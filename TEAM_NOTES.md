# ChargeSpot — Notes

> **Quick Start:** Run `flutter pub get` inside `phone_app/` and `web_dashboard/` after `git pull`.
> Supabase is already configured, seeded, and live — **you do not need to configure keys or run SQL.**

---

## 1. Ready-to-Use Demo Accounts

| Role | Email | Password | Notes |
|---|---|---|---|
| **SystemAdmin** (`web_dashboard`) | `admin@chargespot.sa` | `Admin123!` | Full admin access |
| **Driver 1** (`phone_app`) | `driver1@chargespot.sa` | `Driver123!` | Has CCS2 & Type2 vehicles, 2 saved cards (`4242` & `0002`), past receipts, and upcoming booking `CS-SEED-006` |
| **Driver 2** (`phone_app`) | `driver2@chargespot.sa` | `Driver123!` | Has CHAdeMO vehicle |
| **Suspended Driver** | `suspended@chargespot.sa` | `Driver123!` | Use to test blocked login (`DSH-4`) |

---

## 2. Current Implementation Status

### Built & Ready
- **Backend (`backend/`):** All 15 tables, RLS security rules, read-only audit triggers, 6 transactional SQL RPCs, seed data, and Python IoT simulator (`backend/charger_simulator.py`).
- **Driver Mobile App (`phone_app/lib/`):** All core & medium stories built — Auth/Reset (`AUTH-1`, `AUTH-3`), Vehicles & Payment Methods (`DRV-1`), Station Map/List/Filters/Sort/Favorites (`SRC-1`, `SRC-4..6`, `IOT-4`), 3-Step Reserve/Modify/Cancel (`RSV-1`, `RSV-4`, `RSV-5`), QR Check-In, Live Charging, Payment Retry & Receipts (`CHG-1`, `CHG-5..7`), and History (`DRV-3`).
- **Admin Web Dashboard (`web_dashboard/lib/`):** All core & medium stories built — SystemAdmin Login & Role Guard (`AUTH-1`, `AUTH-3`), Overview KPIs/Utilization/Trends (`DSH-1..3`), Stations & Chargers CRUD + Read-Only Audit Logs (`STN-1`, `STN-6`), Live Fault Alerts & Recovery (`IOT-3`, `DSH-5`), Driver Account Suspension/Reactivation (`DSH-4`), and Daily/Weekly/Monthly Reports & Utilization Ranking (`RPT-1..3`).

### Final Demo Tasks Remaining
- Execute live manual test cases in `docs/test_plan.md` (`TC-01..TC-14`).
- Complete one Supabase backup/restore proof in `docs/setup_and_demo_guide.md` (`NFR-3`).
- Rehearse live demo and tag the final GitHub release (`S3-02`, `S3-03`).

---


###  Calling the Ready Services
```dart
// Login (automatically rejects Suspended / Deactivated accounts)
final profile = await AuthProfileService().signIn(email, password);

// Reserve a slot (returns Reservation with bookingReference & quotedPricePerKWh)
final booking = await ReservationService().reserveSlot(
  chargerId: 4,
  vehicleId: 1,
  start: startTime,
  end: endTime,
);

// Check in -> Watch live kWh -> Stop & Pay
final session = await ChargingBillingService().checkIn(booking.bookingReference);
final stream  = ChargingBillingService().watchSession(session.sessionId); // use in StreamBuilder
final receipt = await ChargingBillingService().endAndPaySession(session.sessionId);
```

###  Simulated Payment & Retry (`CHG-5`)
- If `receipt.status == 'Failed'`, show a **"Retry Payment"** button that calls `endAndPaySession(sessionId)` again (optionally passing a different `paymentMethodId`). The backend reuses the **same `payment_reference`** so duplicate charges never happen.
- **To test a failed payment:** Use Driver 1's card ending in **`0002`** (`tok_fail_once_0002`) — it fails on the 1st try and succeeds on retry.

###  Exact Case-Sensitive Enum Strings
Always use the constants from `data/models.dart` (`kConnectors`, `kCurrentTypes`, `kChargerStatuses`, `kStationStatuses`, `kReportTypes`) instead of typing raw strings:
- Connectors: `'Type2'`, `'CCS2'`, `'CHAdeMO'`, `'GBT'`
- Current: `'AC'`, `'DC'`
- Charger status: `'Available'`, `'Reserved'`, `'Occupied'`, `'OutOfService'`
- Station status: `'Active'`, `'Inactive'`, `'Maintenance'`
- Reservation status: `'Confirmed'`, `'CheckedIn'`, `'Completed'`, `'Cancelled'`, `'Expired'`
- Account status: `'Active'`, `'Suspended'`, `'Deactivated'`
- Report types: `'Daily'`, `'Weekly'`, `'Monthly'`

###  Column Names & Dates
- Primary keys follow `<singular>_id` (`station_id`, `charger_id`, `vehicle_id`, `reservation_id`, `session_id`, `payment_id`, `receipt_id`, `change_id`) — **except `users`, which uses `id` (UUID)**.
- All database timestamps are stored in **UTC** — call `.toLocal()` when displaying dates/times in Flutter UI.

###  RLS Security & Automatic Audit Triggers
- **Do NOT** `INSERT` directly into `reservations`, `charging_sessions`, `payments`, or `receipts` — RLS blocks direct writes on purpose. Always use `ReservationService` / `ChargingBillingService`.
- **Do NOT** `INSERT` into `station_change_logs`, `charger_change_logs`, or `user_status_audit_logs` — PostgreSQL triggers fill them automatically whenever a station, charger, or user's `account_status` changes. Only `.select()` them to display.

###  Realtime Streams (`IOT-3`, `IOT-4`, `CHG-7`)
- Supabase Realtime is already enabled on `chargers` and `charging_sessions`. Plug `supabase.from('chargers').stream(primaryKey: ['charger_id'])` directly into a `StreamBuilder`.

---

## 4. Team Rules
1. Keep all Supabase queries inside `lib/services/` — **not** inside `lib/screens/`.
2. Do **not** edit `backend/` or `data/supabase_client.dart` without checking first.
3. Wrap service calls in `try / catch` and show `e.toString()` in a SnackBar/dialog (the backend returns clear, user-friendly error messages).
4. Work on your own branch (`feat/<feature-name>`) to avoid merge conflicts.
