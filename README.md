# Glimpse

**Glimpse** is a visual discovery and creator-sharing application built with Flutter. It allows users to discover visual content, share their own creations, follow creators, and organize saved posts into collections.

## Technologies Used

- **Frontend:** Flutter (Dart)
- **Authentication:** Firebase Authentication
- **Database:** Cloud Firestore
- **Notifications:** Firebase Cloud Messaging (receiving only)
- **Image Hosting:** Cloudinary
- **Supported Platforms:** Web and Android

## Features

### Authentication and User Accounts
- Register and log in using email and password, on a single registration page.
- Google Sign-In.
- Email verification.
- Unique usernames (IGN) with live availability checking.
- IGN changes allowed once every 14 days, enforced by Firestore Security Rules.
- User profile management.

### Content Discovery
- Personalized For You feed.
- Discover and search creators and posts.
- Recommendation system based on user activity and interests.
- Public and private posts.

### Social Features
- Follow and unfollow creators.
- View followers and following lists.
- Display follower and following counts.
- In-app follow notifications.
- Following feed displaying public posts from followed creators.
- Block and unblock accounts (kebab menu on a profile, managed in Settings).
- Report posts and accounts with a reason selection.
- Share profiles, posts and collections.

### Collections and Saved Posts
- Save posts from other creators.
- Organize saved posts into collections.
- Maintain ownership of original posts.
- Manage personal collections.

### Content Creation
- Upload images through Cloudinary.
- Create and publish posts.
- After publishing, the app returns to Home and confirms the upload with a "View" shortcut to the new post.
- Manage uploaded content.

## Project Configuration

This edition is designed to run using the **Firebase Spark (free) plan**. It does not use Firebase Cloud Functions.

Some operations are handled directly by the application and protected through Firestore Security Rules. This makes the project suitable for a student project or early prototype, but it has limitations compared with a trusted backend architecture.

## Getting Started

### Prerequisites

Before running the project, install:

- Flutter SDK 3.27 or later.
- Dart SDK compatible with your Flutter installation.
- Android Studio or Visual Studio Code.
- Firebase project.
- Cloudinary account.
- Git.

### Installation

1. Clone the repository:

```bash
git clone YOUR_GITHUB_REPOSITORY_URL
```

2. Navigate to the project directory:

```bash
cd glimpse
```

3. Install dependencies:

```bash
flutter pub get
```

4. Configure Firebase for your application using FlutterFire CLI:

```bash
flutterfire configure
```

5. Run the application in Chrome:

```bash
flutter run -d chrome --web-port 5000
```

To run on an Android device:

```bash
flutter run -d <android-device>
```

## Firebase Setup

Create or select a Firebase project and configure the following:

1. Add Android and Web applications to your Firebase project.
2. Enable **Email/Password** and **Google** authentication.
3. Configure authorized domains, including localhost and your hosting domain.
4. Configure Android SHA-1 and SHA-256 fingerprints for Google Sign-In.
5. Create a Cloud Firestore database.
6. Deploy the Firestore security rules and indexes.

Deploy rules and indexes using:

```bash
firebase deploy --only firestore:rules,firestore:indexes
```

Wait until the required Firestore indexes are enabled before testing the application.

**Security reminder:** Never commit Firebase service account private keys, private credentials, or other server secrets to a public repository.

## Cloudinary Setup

Glimpse uses Cloudinary for image hosting.

To configure Cloudinary:

1. Create or access your Cloudinary account.
2. Create an upload preset named `glimpse`, or update the application configuration to use your own preset.
3. Configure the upload preset according to your application's image-upload requirements.
4. Update the Cloudinary cloud name and upload preset in the appropriate application configuration and Firestore rules.

Example configuration:

```text
CLOUDINARY_CLOUD_NAME=your_cloud_name
CLOUDINARY_UPLOAD_PRESET=your_upload_preset
```

The application uses unsigned uploads. These presets should have appropriate restrictions because unsigned uploads do not provide server-side enforcement of per-user folder ownership.

