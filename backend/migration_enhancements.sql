-- =============================================================================
-- FILE: backend/migration_enhancements.sql
-- PURPOSE: Idempotent migration for existing Supabase instances adding:
--   1. Vehicle detail fields (label, make, model, year, color)
--   2. Energy-based (kWh) reservations, prepayment, and auto-disconnect
-- RUN ORDER: Execute this file in Supabase SQL Editor, then run backend/rpc_functions.sql
-- =============================================================================

-- 1. Vehicle detail columns
ALTER TABLE public.vehicles
  ADD COLUMN IF NOT EXISTS label text NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS make  text,
  ADD COLUMN IF NOT EXISTS model text,
  ADD COLUMN IF NOT EXISTS year  integer,
  ADD COLUMN IF NOT EXISTS color text;

DO $$ BEGIN
  ALTER TABLE public.vehicles
    ADD CONSTRAINT vehicles_year_check CHECK (year IS NULL OR year BETWEEN 1990 AND 2035);
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

-- Backfill blank labels on existing rows with plate_number so every car has a display label
UPDATE public.vehicles SET label = plate_number WHERE trim(label) = '';

-- 2. Energy-target & prepayment columns on reservations
ALTER TABLE public.reservations
  ADD COLUMN IF NOT EXISTS target_kwh                numeric(10,3),
  ADD COLUMN IF NOT EXISTS is_prepaid                boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS prepaid_amount            numeric(10,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS prepaid_payment_method_id bigint REFERENCES public.payment_methods(payment_method_id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS prepaid_reference         text;

DO $$ BEGIN
  ALTER TABLE public.reservations
    ADD CONSTRAINT reservations_target_kwh_check CHECK (target_kwh IS NULL OR target_kwh > 0);
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  ALTER TABLE public.reservations
    ADD CONSTRAINT reservations_prepaid_amount_check CHECK (prepaid_amount >= 0);
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

CREATE UNIQUE INDEX IF NOT EXISTS idx_reservations_prepaid_ref
  ON public.reservations(prepaid_reference) WHERE prepaid_reference IS NOT NULL;

-- 3. Energy-target & prepayment columns on charging_sessions
ALTER TABLE public.charging_sessions
  ADD COLUMN IF NOT EXISTS target_kwh     numeric(10,3),
  ADD COLUMN IF NOT EXISTS is_prepaid     boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS prepaid_amount numeric(10,2) NOT NULL DEFAULT 0;

DO $$ BEGIN
  ALTER TABLE public.charging_sessions
    ADD CONSTRAINT sessions_target_kwh_check CHECK (target_kwh IS NULL OR target_kwh > 0);
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  ALTER TABLE public.charging_sessions
    ADD CONSTRAINT sessions_prepaid_amount_check CHECK (prepaid_amount >= 0);
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

-- NOTE: Immediately after running this migration, run backend/rpc_functions.sql
--       to update the RPC functions and install the auto-disconnect triggers.
