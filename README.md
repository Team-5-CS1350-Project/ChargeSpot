# ChargeSpot — EV Charging Station Management System

ChargeSpot is a full-stack electric vehicle (EV) charging station management platform built with **Flutter** and **Supabase**. It provides a cross-platform **Driver Mobile App** for discovering stations, reserving charging slots, and managing live charging sessions, paired with an **Administrator Web Dashboard** for managing infrastructure, monitoring charger faults, overseeing user accounts, and generating operational reports.

> **Course:** CS 1350 — Software Engineering 1 | **Group 5 (Section 172)**
> **Team:** Mustafa AL-ashraf (Team Leader), Riyad AL-zahrani, Sultan AL-qumaya, Abdullah AL-hammad

---

## Key Features

### Driver Mobile App (`phone_app/`)
- **Account & Profile Management:** Registration, sign-in, password reset, vehicle profiles (label, make, model, year, color, connector type, battery capacity), saved payment methods, and account deactivation.
- **Station Discovery:** Nearby station search via GPS with automatic manual-area fallback, interactive map & list views, live charger status, vehicle compatibility filtering, distance/price sorting, favorites, and external maps directions.
- **Atomic Reservations:** 3-step booking flow supporting both time-based and energy-target (`kWh`) reservations with optional prepayment, locked quoted rates, QR booking confirmation, atomic rescheduling, cancellation, and check-in reminders.
- **Charging & Billing:** QR code or booking-reference check-in, spontaneous walk-in charging, live `kWh` and cost updates, automatic stop on target energy or vehicle-full signal, idempotent simulated payments with safe retry, digital receipts, and charging history.
- **Localization:** Built-in English and Arabic (RTL) interface support.

### Administrator Web Dashboard (`web_dashboard/`)
- **Role-Guarded Access:** Strict `SystemAdmin`-only login and route enforcement with password recovery.
- **Operations Overview:** Real-time KPI summary cards, charger utilization metrics, booking/cancellation trend charts, and active fault alert banners.
- **Station & Charger Management:** Full CRUD for stations and chargers alongside strictly read-only audit history logs.
- **Fault Monitoring:** Live fault alerts, stale-heartbeat detection, maintenance notes, and one-click return-to-service workflows.
- **User Administration:** Driver account search, inspection, suspension/reactivation, and automated status audit logs.
- **Analytics & Reporting:** Daily, weekly, and monthly usage & revenue reports, charger/station utilization rankings, and CSV export.

### Shared Backend & IoT Simulator (`backend/`)
- **PostgreSQL + Supabase:** 15-table relational schema with Row-Level Security (RLS) policies, performance indexes, and immutable audit triggers.
- **Transactional SQL RPCs:** Database-level locking and idempotency to prevent double-bookings, enforce check-in grace windows, expire no-shows (`pg_cron`), and prevent duplicate payment charges.
- **IoT Charger Simulator:** Zero-dependency Python 3 CLI (`backend/charger_simulator.py`) that streams charger status changes, incremental `kWh` energy ticks, vehicle-full auto-stops, and fault alerts in real time.

---

## Architecture

Both Flutter applications connect to a single shared Supabase backend and follow a strict 3-layer client structure:

```text
  [ screens/  ]  Presentation Layer   -> UI screens & shared widgets
        |
        v
  [ services/ ]  Business Logic Layer -> Supabase queries, RPC calls, filtering & state
        |
        v
  [ data/     ]  Infrastructure Layer -> Domain models, Supabase config & platform adapters
        |
        v
  [ backend/  ]  Shared Supabase DB   -> Schema, RLS policies, atomic RPCs & IoT simulator
```

### Repository Structure

```text
ChargeSpot/
├── README.md                    # Project overview and setup guide
├── backend/                     # Supabase SQL schema, RPCs, seed data, and Python IoT simulator
│   ├── README.md
│   ├── schema.sql
│   ├── rpc_functions.sql
│   ├── seed_data.sql
│   ├── migration_enhancements.sql
│   └── charger_simulator.py
├── phone_app/                   # Flutter Driver Mobile App (Android / iOS / Web)
│   ├── README.md
│   ├── lib/
│   └── test/
├── web_dashboard/               # Flutter Admin Web Dashboard (Chrome / Edge / Safari)
│   ├── README.md
│   ├── lib/
│   └── test/
└── docs/                        # Setup/demo guide and Sprint 3 test plan & verification results
    ├── setup_and_demo_guide.md
    └── test_plan.md
```

---

## Getting Started

### Prerequisites
- **Flutter SDK** (Dart 3.10+ for `phone_app`; Dart 3.14+ for `web_dashboard`)
- **Python 3** (standard library only — used for the IoT charger simulator)
- Internet access for Supabase and OpenStreetMap tiles

Both apps are pre-configured to connect to the live project Supabase instance. To target your own Supabase project, pass `--dart-define=SUPABASE_URL=...` and `--dart-define=SUPABASE_PUBLISHABLE_KEY=...` when running or building.

### 1. Run the Driver Mobile App
```bash
cd phone_app
flutter pub get
flutter run -d chrome   # or replace 'chrome' with an Android/iOS device ID
```

### 2. Run the Admin Web Dashboard
```bash
cd web_dashboard
flutter pub get
flutter run -d chrome
```

### 3. Run the IoT Charger Simulator
```bash
# Update charger status
python backend/charger_simulator.py status 1 Available

# Stream energy ticks and auto-finish when full
python backend/charger_simulator.py tick 1 --steps 4 --step-kwh 5.0 --interval 5 --finish

# Trigger a charger fault alert
python backend/charger_simulator.py fault 1 "Overheating sensor triggered"
```

### 4. Fresh Database Setup (Optional)
If deploying to a brand-new Supabase project, run the SQL scripts in order inside the Supabase SQL Editor:
1. [`backend/schema.sql`](backend/schema.sql)
2. [`backend/rpc_functions.sql`](backend/rpc_functions.sql)
3. [`backend/seed_data.sql`](backend/seed_data.sql)

See [`backend/README.md`](backend/README.md) for details.

---

## Demo Accounts

| Role | App | Email | Password | Notes |
|---|---|---|---|---|
| **SystemAdmin** | `web_dashboard` | `admin@chargespot.sa` | `Admin123!` | Full admin access |
| **Driver 1** | `phone_app` | `driver1@chargespot.sa` | `Driver123!` | Saved CCS2/Type2 vehicles, 2 cards (`4242` & `0002`), receipts & seeded booking `CS-SEED-006` |
| **Driver 2** | `phone_app` | `driver2@chargespot.sa` | `Driver123!` | Saved CHAdeMO vehicle |
| **Suspended Driver** | `phone_app` | `suspended@chargespot.sa` | `Driver123!` | Demonstrates blocked login for suspended accounts |

> **Testing payment retry:** Driver 1's card ending in `0002` simulates a failure on the first payment attempt and succeeds on retry while reusing the same `payment_reference`.

---

## Testing & Documentation

Run static analysis and automated tests for each Flutter application:

```bash
cd phone_app && flutter analyze && flutter test
cd ../web_dashboard && flutter analyze && flutter test
```

Additional documentation:
- [Setup, API Summary, Backup Log & Demo Guide](docs/setup_and_demo_guide.md)
- [Test Plan & Verification Results](docs/test_plan.md)
- [Backend Documentation](backend/README.md)
- [Driver Mobile App Documentation](phone_app/README.md)
- [Admin Web Dashboard Documentation](web_dashboard/README.md)
