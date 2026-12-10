# ChargeSpot — Shared Backend & IoT Simulator (`backend`)

This directory contains the shared Supabase PostgreSQL schema, Row-Level Security (RLS) policies, transactional RPC functions, sample seed data, and the Python IoT charger simulator used by both `phone_app` and `web_dashboard`.

## 1. Database Setup Order (Supabase SQL Editor)

For a fresh Supabase project, run the SQL files in the following order:

1. [`schema.sql`](schema.sql) — Creates all 15 relational tables, enums, indexes, RLS security policies, and automatic read-only audit triggers.
2. [`rpc_functions.sql`](rpc_functions.sql) — Installs all transactional booking, check-in, no-show expiry, billing, idempotent payment, walk-in, auto-disconnect, and simulator event RPC functions.
3. [`seed_data.sql`](seed_data.sql) — Seeds sample stations, chargers, demo user accounts, vehicles, payment methods, reservations, and historical sessions/receipts.

> **Upgrading an existing instance:** [`migration_enhancements.sql`](migration_enhancements.sql) provides an idempotent upgrade script for older databases created before vehicle detail fields and kWh-target/prepaid reservations were added to `schema.sql`. Run `rpc_functions.sql` after applying it.

## 2. Automatic No-Show Expiry

- `pg_cron` schedules `SELECT public.rpc_expire_no_shows();` every 5 minutes (configured at the bottom of `rpc_functions.sql`).
- As an additional safeguard, `rpc_check_in_reservation` enforces `now() <= check_in_deadline` and the driver app triggers `rpc_expire_no_shows()` when loading reservations.

## 3. IoT Charger Simulator

`charger_simulator.py` uses only the Python 3 standard library (no `pip install` required) to send events to `rpc_charger_event`:

```bash
# 1. Update charger status
python backend/charger_simulator.py status 1 Available

# 2. Stream rising kWh energy ticks and auto-finish when full
python backend/charger_simulator.py tick 1 --steps 4 --step-kwh 5.0 --interval 5 --finish

# 3. Trigger a charger fault alert
python backend/charger_simulator.py fault 1 "Overheating sensor triggered"
```

Environment variables `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, and `CHARGESPOT_SIM_KEY` can be set to override the defaults.

## 4. Backup & Recovery

Automated database backup/restore verification results are documented in [`docs/setup_and_demo_guide.md`](../docs/setup_and_demo_guide.md).
