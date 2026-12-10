-- =============================================================================
-- FILE: backend/schema.sql
-- PROJECT: ChargeSpot (CS 1350 — Group 5)
-- RUN ORDER: 1st in Supabase SQL Editor
-- COVERS: S3-01, AUTH-1, DRV-1, STN-1, STN-6, DSH-4, RSV-1 (DB constraint),
--         NFR-4 (indexes), and all 15 Phase 2 Class Diagram entities.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. EXTENSIONS
-- -----------------------------------------------------------------------------
CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE EXTENSION IF NOT EXISTS btree_gist;

-- -----------------------------------------------------------------------------
-- 2. ENUMS (Phase 2 Section 8.4 Class Diagram)
-- -----------------------------------------------------------------------------
DO $$ BEGIN
  CREATE TYPE public.account_status AS ENUM ('Active', 'Suspended', 'Deactivated');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE public.user_role AS ENUM ('Driver', 'SystemAdmin');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE public.connector_type AS ENUM ('Type2', 'CCS2', 'CHAdeMO', 'GBT');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE public.current_type AS ENUM ('AC', 'DC');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE public.station_status AS ENUM ('Active', 'Inactive', 'Maintenance');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE public.charger_status AS ENUM ('Available', 'Reserved', 'Occupied', 'OutOfService');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE public.reservation_status AS ENUM ('Confirmed', 'CheckedIn', 'Completed', 'Cancelled', 'Expired');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE public.payment_status AS ENUM ('Pending', 'Paid', 'Failed');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE public.report_type AS ENUM ('Daily', 'Weekly', 'Monthly');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

-- -----------------------------------------------------------------------------
-- 3. CORE TABLES (All 15 Class Diagram Entities)
-- -----------------------------------------------------------------------------

-- 1–3. User (Driver & SystemAdmin distinguished by `role`)
CREATE TABLE IF NOT EXISTS public.users (
  id             uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name      text NOT NULL,
  email          text NOT NULL UNIQUE,
  phone          text,
  role           public.user_role NOT NULL DEFAULT 'Driver',
  account_status public.account_status NOT NULL DEFAULT 'Active',
  created_at     timestamptz NOT NULL DEFAULT now(),
  updated_at     timestamptz NOT NULL DEFAULT now()
);

-- 4. Vehicle
CREATE TABLE IF NOT EXISTS public.vehicles (
  vehicle_id       bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  driver_id        uuid NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  label            text NOT NULL DEFAULT '',
  plate_number     text NOT NULL,
  make             text,
  model            text,
  year             integer CHECK (year IS NULL OR year BETWEEN 1990 AND 2035),
  color            text,
  connector_type   public.connector_type NOT NULL,
  battery_capacity numeric(6,2) NOT NULL CHECK (battery_capacity > 0),
  is_default       boolean NOT NULL DEFAULT false,
  created_at       timestamptz NOT NULL DEFAULT now(),
  UNIQUE (driver_id, plate_number)
);

-- 5. PaymentMethod (Simulated tokenized payment methods — never raw card numbers)
CREATE TABLE IF NOT EXISTS public.payment_methods (
  payment_method_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  driver_id         uuid NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  payment_token     text NOT NULL,
  label             text NOT NULL DEFAULT 'Simulated Card',
  last4             text NOT NULL CHECK (char_length(last4) = 4),
  is_default        boolean NOT NULL DEFAULT false,
  created_at        timestamptz NOT NULL DEFAULT now()
);

