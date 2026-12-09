# ChargeSpot — Sprint 3 Test Plan & Results Log

> **User Stories:** `TSK-6` (3-high), `NFR-4`, `NFR-7`, `NFR-8`, `NFR-9`
> **Purpose:** Track automated & manual test execution across `phone_app`, `web_dashboard`, and `backend`.

## 1. Automated Verification
- `phone_app`: `flutter analyze` & `flutter test` (`test/driver_flow_test.dart`) — Onboarding/sign-in validation & QR booking confirmation.
- `web_dashboard`: `flutter analyze` & `flutter test` (`test/dashboard_test.dart`) — Coordinate/price validators, formatters, AdminLoginScreen validation, KPI & StatusBadge rendering.
- `backend`: `python backend/charger_simulator.py --help` CLI syntax verified.

## 2. Use-Case Test Matrix (Run Against Live Supabase Before Demo)

| Test ID | Story / UC | Scenario | Inputs | Expected Result | Status |
|---|---|---|---|---|---|
| TC-01 | `AUTH-1` | Driver register & sign in | Valid email/password/name | Created with `Driver` role; login succeeds | Ready to run |
| TC-02 | `AUTH-1` | Role restriction on Dashboard | Driver credentials in `web_dashboard` | Rejected; only `SystemAdmin` allowed | Ready to run |
| TC-03 | `DSH-4` | Suspended user blocked | `suspended@chargespot.sa` | Login rejected; suspension logged in audit | Ready to run |
| TC-04 | `STN-1` | Admin station & charger CRUD | Create station + CCS2 charger @ 1.50/kWh | Saved to DB; visible in Driver search | Ready to run |
| TC-05 | `DRV-1` | Save vehicle & payment method | Plate, CCS2, 75 kWh + test card | Saved; isolated to owning driver via RLS | Ready to run |
| TC-06 | `SRC-1/4/5` | Search, manual location, filter & sort | GPS denied -> manual city; compatibility toggle; sort price | Shows matching chargers; works without GPS | Ready to run |
| TC-07 | `RSV-1` | Concurrent overlapping booking | 2 overlapping requests for same charger & slot | Only 1 succeeds with quoted rate; 2nd rejected | Ready to run |
| TC-08 | `RSV-4/5` | Atomic modify & cancel | Move slot, then cancel | Old slot released; cancelled slot bookable again | Ready to run |
| TC-09 | `RSV-6` | No-show expiry | Reservation past `check_in_deadline` | Marked `Expired`; late check-in rejected | Ready to run |
| TC-10 | `CHG-1..6` | Full charge -> cost -> pay -> receipt | Check-in -> `charger_simulator.py tick` -> stop | Cost = `kWh * rate`, charger Available, paid receipt | Ready to run |
| TC-11 | `CHG-5` | Failed payment retry | Driver 1 card `0002` (`tok_fail_once_0002`) -> retry | Same `payment_reference` reused; no duplicate charge | Ready to run |
| TC-12 | `IOT-1/3`, `DSH-5` | Simulated fault alert & recovery | `charger_simulator.py fault` -> admin returns to service | Flagged live in Faults tab; returns to Available | Ready to run |
| TC-13 | `STN-6` | Read-only audit log | Edit charger rate 1.50 -> 1.80 | Audit History shows admin, time, old/new values | Ready to run |
| TC-14 | `DSH-1..3`, `RPT-1..3` | Dashboard KPIs & reports | Daily + Weekly range query | Weekly totals equal sum of daily breakdown rows | Ready to run |

## 3. Non-Functional Verification Checklist
- [x] **`NFR-7` Usability:** Main booking flow verified at 3 steps (`Charger -> Time -> Confirm`, well under `<= 5` steps).
- [ ] **`NFR-4` Performance:** Time station search & dashboard load live (< 3s).
- [ ] **`NFR-8` Compatibility:** Run `phone_app` on Android/iOS and `web_dashboard` on Chrome/Edge.
- [ ] **`NFR-3` Backup & Recovery:** Log restore test proof in `docs/setup_and_demo_guide.md`.
- [ ] **`NFR-6` Availability:** Record uptime notes during demo period.
