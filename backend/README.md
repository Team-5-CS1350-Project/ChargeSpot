# ChargeSpot Backend (`[Shared]` — Supabase)

> **What lives here:** Everything shared by both apps — the PostgreSQL database schema, security rules (RLS), transactional RPC functions, sample data, IoT simulator notes, and backup plan.

## 1. Run Order in Supabase SQL Editor
1. [schema.sql](file:///c:/Users/new%20musta/Desktop/uni/software%20eng/CodeBase/backend/schema.sql) — Creates all 15 Class Diagram tables, enums, RLS security policies, and read-only audit triggers.
2. [rpc_functions.sql](file:///c:/Users/new%20musta/Desktop/uni/software%20eng/CodeBase/backend/rpc_functions.sql) — Creates all atomic booking, check-in, expiry, billing, simulated payment, simulator event, and reporting functions.
3. [seed_data.sql](file:///c:/Users/new%20musta/Desktop/uni/software%20eng/CodeBase/backend/seed_data.sql) — Inserts realistic sample stations, chargers, drivers, and past sessions (`TSK-6`).

> **Why PostgreSQL RPCs?** Calling `supabase.rpc(...)` directly from Flutter guarantees safe database transactions (no double-bookings, no duplicate payments) without needing to deploy separate backend servers or Edge Functions.

## 2. Automatic No-Show Expiry (`RSV-6` — HIGH)
- Enable `pg_cron` in Supabase and schedule `SELECT rpc_expire_no_show_reservations();` every 1–5 minutes.
- Safety net: `rpc_check_in_reservation` also checks `now() <= check_in_deadline` so late arrivals are always rejected.

## 3. IoT Charger Simulator (`IOT-1`, `IOT-3`, `CHG-2`, `CHG-3`)
Physical chargers are out of scope — add a small script right here in `backend/` (e.g., `charger_simulator.py` or `charger_simulator.dart`) that calls `rpc_ingest_charger_event` to simulate:
1. **Status change (`IOT-1`, `IOT-4`):** Flip a charger between `Available` and `Occupied`.
2. **Energy meter ticks (`CHG-2`, `CHG-7`):** Send rising `p_kwh` every 5–15 seconds during an active session so the app refreshes at least every 30 seconds.
3. **Vehicle full (`CHG-3`):** Send `p_vehicle_full: true` to auto-end the session and trigger billing.
4. **Fault alert (`IOT-3`, `DSH-5`):** Send `p_status: 'OutOfService'` + a fault message so the Admin Dashboard flags the charger immediately.

Example JSON payload for `rpc_ingest_charger_event`:
```json
{
  "p_simulator_key": "<secret-from-env>",
  "p_charger_id": 1,
  "p_status": "Occupied",
  "p_kwh": 14.5,
  "p_vehicle_full": false,
  "p_fault": null
}
```

## 4. Backup & Recovery (`NFR-3` — HIGH)
- [ ] Enable daily automated backups in Supabase (or schedule daily `pg_dump`).
- [ ] Run one restore test into a test DB and verify row counts match.
- [ ] Record the restore test date & proof in `docs/setup_and_demo_guide.md`.