-- 6. Station
CREATE TABLE IF NOT EXISTS public.stations (
  station_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name       text NOT NULL,
  address    text NOT NULL,
  latitude   double precision NOT NULL CHECK (latitude BETWEEN -90 AND 90),
  longitude  double precision NOT NULL CHECK (longitude BETWEEN -180 AND 180),
  status     public.station_status NOT NULL DEFAULT 'Active',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- 7. Charger
CREATE TABLE IF NOT EXISTS public.chargers (
  charger_id        bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  station_id        bigint NOT NULL REFERENCES public.stations(station_id) ON DELETE CASCADE,
  port_id           text NOT NULL,
  connector_type    public.connector_type NOT NULL,
  current_type      public.current_type NOT NULL,
  price_per_kwh     numeric(8,2) NOT NULL CHECK (price_per_kwh > 0),
  status            public.charger_status NOT NULL DEFAULT 'Available',
  is_flagged        boolean NOT NULL DEFAULT false,
  flag_notes        text,
  last_heartbeat_at timestamptz DEFAULT now(),
  created_at        timestamptz NOT NULL DEFAULT now(),
  updated_at        timestamptz NOT NULL DEFAULT now(),
  UNIQUE (station_id, port_id)
);

-- Supporting table: Favorite Stations [SRC-6]
CREATE TABLE IF NOT EXISTS public.favorite_stations (
  driver_id  uuid NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  station_id bigint NOT NULL REFERENCES public.stations(station_id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (driver_id, station_id)
);

-- 8. Reservation (Protected against overlapping active bookings at DB level!)
CREATE TABLE IF NOT EXISTS public.reservations (
  reservation_id            bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  driver_id                 uuid NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  charger_id                bigint NOT NULL REFERENCES public.chargers(charger_id) ON DELETE CASCADE,
  vehicle_id                bigint REFERENCES public.vehicles(vehicle_id) ON DELETE SET NULL,
  start_time                timestamptz NOT NULL,
  end_time                  timestamptz NOT NULL,
  check_in_deadline         timestamptz NOT NULL,
  status                    public.reservation_status NOT NULL DEFAULT 'Confirmed',
  quoted_price_per_kwh      numeric(8,2) NOT NULL CHECK (quoted_price_per_kwh > 0),
  target_kwh                numeric(10,3) CHECK (target_kwh IS NULL OR target_kwh > 0),
  is_prepaid                boolean NOT NULL DEFAULT false,
  prepaid_amount            numeric(10,2) NOT NULL DEFAULT 0 CHECK (prepaid_amount >= 0),
  prepaid_payment_method_id bigint REFERENCES public.payment_methods(payment_method_id) ON DELETE SET NULL,
  prepaid_reference         text UNIQUE,
  booking_reference         text NOT NULL UNIQUE,
  created_at                timestamptz NOT NULL DEFAULT now(),
  updated_at                timestamptz NOT NULL DEFAULT now(),
  CHECK (end_time > start_time),
  CHECK (check_in_deadline >= start_time),
  CONSTRAINT no_overlapping_active_reservations
    EXCLUDE USING gist (
      charger_id WITH =,
      tstzrange(start_time, end_time, '[)') WITH &&
    )
    WHERE (status IN ('Confirmed', 'CheckedIn'))
);

-- 9. ChargingSession (reservation_id nullable to support walk-in CHG-8)
CREATE TABLE IF NOT EXISTS public.charging_sessions (
  session_id             bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  reservation_id         bigint UNIQUE REFERENCES public.reservations(reservation_id) ON DELETE SET NULL,
  driver_id              uuid NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  charger_id             bigint NOT NULL REFERENCES public.chargers(charger_id) ON DELETE CASCADE,
  started_at             timestamptz NOT NULL DEFAULT now(),
  ended_at               timestamptz,
  energy_delivered_kwh   numeric(10,3) NOT NULL DEFAULT 0 CHECK (energy_delivered_kwh >= 0),
  target_kwh             numeric(10,3) CHECK (target_kwh IS NULL OR target_kwh > 0),
  is_prepaid             boolean NOT NULL DEFAULT false,
  prepaid_amount         numeric(10,2) NOT NULL DEFAULT 0 CHECK (prepaid_amount >= 0),
  price_per_kwh_applied  numeric(8,2) NOT NULL CHECK (price_per_kwh_applied > 0),
  total_cost             numeric(10,2) NOT NULL DEFAULT 0 CHECK (total_cost >= 0),
  created_at             timestamptz NOT NULL DEFAULT now(),
  CHECK (ended_at IS NULL OR ended_at >= started_at)
);

-- 10. Payment (payment_reference is UNIQUE to prevent duplicate charges [CHG-5])
CREATE TABLE IF NOT EXISTS public.payments (
  payment_id        bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  session_id        bigint NOT NULL REFERENCES public.charging_sessions(session_id) ON DELETE CASCADE,
  payment_method_id bigint REFERENCES public.payment_methods(payment_method_id) ON DELETE SET NULL,
  amount            numeric(10,2) NOT NULL CHECK (amount >= 0),
  status            public.payment_status NOT NULL DEFAULT 'Pending',
  paid_at           timestamptz,
  payment_reference text NOT NULL UNIQUE,
  failure_reason    text,
  created_at        timestamptz NOT NULL DEFAULT now()
);

-- 11. Receipt (1-to-1 with a paid Payment [CHG-6])
CREATE TABLE IF NOT EXISTS public.receipts (
  receipt_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  payment_id bigint NOT NULL UNIQUE REFERENCES public.payments(payment_id) ON DELETE CASCADE,
  issued_at  timestamptz NOT NULL DEFAULT now()
);

-- 12. ChargerStatusEvent (Incoming simulated IoT sensor events [IOT-1, IOT-3, CHG-2])
CREATE TABLE IF NOT EXISTS public.charger_status_events (
  event_id           bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  charger_id         bigint NOT NULL REFERENCES public.chargers(charger_id) ON DELETE CASCADE,
  reported_status    public.charger_status NOT NULL,
  energy_kwh_reading numeric(10,3),
  fault_code         text,
  received_at        timestamptz NOT NULL DEFAULT now()
);

-- 13. StationChangeLog (Read-only audit history [STN-6])
CREATE TABLE IF NOT EXISTS public.station_change_logs (
  change_id   bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  station_id  bigint REFERENCES public.stations(station_id) ON DELETE SET NULL,
  admin_id    uuid REFERENCES public.users(id) ON DELETE SET NULL,
  changed_at  timestamptz NOT NULL DEFAULT now(),
  change_type text NOT NULL,
  old_value   text,
  new_value   text
);

-- 14. ChargerChangeLog (Read-only audit history [STN-6])
CREATE TABLE IF NOT EXISTS public.charger_change_logs (
  change_id   bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  charger_id  bigint REFERENCES public.chargers(charger_id) ON DELETE SET NULL,
  admin_id    uuid REFERENCES public.users(id) ON DELETE SET NULL,
  changed_at  timestamptz NOT NULL DEFAULT now(),
  change_type text NOT NULL,
  old_value   text,
  new_value   text
);

-- Supporting Audit Table: User Account Status Audit Log [DSH-4]
CREATE TABLE IF NOT EXISTS public.user_status_audit_logs (
  audit_id   bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  target_id  uuid REFERENCES public.users(id) ON DELETE SET NULL,
  admin_id   uuid REFERENCES public.users(id) ON DELETE SET NULL,
  changed_at timestamptz NOT NULL DEFAULT now(),
  old_status public.account_status,
  new_status public.account_status NOT NULL
);

-- 15. Report [RPT-1, RPT-2, RPT-3]
CREATE TABLE IF NOT EXISTS public.reports (
  report_id          bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  admin_id           uuid REFERENCES public.users(id) ON DELETE SET NULL,
  report_type        public.report_type NOT NULL,
  period_start       date NOT NULL,
  period_end         date NOT NULL,
  generated_at       timestamptz NOT NULL DEFAULT now(),
  total_sessions     integer NOT NULL DEFAULT 0,
  total_energy_kwh   numeric(12,3) NOT NULL DEFAULT 0,
  total_revenue      numeric(12,2) NOT NULL DEFAULT 0,
  utilization_rate   numeric(5,2) NOT NULL DEFAULT 0,
  reservation_count  integer NOT NULL DEFAULT 0,
  cancellation_count integer NOT NULL DEFAULT 0,
  CHECK (period_end >= period_start)
);

-- -----------------------------------------------------------------------------
-- 4. PERFORMANCE INDEXES (NFR-4: Search & Dashboard < 3 seconds)
-- -----------------------------------------------------------------------------
CREATE INDEX IF NOT EXISTS idx_stations_status ON public.stations(status);
CREATE INDEX IF NOT EXISTS idx_chargers_station_status ON public.chargers(station_id, status);
CREATE INDEX IF NOT EXISTS idx_chargers_flagged ON public.chargers(is_flagged) WHERE is_flagged = true;
CREATE INDEX IF NOT EXISTS idx_reservations_driver_time ON public.reservations(driver_id, start_time DESC);
CREATE INDEX IF NOT EXISTS idx_reservations_charger_status ON public.reservations(charger_id, status, start_time);
CREATE INDEX IF NOT EXISTS idx_reservations_expiry ON public.reservations(check_in_deadline) WHERE status = 'Confirmed';
CREATE INDEX IF NOT EXISTS idx_sessions_driver_time ON public.charging_sessions(driver_id, started_at DESC);
CREATE INDEX IF NOT EXISTS idx_sessions_charger_time ON public.charging_sessions(charger_id, started_at DESC);
CREATE INDEX IF NOT EXISTS idx_payments_session ON public.payments(session_id);
CREATE INDEX IF NOT EXISTS idx_events_charger_time ON public.charger_status_events(charger_id, received_at DESC);

-- -----------------------------------------------------------------------------
-- 5. AUTH & SECURITY HELPER FUNCTIONS
-- -----------------------------------------------------------------------------

-- Automatically create a public.users profile when a user registers via Supabase Auth [AUTH-1]
CREATE OR REPLACE FUNCTION public.handle_new_auth_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.users (id, full_name, email, phone, role, account_status)
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data ->> 'full_name', split_part(NEW.email, '@', 1)),
    NEW.email,
    NEW.raw_user_meta_data ->> 'phone',
    'Driver', -- Always Driver on public signup; admins are promoted by DB/seed only
    'Active'
  )
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_auth_user();

