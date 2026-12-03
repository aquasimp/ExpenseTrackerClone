# Gist Money

A local-first, dark-mode-only Android personal expense manager built with Flutter, Drift (SQLite), Riverpod, GoRouter, fl_chart, WorkManager, Firebase Auth, Cloud Firestore, and Google Drive (`appDataFolder`).

## Features
- **Local-First & Guest Usable**: Full offline persistence in Drift SQLite with integer minor-unit (`int` paise) math and Indian grouping formatting (`₹1,00,000`).
- **Home & Analytics**: Category spending donut, recent transactions, period switcher (`Week | Month | Year | Custom`), cumulative spending + prediction trajectory chart, day/month bar chart with dashed `AVERAGE` baseline, and previous-period overlay comparison.
- **Accounts & Credit Cards**: Grouped balances (`Cash`, `Bank`, `Credit Card`, `Wallet/UPI`, `Savings`, `Investments`), privacy toggle (`*****`), available credit tracking, `"Mark as paid"` transfer sheet, and bill due reminders.
- **Budgets, Scheduled Transactions & Lending**: Overall + per-category monthly caps with 80%/100% alerts, recurring rules processed via WorkManager, and lent/borrowed tracker with partial repayments & linked account transactions.
- **CSV / XLSX / PDF & Security**: Multi-format export, isolate CSV import with duplicate detection, built-in arithmetic calculator, receipt image attachments with pinch zoom, biometric + 4-digit PIN app lock, and zero-paywall design.
- **Cloud Sync & Drive Backup**: Google Sign-In via Firebase Auth, incremental `lastSyncedAt` Firestore sync (`users/{uid}/...`) with union-by-id LWW conflict resolution, and optional manual Google Drive `appDataFolder` backup/restore in Settings.

---

## Manual Firebase & Google Cloud Setup Steps

Before signing in with Google or enabling cloud sync on a production device, follow these exact setup steps once:

### 1. Create a Firebase Project
1. Go to the [Firebase Console](https://console.firebase.google.com/) and create a new project (e.g., `gist-money`).
2. You do **not** need Google Analytics enabled.

### 2. Configure FlutterFire (`flutterfire configure`)
Install the Firebase CLI and FlutterFire CLI if not already installed:
```bash
npm install -g firebase-tools
dart pub global activate flutterfire_cli
firebase login
flutterfire configure --project=<your-firebase-project-id> --platforms=android
```
This generates:
- `android/app/google-services.json` (which Gradle's `com.google.gms.google-services` plugin auto-detects in `android/app/build.gradle.kts`)
- `lib/firebase_options.dart`

> **Note:** `android/app/build.gradle.kts` automatically applies `com.google.gms.google-services` when `android/app/google-services.json` exists. Once `flutterfire configure` completes, optionally pass `options: DefaultFirebaseOptions.currentPlatform` in `CloudSyncService.ensureFirebaseInitialized()`.

### 3. Generate & Register Your Keystore SHA-1 and SHA-256
Google Sign-In and Drive scopes **will fail with Developer Error (ApiException: 10)** unless the APK signing certificate fingerprints are registered in Firebase!

1. **Always use the SAME release keystore** across builds. If you don't have one yet:
   ```bash
   keytool -genkey -v -keystore release-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias gistmoney
   ```
   Configure `android/key.properties` and update `android/app/build.gradle.kts` release `signingConfig` to use it before shipping Play Store / GitHub APKs.
2. Print SHA-1 and SHA-256 of your signing keystore (and your debug keystore if testing debug builds):
   ```bash
   keytool -list -v -keystore release-keystore.jks -alias gistmoney
   # For debug builds too:
   keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android
   ```
3. In Firebase Console -> **Project Settings** -> **Your apps** (`com.gistmoney.gist_money`) -> **Add fingerprint**, paste both the **SHA-1** and **SHA-256** fingerprints.
4. Re-download `google-services.json` (or re-run `flutterfire configure`) so the updated OAuth client IDs are embedded.

### 4. Enable Google Sign-In Provider
1. In Firebase Console -> **Authentication** -> **Sign-in method** -> **Add new provider** -> **Google**.
2. Toggle **Enable**, choose a **Support email**, and click **Save**.

### 5. Create Cloud Firestore Database
1. In Firebase Console -> **Firestore Database** -> **Create database**.
2. Select **Production mode** and your preferred region (e.g., `asia-south1`).

### 6. Publish Security Rules (`firestore.rules`)
Deploy the included `firestore.rules` file (ensuring every user can only read/write under `users/{uid}/**`):
```bash
firebase deploy --only firestore:rules
```
Or copy the contents of [`firestore.rules`](firestore.rules) directly into Firebase Console -> **Firestore Database** -> **Rules** and click **Publish**.

### 7. Optional: Enable Google Drive API (Release 4 AppData Backup)
To use the manual **Backup to Google Drive / Restore from Drive** options in Settings:
1. Open [Google Cloud Console](https://console.cloud.google.com/) for the exact same project ID as your Firebase project.
2. Enable **Google Drive API** under **APIs & Services -> Library**.
3. Ensure **OAuth consent screen** includes the non-sensitive/app-specific scope `https://www.googleapis.com/auth/drive.appdata`.

---

## Build & Verify Commands
```bash
flutter analyze
flutter test
flutter build apk --debug
flutter build apk --release --split-per-abi
```
