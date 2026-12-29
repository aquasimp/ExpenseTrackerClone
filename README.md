# Xencia

Track expenses, budgets and repayments on Android without creating an account. Xencia keeps records in SQLite and stores ₹42.75 as 4,275 paise so totals stay exact.

Start as a guest, record a transaction and compare the monthly summary with a CSV export. [Money tests](test/money_formatter_test.dart) · [CSV tests](test/csv_service_test.dart) · [Optional cloud setup](docs/cloud-setup.md)

<img src="download-site/screens/home.png" alt="Xencia home screen" width="230"> <img src="download-site/screens/stats.png" alt="Monthly spending statistics" width="230">

## Stack

- Flutter / Dart (Android)
- Drift SQLite (`accounts`, `categories`, `tags`, `transactions`, `transaction_tags`, `attachments`, `budgets`, `scheduled_txns`, `lendings`, `lending_repayments`, `app_settings`)
- Riverpod, GoRouter, fl_chart
- CSV, XLSX, and PDF export (`csv`, `excel`, `pdf`)
- Optional Firebase Auth, Cloud Firestore sync, and Google Drive app-data backup

## Local setup

Use Flutter 3.47 or later with Dart 3.14 or later, the Android SDK and an emulator or device.

```bash
flutter pub get
flutter run
```

Start as a guest to use local storage immediately. Enabling Google sign-in, Firestore sync, or Drive backup requires your own Firebase project configuration — see [docs/cloud-setup.md](docs/cloud-setup.md).

A static download page lives in `download-site/` (it points to `/xencia.apk`, which is gitignored and not committed in this repo).

## Verification

```bash
flutter analyze
flutter test
flutter build apk --debug
```

## Before distributing

The Android release build uses a debug signing configuration. Set up private release signing before distributing an APK. The optional local PIN uses a static salt and single-pass hash. Treat it as a convenience lock. The Android application ID still uses the original `gist_money` name.

[Flutter checks](.github/workflows/checks.yml) · [Apache-2.0](LICENSE)