-- Check if the currently authenticated user is Active (blocks Suspended/Deactivated)
CREATE OR REPLACE FUNCTION public.is_active_user()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.users
    WHERE id = auth.uid() AND account_status = 'Active'
  );
$$;

-- Check if the currently authenticated user is an Active SystemAdmin
CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.users
    WHERE id = auth.uid()
      AND role = 'SystemAdmin'
      AND account_status = 'Active'
  );
$$;

-- Prevent Drivers from escalating their own role or reactivating a Suspended account
CREATE OR REPLACE FUNCTION public.guard_user_profile_update()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.uid() IS NOT NULL AND NOT public.is_admin() THEN
    IF NEW.role IS DISTINCT FROM OLD.role THEN
      RAISE EXCEPTION 'Only SystemAdmin can change user roles.';
    END IF;
    -- Drivers may only deactivate their own Active account (DRV-4), never unsuspend themselves
    IF NEW.account_status IS DISTINCT FROM OLD.account_status THEN
      IF NOT (OLD.account_status = 'Active' AND NEW.account_status = 'Deactivated') THEN
        RAISE EXCEPTION 'Only SystemAdmin can change account status.';
      END IF;
      IF EXISTS (
        SELECT 1 FROM public.reservations
        WHERE driver_id = OLD.user_id AND status IN ('Confirmed', 'CheckedIn')
      ) THEN
        RAISE EXCEPTION 'Cancel or complete your active reservations before deactivating your account.';
      END IF;
      IF EXISTS (
        SELECT 1 FROM public.charging_sessions
        WHERE driver_id = OLD.user_id AND ended_at IS NULL
      ) THEN
        RAISE EXCEPTION 'End your active charging session before deactivating your account.';
      END IF;
    END IF;
  END IF;
  NEW.updated_at := now();
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_guard_user_profile_update ON public.users;
CREATE TRIGGER trg_guard_user_profile_update
  BEFORE UPDATE ON public.users
  FOR EACH ROW EXECUTE FUNCTION public.guard_user_profile_update();

