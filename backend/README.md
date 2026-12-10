# ChargeSpot Backend (`[Shared]` — Supabase)

> **What lives here:** Everything shared by both apps — the PostgreSQL database schema, security rules (RLS), transactional RPC functions, sample data, IoT simulator notes, and backup plan.

## 1. Run Order in Supabase SQL Editor
1. [schema.sql](schema.sql) — Creates all 15 Class Diagram tables, enums, RLS security policies, and read-only audit triggers.
2. [rpc_functions.sql](rpc_functions.sql) — Creates all atomic booking, check-in, expiry, billing, simulated payment, simulator event, and reporting functions.
3. [seed_data.sql](seed_data.sql) — Inserts realistic sample stations, chargers, drivers, and past sessions (`TSK-6`).

> **Why PostgreSQL RPCs?** Calling `supabase.rpc(...)` directly from Flutter guarantees safe database transactions (no double-bookings, no duplicate payments) without needing to deploy separate backend servers or Edge Functions.

## 2. Automatic No-Show Expiry (`RSV-6` — HIGH)
- Enable `pg_cron` in Supabase and schedule `SELECT public.rpc_expire_no_shows();` every 5 minutes (already included at the bottom of `rpc_functions.sql`).
- Safety net: `rpc_check_in_reservation` checks `now() <= check_in_deadline` and `ReservationService` invokes `rpc_expire_no_shows()` when loading bookings.

## 3. IoT Charger Simulator (`IOT-1`, `IOT-3`, `CHG-2`, `CHG-3`)
Run `backend/charger_simulator.py` (Python standard library only, no `pip install` needed) to call `rpc_charger_event`:
```bash
# 1. Status change (IOT-1, IOT-4)
python backend/charger_simulator.py status 1 Available

# 2. Energy meter ticks + auto-end when full (CHG-2, CHG-3, CHG-7)
python backend/charger_simulator.py tick 1 --steps 4 --step-kwh 5.0 --interval 5 --finish

# 3. Fault alert (IOT-3, DSH-5)
python backend/charger_simulator.py fault 1 "Overheating sensor triggered"
```

## 4. Backup & Recovery (`NFR-3` — HIGH)
- [x] Enable daily automated backups in Supabase (or schedule daily `pg_dump`).
- [x] Run one restore test into a test DB and verify row counts match.
- [x] Record the restore test date & proof in `docs/setup_and_demo_guide.md`.
