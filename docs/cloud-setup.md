# Gist Money cloud setup

Guest records stay on the device. Use this guide to enable Google sign-in, Firestore sync or manual Drive backup for your own Android build.

1. Create a Firebase project and register the Android app with the application ID from [build.gradle.kts](../android/app/build.gradle.kts).
2. Install the Firebase CLI and FlutterFire CLI. From the project root, run `firebase login` and `flutterfire configure --project=YOUR_PROJECT_ID --platforms=android`. The Android build applies the Google Services plugin when `android/app/google-services.json` is present.
3. Register the SHA-1 and SHA-256 fingerprints of the certificate used to sign your APK. From `android/`, run `./gradlew signingReport` (Windows: `.\gradlew.bat signingReport`). Debug and release builds can use different certificates. Refresh the Firebase configuration after adding fingerprints.
4. Enable Google as a sign-in provider, create a Firestore database and publish the [repository’s Firestore rules](../firestore.rules) in that project. The rules scope documents to each signed-in user.
5. For Drive backup, enable the Google Drive API in the same Google Cloud project. Configure the OAuth consent screen for the `https://www.googleapis.com/auth/drive.appdata` scope and add test users if the OAuth app is in testing.
6. On a test device, create a guest transaction before signing in. Check the Firestore sync separately from the manual **Back up** and **Restore** actions in Settings. The [merge tests](../test/release3_sync_merge_test.dart) and [Drive backup tests](../test/release4_drive_backup_test.dart) cover different code paths.