-- -----------------------------------------------------------------------------
-- 6. AUTOMATIC READ-ONLY AUDIT TRIGGERS [STN-6, DSH-4]
-- -----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.log_station_changes()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    INSERT INTO public.station_change_logs(station_id, admin_id, change_type, old_value, new_value)
    VALUES (NEW.station_id, auth.uid(), 'INSERT', NULL, to_jsonb(NEW)::text);
    RETURN NEW;
  ELSIF TG_OP = 'UPDATE' THEN
    INSERT INTO public.station_change_logs(station_id, admin_id, change_type, old_value, new_value)
    VALUES (NEW.station_id, auth.uid(), 'UPDATE', to_jsonb(OLD)::text, to_jsonb(NEW)::text);
    RETURN NEW;
  ELSIF TG_OP = 'DELETE' THEN
    INSERT INTO public.station_change_logs(station_id, admin_id, change_type, old_value, new_value)
    VALUES (NULL, auth.uid(), 'DELETE', to_jsonb(OLD)::text, NULL);
    RETURN OLD;
  END IF;
  RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_log_station_changes ON public.stations;
CREATE TRIGGER trg_log_station_changes
  AFTER INSERT OR UPDATE OR DELETE ON public.stations
  FOR EACH ROW EXECUTE FUNCTION public.log_station_changes();

