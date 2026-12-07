# Gist Money

An Android expense tracker for rupee-denominated accounts. Enter a transaction as a guest and it stays in a local SQLite database, even offline. Amounts use integer paise so a total never depends on floating-point rounding.

<img src="download-site/screens/home.png" alt="Gist Money home screen" width="265">

## Run on Android

Install Flutter and the Android SDK, connect an emulator or phone, then run:

```bash
flutter pub get
flutter run
```

Start with a guest account. Record an expense, switch reporting periods and check the totals against the transaction list. The app also tracks goals, exports CSV and can back up data to Google Drive when configured.

## Optional Google services

Guest storage works locally. Google sign-in and Firestore sync need a Firebase project configured for the Android application ID. Drive backup additionally needs the Drive API and its application-data scope. The [cloud setup guide](docs/cloud-setup.md) covers Android signing fingerprints, Firestore rules and Drive permissions.

## Checks

```bash
flutter analyze
flutter test
flutter build apk --debug
```

[Flutter entry point](lib/main.dart) · [Sync merge tests](test/release3_sync_merge_test.dart) · [Drive backup tests](test/release4_drive_backup_test.dart)
