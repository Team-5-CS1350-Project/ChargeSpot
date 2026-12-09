# ChargeSpot — Driver Mobile App (`phone_app`)

> **Platform:** Flutter (Android & iOS — `NFR-8`) | **User:** EV Driver
> **Structure:** Only **3 folders** inside `lib/`, matching Phase 2's Layered Architecture (`screens/` -> `services/` -> `data/`).

## Run the driver app

From this directory, using Flutter 3.38.7 and Android SDK 36:

```powershell
flutter pub get
flutter devices
flutter run -d chrome
```

To use an Android phone or emulator, replace `chrome` with its device ID. On macOS, select an iOS simulator or device. An internet connection is required for Supabase and map tiles. The demo email accounts are listed in [TEAM_NOTES.md](../TEAM_NOTES.md).

The app reads the project URL and publishable key from its existing configuration. To point a development build at another ChargeSpot deployment, pass `--dart-define=SUPABASE_URL=...` and `--dart-define=SUPABASE_PUBLISHABLE_KEY=...`.

For email links and social login on Android and iOS, allow `sa.chargespot.driver://auth/` under **Authentication → URL Configuration → Redirect URLs** in the configured Supabase project. For Chrome, allow the web origin used by Flutter. Use `--web-port=7357` for a stable local origin. Google and Apple sign-in also require enabling and configuring their OAuth providers in that project.

## Folder Map (`lib/`)

```text
phone_app/lib/
├── main.dart                     # App startup, Supabase init, auth gate & 4-tab bottom bar
├── data/                         # [Infrastructure Layer]
│   ├── supabase_client.dart      # Supabase URL/key config, refresh constants & shared client
│   ├── models.dart               # Driver-side Class Diagram models & enums
│   └── location_adapter.dart     # GPS + manual location fallback & distance calc (SRC-1)
├── services/                     # [Business Logic Layer]
│   ├── auth_profile_service.dart # Login/Register/Reset, Vehicles, Payment Methods, History, Deactivate
│   ├── station_service.dart      # Search, filters, vehicle compatibility, sort, favorites, live status
│   ├── reservation_service.dart  # Atomic Reserve, Modify, Cancel & optional reminders
│   └── charging_billing_service.dart # Check-in, walk-in, live kWh (<=30s), stop, simulated pay & receipt
└── screens/                      # [Presentation Layer]
    ├── ui_helpers.dart           # Theme, status colors, validators, formatters, StatusBadge
    ├── auth_screen.dart          # Login, Register & Forgot Password (AUTH-1, AUTH-3)
    ├── stations_screen.dart      # Find nearby stations (GPS/manual), filter, sort & favorites (SRC-1/4/5/6, IOT-4)
    ├── reserve_slot_screen.dart  # View station chargers, pick slot & rate, confirm + QR code (RSV-1, NFR-7)
    ├── my_reservations_screen.dart # Upcoming bookings + Modify / Cancel / Show QR / Check-In (RSV-4, RSV-5)
    ├── charging_screen.dart      # Check-in -> Live kWh/cost (<=30s) -> Stop -> Digital Receipt & retry (CHG-1..8)
    ├── profile_screen.dart       # Account details, My Vehicles, Saved Payment Methods, Deactivate (DRV-1, DRV-4)
    └── history_screen.dart       # Past reservations & charging history (newest first) + Receipts (DRV-3, CHG-6)
```

## Quick Notes for `phone_app` Developers
1. **<= 5-Step Booking Flow (`NFR-7`):** Open Stations -> Tap Station -> Pick Compatible Charger & Time -> Review Quoted Rate -> Confirm & View QR (all cleanly handled between `stations_screen.dart` and `reserve_slot_screen.dart`).
2. **Manual Location (`SRC-1`):** Always keep a "Choose location manually" option when GPS is denied or maps don't load.
3. **Live Refresh (`CHG-7`, `IOT-4`):** Update active charging progress at least every **30 seconds**.
4. **Build Order:** Finish `HIGH` stories first (`AUTH-1`, `DRV-1`, `SRC-1`, `RSV-1`, `RSV-4`, `CHG-1`, `CHG-5`, `CHG-6`), then `MEDIUM` (`SRC-4`, `SRC-5`, `RSV-5`, `DRV-3`, `AUTH-3`), then `OPTIONAL` (`CHG-7`, `IOT-4`, `SRC-6`, `DRV-4`, `RSV-7`, `CHG-8`, `NFR-1`).
