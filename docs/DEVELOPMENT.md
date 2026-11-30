# Development Guide

## Prerequisites

- Flutter/Dart SDK compatible with `pubspec.yaml`
- Android Studio or Xcode for target-specific builds
- Supabase CLI for migrations and Edge Function deployment
- A Supabase project
- A Midtrans sandbox account for digital-payment testing

## Install and run

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

For a specific device:

```bash
flutter devices
flutter run -d <device-id>
```

## Supabase setup

Set the project URL and publishable key in
`lib/core/constants/supabase_constants.dart`. This file is for public client
configuration; do not add a Supabase service-role key or Midtrans server key.

Create or link a Supabase project:

```bash
supabase login
supabase link --project-ref <project-ref>
supabase db push
```

For an existing database created before migration tracking, verify the initial
schema and repair migration history before applying later migrations:

```bash
supabase migration repair --status applied 20261124000000
supabase db push
```

## Midtrans setup

Rotate any key that may previously have been embedded in source or builds.
Store the replacement only as a Supabase secret:

```bash
supabase secrets set MIDTRANS_SERVER_KEY=<sandbox-or-production-server-key>
```

Deploy the function:

```bash
supabase functions deploy midtrans-payment
```

Optional environment configuration:

```bash
supabase secrets set \
  MIDTRANS_BASE_URL=https://api.sandbox.midtrans.com/v2
```

Use `https://api.midtrans.com/v2` only for production. Add
`kosmate://reset-password` and any platform-specific auth callback in the
Supabase Auth redirect configuration.

## Password recovery

Android and iOS already declare the `kosmate` custom scheme. The app sends
`kosmate://reset-password` for recovery requests. Supabase must permit that
redirect in the Auth URL configuration.

## Build commands

Android:

```bash
flutter build apk --release
flutter build appbundle --release
```

Web:

```bash
flutter build web
```

Desktop runners are present for Linux, Windows, and macOS:

```bash
flutter build linux
flutter build windows
flutter build macos
```

The Android launcher icon is configured in `pubspec.yaml` with
`assets/app_icon.png`:

```bash
dart run flutter_launcher_icons
```

## Testing

Run the full suite:

```bash
flutter test
```

Current coverage is organized around:

- app/splash startup;
- complaint deletion policy;
- owner-information card rendering;
- room-facility normalization;
- zoomable image behavior.

## Code conventions

- Keep UI, domain models, and Supabase operations separated.
- Use `sl` for application services and accept optional clients in service
  constructors for testability.
- Convert database rows in model `fromJson` factories.
- Catch Supabase and Auth exceptions in services and expose
  `AppException.message` at the UI boundary.
- Preserve RLS and trigger behavior when changing mutations; database rules
  are security boundaries, not just validation helpers.
- Store private file paths in tables and create signed URLs only at read time.
- Add migrations instead of editing database state out of band.

## Generated files

Do not hand-edit Flutter-generated plugin registrants or build caches. Source
configuration belongs in:

- `pubspec.yaml` and `pubspec.lock`;
- platform manifests and runner configuration;
- `lib/core/constants/supabase_constants.dart`;
- `supabase/migrations`;
- `supabase/functions/midtrans-payment/index.ts`.
