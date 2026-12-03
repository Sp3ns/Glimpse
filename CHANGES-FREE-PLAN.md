# Changes from glimpse-v2 to the free-plan edition

Removed: `functions/` (all Cloud Functions), `lib/services/functions_service.dart`, the `cloud_functions` dependency,
the `functions` block in `firebase.json`, the "Push notifications" toggle in Settings.

Added: `lib/screens/auth/verify_email_screen.dart`.

Rewritten: `firestore.rules`, `lib/providers/auth_provider.dart`, `lib/repositories/follow_repository.dart`,
`lib/screens/auth/register_screen.dart` (3 steps -> 2 steps), `tools/rules-test/rules.test.js`, `README.md`.

Edited: `app.dart`, `core/config/app_config.dart`, `models/app_user.dart` (no stored counters),
`providers/upload_provider.dart`, `repositories/{collection,notification,post,user}_repository.dart`,
`screens/auth/{auth_gate,complete_profile_screen,login_screen}.dart`,
`screens/profile/{edit_profile,profile}_screen.dart`, `screens/settings/settings_screen.dart`,
`services/{auth,cloudinary}_service.dart`, `widgets/follow_button.dart`, `pubspec.yaml`, `tools/seed/seed.js`, `.gitignore`.

Unchanged: Home (For You / Following), feeds, search, discover, collections UI, notifications UI and router,
Google sign-in button and linking dialog, Android manifest (INTERNET permission fix), indexes, tests under `test/`.
