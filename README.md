# Medicine & Health Reminder

An offline-first Android app for recording family medication schedules, intake, medicine stock, refill history, and personal water tracking. Data is stored on device in SQLite. There is no account, backend, analytics, or network requirement.

## Features

- Family profiles with medicine assignment and active/inactive status.
- Guided first-run setup for a first medicine, reminder permissions, and an optional personal water goal.
- Medicine creation, editing, pause/resume, archive, and permanent deletion, with schedule times, weekdays, and interval schedules.
- Local medication notifications with Taken and Snooze actions, a configurable one-time follow-up, quiet hours, sound/vibration settings, and Android permission checks.
- Overdue doses become Missed after 30 minutes. A dose is never marked Taken by a notification.
- Stock decreases only when an intake is confirmed. Low stock notifications and refill purchase history are supported.
- Per-profile water goals, intake logs, quick-add amounts, optional reminders, and weekly totals. The app does not recommend a water target.
- Daily, weekly, and monthly medication history, search, member/medicine filters, and CSV sharing.
- Date-selectable recorded-activity reports with a shareable summary and detailed CSV, English/Hindi UI and dates, light/dark/system theme, and optional device authentication.
- AES-256-GCM encrypted backup and restore. The backup password is not stored; photos saved in the app are included.
- Android cloud backup is disabled; use the app's encrypted export to move data between devices.

## Local setup

Requirements used for this project:

- Flutter 3.50.0 stable / Dart 3.14.0
- Android SDK 37 and accepted Android SDK licenses
- Android Studio and a Java 17 compatible Android Gradle toolchain

From the project folder:

```sh
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

The local APK is created at:

```text
build/app/outputs/flutter-apk/app-release.apk
```

Install on a connected Android device with:

```sh
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

For smaller device-specific APKs, build with `flutter build apk --release --split-per-abi`; install `app-arm64-v8a-release.apk` on current ARM64 Android phones.

The release build uses a private signing configuration when `android/key.properties` exists. Start from `android/key.properties.example`, create a private upload keystore, and keep the real properties and keystore out of version control. Without those private files, local builds use Flutter's debug signing configuration and are not suitable for store distribution.

## Project layout

```text
lib/
  data/app_database.dart        Versioned SQLite schema and transactions
  services/notification_service.dart  Local alarms, quiet hours, snooze, refills, water reminders
  state/providers.dart          Riverpod providers and local app state
  ui/app.dart                   App themes, localization and five-tab shell
  ui/screens/                   Dashboard and feature screens
test/
  app_database_test.dart        Persistence, schedules, stock, water, deletion and backup tests
  report_csv_test.dart          Shareable report formatting and CSV injection safety
  widget_test.dart              Medication status and Hindi localization tests
```

SQLite schema changes belong in `AppDatabase._upgradeSchema` as ordered migrations. App records are stored locally; exported backups are encrypted before sharing.

## Android reminder setup

Enable Medication reminders in **Profile → Notification settings**. Android notification access and exact alarm access are requested there. If Android denies exact alarms, the app keeps reminders enabled with approximate delivery and displays that status. Scheduled reminders are rebuilt on app resume and declared to reschedule after reboot, date, clock, and time-zone broadcasts. Battery management on some Android manufacturers can still delay local alarms.

The app has been installed and opened on the Android 13 (API 33) emulator. Notification delivery across reboot, exact-alarm permission changes, time-zone transitions, and manufacturer battery restrictions still needs broader testing, especially on a physical handset.

## Safety

This app records schedules entered by the user. It does not recommend medication, doses, missed-dose actions, diagnoses, hydration needs, or treatment changes. Follow the prescription and ask a healthcare professional about missed doses.
