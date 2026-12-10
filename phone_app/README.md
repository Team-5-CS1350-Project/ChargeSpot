# ChargeSpot — Driver Mobile App (`phone_app`)

> **Platform:** Flutter (Android, iOS & Web) | **Target User:** EV Driver
> **Architecture:** 3-layer structure inside `lib/` (`screens/` -> `services/` -> `data/`).

## Running the App

From the `phone_app/` directory:

```bash
flutter pub get
flutter devices
flutter run -d chrome
```

Replace `chrome` with an Android emulator/device or iOS simulator/device ID to run natively. An internet connection is required for Supabase and map tiles. See the root [README.md](../README.md#demo-accounts) for seeded demo accounts.

To target a different Supabase instance, pass:

```bash
flutter run --dart-define=SUPABASE_URL=<your-url> --dart-define=SUPABASE_PUBLISHABLE_KEY=<your-key>
```

For password-reset deep links on Android and iOS, allow `sa.chargespot.driver://auth/` under **Authentication -> URL Configuration -> Redirect URLs** in Supabase. When running on Chrome, allow the local origin (e.g., pass `--web-port=7357` for a stable URL).

## Folder Structure (`lib/`)

```text
phone_app/lib/
├── main.dart                         # App startup, Supabase init, auth gate, locale toggle & navigation shell
├── data/                             # Infrastructure Layer
│   ├── supabase_client.dart          # Supabase URL/key config, refresh constants & shared client
│   ├── models.dart                   # Domain models & SQL enum constants
│   └── location_adapter.dart         # GPS + manual Riyadh area fallback & distance calculations
├── services/                         # Business Logic Layer
│   ├── auth_profile_service.dart     # Auth, password reset, vehicles, payment methods, history & deactivation
│   ├── station_service.dart          # Station search, filters, vehicle compatibility, sorting, favorites & live status
│   ├── reservation_service.dart      # Atomic reserve (time/kWh + prepay), modify, cancel & reminders
│   └── charging_billing_service.dart # QR/code check-in, walk-in, live kWh updates, stop, payment retry & receipts
└── screens/                          # Presentation Layer
    ├── ui_helpers.dart               # Theme, localization helpers, validators, formatters & shared widgets
    ├── auth_screen.dart              # Sign-in, sign-up & password recovery
    ├── stations_screen.dart          # Map & list discovery, filters, sorting, favorites & directions
    ├── reserve_slot_screen.dart      # 3-step booking flow, quoted rate/prepay & QR confirmation
    ├── my_reservations_screen.dart   # Upcoming bookings, modify, cancel, QR code & check-in
    ├── charging_screen.dart          # Check-in (QR scan / code), walk-in, live session & receipt/payment retry
    ├── profile_screen.dart           # Profile, vehicles CRUD, saved payment methods & account deactivation
    └── history_screen.dart           # Past reservations, completed sessions & digital receipts
```

## Testing

```bash
flutter analyze
flutter test
```
