# Gist Money — Implementation Decisions & Release Notes

## Release 1 Decisions
1. **Logo Asset Processing (`logo.png`)**:
   - The source `logo.png` (2752×1536) contains the circular G-arrow emblem centered at `(1376, 768)` on a `#14151A` dark background with a small corner watermark in the bottom-right.
   - Cropped squarely around the emblem without redrawing or modifying the artwork, generated a premultiplied transparent foreground (`assets/images/ic_launcher_foreground.png` & mipmaps) scaled to fit the 66% Android Adaptive Icon safe zone over `#14151A` background (`@color/ic_launcher_background`), plus a matching `#14151A` splash screen drawable (`splash_logo.png`) and `assets/images/app_logo.png` for the About screen.
2. **Bundled Typography (`Outfit` & `Inter`)**:
   - Instantiated static `Regular (400)`, `Medium (500)`, `SemiBold (600)`, and `Bold (700)` TTF weights from official Google Fonts `Outfit` and `Inter` sources into `assets/fonts/` so no runtime font download occurs.
   - All numeric amounts use `FontFeature.tabularFigures()`.
3. **Color Tokens**:
   - Sampled directly from the 7 reference screenshots: scaffold `#121619`, card/nav surface `#1E2128`, Home donut surface `#1A1D22`, subtle borders `#2A2E37`, expense `#C75B5B`, income `#22C55E`, and exact category palette (`#A0583F`, `#A8661E`, `#2F86B5`, `#2F5A5A`, `#8B2E3C`, `#4C8A4F`, `#5B3F8F`).
4. **Deterministic UUID v5 Seeds**:
   - Built-in default account (`Cash`), default categories (`Food & Dining`, `Groceries`, `Shopping`, `Entertainment`, `Travel`, `Bills`, `Rent`, `Health`, `Education`, `Transport`, `Salary`, `Others`), and starter tags (`vacation`, `amazon`, `business`) use RFC 4122 UUID v5 IDs derived from stable keys (`gistmoney.*`) instead of random v4 IDs, preventing duplicate default rows when merging across devices during Release 3 cloud sync.
5. **Credit Card Balance Invariant**:
   - All accounts share the single integer-paise formula `balance = openingBalance + income - expense + transferIn - transferOut`.
   - For `credit_card` accounts, opening unpaid outstanding is stored as `-openingOutstanding`, so expenses reduce `balance` (increasing `outstanding = (-balance).clamp(0, ...)` and decreasing `availableCredit = creditLimit + balance`), while transfers into the credit card pay down the balance and restore `availableCredit`.
6. **Zero Paywall Adherence**:
   - Removed all "Go Premium" and "Unlock Premium Features" UI from the More screen and FAQs; placed `Lending & Borrowing` directly in the 6th grid tile slot on More.
7. **Package & Toolchain Adjustments**:
   - Updated calls for `flutter_riverpod 3.5.0`, `csv 8.0.0` (`csv.encode`/`csv.decode`), `file_picker 13.4.1` (`FilePicker.pickFile`), and `share_plus 13.3.1` (`SharePlus.instance.share(ShareParams(...))`), and migrated imports to `package:material_ui/material_ui.dart` for Flutter 3.50.1.

## Release 2 Decisions
1. **Android `compileSdk = 37` & Java 17 Desugaring**:
   - `flutter_local_notifications 23.0.4` and `androidx.core:1.19.0` require compiling against Android SDK 37, with `isCoreLibraryDesugaringEnabled = true` and `com.android.tools:desugar_jdk_libs:2.1.5` enabled in `android/app/build.gradle.kts` (`minSdk = 26`).
   - Avoided `SCHEDULE_EXACT_ALARM` / `USE_EXACT_ALARM`; recurring rules, budget 80%/100% checks, credit card 3-day/due-day checks, and lending due-date reminders run via WorkManager periodic tasks (every 6h) plus non-blocking foreground checks on launch, manual `"Run now"`, and expense save/import.
