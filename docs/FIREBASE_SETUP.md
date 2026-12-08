# Firebase setup (optional, Phase 5)

Calyx is fully usable without Firebase. The app only touches Firebase when
`android/app/google-services.json` exists **and** the user signs in and turns
sync on. FOSS builds without that file never initialize Firebase.

1. Create a Firebase project and add an Android app with the id
   `app.calyx.tracker` (the release package is set by `applicationId`).
2. Enable **Authentication** providers: Google and Email/Password.
3. Create a **Cloud Firestore** database in production mode and publish
   `firestore.rules` (per-user access only).
4. Register the SHA-1 and SHA-256 fingerprints of the release keystore
   (Google sign-in requires them):

   ```powershell
   keytool -list -v -keystore calyx-release.jks -alias calyx
   ```

5. Download `google-services.json` into `android/app/`. The Gradle plugin is
   applied conditionally, so builds without the file keep working.
6. Sign in from Settings → Account and sync, accept the opt-in sheet, and the
   app pulls, merges and pushes. Preferences stay device-local and are never
   synced.
