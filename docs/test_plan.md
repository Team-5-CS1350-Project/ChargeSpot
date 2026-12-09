# ChargeSpot — Sprint 3 Test Plan & Results Log

> **User Stories:** `TSK-6` (3-high), `NFR-4`, `NFR-7`, `NFR-8`, `NFR-9`
> **Purpose:** Record Test ID, use case/story, inputs, expected & actual results, and Pass/Fail status across Sprints 1–3.

## 1. Use-Case Test Matrix (TODO: Run & Record Actual Results)

| Test ID | Story / UC | Scenario | Inputs | Expected Result | Actual Result | Status |
|---|---|---|---|---|---|---|
| TC-01 | `AUTH-1` | Driver register & sign in | Valid email/password/name | Created with `Driver` role; login succeeds | Registered a new driver account, signed out, and signed back in. The driver home screen loaded. | Pass |
| TC-02 | `AUTH-1` | Role restriction on Dashboard | Driver credentials in `web_dashboard` | Rejected; only `SystemAdmin` allowed | _TBD_ | To Do |
| TC-03 | `DSH-4` | Suspended user blocked | Suspended driver credentials | Login rejected; suspension recorded in audit log | _TBD_ | To Do |
| TC-04 | `STN-1` | Admin station & charger CRUD | Create station + CCS2 charger @ 1.50/kWh | Saved to DB; visible in Driver search | _TBD_ | To Do |
| TC-05 | `DRV-1` | Save vehicle & payment method | Plate, CCS2, 75 kWh + simulated token | Saved; isolated to owning driver via RLS | The vehicle appeared under My Vehicles after saving. The app displayed setState() callback argument returned a Future. | To Do |
| TC-06 | `SRC-1/4/5` | Search, manual location, filter & sort | GPS denied -> manual city; compatibility ON/OFF; sort price | Shows matching chargers; works without GPS | With browser location blocked, stations loaded after selecting North Riyadh manually. The compatibility filter showed stations with CCS2 chargers, and List view sorted stations from lowest to highest price. | Pass |
| TC-07 | `RSV-1` | Concurrent overlapping booking | 2 simultaneous requests for same charger & time | Only 1 succeeds with quoted rate; 2nd rejected cleanly | _TBD_ | To Do |
| TC-08 | `RSV-4/5` | Atomic modify & cancel | Move slot atomically, then cancel | Old slot released; cancelled slot bookable again | The reservation moved to the new time, and the original slot became available again. After cancellation, the new slot became bookable again. Both actions displayed the Flutter error `setState() callback argument returned a Future.` | Pass |
| TC-09 | `RSV-6` | No-show expiry | Reservation past `check_in_deadline` | Marked `Expired`; late check-in rejected | _TBD_ | To Do |
| TC-10 | `CHG-1..6` | Full charge -> cost -> pay -> receipt | Check-in -> 20 kWh @ 1.50 -> stop | Cost = 30.00, charger Available, paid receipt shown | _TBD_ | To Do |
| TC-11 | `CHG-5` | Failed payment retry | Simulated failure token -> retry | Same `payment_reference` reused; no duplicate charge | _TBD_ | To Do |
| TC-12 | `IOT-1/3`, `DSH-5` | Simulated fault alert & recovery | Simulator sends fault -> admin adds note & restores | Flagged in dashboard; returns to Available when fixed | _TBD_ | To Do |
| TC-13 | `STN-6` | Read-only audit log | Edit charger rate 1.50 -> 1.80 | Audit log shows admin, time, old/new values; read-only | _TBD_ | To Do |
| TC-14 | `DSH-1..3`, `RPT-1..3` | Dashboard KPIs & reports | Daily + weekly range query | KPIs & weekly/monthly totals match daily DB aggregates | _TBD_ | To Do |

## 2. Non-Functional Verification Checklist
- [ ] **`NFR-4` Performance:** Measure station search & dashboard overview load times -> **< 3 seconds**.
- [x] **NFR-7** Usability: The booking flow took 5 steps from selecting Reserve to receiving confirmation. **Result: Pass.**
- [ ] **`NFR-8` Compatibility:** Test `phone_app` on Android & iOS and `web_dashboard` on Chrome, Edge, Safari.
- [ ] **`NFR-3` Backup & Recovery:** Tested restore logged in `docs/setup_and_demo_guide.md`.
- [ ] **`NFR-6` Availability:** Record uptime notes during demo period (target >= 99%).