CREATE OR REPLACE FUNCTION public.log_charger_changes()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  -- Only record admin-initiated changes; driver session RPCs and IoT ticks go to charger_status_events
  IF NOT public.is_admin() THEN
    RETURN COALESCE(NEW, OLD);
  END IF;
  IF TG_OP = 'INSERT' THEN
    INSERT INTO public.charger_change_logs(charger_id, admin_id, change_type, old_value, new_value)
    VALUES (NEW.charger_id, auth.uid(), 'INSERT', NULL, to_jsonb(NEW)::text);
    RETURN NEW;
  ELSIF TG_OP = 'UPDATE' THEN
    INSERT INTO public.charger_change_logs(charger_id, admin_id, change_type, old_value, new_value)
    VALUES (NEW.charger_id, auth.uid(), 'UPDATE', to_jsonb(OLD)::text, to_jsonb(NEW)::text);
    RETURN NEW;
  ELSIF TG_OP = 'DELETE' THEN
    INSERT INTO public.charger_change_logs(charger_id, admin_id, change_type, old_value, new_value)
    VALUES (NULL, auth.uid(), 'DELETE', to_jsonb(OLD)::text, NULL);
    RETURN OLD;
  END IF;
  RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_log_charger_changes ON public.chargers;
CREATE TRIGGER trg_log_charger_changes
  AFTER INSERT OR UPDATE OR DELETE ON public.chargers
  FOR EACH ROW EXECUTE FUNCTION public.log_charger_changes();

CREATE OR REPLACE FUNCTION public.log_user_status_changes()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NEW.account_status IS DISTINCT FROM OLD.account_status THEN
    INSERT INTO public.user_status_audit_logs(target_id, admin_id, old_status, new_status)
    VALUES (NEW.id, auth.uid(), OLD.account_status, NEW.account_status);
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_log_user_status_changes ON public.users;
CREATE TRIGGER trg_log_user_status_changes
  AFTER UPDATE ON public.users
  FOR EACH ROW EXECUTE FUNCTION public.log_user_status_changes();

-- -----------------------------------------------------------------------------
-- 7. ROW LEVEL SECURITY (RLS) POLICIES [AUTH-1, DRV-1, STN-1, STN-6, DSH-4]
-- -----------------------------------------------------------------------------
ALTER TABLE public.users                  ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.vehicles               ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payment_methods        ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.stations               ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.chargers               ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.favorite_stations      ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.reservations           ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.charging_sessions      ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payments               ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.receipts               ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.charger_status_events  ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.station_change_logs    ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.charger_change_logs    ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_status_audit_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.reports                ENABLE ROW LEVEL SECURITY;

-- users
DROP POLICY IF EXISTS users_select_self_or_admin ON public.users;
CREATE POLICY users_select_self_or_admin ON public.users
  FOR SELECT USING (id = auth.uid() OR public.is_admin());

DROP POLICY IF EXISTS users_update_self_or_admin ON public.users;
CREATE POLICY users_update_self_or_admin ON public.users
  FOR UPDATE
  USING ((id = auth.uid() AND public.is_active_user()) OR public.is_admin())
  WITH CHECK (id = auth.uid() OR public.is_admin());

-- vehicles (Drivers own records only [DRV-1])
DROP POLICY IF EXISTS vehicles_driver_own ON public.vehicles;
CREATE POLICY vehicles_driver_own ON public.vehicles
  FOR ALL
  USING ((driver_id = auth.uid() AND public.is_active_user()) OR public.is_admin())
  WITH CHECK (driver_id = auth.uid() AND public.is_active_user());

-- payment_methods (Drivers own records only [DRV-1])
DROP POLICY IF EXISTS payment_methods_driver_own ON public.payment_methods;
CREATE POLICY payment_methods_driver_own ON public.payment_methods
  FOR ALL
  USING (driver_id = auth.uid() AND public.is_active_user())
  WITH CHECK (driver_id = auth.uid() AND public.is_active_user());

-- favorite_stations (Drivers own favorites [SRC-6])
DROP POLICY IF EXISTS favorites_driver_own ON public.favorite_stations;
CREATE POLICY favorites_driver_own ON public.favorite_stations
  FOR ALL
  USING (driver_id = auth.uid() AND public.is_active_user())
  WITH CHECK (driver_id = auth.uid() AND public.is_active_user());

-- stations (Active users read; SystemAdmin full CRUD [STN-1])
DROP POLICY IF EXISTS stations_select_active ON public.stations;
CREATE POLICY stations_select_active ON public.stations
  FOR SELECT USING (public.is_active_user());

