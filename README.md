# Glimpse

Flutter (Provider) + Firebase Auth + Cloud Firestore + Cloudinary (unsigned upload) + FCM.

## 1. Firebase
1. Create a Firebase project. Enable **Authentication > Email/Password** and **Cloud Firestore**.
2. `dart pub global activate flutterfire_cli && flutterfire configure` (overwrites `lib/firebase_options.dart`).
3. `firebase deploy --only firestore:rules,firestore:indexes` (files in project root).
4. Android: `minSdkVersion 23`, add `<uses-permission android:name="android.permission.INTERNET"/>` and `POST_NOTIFICATIONS`.
   iOS: add `NSPhotoLibraryUsageDescription`, `NSCameraUsageDescription` to `Info.plist`; enable Push Notifications + upload an APNs key to Firebase.

## 2. Cloudinary
1. Create a free account; copy the **cloud name**.
2. Settings > Upload > **Add upload preset**: name `glimpse_unsigned`, **Signing mode: Unsigned**, folder `glimpse`, allowed formats `jpg,png,webp,heic`,
   incoming transformation `c_limit,w_2400,h_2400`.
3. Put cloud name in `lib/core/config/app_config.dart`. **Never** put the API key/secret in the app.
4. API secret is used only by the Cloud Function (below).

## 3. Cloud Functions (Blaze plan) - Cloudinary cleanup + push
```
cd functions && npm install && cd ..
firebase functions:secrets:set CLOUDINARY_CLOUD_NAME
firebase functions:secrets:set CLOUDINARY_API_KEY
firebase functions:secrets:set CLOUDINARY_API_SECRET
firebase deploy --only functions
```
Without functions the app still works; deleted posts just leave an orphaned image in Cloudinary and push is disabled (in-app notifications still work).

## 4. Seed demo accounts and content (development only)
Seeding uses the **Firebase Admin SDK on your machine**. Authentication users are never created from the Flutter app.
1. Firebase console > Project settings > Service accounts > **Generate new private key**. Save the JSON **outside** this repository.
2. ```
   cd tools/seed && npm install
   export GOOGLE_APPLICATION_CREDENTIALS=/absolute/path/to/serviceAccountKey.json
   node seed.js
   ```
   (Windows PowerShell: `$env:GOOGLE_APPLICATION_CREDENTIALS="C:\path\key.json"`.)
3. It creates 5 demo accounts, each with a profile, avatar and 4-5 posts (one private post each), a Favorites collection
   with one cross-save, and notifications. Demo posts show a small "Sample" badge.
4. Re-running refreshes the demo data without duplicating it. Real accounts are never modified: an email or username
   already used by a real account is skipped. `node seed.js --remove` deletes only the demo accounts and their content.
5. Images are stable placeholder photos from picsum.photos (not matched to the captions). To host them in your own Cloudinary
   account instead, also `export CLOUDINARY_URL=cloudinary://KEY:SECRET@CLOUD_NAME` before running (the secret stays on your machine).

### Demo credentials (password for all: `Glimpse#Demo2026`, override with `DEMO_PASSWORD`)
| Username | Email | Notes |
|---|---|---|
| mia_travels | miatravels@glimpse-demo.test | Travel, Food |
| leo.frames | leoframes@glimpse-demo.test | Photography, Nature |
| ava.interiors | avainteriors@glimpse-demo.test | Interior Design, Art |
| kai_outdoors | kaioutdoors@glimpse-demo.test | Nature |
| theo_hidden | theohidden@glimpse-demo.test | "Appear in search" is OFF: must not appear in people search; public posts still show |

## 5. Run
```
flutter pub get
flutter test
flutter run
```
If Flutter reports a package-version conflict: `flutter pub upgrade --major-versions`.
If a query errors with "requires an index", open the link in the error (or deploy `firestore.indexes.json`).

## 6. Platforms
This zip has no `android/`, `web/` or `ios/` folders. Generate them without touching `lib/`:
```
flutter create . --platforms=android,web --project-name glimpse
```
Then add `google-services.json` (Android, from the Firebase console) or run `flutterfire configure`.
Android: `minSdkVersion 23`, `INTERNET` permission. Web: add `localhost` to Firebase Auth > Settings > Authorized domains.
Requires Flutter 3.27 or newer.

## 7. Verify (nothing here has been run for you)
```
flutter pub get
flutter analyze
flutter test
flutter run -d chrome        # Web
flutter run -d <android>     # Android device or emulator
cd tools/rules-test && npm install && npm test    # Firestore rules, local emulator only
```
Manual checklist:
1. Register two real accounts (A and B) in two browsers/devices. Duplicate username is rejected.
2. A uploads a public photo and a private photo (pick, preview, replace, remove, progress, cancel, publish).
3. B searches A's username (also with a leading `@`, and partial) > opens A's profile: sees the public photo, not the private one.
4. B sees A's public photo in Home and Discover; never the private one. A sees both on their own profile.
5. B saves A's photo to a collection: count and A's notification update; un-save: count goes back.
6. A switches the photo to private: B can no longer open it; A switches Search visibility off: B no longer finds A.
7. Log out/in and restart: data persists. Sign in as each demo account and repeat the checks.
