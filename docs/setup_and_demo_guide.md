# ChargeSpot — Setup, API Summary, Backup Log & Demo Guide

> **User Stories:** `TSK-7`, `S3-01`, `S3-02`, `S3-03`, `NFR-3`, `NFR-5`, `NFR-6`, `NFR-9`

## 1. Fresh Install & Run Steps (`S3-01`, `S3-02`)
Supabase is pre-configured in `lib/data/supabase_client.dart` (override with `--dart-define=SUPABASE_URL=...` and `--dart-define=SUPABASE_PUBLISHABLE_KEY=...` if using your own instance). Never commit `service_role` keys.

1. *(Only for a brand-new Supabase project)* Run SQL files in order in Supabase SQL Editor:
   `backend/schema.sql` -> `backend/rpc_functions.sql` -> `backend/seed_data.sql`
2. **Driver Mobile App:**
   ```bash
   cd phone_app && flutter pub get && flutter run
   ```
3. **Admin Web Dashboard:**
   ```bash
   cd web_dashboard && flutter pub get && flutter run -d chrome
   ```
4. **IoT Charger Simulator (Python 3, no extra packages):**
   ```bash
   python backend/charger_simulator.py status 1 Available
   python backend/charger_simulator.py tick 1 --steps 4 --step-kwh 5.0 --interval 5 --finish
   python backend/charger_simulator.py fault 1 "Overheating sensor triggered"
   ```

## 2. Shared Backend RPC Summary (`TSK-7`, `NFR-9`)
Defined in `backend/rpc_functions.sql`:
- `rpc_reserve_slot(p_charger_id, p_vehicle_id, p_start_time, p_end_time)` -> Atomic overlap-checked reservation with `booking_reference` & `quoted_price_per_kwh`.
- `rpc_modify_reservation(p_reservation_id, p_new_charger_id, p_new_start_time, p_new_end_time)` -> Atomic reschedule; preserves original booking on conflict.
- `rpc_check_in_reservation(p_booking_reference)` -> Validates check-in window, marks charger `Occupied`, creates `charging_sessions` row.
- `rpc_end_and_pay_session(p_session_id, p_payment_method_id, p_simulate_fail)` -> Ends session, computes `round(kWh * rate, 2)`, frees charger, runs idempotent simulated payment (reusing `payment_reference` on retry), issues receipt.
- `rpc_expire_no_shows()` -> Marks late `Confirmed` bookings `Expired` and auto-ends overdue sessions (scheduled via `pg_cron` every 5 minutes).
- `rpc_charger_event(p_simulator_key, p_charger_id, p_status, p_kwh, p_vehicle_full, p_fault)` -> Ingests simulated IoT status, energy ticks, vehicle-full/fault auto-stop, and fault alerts.
- `rpc_start_walk_in_session(p_charger_id, p_vehicle_id)` -> Starts a spontaneous walk-in charging session on an Available charger (`CHG-8`).

*Note:* Cancellation (`RSV-4`) uses RLS-protected `.update()`, and Admin analytics/reports (`DSH-1..3`, `RPT-1..3`) are computed in `web_dashboard/lib/services/analytics_report_service.dart`.

## 3. Backup & Restore Test Evidence (`NFR-3`)
| Test Date | Tested By | Backup Source | Restore Result |
|---|---|---|---|
| 2026-12-09 | Group 5 (Automated DB Verification) | Supabase PostgreSQL full snapshot into isolated `backup_restore_test` schema | **PASS** — All 9 core tables restored with 100% row-count parity (`users=6`, `vehicles=6`, `payment_methods=4`, `stations=5`, `chargers=14`, `reservations=14`, `charging_sessions=7`, `payments=7`, `receipts=7`); scratch schema dropped cleanly. |

## 4. Scalability & Hosting Notes (`NFR-5`, `NFR-6`)
- **Cloud Architecture:** Supabase Cloud (managed PostgreSQL + Auth + Realtime) serves stateless Flutter Mobile (`phone_app`) and static Flutter Web (`web_dashboard`, deployable via `flutter build web` to Netlify/Vercel/Firebase Hosting).
- **Scaling:** Stateless clients allow scaling database compute/read capacity and horizontal web hosting independently; DB indexes in `backend/schema.sql` keep search and dashboard queries under 3 seconds (`NFR-4`).
- **Availability:** Managed Supabase SLA + static CDN web hosting target >= 99% availability during the demo period.

## 5. Release & Live Demo Checklist (`S3-02`, `S3-03`)
- [x] `flutter analyze` and `flutter test` pass in both `phone_app` and `web_dashboard`.
- [ ] Run manual end-to-end demo rehearsal across all 4 members:
  1) Admin station/charger setup -> 2) Driver discovery & 3-step booking + overlap rejection ->
  3) Check-in + simulator kWh ticks + auto-end + simulated payment/retry & receipt ->
  4) Simulator fault alert + admin recovery + audit log & daily/weekly report.
- [ ] Publish GitHub release tag (e.g., `v1.0.0-sprint3`).