2. **Charting (`fl_chart`) & Integer Money Invariant**:
   - Kept all balances, sums, predictions, and averages strictly in integer minor units (`int` paise), converting to Rupees only at the final axis/spot projection boundary inside `fl_chart` widgets (`LineChart` cumulative + dashed prediction overlay, `BarChart` day/month bars + dashed `AVERAGE` line, and period-over-period comparison toggle).
3. **Modal Controller Lifecycle**:
   - Dedicated `ConsumerStatefulWidget` sheets (`_BudgetEditorSheet`, `_ScheduledEditorSheet`, `_LendingEditorSheet`, `_RepaymentSheet`, `_SetPinSheet`) own and dispose their `TextEditingController`s inside `State.dispose()` so route pop transition animations never access disposed controllers.
4. **Local Security (`AppLockGate` + `local_auth`)**:
   - App Lock stores SHA-256 salted hashes of 4-digit PINs in `AppSettings`, guards against `AppLifecycleState.paused`/`resumed` loops while the Android biometric prompt is displayed, and supports fallback PIN keypad unlock.

## Release 3 Decisions
1. **`google_sign_in 7.2.0` + Conditional Gradle Google Services Plugin**:
   - Implemented Google authentication using the current `google_sign_in 7.x` singleton API (`GoogleSignIn.instance.initialize()`, `authenticate()`, and `authorizationClient`) paired with `FirebaseAuth.instance.signInWithCredential`.
   - `android/app/build.gradle.kts` conditionally applies `com.google.gms.google-services` only when `android/app/google-services.json` is present, allowing clean builds prior to running `flutterfire configure`, while `CloudSyncService.ensureFirebaseInitialized()` degrades gracefully into Guest mode and surfaces clear instructions referencing `README.md` if Sign-In is invoked before Firebase configuration.
2. **Union-by-ID LWW Cloud Sync & Firestore Security**:
   - Syncs `accounts`, `categories`, `tags`, `transactions`, `transaction_tags`, `budgets`, `scheduled_txns`, `lendings`, `lending_repayments`, and user preferences under `users/{uid}/...` (`firestore.rules` restricts access strictly to `request.auth.uid == userId`).
   - Attachments stay local on-device without Cloud Storage.
   - First sign-in uploads all local data if remote is empty, or performs a full union-by-id last-write-wins merge on `updatedAt` (honoring `deletedAt` tombstones). Subsequent syncs use incremental `last_synced_at` cursor queries (`where('updatedAt', isGreaterThan: sinceMs)`) and schedule network-constrained WorkManager retries with exponential backoff.
   - Sign out checks `pending_changes`, forces sync first (blocking sign-out if offline/sync fails), signs out Firebase + Google, and wipes local Drift data back to a clean Guest state.
3. **Root-Navigator Modals Inside Shell Routes**:
   - Passed `useRootNavigator: true` for modal bottom sheets triggered inside `StatefulShellRoute` tabs (`ExportSheet`, `PayCreditCardBillSheet`, `AddEditAccountSheet`) so sheets always render above the bottom navigation bar and center FAB.

## Release 4 Decisions
1. **Lean Google Drive `appDataFolder` Integration**:
   - Used `google_sign_in 7.2.0`'s `authorizationClient.authorizationHeaders(['https://www.googleapis.com/auth/drive.appdata'], promptIfNecessary: true)` paired directly with Dart's built-in `HttpClient` against Google Drive REST v3 (`/drive/v3/files` & `/upload/drive/v3/files`) — keeping the app lean without adding extra `googleapis` dependencies.
   - Manual **"Backup to Google Drive"** exports all 9 database collections and user preferences as a versioned JSON snapshot (`gist_money_backup.json` in `appDataFolder`). Manual **"Restore from Google Drive"** merges records with `resolveLwwMerge` (`updatedAt` last-write-wins) so newer local data is preserved.
