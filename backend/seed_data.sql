-- =============================================================================
-- FILE: backend/seed_data.sql
-- PROJECT: ChargeSpot (CS 1350 — Group 5)
-- RUN ORDER: 2nd (or 3rd after rpc_functions.sql) in Supabase SQL Editor
-- COVERS: TSK-6 (realistic sample data for stations, chargers, drivers, history)
--
-- DEMO LOGIN CREDENTIALS CREATED BY THIS SCRIPT:
--   SystemAdmin : admin@chargespot.sa     / Admin123!
--   Driver 1    : driver1@chargespot.sa   / Driver123!
--   Driver 2    : driver2@chargespot.sa   / Driver123!
--   Suspended   : suspended@chargespot.sa / Driver123!  (for testing DSH-4)
-- =============================================================================

DO $$
DECLARE
  v_admin_id     uuid := '11111111-1111-1111-1111-111111111111';
  v_driver1_id   uuid := '22222222-2222-2222-2222-222222222222';
  v_driver2_id   uuid := '33333333-3333-3333-3333-333333333333';
  v_suspended_id uuid := '44444444-4444-4444-4444-444444444444';

  v_st_kafd      bigint;
  v_st_imam      bigint;
  v_st_olaya     bigint;
  v_st_rpark     bigint;
  v_st_dq        bigint;

  v_ch1          bigint;
  v_ch2          bigint;
  v_ch3          bigint;
  v_ch4          bigint;
  v_ch_fault     bigint;

  v_veh1         bigint;
  v_veh2         bigint;
  v_pm1          bigint;
  v_pm2          bigint;

  v_res1         bigint;
  v_res2         bigint;
  v_res3         bigint;
  v_sess1        bigint;
  v_sess2        bigint;
  v_sess3        bigint;
  v_pay1         bigint;
  v_pay2         bigint;
  v_pay3         bigint;
