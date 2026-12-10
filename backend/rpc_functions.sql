-- =============================================================================
-- FILE: backend/rpc_functions.sql (7 Core Transactional RPCs)
-- RUN ORDER: 2nd in Supabase SQL Editor (after schema.sql)
-- COVERS: RSV-1, RSV-5, RSV-6, CHG-1..8, IOT-1, IOT-3
-- NOTE: Cancel (RSV-4) uses RLS .update(), and Dashboard/Reports (DSH-1..3,
--       RPT-1..3) are computed cleanly in Dart (`analytics_report_service.dart`).
-- =============================================================================

-- 1. ATOMIC RESERVE SLOT [RSV-1] (supports time-based OR kWh-target + optional prepay)
DROP FUNCTION IF EXISTS public.rpc_reserve_slot(bigint, bigint, timestamptz, timestamptz);
CREATE OR REPLACE FUNCTION public.rpc_reserve_slot(
  p_charger_id bigint,
  p_vehicle_id bigint,
  p_start_time timestamptz,
  p_end_time timestamptz,
  p_target_kwh numeric DEFAULT NULL,
  p_prepay boolean DEFAULT false,
  p_payment_method_id bigint DEFAULT NULL
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_ch record; v_veh record; v_pm public.payment_methods%ROWTYPE; v_res public.reservations%ROWTYPE;
  v_prepaid_amount numeric(10,2) := 0;
  v_prepaid_pm_id bigint := NULL;
  v_prepaid_ref text := NULL;
BEGIN
  IF NOT public.is_active_user() THEN RAISE EXCEPTION 'Active driver account required.'; END IF;
  IF p_end_time <= p_start_time OR p_start_time < now() - interval '2 minutes' THEN
    RAISE EXCEPTION 'Invalid reservation time window.';
  END IF;
  IF p_target_kwh IS NOT NULL AND p_target_kwh <= 0 THEN
    RAISE EXCEPTION 'Target energy (kWh) must be greater than zero.';
  END IF;
  IF p_prepay AND (p_target_kwh IS NULL OR p_target_kwh <= 0) THEN
    RAISE EXCEPTION 'Prepayment requires a positive target kWh amount.';
  END IF;

  SELECT c.*, s.status AS station_status, s.name AS station_name, s.latitude AS station_latitude, s.longitude AS station_longitude INTO v_ch
  FROM public.chargers c JOIN public.stations s ON s.station_id = c.station_id
  WHERE c.charger_id = p_charger_id FOR UPDATE OF c;

  IF NOT FOUND OR v_ch.station_status <> 'Active' OR v_ch.status = 'OutOfService' OR v_ch.is_flagged THEN
    RAISE EXCEPTION 'Charger is unavailable or out of service.';
  END IF;

  SELECT * INTO v_veh FROM public.vehicles WHERE vehicle_id = p_vehicle_id AND driver_id = auth.uid();
  IF NOT FOUND OR v_veh.connector_type <> v_ch.connector_type THEN
    RAISE EXCEPTION 'Vehicle not found or connector is incompatible.';
  END IF;

  -- Expire any past-deadline no-show reservations on this charger before checking overlap [RSV-1, RSV-6]
  UPDATE public.reservations
  SET status = 'Expired', updated_at = now()
  WHERE charger_id = p_charger_id AND status = 'Confirmed' AND now() > check_in_deadline;

  IF EXISTS (
    SELECT 1 FROM public.reservations
    WHERE charger_id = p_charger_id AND status IN ('Confirmed', 'CheckedIn')
      AND tstzrange(start_time, end_time, '[)') && tstzrange(p_start_time, p_end_time, '[)')
  ) THEN RAISE EXCEPTION 'Time slot overlaps an existing reservation.'; END IF;

  IF p_prepay THEN
    SELECT * INTO v_pm FROM public.payment_methods
    WHERE driver_id = auth.uid() AND (p_payment_method_id IS NULL OR payment_method_id = p_payment_method_id)
    ORDER BY is_default DESC, created_at ASC LIMIT 1;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'Add a saved payment method in Profile before prepaying.';
    END IF;
    v_prepaid_amount := ROUND(p_target_kwh * v_ch.price_per_kwh, 2);
    v_prepaid_pm_id := v_pm.payment_method_id;
    v_prepaid_ref := 'PRE-' || upper(substr(md5(gen_random_uuid()::text), 1, 8));
  END IF;

  INSERT INTO public.reservations (
    driver_id, charger_id, vehicle_id, start_time, end_time,
    check_in_deadline, status, quoted_price_per_kwh,
    target_kwh, is_prepaid, prepaid_amount, prepaid_payment_method_id, prepaid_reference,
    booking_reference
  ) VALUES (
    auth.uid(), p_charger_id, p_vehicle_id, p_start_time, p_end_time,
    p_start_time + interval '15 minutes', 'Confirmed', v_ch.price_per_kwh,
    p_target_kwh, p_prepay, v_prepaid_amount, v_prepaid_pm_id, v_prepaid_ref,
    'CS-' || upper(substr(md5(gen_random_uuid()::text), 1, 8))
  ) RETURNING * INTO v_res;

  RETURN to_jsonb(v_res) || jsonb_build_object(
    'station_name', v_ch.station_name,
    'station_latitude', v_ch.station_latitude,
    'station_longitude', v_ch.station_longitude,
    'port_id', v_ch.port_id
  );
END;
$$;

-- 2. ATOMIC MODIFY RESERVATION [RSV-5]
DROP FUNCTION IF EXISTS public.rpc_modify_reservation(bigint, bigint, timestamptz, timestamptz);
CREATE OR REPLACE FUNCTION public.rpc_modify_reservation(
  p_reservation_id bigint,
  p_new_charger_id bigint,
  p_new_start_time timestamptz,
  p_new_end_time timestamptz,
  p_target_kwh numeric DEFAULT NULL
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_res public.reservations%ROWTYPE; v_ch record;
BEGIN
  IF NOT public.is_active_user() THEN RAISE EXCEPTION 'Active driver account required.'; END IF;
  IF p_new_end_time <= p_new_start_time OR p_new_start_time < now() - interval '2 minutes' THEN
    RAISE EXCEPTION 'Invalid new time window.';
  END IF;
  IF p_target_kwh IS NOT NULL AND p_target_kwh <= 0 THEN
    RAISE EXCEPTION 'Target energy (kWh) must be greater than zero.';
  END IF;

  SELECT * INTO v_res FROM public.reservations WHERE reservation_id = p_reservation_id FOR UPDATE;
  IF NOT FOUND OR v_res.driver_id <> auth.uid() OR v_res.status <> 'Confirmed' THEN
    RAISE EXCEPTION 'Eligible Confirmed reservation not found.';
  END IF;

  SELECT c.*, s.status AS station_status, s.name AS station_name, s.latitude AS station_latitude, s.longitude AS station_longitude INTO v_ch
  FROM public.chargers c JOIN public.stations s ON s.station_id = c.station_id
  WHERE c.charger_id = p_new_charger_id FOR UPDATE OF c;
  IF NOT FOUND OR v_ch.station_status <> 'Active' OR v_ch.status = 'OutOfService' OR v_ch.is_flagged THEN
    RAISE EXCEPTION 'Target charger is unavailable.';
  END IF;
  IF v_res.vehicle_id IS NOT NULL AND EXISTS (
    SELECT 1 FROM public.vehicles WHERE vehicle_id = v_res.vehicle_id AND connector_type <> v_ch.connector_type
  ) THEN RAISE EXCEPTION 'Target charger connector is incompatible with your vehicle.'; END IF;

  -- Expire any other past-deadline no-show reservations on target charger before checking overlap
  UPDATE public.reservations
  SET status = 'Expired', updated_at = now()
  WHERE charger_id = p_new_charger_id AND reservation_id <> p_reservation_id
    AND status = 'Confirmed' AND now() > check_in_deadline;

  IF EXISTS (
    SELECT 1 FROM public.reservations
    WHERE charger_id = p_new_charger_id AND reservation_id <> p_reservation_id
      AND status IN ('Confirmed', 'CheckedIn')
      AND tstzrange(start_time, end_time, '[)') && tstzrange(p_new_start_time, p_new_end_time, '[)')
  ) THEN RAISE EXCEPTION 'New slot overlaps another booking. Original reservation kept.'; END IF;

  UPDATE public.reservations
  SET charger_id = p_new_charger_id, start_time = p_new_start_time, end_time = p_new_end_time,
      check_in_deadline = p_new_start_time + interval '15 minutes',
      quoted_price_per_kwh = CASE WHEN is_prepaid THEN quoted_price_per_kwh ELSE v_ch.price_per_kwh END,
      target_kwh = CASE WHEN is_prepaid THEN target_kwh ELSE p_target_kwh END,
      updated_at = now()
  WHERE reservation_id = p_reservation_id RETURNING * INTO v_res;

  RETURN to_jsonb(v_res) || jsonb_build_object(
    'station_name', v_ch.station_name,
    'station_latitude', v_ch.station_latitude,
    'station_longitude', v_ch.station_longitude,
    'port_id', v_ch.port_id
  );
END;
$$;

-- 3. CHECK IN AT CHARGER [CHG-1, RSV-6 safety net]
CREATE OR REPLACE FUNCTION public.rpc_check_in_reservation(p_booking_reference text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_res public.reservations%ROWTYPE; v_ch record; v_sess public.charging_sessions%ROWTYPE;
BEGIN
  IF NOT public.is_active_user() THEN RAISE EXCEPTION 'Active driver account required.'; END IF;

  SELECT * INTO v_res FROM public.reservations WHERE booking_reference = trim(p_booking_reference) FOR UPDATE;
  IF NOT FOUND OR v_res.driver_id <> auth.uid() THEN RAISE EXCEPTION 'Reservation not found.'; END IF;

  IF v_res.status = 'Confirmed' AND now() > v_res.check_in_deadline THEN
    RAISE EXCEPTION 'Reservation expired after check-in grace period.';
  END IF;
  IF v_res.status <> 'Confirmed' OR now() < v_res.start_time - interval '10 minutes' THEN
    RAISE EXCEPTION 'Check-in not allowed right now (status: %).', v_res.status;
  END IF;

  SELECT c.*, s.status AS station_status INTO v_ch
  FROM public.chargers c JOIN public.stations s ON s.station_id = c.station_id
  WHERE c.charger_id = v_res.charger_id FOR UPDATE OF c;
  IF NOT FOUND OR v_ch.station_status <> 'Active' OR v_ch.status IN ('OutOfService', 'Occupied') OR v_ch.is_flagged THEN
    RAISE EXCEPTION 'Charger or station is not ready for check-in.';
  END IF;

  UPDATE public.reservations SET status = 'CheckedIn', updated_at = now() WHERE reservation_id = v_res.reservation_id;
  UPDATE public.chargers SET status = 'Occupied', updated_at = now() WHERE charger_id = v_res.charger_id;

  INSERT INTO public.charging_sessions (
    reservation_id, driver_id, charger_id, price_per_kwh_applied,
    target_kwh, is_prepaid, prepaid_amount
  ) VALUES (
    v_res.reservation_id, auth.uid(), v_res.charger_id, v_res.quoted_price_per_kwh,
    v_res.target_kwh, v_res.is_prepaid, v_res.prepaid_amount
  ) RETURNING * INTO v_sess;

  RETURN to_jsonb(v_sess) || jsonb_build_object('end_time_limit', v_res.end_time);
END;
$$;

-- 4. END SESSION, CALCULATE COST & IDEMPOTENT SIMULATED PAYMENT + RECEIPT [CHG-3..6]
--    Safe to call again on a Failed payment — reuses the SAME payment_reference!
CREATE OR REPLACE FUNCTION public.rpc_end_and_pay_session(
  p_session_id bigint, p_payment_method_id bigint DEFAULT NULL, p_simulate_fail boolean DEFAULT false
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_s public.charging_sessions%ROWTYPE; v_p public.payments%ROWTYPE;
  v_pm public.payment_methods%ROWTYPE; v_r public.receipts%ROWTYPE;
  v_res public.reservations%ROWTYPE;
  v_ch record; v_cost numeric(10,2); v_energy numeric(10,3);
BEGIN
  SELECT * INTO v_s FROM public.charging_sessions WHERE session_id = p_session_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Session not found.'; END IF;
  IF auth.uid() IS NOT NULL AND v_s.driver_id <> auth.uid() AND NOT public.is_admin() THEN
    RAISE EXCEPTION 'Not authorized.';
  END IF;

  SELECT c.port_id, s.name AS station_name INTO v_ch
  FROM public.chargers c JOIN public.stations s ON s.station_id = c.station_id
  WHERE c.charger_id = v_s.charger_id;

  IF v_s.reservation_id IS NOT NULL THEN
    SELECT * INTO v_res FROM public.reservations WHERE reservation_id = v_s.reservation_id;
  END IF;

  -- End session & free charger if still running [CHG-3, CHG-4]
  IF v_s.ended_at IS NULL THEN
    v_energy := CASE
      WHEN v_s.target_kwh IS NOT NULL THEN LEAST(v_s.energy_delivered_kwh, v_s.target_kwh)
      ELSE v_s.energy_delivered_kwh
    END;
    v_cost := CASE
      WHEN v_s.is_prepaid THEN v_s.prepaid_amount
      ELSE ROUND(v_energy * v_s.price_per_kwh_applied, 2)
    END;
    UPDATE public.charging_sessions
    SET ended_at = now(), energy_delivered_kwh = v_energy, total_cost = v_cost
    WHERE session_id = p_session_id RETURNING * INTO v_s;

    IF v_s.reservation_id IS NOT NULL THEN
      UPDATE public.reservations SET status = 'Completed', updated_at = now() WHERE reservation_id = v_s.reservation_id;
    END IF;
    UPDATE public.chargers SET status = 'Available', updated_at = now()
    WHERE charger_id = v_s.charger_id AND status <> 'OutOfService' AND is_flagged = false;
  END IF;

  -- Fetch or create single payment record with unique payment_reference [CHG-5]
  SELECT * INTO v_p FROM public.payments WHERE session_id = p_session_id FOR UPDATE;
  IF NOT FOUND THEN
    INSERT INTO public.payments (session_id, amount, status, payment_reference)
    VALUES (
      p_session_id,
      v_s.total_cost,
      'Pending',
      COALESCE(v_res.prepaid_reference, 'PAY-' || p_session_id || '-' || upper(substr(md5(gen_random_uuid()::text), 1, 8)))
    )
    RETURNING * INTO v_p;
  ELSIF v_p.status = 'Paid' THEN
    SELECT * INTO v_r FROM public.receipts WHERE payment_id = v_p.payment_id;
    RETURN jsonb_build_object(
      'already_paid', true, 'status', 'Paid', 'payment_reference', v_p.payment_reference,
      'receipt_id', v_r.receipt_id, 'issued_at', v_r.issued_at, 'total_cost', v_p.amount,
      'energy_kwh', v_s.energy_delivered_kwh, 'rate_applied', v_s.price_per_kwh_applied,
      'station_name', v_ch.station_name, 'port_id', v_ch.port_id,
      'started_at', v_s.started_at, 'ended_at', v_s.ended_at
    );
  END IF;

  -- If the reservation was already prepaid, settle immediately without charging again
  IF v_s.is_prepaid THEN
    UPDATE public.payments
    SET status = 'Paid',
        payment_method_id = COALESCE(v_res.prepaid_payment_method_id, p_payment_method_id),
        paid_at = now(),
        failure_reason = NULL
    WHERE payment_id = v_p.payment_id RETURNING * INTO v_p;

    INSERT INTO public.receipts (payment_id) VALUES (v_p.payment_id) ON CONFLICT (payment_id) DO NOTHING;
    SELECT * INTO v_r FROM public.receipts WHERE payment_id = v_p.payment_id;

    RETURN jsonb_build_object(
      'already_paid', true, 'status', 'Paid', 'payment_reference', v_p.payment_reference,
      'receipt_id', v_r.receipt_id, 'issued_at', v_r.issued_at, 'total_cost', v_p.amount,
      'energy_kwh', v_s.energy_delivered_kwh, 'rate_applied', v_s.price_per_kwh_applied,
      'station_name', v_ch.station_name, 'port_id', v_ch.port_id,
      'started_at', v_s.started_at, 'ended_at', v_s.ended_at
    );
  END IF;

  SELECT * INTO v_pm FROM public.payment_methods
  WHERE driver_id = v_s.driver_id AND (p_payment_method_id IS NULL OR payment_method_id = p_payment_method_id)
  ORDER BY is_default DESC, created_at ASC LIMIT 1;

  IF NOT FOUND OR p_simulate_fail OR (v_pm.payment_token LIKE 'tok_fail%' AND v_p.status = 'Pending') THEN
    UPDATE public.payments SET status = 'Failed', payment_method_id = v_pm.payment_method_id,
      failure_reason = CASE WHEN v_pm.payment_method_id IS NULL
        THEN 'No saved payment method found. Add a card in Profile and retry.'
        ELSE 'Simulated payment failed. Retry with the same reference.' END
    WHERE payment_id = v_p.payment_id RETURNING * INTO v_p;
    RETURN jsonb_build_object(
      'status', 'Failed', 'payment_reference', v_p.payment_reference, 'amount', v_p.amount,
      'energy_kwh', v_s.energy_delivered_kwh, 'rate_applied', v_s.price_per_kwh_applied,
      'station_name', v_ch.station_name, 'port_id', v_ch.port_id,
      'started_at', v_s.started_at, 'ended_at', v_s.ended_at, 'reason', v_p.failure_reason
    );
  END IF;

  UPDATE public.payments SET status = 'Paid', payment_method_id = v_pm.payment_method_id, paid_at = now(), failure_reason = NULL
  WHERE payment_id = v_p.payment_id RETURNING * INTO v_p;

  INSERT INTO public.receipts (payment_id) VALUES (v_p.payment_id) ON CONFLICT (payment_id) DO NOTHING;
  SELECT * INTO v_r FROM public.receipts WHERE payment_id = v_p.payment_id;

  RETURN jsonb_build_object(
    'already_paid', false, 'status', 'Paid', 'payment_reference', v_p.payment_reference,
    'receipt_id', v_r.receipt_id, 'issued_at', v_r.issued_at, 'total_cost', v_p.amount,
    'energy_kwh', v_s.energy_delivered_kwh, 'rate_applied', v_s.price_per_kwh_applied,
    'station_name', v_ch.station_name, 'port_id', v_ch.port_id,
    'started_at', v_s.started_at, 'ended_at', v_s.ended_at
  );
END;
$$;

-- 5. EXPIRE NO-SHOW RESERVATIONS & OVERDUE SESSIONS [RSV-6, CHG-3]
CREATE OR REPLACE FUNCTION public.rpc_expire_no_shows()
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_count integer; v_s record;
BEGIN
  UPDATE public.reservations SET status = 'Expired', updated_at = now()
  WHERE status = 'Confirmed' AND now() > check_in_deadline;
  GET DIAGNOSTICS v_count = ROW_COUNT;

  FOR v_s IN
    SELECT s.session_id FROM public.charging_sessions s
    LEFT JOIN public.reservations r ON r.reservation_id = s.reservation_id
    WHERE s.ended_at IS NULL
      AND (
        (r.end_time IS NOT NULL AND now() >= r.end_time)
        OR (s.target_kwh IS NOT NULL AND s.energy_delivered_kwh >= s.target_kwh)
      )
  LOOP
    PERFORM public.rpc_end_and_pay_session(v_s.session_id);
  END LOOP;
  RETURN v_count;
END;
$$;

-- 6. SIMULATED IOT CHARGER EVENT [IOT-1, IOT-3, CHG-2, CHG-3]
CREATE OR REPLACE FUNCTION public.rpc_charger_event(
  p_simulator_key text, p_charger_id bigint, p_status public.charger_status,
  p_kwh numeric DEFAULT NULL, p_vehicle_full boolean DEFAULT false, p_fault text DEFAULT NULL
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_eff public.charger_status := COALESCE(CASE WHEN p_fault IS NOT NULL THEN 'OutOfService'::public.charger_status END, p_status);
        v_sid bigint;
        v_energy numeric(10,3);
        v_target numeric(10,3);
BEGIN
  IF p_simulator_key IS DISTINCT FROM 'CHARGESPOT_SIM_2026' THEN RAISE EXCEPTION 'Unauthorized simulator key.'; END IF;

  INSERT INTO public.charger_status_events (charger_id, reported_status, energy_kwh_reading, fault_code)
  VALUES (p_charger_id, v_eff, p_kwh, p_fault);

  SELECT session_id INTO v_sid FROM public.charging_sessions
  WHERE charger_id = p_charger_id AND ended_at IS NULL ORDER BY started_at DESC LIMIT 1;

  IF v_sid IS NULL AND p_vehicle_full AND v_eff = 'Occupied' THEN
    UPDATE public.chargers
    SET status = CASE WHEN status <> 'OutOfService' AND is_flagged = false THEN 'Available'::public.charger_status ELSE status END,
        last_heartbeat_at = now(), updated_at = now()
    WHERE charger_id = p_charger_id;
  ELSIF v_sid IS NULL AND p_kwh IS NOT NULL AND v_eff = 'Occupied' THEN
    -- Ignore stale in-flight kWh ticks after the driver already stopped charging.
    UPDATE public.chargers SET last_heartbeat_at = now() WHERE charger_id = p_charger_id;
  ELSE
    UPDATE public.chargers SET status = v_eff, last_heartbeat_at = now(), updated_at = now(),
      is_flagged = CASE WHEN v_eff = 'OutOfService' THEN true ELSE is_flagged END,
      flag_notes = COALESCE(p_fault, flag_notes)
    WHERE charger_id = p_charger_id;
  END IF;

  IF v_sid IS NOT NULL AND p_kwh IS NOT NULL THEN
    UPDATE public.charging_sessions
    SET energy_delivered_kwh = CASE
          WHEN target_kwh IS NOT NULL THEN LEAST(GREATEST(energy_delivered_kwh, p_kwh), target_kwh)
          ELSE GREATEST(energy_delivered_kwh, p_kwh)
        END,
        total_cost = CASE
          WHEN is_prepaid THEN prepaid_amount
          ELSE ROUND((CASE
            WHEN target_kwh IS NOT NULL THEN LEAST(GREATEST(energy_delivered_kwh, p_kwh), target_kwh)
            ELSE GREATEST(energy_delivered_kwh, p_kwh)
          END) * price_per_kwh_applied, 2)
        END
    WHERE session_id = v_sid
    RETURNING energy_delivered_kwh, target_kwh INTO v_energy, v_target;
  END IF;
  IF v_sid IS NOT NULL AND (
    p_vehicle_full
    OR v_eff = 'OutOfService'
    OR (v_target IS NOT NULL AND v_energy >= v_target)
  ) THEN
    PERFORM public.rpc_end_and_pay_session(v_sid);
  END IF;

  SELECT status INTO v_eff FROM public.chargers WHERE charger_id = p_charger_id;
  RETURN jsonb_build_object('charger_id', p_charger_id, 'status', v_eff, 'session_id', v_sid);
END;
$$;

-- 7. WALK-IN SESSION WITHOUT RESERVATION [CHG-8]
CREATE OR REPLACE FUNCTION public.rpc_start_walk_in_session(p_charger_id bigint, p_vehicle_id bigint)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_ch record; v_veh record; v_sess public.charging_sessions%ROWTYPE;
BEGIN
  IF NOT public.is_active_user() THEN RAISE EXCEPTION 'Active driver account required.'; END IF;

  SELECT c.*, s.status AS station_status, s.name AS station_name INTO v_ch
  FROM public.chargers c JOIN public.stations s ON s.station_id = c.station_id
  WHERE c.charger_id = p_charger_id FOR UPDATE OF c;

  IF NOT FOUND OR v_ch.station_status <> 'Active' OR v_ch.status <> 'Available' OR v_ch.is_flagged THEN
    RAISE EXCEPTION 'Only available chargers can start a walk-in session.';
  END IF;

  SELECT * INTO v_veh FROM public.vehicles WHERE vehicle_id = p_vehicle_id AND driver_id = auth.uid();
  IF NOT FOUND OR v_veh.connector_type <> v_ch.connector_type THEN
    RAISE EXCEPTION 'Vehicle not found or connector is incompatible.';
  END IF;

  -- Expire any past-deadline no-show reservations on this charger before checking upcoming bookings
  UPDATE public.reservations
  SET status = 'Expired', updated_at = now()
  WHERE charger_id = p_charger_id AND status = 'Confirmed' AND now() > check_in_deadline;

  IF EXISTS (
    SELECT 1 FROM public.reservations
    WHERE charger_id = p_charger_id AND status IN ('Confirmed', 'CheckedIn')
      AND tstzrange(start_time, end_time, '[)') && tstzrange(now(), now() + interval '30 minutes', '[)')
  ) THEN RAISE EXCEPTION 'Charger has an upcoming reservation within 30 minutes.'; END IF;

  UPDATE public.chargers SET status = 'Occupied', updated_at = now() WHERE charger_id = p_charger_id;
  INSERT INTO public.charging_sessions (reservation_id, driver_id, charger_id, price_per_kwh_applied)
  VALUES (NULL, auth.uid(), p_charger_id, v_ch.price_per_kwh)
  RETURNING * INTO v_sess;

  RETURN to_jsonb(v_sess) || jsonb_build_object('station_name', v_ch.station_name, 'port_id', v_ch.port_id);
END;
$$;

-- AUTO-DISCONNECT TRIGGERS FOR TARGET kWh SESSIONS
CREATE OR REPLACE FUNCTION public.cap_session_energy_to_target()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NEW.target_kwh IS NOT NULL AND NEW.energy_delivered_kwh > NEW.target_kwh THEN
    NEW.energy_delivered_kwh := NEW.target_kwh;
  END IF;
  IF NEW.is_prepaid THEN
    NEW.total_cost := NEW.prepaid_amount;
  ELSIF NEW.target_kwh IS NOT NULL AND NEW.energy_delivered_kwh >= NEW.target_kwh THEN
    NEW.total_cost := ROUND(NEW.energy_delivered_kwh * NEW.price_per_kwh_applied, 2);
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_cap_session_energy ON public.charging_sessions;
CREATE TRIGGER trg_cap_session_energy
  BEFORE UPDATE OF energy_delivered_kwh ON public.charging_sessions
  FOR EACH ROW EXECUTE FUNCTION public.cap_session_energy_to_target();

CREATE OR REPLACE FUNCTION public.auto_disconnect_on_target_kwh()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  PERFORM public.rpc_end_and_pay_session(NEW.session_id);
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_auto_disconnect_target_kwh ON public.charging_sessions;
CREATE TRIGGER trg_auto_disconnect_target_kwh
  AFTER UPDATE OF energy_delivered_kwh ON public.charging_sessions
  FOR EACH ROW
  WHEN (NEW.ended_at IS NULL AND NEW.target_kwh IS NOT NULL AND NEW.energy_delivered_kwh >= NEW.target_kwh)
  EXECUTE FUNCTION public.auto_disconnect_on_target_kwh();

-- PERMISSIONS & OPTIONAL 5-MINUTE CRON SCHEDULE [RSV-6]
GRANT EXECUTE ON FUNCTION public.rpc_reserve_slot(bigint, bigint, timestamptz, timestamptz, numeric, boolean, bigint) TO authenticated;
GRANT EXECUTE ON FUNCTION public.rpc_modify_reservation(bigint, bigint, timestamptz, timestamptz, numeric) TO authenticated;
GRANT EXECUTE ON FUNCTION public.rpc_check_in_reservation(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.rpc_end_and_pay_session(bigint, bigint, boolean) TO authenticated;
GRANT EXECUTE ON FUNCTION public.rpc_expire_no_shows() TO authenticated;
GRANT EXECUTE ON FUNCTION public.rpc_charger_event(text, bigint, public.charger_status, numeric, boolean, text) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.rpc_start_walk_in_session(bigint, bigint) TO authenticated;

DO $$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron') THEN
    IF EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'chargespot_expire_no_shows') THEN
      PERFORM cron.unschedule('chargespot_expire_no_shows');
    END IF;
    PERFORM cron.schedule('chargespot_expire_no_shows', '*/5 * * * *', 'SELECT public.rpc_expire_no_shows();');
  END IF;
END $$;
