# Glimpse (free-plan edition)

Visual discovery and creator-sharing app: Flutter (Web + Android), Firebase Auth / Firestore / Cloud Messaging
(receiving only), Cloudinary for images.

**This edition runs entirely on the free Firebase Spark plan. There is no Cloud Functions backend.**
It is the v2 feature set (Google sign-in, follow system, Following feed, profile counts, follow notifications)
re-implemented in the app and in `firestore.rules`, using the same patterns as the original `glimpsetest` project.

**Nothing in this repository has been compiled or run by the person who wrote it** (no Flutter SDK, Firebase
emulator or network was available). Dart files were only syntax-parsed. Follow section 7 to verify it on your machine.

## 1. What changed from v2 (and why)
| v2 (needed Blaze) | This edition (Spark) |
|---|---|
| 6-digit email OTP, then password | Email/password sign-up, then **Firebase's verification link**. The app blocks email/password accounts until the link is opened (`AppConfig.requireEmailVerification`). Google accounts are already verified. |
| Login with username or email | **Email login only.** Looking up an email from a username needs a server (or a public list of emails). The username is still unique and shown everywhere. |
| Follow/unfollow in a function, stored counters | Client **transaction** writes `users/{me}/following/{x}` and `users/{x}/followers/{me}` together. Follower/following totals are exact `count()` queries, so there is no counter to tamper with or drift. |
| Server-created notifications | Client-created, but the rules only allow a notification **from its sender, about an action that happened in the same write**, and the sender can only overwrite/delete their own. |
| `saveCount` / `viewCount` maintained by triggers | Updated by the client, but the rules accept `+1` only together with the saved document (`counted: true`) or the viewer's one-time view document. Un-saving reverses exactly what was counted. |
| Signed Cloudinary uploads into `glimpse/<kind>/<uid>/` | **Unsigned upload preset** `glimpse` (as before). The app still asks for the per-user folder, but Cloudinary cannot enforce it, so the rules no longer require it. |
| Cloudinary cleanup on delete | **Not possible** without the API secret (which must never ship in the app). Deleted posts/old avatars stay in Cloudinary; remove them from its console if you care. |
| Push notifications sent by a function | **Not sent.** In-app notifications work; the app can still *receive* pushes (e.g. test messages from the Firebase console). |
| Account deletion in a function | Client routine: re-authenticate, un-save (fixing counts), remove follows on both sides, delete posts/collections/profile/username, delete the sign-in account. Every step can be repeated if it stops half-way. |

## 2. Firebase console
1. Create/choose the project, add Android and Web apps, run `flutterfire configure`. (Spark plan is fine.)
2. **Authentication > Sign-in method:** enable **Email/Password** and **Google** (set the support email).
3. **Authentication > Settings > Authorized domains:** add `localhost` and your hosting domain.
4. **Google on Android:** add your debug and release **SHA-1 and SHA-256** fingerprints
   (`cd android && ./gradlew signingReport`), then download the new `google-services.json`.
5. **Authentication > Templates > Email address verification:** optionally customise the sender name/text.
6. **Firestore:** create the database, then deploy rules and indexes (section 4).

## 3. Cloudinary
1. Settings > Upload > **Upload presets > Add upload preset**: name `glimpse`, signing mode **Unsigned**.
   (If you already have it from the original project, keep it.) Leave the preset's own *Folder* empty so the app's
   per-user folder is used.
2. Cloud name `e8tsvraj` is in `lib/core/config/app_config.dart` and in `firestore.rules` (image URL validation).
   Change both if you use another Cloudinary account.

## 4. Deploy rules and indexes (before the first run, and after every change to them)
```
firebase deploy --only firestore:rules,firestore:indexes
```
Do **not** deploy functions (the project no longer has any). Wait until every index shows **Enabled** in the console
(people search and feeds need them).

### Security model in one paragraph
Clients read only what they may see. Private posts are readable only by their owner, and following someone never
changes that. A profile can only be created together with its unique username reservation. Follow relationships exist
only as a mirrored pair created by the follower. Counters can only move by one and only in the same write as the
document that justifies the change. Notifications cannot be forged. **The rules are the only protection** (there is
no trusted server), so a determined user can still do things a server would stop, such as repeatedly re-saving a post
to refresh a notification. Treat it as suitable for a student project / early prototype.

## 5. Seed demo accounts and content (development only)
Seeding uses the Firebase Admin SDK on your machine (works on the free plan); sign-in users are never created from the app.
```
cd tools/seed && npm install
export GOOGLE_APPLICATION_CREDENTIALS=/path/outside/repo/serviceAccountKey.json   # PowerShell: $env:GOOGLE_APPLICATION_CREDENTIALS="C:\path\key.json"
node seed.js            # create / refresh        node seed.js --remove   # delete only the demo data
```
Creates 5 demo accounts (email already verified) with posts (one private each), a Favorites collection with a
cross-save, follows between the demo accounts and notifications. Real accounts are never modified.
Optional: `export CLOUDINARY_URL=cloudinary://KEY:SECRET@CLOUD` re-hosts the sample images in your account.