DROP POLICY IF EXISTS stations_admin_write ON public.stations;
CREATE POLICY stations_admin_write ON public.stations
  FOR ALL USING (public.is_admin()) WITH CHECK (public.is_admin());

-- chargers (Active users read; SystemAdmin full CRUD [STN-1])
DROP POLICY IF EXISTS chargers_select_active ON public.chargers;
CREATE POLICY chargers_select_active ON public.chargers
  FOR SELECT USING (public.is_active_user());

DROP POLICY IF EXISTS chargers_admin_write ON public.chargers;
CREATE POLICY chargers_admin_write ON public.chargers
  FOR ALL USING (public.is_admin()) WITH CHECK (public.is_admin());

-- reservations (Read own or admin; drivers can cancel own Confirmed bookings via RLS; reserve/modify via RPC)
DROP POLICY IF EXISTS reservations_select_own_or_admin ON public.reservations;
CREATE POLICY reservations_select_own_or_admin ON public.reservations
  FOR SELECT USING ((driver_id = auth.uid() AND public.is_active_user()) OR public.is_admin());

DROP POLICY IF EXISTS reservations_driver_cancel ON public.reservations;
CREATE POLICY reservations_driver_cancel ON public.reservations
  FOR UPDATE
  USING (driver_id = auth.uid() AND public.is_active_user() AND status = 'Confirmed')
  WITH CHECK (driver_id = auth.uid() AND status = 'Cancelled');

-- charging_sessions (Read own or admin; writes go through RPCs)
DROP POLICY IF EXISTS sessions_select_own_or_admin ON public.charging_sessions;
CREATE POLICY sessions_select_own_or_admin ON public.charging_sessions
  FOR SELECT USING ((driver_id = auth.uid() AND public.is_active_user()) OR public.is_admin());

-- payments (Read own via session or admin; writes go through RPCs)
DROP POLICY IF EXISTS payments_select_own_or_admin ON public.payments;
CREATE POLICY payments_select_own_or_admin ON public.payments
  FOR SELECT USING (
    public.is_admin() OR (
      public.is_active_user() AND EXISTS (
        SELECT 1 FROM public.charging_sessions s
        WHERE s.session_id = payments.session_id AND s.driver_id = auth.uid()
      )
    )
  );

-- receipts (Read own via payment/session or admin)
DROP POLICY IF EXISTS receipts_select_own_or_admin ON public.receipts;
CREATE POLICY receipts_select_own_or_admin ON public.receipts
  FOR SELECT USING (
    public.is_admin() OR (
      public.is_active_user() AND EXISTS (
        SELECT 1
        FROM public.payments p
        JOIN public.charging_sessions s ON s.session_id = p.session_id
        WHERE p.payment_id = receipts.payment_id AND s.driver_id = auth.uid()
      )
    )
  );

-- charger_status_events (Admin read; simulator writes via RPC)
DROP POLICY IF EXISTS events_select_admin ON public.charger_status_events;
CREATE POLICY events_select_admin ON public.charger_status_events
  FOR SELECT USING (public.is_admin());

-- Audit logs (STRICTLY READ-ONLY for SystemAdmin [STN-6, DSH-4])
DROP POLICY IF EXISTS station_logs_select_admin ON public.station_change_logs;
CREATE POLICY station_logs_select_admin ON public.station_change_logs
  FOR SELECT USING (public.is_admin());

DROP POLICY IF EXISTS charger_logs_select_admin ON public.charger_change_logs;
CREATE POLICY charger_logs_select_admin ON public.charger_change_logs
  FOR SELECT USING (public.is_admin());

DROP POLICY IF EXISTS user_audit_logs_select_admin ON public.user_status_audit_logs;
CREATE POLICY user_audit_logs_select_admin ON public.user_status_audit_logs
  FOR SELECT USING (public.is_admin());

-- reports (Admin read & create)
DROP POLICY IF EXISTS reports_admin_all ON public.reports;
CREATE POLICY reports_admin_all ON public.reports
  FOR ALL USING (public.is_admin()) WITH CHECK (public.is_admin());

-- -----------------------------------------------------------------------------
-- 8. REALTIME SUBSCRIPTIONS (For IOT-3, IOT-4, CHG-7 live updates)
-- -----------------------------------------------------------------------------
DO $$ BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.chargers;
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.charging_sessions;
EXCEPTION WHEN duplicate_object THEN NULL; END $$;