**Never include your Cloudinary API secret in Flutter application code or a public repository.**

## Demo Data (Development Only)

The project includes an optional development seeding utility for creating sample accounts and content.

The seeding utility uses the Firebase Admin SDK and requires a service account credential stored outside the repository.

For security:
- Do not commit service account JSON files.
- Do not publish demo account passwords.
- Use environment variables for development credentials.
- Avoid using real user accounts when testing seed operations.

Refer to the development seeding scripts in the `tools/seed` directory for implementation details.

### Repairing Existing Data

Accounts created by older versions of the app may be missing fields that newer versions write (display name, lowercase search indexes, settings). The app already falls back gracefully and repairs the signed-in owner automatically, but the `tools/repair` utility fixes every account at once and re-syncs the creator name stored on their posts.

```bash
cd tools/repair
npm install
export GOOGLE_APPLICATION_CREDENTIALS=/path/to/serviceAccountKey.json   # keep OUTSIDE the repo
node repair_profiles.js           # dry run: prints what would change
node repair_profiles.js --apply   # writes the changes
```

The same credential and safety guidance as the seeding utility applies: never commit service account keys.

## Testing and Verification

Run Flutter static analysis:

```bash
flutter analyze
```

Run available Flutter tests:

```bash
flutter test
```

Firestore Security Rules tests can be executed using the local Firebase emulator:

```bash
cd tools/rules-test
npm install
npm test
```

### Recommended Manual Testing

Test the following application features:

1. Email registration and verification.
2. Email login and Google Sign-In.
3. Username uniqueness.
4. User profile completion.
5. Following and unfollowing creators.
6. Follower and following counts.
7. Following feed and public post visibility.
8. Personalized For You feed.
9. Saving and unsaving posts.
10. Image uploads and post publishing (including the success dialog and "View" shortcut).
11. IGN changes: availability check, format validation, and the 14-day cooldown.
12. Reporting a post and an account, blocking and unblocking a user.
13. In-app notifications.
14. Account deletion and related data cleanup.

The original development notes indicate that the project and its security tests still require execution and verification in a properly configured environment. Do not consider the tests passed until they have actually been run.

## Known Limitations

- The application does not use Firebase Cloud Functions.
- Email verification uses Firebase's verification link rather than a six-digit OTP.
- Login currently uses email rather than username.
- Follow relationships and notifications are handled by the client with Firestore Security Rules.
- Push notification sending is not implemented; Firebase Cloud Messaging is configured for receiving.
- Cloudinary cleanup is not automatic when posts or profile images are deleted.
- The Following feed retrieves and merges followed creators' posts on the client, with a limit of 600 followed accounts.
- Follower and following lists are visible to signed-in users.
- Blocking is enforced by Firestore Security Rules for direct profile/post reads, follows and notifications. Feed queries cannot be filtered by block state in Firestore, so blocked content is also filtered by the client.
- Reports are stored write-only in Firestore and reviewed outside the app (Firebase console / Admin SDK); there is no in-app moderation dashboard.
- An IGN change updates the creator name on existing posts with a best-effort sync; a post keeps its old name if that sync is interrupted.
- Firebase Spark plan usage quotas apply.
- Some operations have security limitations because there is no trusted backend.

## Platform Support

| Platform | Status |
|---|---|
| Android | Supported |
| Web | Supported |
| iOS | Not configured in the current project |

iOS requires additional Firebase configuration, Google Sign-In URL scheme setup, photo library and camera permissions, and an Apple Sign-In option if required by App Store guidelines.

## Project Purpose

Glimpse aims to provide a platform where users can discover visual content, connect with creators, share their work, and organize inspiration through collections.

The project focuses on visual discovery, personalized recommendations, social interaction, and an accessible user experience.

---

**Note:** This project is intended for educational and development purposes. Review the security configuration, Firebase rules, and service restrictions before deploying it for production use.