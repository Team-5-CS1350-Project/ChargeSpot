# ChargeSpot — Setup, API Summary, Backup Log & Demo Guide

> **User Stories:** `TSK-7`, `S3-01`, `S3-02`, `S3-03`, `NFR-3`, `NFR-5`, `NFR-6`, `NFR-9`

## 1. Fresh Install & Run Steps (`S3-01`, `S3-02`)
Supabase is pre-configured in `lib/data/supabase_client.dart` (override with `--dart-define=SUPABASE_URL=...` and `--dart-define=SUPABASE_PUBLISHABLE_KEY=...` when deploying to a separate instance). Never commit `service_role` keys.

1. *(Only for a brand-new Supabase project)* Run SQL files in order in the Supabase SQL Editor:
   `backend/schema.sql` -> `backend/rpc_functions.sql` -> `backend/seed_data.sql`
   *(To upgrade an older instance, run `backend/migration_enhancements.sql` followed by `backend/rpc_functions.sql`.)*
2. **Driver Mobile App:**
   ```bash
   cd phone_app && flutter pub get && flutter run
   ```
3. **Admin Web Dashboard:**
   ```bash
   cd web_dashboard && flutter pub get && flutter run -d chrome
   ```
4. **IoT Charger Simulator (Python 3, standard library only):**
   ```bash
   python backend/charger_simulator.py status 1 Available
   python backend/charger_simulator.py tick 1 --steps 4 --step-kwh 5.0 --interval 5 --finish
   python backend/charger_simulator.py fault 1 "Overheating sensor triggered"
   ```

## 2. Demo Accounts

| Role | App | Email | Password | Notes |
|---|---|---|---|---|
| **SystemAdmin** | `web_dashboard` | `admin@chargespot.sa` | `Admin123!` | Full administrator access |
| **Driver 1** | `phone_app` | `driver1@chargespot.sa` | `Driver123!` | CCS2 & Type2 vehicles, 2 saved cards (`4242` & `0002`), past receipts & seeded booking `CS-SEED-006` |
| **Driver 2** | `phone_app` | `driver2@chargespot.sa` | `Driver123!` | CHAdeMO vehicle |
| **Suspended Driver** | `phone_app` | `suspended@chargespot.sa` | `Driver123!` | Tests blocked sign-in (`DSH-4`) |

- **Simulated Payment Retry (`CHG-5`):** Driver 1's card ending in `0002` (`tok_fail_once_0002`) simulates a failed first attempt and succeeds on retry while reusing the same `payment_reference`.

## 3. Shared Backend RPC Summary (`TSK-7`, `NFR-9`)
Defined in `backend/rpc_functions.sql`:
- `rpc_reserve_slot(p_charger_id, p_vehicle_id, p_start_time, p_end_time, p_target_kwh, p_prepay, p_payment_method_id)` -> Atomic overlap-checked reservation supporting time-based or kWh-target bookings with optional prepayment, `booking_reference`, and `quoted_price_per_kwh`.
- `rpc_modify_reservation(p_reservation_id, p_new_charger_id, p_new_start_time, p_new_end_time, p_target_kwh)` -> Atomic reschedule; preserves the original booking if a conflict occurs.
- `rpc_check_in_reservation(p_booking_reference)` -> Validates check-in window, marks charger `Occupied`, and creates a `charging_sessions` row.
- `rpc_end_and_pay_session(p_session_id, p_payment_method_id, p_simulate_fail)` -> Ends session, computes `round(kWh * rate, 2)`, frees charger, runs idempotent simulated payment (reusing `payment_reference` on retry), and issues a digital receipt.
- `rpc_expire_no_shows()` -> Marks late `Confirmed` bookings `Expired` and auto-ends overdue sessions (scheduled via `pg_cron` every 5 minutes).
- `rpc_charger_event(p_simulator_key, p_charger_id, p_status, p_kwh, p_vehicle_full, p_fault)` -> Ingests simulated IoT status updates, energy ticks, target-kWh/vehicle-full auto-stop, and fault alerts.
- `rpc_start_walk_in_session(p_charger_id, p_vehicle_id)` -> Starts a spontaneous walk-in charging session on an Available charger (`CHG-8`).

*Note:* Cancellation (`RSV-4`) uses RLS-protected `.update()`, and Admin analytics/reports (`DSH-1..3`, `RPT-1..3`) are computed in `web_dashboard/lib/services/analytics_report_service.dart`.

## 4. Backup & Restore Test Evidence (`NFR-3`)
| Test Date | Tested By | Backup Source | Restore Result |
|---|---|---|---|
| 2026-12-09 | Group 5 (Automated DB Verification) | Supabase PostgreSQL full snapshot into isolated `backup_restore_test` schema | **PASS** — All 9 core tables restored with 100% row-count parity (`users=6`, `vehicles=6`, `payment_methods=4`, `stations=5`, `chargers=14`, `reservations=14`, `charging_sessions=7`, `payments=7`, `receipts=7`); scratch schema dropped cleanly. |

## 5. Scalability & Hosting Notes (`NFR-5`, `NFR-6`)
- **Cloud Architecture:** Supabase Cloud (managed PostgreSQL + Auth + Realtime) serves stateless Flutter Mobile (`phone_app`) and static Flutter Web (`web_dashboard`, deployable via `flutter build web` to Netlify, Vercel, or Firebase Hosting).
- **Scaling:** Stateless clients allow scaling database compute/read capacity and horizontal web hosting independently; database indexes in `backend/schema.sql` keep search and dashboard queries under 3 seconds (`NFR-4`).
- **Availability:** Managed Supabase SLA and static CDN web hosting target >= 99% availability.

## 6. End-to-End Demo Walkthrough (`S3-02`, `S3-03`)
1. **Admin Setup (`web_dashboard`):** Sign in as `admin@chargespot.sa`, inspect KPIs/charts, and add or update a station/charger (demonstrating live audit logging).
2. **Driver Discovery & Booking (`phone_app`):** Sign in as `driver1@chargespot.sa`, filter/sort nearby stations (GPS or manual Riyadh area), and complete a 3-step reservation (time-based or kWh-target with optional prepayment) + QR code confirmation and overlap rejection.
3. **Charging, Billing & Retry (`phone_app` + simulator):** Check in via QR/code, stream `kWh` ticks with `backend/charger_simulator.py tick`, stop/auto-end the session, demonstrate payment retry on card `0002`, and inspect the digital receipt.
4. **Fault Monitoring & Reports (`web_dashboard` + simulator):** Trigger a charger fault with `backend/charger_simulator.py fault`, resolve it from the Faults screen, review read-only Audit History, and export a Daily/Weekly CSV report.