Demo credentials (password for all: `Glimpse#Demo2026`, override with `DEMO_PASSWORD`). **Log in with the email:**

| Username | Email | Notes |
|---|---|---|
| mia_travels | miatravels@glimpse-demo.test | Travel, Food |
| leo.frames | leoframes@glimpse-demo.test | Photography, Nature |
| ava.interiors | avainteriors@glimpse-demo.test | Interior Design, Art |
| kai_outdoors | kaioutdoors@glimpse-demo.test | Nature |
| theo_hidden | theohidden@glimpse-demo.test | "Appear in search" is OFF |

## 6. Run
```
flutter pub get
flutter run -d chrome --web-port 5000     # keeps your login between runs
flutter run -d <android-device>
```
`cloud_functions` was removed from `pubspec.yaml`, so `flutter pub get` will also drop it from `pubspec.lock`.
Platforms: `android/` and `web/` support. Generate missing folders with
`flutter create . --platforms=android,web --project-name glimpse` (does not touch `lib/`). Requires Flutter 3.27+.
Android: `INTERNET` and `POST_NOTIFICATIONS` are declared in the main manifest.

### iOS (not configured in this zip)
1. `flutter create . --platforms=ios`, open `ios/Runner.xcworkspace`, set a bundle id and signing team.
2. Add `GoogleService-Info.plist` to `ios/Runner`; add its **REVERSED_CLIENT_ID** as a URL scheme in `Info.plist`.
3. Photos: add `NSPhotoLibraryUsageDescription` and `NSCameraUsageDescription`.
4. iOS builds need a Mac with Xcode. **App Store rule 4.8:** apps offering Google sign-in must also offer Sign in with
   Apple. Not implemented here.

## 7. Verify
```
flutter analyze
flutter test
cd tools/rules-test && npm install && npm test   # Firestore rules (local emulator; needs Firebase CLI + Java)
```
**Run the rules tests first.** They were written without being run; a failing test means either a typo in the test or a
real problem in `firestore.rules`, and the rules are the security of this edition.

Manual checklist (use two browsers or a browser + phone):
1. **Register:** display name, username, email > password > "Verify your email" screen. Open the link from the email,
   return, tap "I've verified my email" > interests > Home. A taken username or email sends you back to step 1.
2. **Login** with email. Wrong password gives one generic message. Typing a username in the email box is rejected.
3. **Google:** on login and register. New Google user > Complete your profile > username > interests. Same email as an
   existing password account > password prompt, then Google is linked.
4. **Follow:** open a creator (search, post detail, notification), Follow > button becomes Following; the creator's
   Followers total goes up by one and your Following total goes up; they get one "New follower" notification (tap opens
   your profile). Unfollow asks for confirmation, offers Undo, and removes that notification. Following twice never
   double-counts. You cannot follow yourself.
5. **Home > Following:** only public posts from followed accounts, newest first; pull to refresh; scroll for more.
6. **For You:** unchanged algorithm.
7. **Save:** save another user's public post; the owner keeps ownership; `saveCount` goes up once; un-save reverses it;
   the owner gets one "saved" notification (saving again later refreshes that one notification).
8. **Views:** open another user's public post twice (even after restarting the app): `viewCount` goes up once.
9. **Upload:** photo preview, publish; Cloudinary shows it under `glimpse/posts/<your uid>/` (or `glimpse/posts/` if
   your preset forces a folder; both work). Publishing a post must not fail with PERMISSION_DENIED.
10. **Delete account** (Settings): your posts, collections, follows (both sides) and username disappear; counts on posts
    you had saved go back down; you can register the same username again.

## 8. Known limitations
- Anything a server would have enforced is now enforced only by `firestore.rules` (see the security model).
- Saves made with the previous version of the app have no `counted` flag, so un-saving them does not lower `saveCount`.
- Deleted posts and replaced avatars remain in Cloudinary (no API secret in the app).
- No push *sending*; notification toggles in Settings affect in-app notifications only.
- No username login; no 6-digit email code (Firebase's verification link is used instead).
- The Following feed merges up to 600 followed accounts client-side (30 per Firestore query).
- Follower/following lists are visible to any signed-in user.
- Free-plan Firestore quotas apply (about 50k reads / 20k writes per day). `count()` queries on profiles cost one read
  per 1,000 entries counted.
- Registration/username checks reveal whether a username is taken (after sign-in), as before.
