# ChargeSpot — EV Charging Station Management System (Sprint 3)

> **Course:** CS 1350 — Software Engineering 1 | **Group 5 (Section 172)**
> **Team:** Mustafa AL-ashraf (Team Leader), Riyad AL-zahrani, Sultan AL-qumaya, Abdullah AL-hammad
> **Status:** All Backend, Driver Mobile App (`phone_app`), Admin Web Dashboard (`web_dashboard`), and IoT Simulator features are implemented. See [TEAM_NOTES.md](TEAM_NOTES.md) and [docs/setup_and_demo_guide.md](docs/setup_and_demo_guide.md) to run.

---

## Start Here
1. **Read your section below** to see which files you own.
2. **Day 1–2 (Together):** Set up the Supabase project and run the 3 SQL files in `backend/` (`schema.sql` -> `rpc_functions.sql` -> `seed_data.sql`).
3. **Build in Priority Order** (from `ChargeSpotProject_Group5.xlsx`):
   - **HIGH (`3-high`)** = Core features we **must** finish first.
   - **MEDIUM (`2-medium`)** = Important features to build right after core flows work.
   - **OPTIONAL (`1-low`)** = Bonus features — only do these if we have extra time.
4. **Open any file you own** — every file has a short checklist at the top explaining exactly what to build and which file it connects to.

---

## How the Project Is Organized (Matches Phase 2 Layered Architecture)

Both `phone_app/` (Driver App) and `web_dashboard/` (Admin Dashboard) are Flutter apps connected to **one shared Supabase backend**. Inside each app's `lib/` folder, there are **only 3 folders**, matching Phase 2 Figure 4 directly:

```text
  [ screens/  ]  Presentation Layer   -> UI screens & shared widgets (NO SQL or billing math!)
        |
        v
  [ services/ ]  Business Logic Layer -> Calls Supabase tables & RPCs, handles filtering/state
        |
        v
  [ data/     ]  Infrastructure Layer -> Data models (15 classes), Supabase connection & adapters
        |
        v
  [ backend/  ]  Shared Supabase DB   -> Tables, Security (RLS), Atomic SQL RPCs & IoT Simulator
```

### Top-Level Folders
```text
CodeBase/
├── README.md        # You are here — team guide & feature map
├── backend/         # Shared Supabase SQL (schema, RPCs, sample data) + IoT simulator notes
├── docs/            # Course deliverables: test plan (TSK-6) & setup/demo guide (TSK-7, S3-02/03)
├── phone_app/       # Flutter Driver Mobile App (Android / iOS)
└── web_dashboard/   # Flutter Admin Web Dashboard (Chrome / Edge / Safari)
```

---

## Suggested 4-Person Work Split (No Merge Conflicts!)

Each person can work on their own branch (`feat/<story-id>-name`) without editing the same files:

| Role | What You Own | Main Files |
|---|---|---|
| **Person 1 — Backend & Simulator** | Database tables, security rules, atomic booking/billing SQL functions, sample data, charger simulator | `backend/schema.sql`, `backend/rpc_functions.sql`, `backend/seed_data.sql`, simulator script |
| **Person 2 — Driver App (Find & Book)** | Driver login/register, station search/filters/sort, reserve slot (<=5 steps) & my reservations | `phone_app/lib/screens/{auth,stations,reserve_slot,my_reservations}_screen.dart` + `station_service.dart`, `reservation_service.dart`, `location_adapter.dart` |
| **Person 3 — Driver App (Charge & Profile)** | Check-in, live charging progress, simulated payment & receipt, vehicles, payment methods, history | `phone_app/lib/screens/{charging,profile,history}_screen.dart` + `auth_profile_service.dart`, `charging_billing_service.dart`, `data/models.dart` |
| **Person 4 — Admin Web Dashboard** | Admin login, overview KPIs/charts, station & charger CRUD, audit logs, fault alerts, user suspension, reports | Everything in `web_dashboard/lib/` |

---

## Where Every Sprint 3 User Story Lives

### 1. Shared Backend & Docs (`backend/` & `docs/`)
| Story ID | Priority | Feature | File |
|---|---|---|---|
| `S3-01` | HIGH | Project, DB & GitHub setup | `README.md`, `backend/README.md`, `docs/setup_and_demo_guide.md` |
| `TSK-6` | HIGH | Test plan & realistic sample data | `backend/seed_data.sql`, `docs/test_plan.md`, `*/test/test_notes.dart` |
| `AUTH-1`, `AUTH-3` | HIGH / MED | Auth, Driver/Admin roles, Password reset | `backend/schema.sql` (RLS) + auth screens/services in both apps |
| `IOT-1`, `CHG-2` | HIGH | Simulated charger status & kWh meter events | `backend/README.md` (simulator), `backend/rpc_functions.sql` |
| `RSV-1`, `RSV-4`, `RSV-5` | HIGH / MED | Atomic reserve, overlap lock, cancel, modify | `backend/rpc_functions.sql` |
| `RSV-6` | HIGH | Auto-expire no-show reservations | `backend/rpc_functions.sql` + Supabase `pg_cron` |
| `CHG-3`, `CHG-4`, `CHG-5` | HIGH | Auto-end session, cost (`kWh * rate`), simulated payment & retry | `backend/rpc_functions.sql` |
| `NFR-3` | HIGH | Daily DB backup & tested restore | `backend/README.md`, `docs/setup_and_demo_guide.md` |
| `NFR-4..9`, `TSK-7`, `S3-02/03` | MED / HIGH | Performance (<3s), Usability (<=5 steps), Docs, Release & Demo | `docs/test_plan.md`, `docs/setup_and_demo_guide.md` |