BEGIN
  -- ---------------------------------------------------------------------------
  -- 1. SEED DEMO AUTH ACCOUNTS (Idempotent — safe to re-run)
  -- ---------------------------------------------------------------------------
  IF NOT EXISTS (SELECT 1 FROM auth.users WHERE id = v_admin_id) THEN
    INSERT INTO auth.users (
      id, instance_id, aud, role, email, encrypted_password,
      email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at
    ) VALUES (
      v_admin_id, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
      'admin@chargespot.sa', crypt('Admin123!', gen_salt('bf')),
      now(), '{"provider":"email","providers":["email"]}',
      '{"full_name":"Mustafa AL-ashraf (Admin)","phone":"+966500000001"}', now(), now()
    );
    INSERT INTO auth.identities (
      id, user_id, identity_data, provider, provider_id, last_sign_in_at, created_at, updated_at
    ) VALUES (
      gen_random_uuid(), v_admin_id,
      jsonb_build_object('sub', v_admin_id::text, 'email', 'admin@chargespot.sa'),
      'email', v_admin_id::text, now(), now(), now()
    );
  END IF;

  IF NOT EXISTS (SELECT 1 FROM auth.users WHERE id = v_driver1_id) THEN
    INSERT INTO auth.users (
      id, instance_id, aud, role, email, encrypted_password,
      email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at
    ) VALUES (
      v_driver1_id, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
      'driver1@chargespot.sa', crypt('Driver123!', gen_salt('bf')),
      now(), '{"provider":"email","providers":["email"]}',
      '{"full_name":"Riyad AL-zahrani","phone":"+966500000002"}', now(), now()
    );
    INSERT INTO auth.identities (
      id, user_id, identity_data, provider, provider_id, last_sign_in_at, created_at, updated_at
    ) VALUES (
      gen_random_uuid(), v_driver1_id,
      jsonb_build_object('sub', v_driver1_id::text, 'email', 'driver1@chargespot.sa'),
      'email', v_driver1_id::text, now(), now(), now()
    );
  END IF;

  IF NOT EXISTS (SELECT 1 FROM auth.users WHERE id = v_driver2_id) THEN
    INSERT INTO auth.users (
      id, instance_id, aud, role, email, encrypted_password,
      email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at
    ) VALUES (
      v_driver2_id, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
      'driver2@chargespot.sa', crypt('Driver123!', gen_salt('bf')),
      now(), '{"provider":"email","providers":["email"]}',
      '{"full_name":"Sultan AL-qumaya","phone":"+966500000003"}', now(), now()
    );
    INSERT INTO auth.identities (
      id, user_id, identity_data, provider, provider_id, last_sign_in_at, created_at, updated_at
    ) VALUES (
      gen_random_uuid(), v_driver2_id,
      jsonb_build_object('sub', v_driver2_id::text, 'email', 'driver2@chargespot.sa'),
      'email', v_driver2_id::text, now(), now(), now()
    );
  END IF;

  IF NOT EXISTS (SELECT 1 FROM auth.users WHERE id = v_suspended_id) THEN
    INSERT INTO auth.users (
      id, instance_id, aud, role, email, encrypted_password,
      email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at
    ) VALUES (
      v_suspended_id, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
      'suspended@chargespot.sa', crypt('Driver123!', gen_salt('bf')),
      now(), '{"provider":"email","providers":["email"]}',
      '{"full_name":"Suspended Test Driver","phone":"+966500000004"}', now(), now()
    );
    INSERT INTO auth.identities (
      id, user_id, identity_data, provider, provider_id, last_sign_in_at, created_at, updated_at
    ) VALUES (
      gen_random_uuid(), v_suspended_id,
      jsonb_build_object('sub', v_suspended_id::text, 'email', 'suspended@chargespot.sa'),
      'email', v_suspended_id::text, now(), now(), now()
    );
  END IF;

  -- Ensure roles & statuses in public.users match demo expectations
  UPDATE public.users SET role = 'SystemAdmin', account_status = 'Active' WHERE id = v_admin_id;
  UPDATE public.users SET role = 'Driver', account_status = 'Suspended' WHERE id = v_suspended_id;

  -- ---------------------------------------------------------------------------
  -- 2. VEHICLES & SIMULATED PAYMENT METHODS [DRV-1, SRC-5, CHG-5]
  -- ---------------------------------------------------------------------------
  INSERT INTO public.vehicles (driver_id, plate_number, connector_type, battery_capacity, is_default)
  VALUES
    (v_driver1_id, 'ABC-1234', 'CCS2',    75.00, true),
    (v_driver1_id, 'KSA-9090', 'Type2',   60.00, false),
    (v_driver2_id, 'EVR-5555', 'CHAdeMO', 62.00, true)
  ON CONFLICT (driver_id, plate_number) DO NOTHING;

  SELECT vehicle_id INTO v_veh1 FROM public.vehicles WHERE driver_id = v_driver1_id AND plate_number = 'ABC-1234';
  SELECT vehicle_id INTO v_veh2 FROM public.vehicles WHERE driver_id = v_driver2_id AND plate_number = 'EVR-5555';

  IF NOT EXISTS (SELECT 1 FROM public.payment_methods WHERE driver_id = v_driver1_id) THEN
    INSERT INTO public.payment_methods (driver_id, payment_token, label, last4, is_default)
    VALUES
      (v_driver1_id, 'tok_ok_visa_4242',   'Simulated Visa (Succeeds)', '4242', true),
      (v_driver1_id, 'tok_fail_once_0002', 'Simulated Card (Fails 1st)', '0002', false);
  END IF;

  IF NOT EXISTS (SELECT 1 FROM public.payment_methods WHERE driver_id = v_driver2_id) THEN
    INSERT INTO public.payment_methods (driver_id, payment_token, label, last4, is_default)
    VALUES (v_driver2_id, 'tok_ok_mada_8888', 'Simulated Mada', '8888', true);
  END IF;

  SELECT payment_method_id INTO v_pm1 FROM public.payment_methods WHERE driver_id = v_driver1_id AND is_default = true LIMIT 1;
  SELECT payment_method_id INTO v_pm2 FROM public.payment_methods WHERE driver_id = v_driver2_id AND is_default = true LIMIT 1;

  -- ---------------------------------------------------------------------------
  -- 3. STATIONS (5 Realistic Riyadh Stations) [STN-1, SRC-1]
  -- ---------------------------------------------------------------------------
  IF NOT EXISTS (SELECT 1 FROM public.stations WHERE name = 'KAFD SuperCharge Hub') THEN
    INSERT INTO public.stations (name, address, latitude, longitude, status)
    VALUES ('KAFD SuperCharge Hub', 'King Abdullah Financial District, Riyadh', 24.7648, 46.6410, 'Active');
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.stations WHERE name = 'Imam University Gate 2') THEN
    INSERT INTO public.stations (name, address, latitude, longitude, status)
    VALUES ('Imam University Gate 2', 'Al-Falah, Riyadh', 24.8112, 46.7014, 'Active');
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.stations WHERE name = 'Olaya Towers Plaza') THEN
    INSERT INTO public.stations (name, address, latitude, longitude, status)
    VALUES ('Olaya Towers Plaza', 'Al Olaya St, Riyadh', 24.6949, 46.6853, 'Active');
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.stations WHERE name = 'Riyadh Park Mall EV Zone') THEN
    INSERT INTO public.stations (name, address, latitude, longitude, status)
    VALUES ('Riyadh Park Mall EV Zone', 'Northern Ring Rd, Al Aqiq, Riyadh', 24.7563, 46.6305, 'Active');
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.stations WHERE name = 'Diplomatic Quarter Green Hub') THEN
    INSERT INTO public.stations (name, address, latitude, longitude, status)
    VALUES ('Diplomatic Quarter Green Hub', 'Al Safarat, Riyadh', 24.6776, 46.6259, 'Active');
  END IF;

  SELECT station_id INTO v_st_kafd  FROM public.stations WHERE name = 'KAFD SuperCharge Hub' LIMIT 1;
  SELECT station_id INTO v_st_imam  FROM public.stations WHERE name = 'Imam University Gate 2' LIMIT 1;
  SELECT station_id INTO v_st_olaya FROM public.stations WHERE name = 'Olaya Towers Plaza' LIMIT 1;
  SELECT station_id INTO v_st_rpark FROM public.stations WHERE name = 'Riyadh Park Mall EV Zone' LIMIT 1;
  SELECT station_id INTO v_st_dq    FROM public.stations WHERE name = 'Diplomatic Quarter Green Hub' LIMIT 1;

  -- ---------------------------------------------------------------------------
  -- 4. CHARGERS (14 Ports — Mixed Connectors, Rates, & 1 Flagged Faulty Port)
  -- ---------------------------------------------------------------------------
  INSERT INTO public.chargers (station_id, port_id, connector_type, current_type, price_per_kwh, status, is_flagged, flag_notes)
  VALUES
    (v_st_kafd,  'KAFD-01', 'CCS2',    'DC', 1.85, 'Available',    false, NULL),
    (v_st_kafd,  'KAFD-02', 'CCS2',    'DC', 1.85, 'Occupied',     false, NULL),
    (v_st_kafd,  'KAFD-03', 'Type2',   'AC', 1.20, 'Available',    false, NULL),
    (v_st_imam,  'IMAM-01', 'CCS2',    'DC', 1.40, 'Available',    false, NULL),
    (v_st_imam,  'IMAM-02', 'Type2',   'AC', 1.10, 'Available',    false, NULL),
    (v_st_imam,  'IMAM-03', 'CHAdeMO', 'DC', 1.50, 'Available',    false, NULL),
    (v_st_olaya, 'OLY-01',  'CCS2',    'DC', 2.00, 'Available',    false, NULL),
    (v_st_olaya, 'OLY-02',  'Type2',   'AC', 1.35, 'OutOfService', true,  'Sensor fault E-402: overheating alert from simulator'),
    (v_st_olaya, 'OLY-03',  'CHAdeMO', 'DC', 1.90, 'Available',    false, NULL),
    (v_st_rpark, 'RPK-01',  'CCS2',    'DC', 1.75, 'Available',    false, NULL),
    (v_st_rpark, 'RPK-02',  'Type2',   'AC', 1.25, 'Available',    false, NULL),
    (v_st_rpark, 'RPK-03',  'GBT',     'DC', 1.70, 'Available',    false, NULL),
    (v_st_dq,    'DQ-01',   'CCS2',    'DC', 2.20, 'Available',    false, NULL),
    (v_st_dq,    'DQ-02',   'Type2',   'AC', 1.45, 'Available',    false, NULL)
  ON CONFLICT (station_id, port_id) DO NOTHING;

  SELECT charger_id INTO v_ch1      FROM public.chargers WHERE station_id = v_st_kafd  AND port_id = 'KAFD-01';
  SELECT charger_id INTO v_ch2      FROM public.chargers WHERE station_id = v_st_imam  AND port_id = 'IMAM-01';
  SELECT charger_id INTO v_ch3      FROM public.chargers WHERE station_id = v_st_imam  AND port_id = 'IMAM-03';
  SELECT charger_id INTO v_ch4      FROM public.chargers WHERE station_id = v_st_rpark AND port_id = 'RPK-01';
  SELECT charger_id INTO v_ch_fault FROM public.chargers WHERE station_id = v_st_olaya AND port_id = 'OLY-02';

  -- Favorite station [SRC-6]
  INSERT INTO public.favorite_stations (driver_id, station_id)
  VALUES (v_driver1_id, v_st_imam), (v_driver1_id, v_st_kafd)
  ON CONFLICT DO NOTHING;

  -- ---------------------------------------------------------------------------
  -- 5. SAMPLE RESERVATIONS, SESSIONS, PAYMENTS & RECEIPTS (For Charts & History)
  -- ---------------------------------------------------------------------------
  IF NOT EXISTS (SELECT 1 FROM public.reservations WHERE booking_reference = 'CS-SEED-001') THEN
    -- Completed session #1 (Today — feeds DSH-1 sessions/revenue today!)
    INSERT INTO public.reservations (
      driver_id, charger_id, vehicle_id, start_time, end_time, check_in_deadline,
      status, quoted_price_per_kwh, booking_reference
    ) VALUES (
      v_driver1_id, v_ch1, v_veh1,
      now() - interval '3 hours', now() - interval '2 hours', now() - interval '2 hours 45 minutes',
      'Completed', 1.85, 'CS-SEED-001'
    ) RETURNING reservation_id INTO v_res1;

    INSERT INTO public.charging_sessions (
      reservation_id, driver_id, charger_id, started_at, ended_at,
      energy_delivered_kwh, price_per_kwh_applied, total_cost
    ) VALUES (
      v_res1, v_driver1_id, v_ch1,
      now() - interval '2 hours 55 minutes', now() - interval '2 hours 5 minutes',
      24.000, 1.85, 44.40
    ) RETURNING session_id INTO v_sess1;

    INSERT INTO public.payments (session_id, payment_method_id, amount, status, paid_at, payment_reference)
    VALUES (v_sess1, v_pm1, 44.40, 'Paid', now() - interval '2 hours 4 minutes', 'PAY-SEED-001')
    RETURNING payment_id INTO v_pay1;

    INSERT INTO public.receipts (payment_id, issued_at)
    VALUES (v_pay1, now() - interval '2 hours 4 minutes');

    -- Completed session #2 (Yesterday — feeds DSH-2/3 & RPT-1/2)
    INSERT INTO public.reservations (
      driver_id, charger_id, vehicle_id, start_time, end_time, check_in_deadline,
      status, quoted_price_per_kwh, booking_reference
    ) VALUES (
      v_driver1_id, v_ch2, v_veh1,
      now() - interval '1 day 4 hours', now() - interval '1 day 3 hours', now() - interval '1 day 3 hours 45 minutes',
      'Completed', 1.40, 'CS-SEED-002'
    ) RETURNING reservation_id INTO v_res2;

    INSERT INTO public.charging_sessions (
      reservation_id, driver_id, charger_id, started_at, ended_at,
      energy_delivered_kwh, price_per_kwh_applied, total_cost
    ) VALUES (
      v_res2, v_driver1_id, v_ch2,
      now() - interval '1 day 3 hours 55 minutes', now() - interval '1 day 3 hours 10 minutes',
      30.500, 1.40, 42.70
    ) RETURNING session_id INTO v_sess2;

    INSERT INTO public.payments (session_id, payment_method_id, amount, status, paid_at, payment_reference)
    VALUES (v_sess2, v_pm1, 42.70, 'Paid', now() - interval '1 day 3 hours 9 minutes', 'PAY-SEED-002')
    RETURNING payment_id INTO v_pay2;

    INSERT INTO public.receipts (payment_id, issued_at)
    VALUES (v_pay2, now() - interval '1 day 3 hours 9 minutes');

    -- Completed session #3 (3 days ago — Driver 2)
    INSERT INTO public.reservations (
      driver_id, charger_id, vehicle_id, start_time, end_time, check_in_deadline,
      status, quoted_price_per_kwh, booking_reference
    ) VALUES (
      v_driver2_id, v_ch3, v_veh2,
      now() - interval '3 days 2 hours', now() - interval '3 days 1 hour', now() - interval '3 days 1 hour 45 minutes',
      'Completed', 1.50, 'CS-SEED-003'
    ) RETURNING reservation_id INTO v_res3;

    INSERT INTO public.charging_sessions (
      reservation_id, driver_id, charger_id, started_at, ended_at,
      energy_delivered_kwh, price_per_kwh_applied, total_cost
    ) VALUES (
      v_res3, v_driver2_id, v_ch3,
      now() - interval '3 days 1 hour 55 minutes', now() - interval '3 days 1 hour 5 minutes',
      18.000, 1.50, 27.00
    ) RETURNING session_id INTO v_sess3;

    INSERT INTO public.payments (session_id, payment_method_id, amount, status, paid_at, payment_reference)
    VALUES (v_sess3, v_pm2, 27.00, 'Paid', now() - interval '3 days 1 hour 4 minutes', 'PAY-SEED-003')
    RETURNING payment_id INTO v_pay3;

    INSERT INTO public.receipts (payment_id, issued_at)
    VALUES (v_pay3, now() - interval '3 days 1 hour 4 minutes');

    -- Cancelled & Expired No-Show reservations (feeds DSH-3 trends chart!)
    INSERT INTO public.reservations (
      driver_id, charger_id, vehicle_id, start_time, end_time, check_in_deadline,
      status, quoted_price_per_kwh, booking_reference
    ) VALUES
      (v_driver1_id, v_ch4, v_veh1, now() - interval '2 days', now() - interval '2 days' + interval '1 hour',
       now() - interval '2 days' + interval '15 minutes', 'Cancelled', 1.75, 'CS-SEED-004'),
      (v_driver2_id, v_ch3, v_veh2, now() - interval '1 day', now() - interval '1 day' + interval '1 hour',
       now() - interval '1 day' + interval '15 minutes', 'Expired', 1.50, 'CS-SEED-005'),
      -- Upcoming confirmed reservation (ready to test Check-In / Modify / Cancel!)
      (v_driver1_id, v_ch2, v_veh1, now() + interval '2 hours', now() + interval '3 hours',
       now() + interval '2 hours 15 minutes', 'Confirmed', 1.40, 'CS-SEED-006');

    -- Sample IoT fault event [IOT-3]
    INSERT INTO public.charger_status_events (charger_id, reported_status, fault_code, received_at)
    VALUES (v_ch_fault, 'OutOfService', 'E-402-OVERHEAT', now() - interval '1 hour');
  END IF;
END $$;
