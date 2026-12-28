# Xencia

Offline-first Android expense tracker for rupee-denominated accounts. Built to keep daily spending, budgets, scheduled transactions, and personal lendings in a local SQLite database without requiring an account or network connection. Amounts are stored as integer paise rather than floating-point numbers.

<img src="download-site/screens/home.png" alt="Xencia home screen" width="260">

## Stack

- Flutter / Dart (Android)
- Drift SQLite (`accounts`, `categories`, `tags`, `transactions`, `transaction_tags`, `attachments`, `budgets`, `scheduled_txns`, `lendings`, `lending_repayments`, `app_settings`)
- Riverpod, GoRouter, fl_chart
- CSV, XLSX, and PDF export (`csv`, `excel`, `pdf`)
- Optional Firebase Auth, Cloud Firestore sync, and Google Drive app-data backup

## Local setup

Requires Flutter and the Android SDK with an emulator or device attached:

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

## Rough edges

- **Release signing:** `android/app/build.gradle.kts` configures the `release` build type with `signingConfigs.getByName("debug")`; configure a private release keystore before distributing builds.
- **PIN hashing:** `lib/data/services/security_service.dart` hashes app-lock PINs with a single pass of SHA-256 and a static salt rather than a slow KDF with a per-user random salt.
- **Legacy naming:** The Dart package (`gist_money`), Android `applicationId` (`com.gistmoney.gist_money`), and WorkManager task identifiers (`gist_money_periodic_automation_v1`, `gist_money_cloud_sync`) still use the earlier `gist_money` name.
- **Platform and repo hygiene:** Android-only with no CI workflow configured. Licensed under [Apache-2.0](LICENSE).
- **Unused dependency:** `url_launcher` is declared in `pubspec.yaml` without active imports in `lib/`.
