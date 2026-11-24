# ChargeSpot — Setup, API Summary, Backup Log & Demo Guide

> **User Stories:** `TSK-7` (2-medium), `S3-01`, `S3-02`, `S3-03`, `NFR-3`, `NFR-5`, `NFR-6`, `NFR-9`

## 1. Fresh Install & Run Steps (`S3-01`, `S3-02`)
- [ ] Create Supabase project and run SQL files in order: `backend/schema.sql` -> `backend/rpc_functions.sql` -> `backend/seed_data.sql`.
- [ ] Configure `SUPABASE_URL` & `SUPABASE_ANON_KEY` via `--dart-define` (never commit `service_role` keys!).
- [ ] `cd phone_app && flutter pub get && flutter run`
- [ ] `cd web_dashboard && flutter pub get && flutter run -d chrome`
- [ ] Start charger simulator (see `backend/README.md`).

## 2. Shared Backend RPC Summary (`TSK-7`, `NFR-9`)
- `rpc_reserve_slot` / `rpc_modify_reservation` / `rpc_cancel_reservation` / `rpc_expire_no_show_reservations`
- `rpc_check_in_reservation` / `rpc_start_walk_in_session` / `rpc_ingest_charger_event`
- `rpc_end_charging_session` / `rpc_process_simulated_payment`
- `rpc_get_dashboard_summary` / `rpc_get_utilization` / `rpc_get_booking_trends` / `rpc_generate_report`
*(TODO: Document exact parameter types & return JSON shapes once `backend/rpc_functions.sql` is finalized.)*

## 3. Backup & Restore Test Evidence (`NFR-3`)
| Test Date | Tested By | Backup Source | Restore Result |
|---|---|---|---|
| _TBD_ | _Member name_ | _Daily backup timestamp_ | _Pass / Fail + screenshot note_ |

## 4. Scalability & Hosting Notes (`NFR-5`, `NFR-6`)
- [ ] Document cloud deployment (Supabase Cloud + static Flutter Web hosting) and how stateless clients allow scaling backend/DB capacity.

## 5. Release & Live Demo Checklist (`S3-02`, `S3-03`)
- [ ] Fresh clone test passes using only Section 1 above; `flutter analyze` & `flutter test` pass.
- [ ] GitHub release tag published (e.g., `v1.0.0-sprint3`).
- [ ] Demo script rehearsed by all 4 members:
  1) Admin station/charger setup -> 2) Driver discovery & <=5-step booking + overlap rejection ->
  3) Check-in + simulator kWh stream + auto-end + simulated payment & receipt ->
  4) Simulator fault alert + admin recovery + audit log & daily/weekly report.