### 2. Driver Mobile App (`phone_app/lib/`)
| Story ID | Priority | Feature | Screen & Service |
|---|---|---|---|
| `AUTH-1`, `AUTH-3` | HIGH / MED | Login, Sign up, Password reset | `screens/auth_screen.dart` + `services/auth_profile_service.dart` |
| `DRV-1`, `DRV-4` | HIGH / OPT | Vehicles CRUD, Payment methods CRUD, Deactivate | `screens/profile_screen.dart` + `services/auth_profile_service.dart` |
| `DRV-3` | MED | Past reservations & charging history (newest first) | `screens/history_screen.dart` + `services/auth_profile_service.dart` |
| `SRC-1`, `SRC-4`, `SRC-5`, `SRC-6`, `IOT-4` | HIGH -> OPT | Nearby search (GPS/manual), filters, compatibility, sort, favorites, live status | `screens/stations_screen.dart` + `services/station_service.dart` + `data/location_adapter.dart` |
| `RSV-1`, `NFR-7` | HIGH | Pick charger & slot, quoted rate, confirm + QR (<=5 steps) | `screens/reserve_slot_screen.dart` + `services/reservation_service.dart` |
| `RSV-4`, `RSV-5`, `RSV-7` | HIGH / MED / OPT | Cancel, atomic Modify, optional reminders | `screens/my_reservations_screen.dart` + `services/reservation_service.dart` |
| `CHG-1`, `CHG-5..8` | HIGH / OPT | Check-in (+ walk-in), live kWh/cost (<=30s), stop, receipt & payment retry | `screens/charging_screen.dart` + `services/charging_billing_service.dart` |
| `NFR-1` | OPT | Optional Arabic language support | Noted in `data/supabase_client.dart` |

### 3. Admin Web Dashboard (`web_dashboard/lib/`)
| Story ID | Priority | Feature | Screen & Service |
|---|---|---|---|
| `AUTH-1`, `AUTH-3` | HIGH / MED | Admin login (`SystemAdmin` only) & password reset | `screens/admin_login_screen.dart` + `services/admin_auth_service.dart` |
| `DSH-1`, `DSH-2`, `DSH-3` | MED / HIGH | Summary KPIs, Utilization chart, Booking/Cancel trends | `screens/overview_screen.dart` + `services/analytics_report_service.dart` |
| `STN-1`, `STN-6` | HIGH / MED | Stations & Chargers CRUD + read-only Audit History | `screens/stations_screen.dart` + `services/station_fault_service.dart` |
| `IOT-3`, `DSH-5` | MED | Fault alerts & Flagged/Out-of-Service chargers | `screens/faults_screen.dart` + `services/station_fault_service.dart` |
| `DSH-4` | HIGH | Search, view, suspend & reactivate driver accounts | `screens/users_screen.dart` + `services/user_admin_service.dart` |
| `RPT-1..4` | MED / OPT | Daily/Weekly/Monthly reports, Utilization ranking, CSV/PDF export | `screens/reports_screen.dart` + `services/analytics_report_service.dart` |

---

## 6 Must-Follow Rules (From Phase 2 Report)

1. **No double bookings (`RSV-1`, `RSV-5`):** Reservation checks & writes MUST run inside one database transaction in `backend/rpc_functions.sql` (never check on the phone and write separately).
2. **Save the quoted rate (`RSV-1`, `CHG-4`):** Store `quoted_price_per_kwh` on the reservation; calculate final cost as `round(kWh * recorded_rate, 2)`.
3. **No duplicate charges (`CHG-5`):** If a simulated payment fails, retry with the **same `payment_reference`**.
4. **Separate physical status from future slots (Sec 7.2):** A charger currently `Occupied` can still be reserved for a later time window (unless it is `OutOfService`).
5. **GPS fallback (`SRC-1`, Sec 7.3):** If GPS is denied or maps fail, drivers must still pick a location manually and browse stations.
6. **Strict security (`AUTH-1`, `DSH-4`, `STN-6`):** Drivers can only touch their own data; Suspended users cannot log in; Drivers cannot open the Admin Dashboard; Audit logs are strictly read-only.

---

## Helpful Notes
- **Packages to add to `pubspec.yaml` when coding:** `supabase_flutter`, `intl`, plus `geolocator` / `flutter_map` / `qr_flutter` in `phone_app`, and `fl_chart` in `web_dashboard`.
- **Git workflow:** `main` (demo-ready) <- `dev` (team integration) <- `feat/<story-id>-short-name`. Never push Supabase `service_role` keys to Git!
