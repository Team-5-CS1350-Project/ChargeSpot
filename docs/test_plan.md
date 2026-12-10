# ChargeSpot — Sprint 3 Test Plan & Results Log

> **User Stories:** `TSK-6` (3-high), `NFR-4`, `NFR-7`, `NFR-8`, `NFR-9`
> **Purpose:** Track automated & manual test execution across `phone_app`, `web_dashboard`, and `backend`.

## 1. Automated Verification
- `phone_app`: `flutter analyze` (0 issues) & `flutter test` (`test/driver_flow_test.dart`, 12/12 passing) — Onboarding/sign-in validation, QR booking confirmation, prepaid energy target & Maps button, cost calculation (`CHG-4`), vehicle details display, compatibility filter & nearest/price sort (`SRC-4`/`SRC-5`), energy duration estimation, reservation reminders (`RSV-7`), digital receipt fields (`CHG-6`), date picker flow, and Arabic localization (`NFR-1`).
- `web_dashboard`: `flutter analyze` (0 issues) & `flutter test` (`test/dashboard_test.dart`, 7/7 passing) — Coordinate/price validators, formatters, AdminLoginScreen validation & password recovery (`AUTH-3`), KPI & StatusBadge rendering, stale heartbeat detection (`IOT-3`), and CSV report export math (`RPT-2`/`RPT-4`).
- `backend`: `python -m py_compile backend/charger_simulator.py` & `--help` CLI verified.

## 2. Use-Case Test Matrix (Verified Against Live Supabase — 2026-12-09)

| Test ID | Story / UC | Scenario | Inputs | Expected Result | Actual Result & Status |
|---|---|---|---|---|---|
| TC-01 | `AUTH-1` | Driver register & sign in | Valid demo credentials (`driver1`, `driver2`, `admin`) & new driver signup | Authenticated with assigned role | **PASS** — New driver signup, sign-out & sign-in loaded home screen; all demo accounts signed in (`349–1592ms`) |
| TC-02 | `AUTH-1` | Role restriction on Dashboard | Driver token attempting admin station write | Rejected; only `SystemAdmin` allowed | **PASS** — Blocked by RLS (`HTTP 403`) & dashboard role guard |
| TC-03 | `DSH-4` | Suspended user blocked | `suspended@chargespot.sa` | Login/access rejected; audit logged | **PASS** — RLS returned `0` rows & client blocked sign-in |
| TC-04 | `STN-1` | Admin station & charger CRUD | Create station + CCS2 charger @ 1.50/kWh | Saved to DB; visible in Driver search | **PASS** — Station & CCS2 charger persisted & visible to drivers |
| TC-05 | `DRV-1` | Save vehicle & payment method | Plate `TST-9999`, CCS2, 80 kWh | Saved; isolated to owning driver via RLS | **PASS** — Vehicle appeared under My Vehicles; Driver 2 query returned `[]`. *(Initial `setState()` Future error observed during UI test was fixed.)* |
| TC-06 | `SRC-1/4/5` | Search, manual location, filter & sort | GPS denied -> North Riyadh; compatibility ON/OFF; sort lowest price | Shows matching chargers; works without GPS | **PASS** — Manual North Riyadh loaded stations (`390ms`); compatibility filter & price sort verified in UI & unit tests |
| TC-07 | `RSV-1` | Concurrent overlapping booking | 2 overlapping requests for same charger & slot | Only 1 succeeds with quoted rate; 2nd rejected | **PASS** — 1st saved @ `1.80 SAR/kWh`; 2nd rejected (`overlap`) |
| TC-08 | `RSV-4/5` | Atomic modify & cancel | Move slot, cancel, then rebook released slot | Old slot released; cancelled slot bookable again | **PASS** — Modify moved slot & released original; cancel made slot bookable again. *(Initial `setState()` Future error observed during UI test was fixed.)* |
| TC-09 | `RSV-6` | No-show expiry | Reservation past `check_in_deadline` | Marked `Expired`; late check-in rejected | **PASS** — Late check-in rejected; `rpc_expire_no_shows()` set `Expired` |
| TC-10 | `CHG-1..6` | Full charge -> cost -> pay -> receipt | Check-in -> `10.0 kWh` tick -> stop & pay | Cost = `kWh * rate`, charger Available, paid receipt | **PASS** — `10.0 kWh * 1.80 = 18.00 SAR`, receipt included station & duration |
| TC-11 | `CHG-5` | Failed payment retry | Driver 1 card `0002` (`tok_fail_once_0002`) -> retry | Same `payment_reference` reused; no duplicate charge | **PASS** — 1st attempt `Failed`, retry `Paid` reusing same reference |
| TC-12 | `IOT-1/3`, `DSH-5` | Simulated fault alert & recovery | `rpc_charger_event` fault -> admin returns to service | Flagged Out of Service; returns to Available | **PASS** — Flagged with zero audit spam; admin restored `Available` |
| TC-13 | `STN-6` | Read-only audit log | Edit charger rate `1.50 -> 1.80` + attempt delete | Audit History shows admin, time, old/new; immutable | **PASS** — Logged by admin ID; `DELETE` blocked (read-only) |
| TC-14 | `DSH-1..3`, `RPT-1..3` | Dashboard KPIs & reports | Summary, trends, daily/weekly/CSV verification | Totals match daily rows; responds < 3s | **PASS** — Live dashboard queries `1391ms`; CSV/report math verified |
| TC-15 | `CHG-8` | Spontaneous walk-in session | `rpc_start_walk_in_session` on Available charger | Starts session (`reservation_id = NULL`) & pays | **PASS** — Walk-in session started, ended, and paid cleanly |

## 3. Non-Functional Verification Checklist
- [x] **`NFR-7` Usability:** Main booking flow verified within `<= 5` steps (3 booking steps `Charger -> Time -> Confirm`; 5 taps end-to-end from selecting Reserve to confirmation). **Result: Pass.**
- [x] **`NFR-4` Performance:** Live station search measured at **390ms** and dashboard queries at **1,391ms** (both well under `< 3s`).
- [x] **`NFR-3` Backup & Recovery:** Restore integrity test executed & recorded in `docs/setup_and_demo_guide.md` (all 9 core tables matched 100%).
- [x] **`NFR-9` Maintainability:** `flutter analyze` (0 issues) and `flutter test` pass in both `phone_app` (12/12) and `web_dashboard` (7/7); `flutter build web` succeeds.
- [ ] **`NFR-8` Compatibility:** Run final manual check on physical Android/iOS device and Chrome/Edge/Safari before presentation.
- [ ] **`NFR-6` Availability:** Record uptime notes during demo period.
