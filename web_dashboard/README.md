# ChargeSpot — Administrator Web Dashboard (`web_dashboard`)

> **Platform:** Flutter Web (Chrome, Edge, Safari — `NFR-8`) | **User:** System Administrator (`SystemAdmin` only!)
> **Structure:** Only **3 folders** inside `lib/`, matching Phase 2's Layered Architecture (`screens/` -> `services/` -> `data/`).

## Folder Map (`lib/`)

```text
web_dashboard/lib/
├── main.dart                     # Web startup, Supabase init, SystemAdmin role guard & sidebar shell
├── data/                         # [Infrastructure Layer]
│   ├── supabase_client.dart      # Supabase URL/key config, fault refresh settings & shared client
│   └── models.dart               # Admin-side Class Diagram models, enums & report DTOs
├── services/                     # [Business Logic Layer]
│   ├── admin_auth_service.dart   # Admin login (strict SystemAdmin role check) & password reset
│   ├── station_fault_service.dart# Stations & Chargers CRUD, Read-only Audit History, Fault alerts & Flagged chargers
│   ├── user_admin_service.dart   # Search, view, suspend & reactivate driver accounts
│   └── analytics_report_service.dart # Dashboard KPIs, Utilization, Booking trends, Daily/Weekly/Monthly reports & CSV/PDF export
└── screens/                      # [Presentation Layer]
    ├── ui_helpers.dart           # Theme, validators, formatters, KPICard & StatusBadge
    ├── admin_login_screen.dart   # Admin login & forgot password (AUTH-1, AUTH-3)
    ├── overview_screen.dart      # KPIs, utilization chart, booking/cancel trends & fault alert banner (DSH-1..3, IOT-3)
    ├── stations_screen.dart      # Stations & Chargers CRUD + read-only Audit History tab (STN-1, STN-6)
    ├── faults_screen.dart        # Flagged & Out-of-Service chargers + maintenance notes (IOT-3, DSH-5)
    ├── users_screen.dart         # Search, view, suspend & reactivate driver accounts (DSH-4)
    └── reports_screen.dart       # Daily/Weekly/Monthly usage & revenue + Utilization ranking + Export (RPT-1..4)
```

## Quick Notes for `web_dashboard` Developers
1. **Strict Role Guard (`AUTH-1`):** Reject any `Driver` or `Suspended` account at login and route level.
2. **Fast Loading (`NFR-4`):** Parallel Supabase queries in `lib/services/analytics_report_service.dart` backed by DB indexes in `backend/schema.sql` keep overview & reports under **3 seconds**.
3. **Read-Only Audits (`STN-6`):** Audit history is strictly read-only in the UI.
4. **Build Order:** Finish `HIGH` stories first (`AUTH-1`, `STN-1`, `DSH-4`, `DSH-2`), then `MEDIUM` (`DSH-1`, `IOT-3`, `DSH-5`, `STN-6`, `RPT-1`, `RPT-2`, `DSH-3`, `RPT-3`, `AUTH-3`), then `OPTIONAL` (`RPT-4` CSV/PDF export).
