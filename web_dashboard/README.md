# ChargeSpot — Administrator Web Dashboard (`web_dashboard`)

> **Platform:** Flutter Web (Chrome, Edge, Safari) | **Target User:** System Administrator (`SystemAdmin`)
> **Architecture:** 3-layer structure inside `lib/` (`screens/` -> `services/` -> `data/`).

## Running the Dashboard

From the `web_dashboard/` directory:

```bash
flutter pub get
flutter run -d chrome
```

To build a production web bundle:

```bash
flutter build web
```

To target a different Supabase instance, pass `--dart-define=SUPABASE_URL=<your-url>` and `--dart-define=SUPABASE_PUBLISHABLE_KEY=<your-key>`. Only accounts with the `SystemAdmin` role can sign in; see the root [README.md](../README.md#demo-accounts) for seeded demo credentials.

## Folder Structure (`lib/`)

```text
web_dashboard/lib/
├── main.dart                           # Web startup, Supabase init, SystemAdmin role guard & sidebar shell
├── data/                               # Infrastructure Layer
│   ├── supabase_client.dart            # Supabase URL/key config, fault refresh settings & shared client
│   ├── models.dart                     # Admin domain models, enums & report DTOs
│   ├── csv_export.dart                 # Platform-aware CSV export entrypoint
│   ├── csv_export_web.dart             # Browser download implementation for CSV export
│   └── csv_export_stub.dart            # Non-web fallback stub for testing
├── services/                           # Business Logic Layer
│   ├── admin_auth_service.dart         # Admin authentication (strict SystemAdmin guard) & password reset
│   ├── station_fault_service.dart      # Station & charger CRUD, read-only audit logs & fault resolution
│   ├── user_admin_service.dart         # Driver search, suspension, reactivation & status audit history
│   └── analytics_report_service.dart   # Dashboard KPIs, utilization, booking trends, reports & CSV export
└── screens/                            # Presentation Layer
    ├── ui_helpers.dart                 # Theme, validators, formatters, KPI cards & status badges
    ├── admin_login_screen.dart         # Admin sign-in & password recovery
    ├── overview_screen.dart            # Summary KPIs, utilization charts, trends & fault banner
    ├── stations_screen.dart            # Stations & chargers CRUD + read-only audit history tab
    ├── faults_screen.dart              # Flagged & out-of-service chargers + maintenance recovery
    ├── users_screen.dart               # Driver account management & status audit logs
    └── reports_screen.dart             # Daily/weekly/monthly reports, utilization rankings & CSV export
```

## Testing

```bash
flutter analyze
flutter test
```
