import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../core/utils/username_rules.dart';
import '../core/utils/validators.dart';
import '../models/app_user.dart';
import '../repositories/collection_repository.dart';
import '../repositories/user_repository.dart';
import '../services/auth_service.dart';
import '../services/messaging_service.dart';

enum GoogleOutcome { signedIn, cancelled, needsLink, error }

class GoogleResult {
  const GoogleResult(this.outcome, {this.message, this.email});
  final GoogleOutcome outcome;
  final String? message, email;
}

/// Outcome of creating an account. [fixDetails] means the username or email must be changed.
class RegisterResult {
  const RegisterResult.ok()
      : error = null,
        fixDetails = false;
  const RegisterResult.failed(this.error, {this.fixDetails = false});
  final String? error;
  final bool fixDetails;
  bool get ok => error == null;
}

class AuthProvider extends ChangeNotifier {
  AuthProvider(this._auth, this._users, this._messaging, this._collections) {
    _authSub = _auth.authState.listen(_onAuth);
  }

  final AuthService _auth;
  final UserRepository _users;
  final MessagingService _messaging;
  final CollectionRepository _collections;
  StreamSubscription<User?>? _authSub;
  StreamSubscription<AppUser?>? _profileSub;
  AuthCredential? _pendingCredential; // Google credential waiting to be linked to an existing account
  final Set<String> _repairedProfiles = {}; // one repair attempt per account and session

  User? firebaseUser;
  AppUser? profile;
  bool initialised = false, profileChecked = false, profileError = false, busy = false;

  String? get email => _auth.email;
  bool get usesGoogleOnly => _auth.usesGoogleOnly;
  bool get needsEmailVerification => firebaseUser != null && _auth.needsEmailVerification;
  AppUser? get readyUser =>
      (firebaseUser != null && profile != null && profile!.onboarded) ? profile : null;

  void _onAuth(User? u) {
    _profileSub?.cancel();
    firebaseUser = u;
    profile = null;
    profileChecked = false;
    profileError = false;
    initialised = true;
    if (u != null) {
      _watchProfile(u.uid);
    }
    notifyListeners();
  }

  void _watchProfile(String uid) {
    _profileSub?.cancel();
    _profileSub = _users.watchUser(uid).listen((p) {
      profile = p;
      profileChecked = true;
      profileError = false;
      if (p != null && p.onboarded) {
        _messaging.init(p.uid);
        // Existing accounts created by older versions may miss fields that newer
        // ones always write. Repair them once, from the owner's own client.
        if (p.needsRepair && _repairedProfiles.add(p.uid)) {
          _users.repairProfile(p).catchError((_) {});
        }
      }
      notifyListeners();
    }, onError: (_) {
      profileChecked = true;
      profileError = true;
      notifyListeners();
    });
  }

  /// Re-subscribes to the profile (used by the "Try again" button).
  void retryProfile() {
    final u = firebaseUser;
    if (u == null) return;
    profileChecked = false;
    profileError = false;
    notifyListeners();
    _watchProfile(u.uid);
  }

  String _fail(Object e, String fallback) {
    if (e is FirebaseAuthException) return AuthService.message(e);
    return fallback;
  }

  // ---------------------------------------------------------------- Login

  /// Email + password. Returns an error message, or null on success.
  Future<String?> signIn(String email, String password) async {
    try {
      await _auth.signIn(email.trim(), password);
      return null;
    } catch (e) {
      return _fail(e, 'Could not sign in. Please try again.');
    }
  }

  Future<GoogleResult> signInWithGoogle() async {
    try {
      await _auth.signInWithGoogle();
      return const GoogleResult(GoogleOutcome.signedIn);
    } on FirebaseAuthException catch (e) {
      if (AuthService.isCancelled(e)) return const GoogleResult(GoogleOutcome.cancelled);
      if (e.code == 'account-exists-with-different-credential' && e.credential != null) {
        _pendingCredential = e.credential;
        return GoogleResult(GoogleOutcome.needsLink, email: e.email);
      }
      return GoogleResult(GoogleOutcome.error, message: AuthService.message(e));
    } catch (_) {
      return const GoogleResult(GoogleOutcome.error, message: 'Google sign-in failed. Please try again.');
    }
  }

  bool get hasPendingGoogleLink => _pendingCredential != null;

  /// Existing email/password account + Google with the same email: verify the password, then link Google.
  Future<String?> linkPendingGoogle({required String email, required String password}) async {
    final cred = _pendingCredential;
    if (cred == null) return 'Nothing to link. Please try Google sign-in again.';
    try {
      await _auth.signIn(email, password);
      await _auth.linkCredential(cred);
      _pendingCredential = null;
      return null;
    } catch (e) {
      return _fail(e, 'Could not link your Google account.');
    }
  }

  void cancelPendingGoogleLink() => _pendingCredential = null;

  // --------------------------------------------------------- Registration

  /// Creates the Firebase account, then the profile (which reserves the unique username in one transaction).
  /// If the username turns out to be taken, the half-created account is removed again.
  Future<RegisterResult> register({
    required String displayName,
    required String username,
    required String email,
    required String password,
  }) async {
    // Validate before creating the Firebase account, so an invalid IGN never leaves a half-made account.
    final invalid = Validators.username(normalizeUsernameInput(username));
    if (invalid != null) return RegisterResult.failed(invalid, fixDetails: true);
    busy = true;
    notifyListeners();
    try {
      final cred = await _auth.register(email, password);
      try {
        await _users.createProfile(uid: cred.user!.uid, username: username.trim(), displayName: displayName.trim());
      } on UsernameTakenException {
        await _auth.deleteCurrentUser();
        return const RegisterResult.failed('That username is already taken. Please choose another.', fixDetails: true);
      } catch (_) {
        await _auth.deleteCurrentUser().catchError((_) {});
        return const RegisterResult.failed('Could not create your profile. Check your connection and try again.');
      }
      try {
        await _auth.sendVerificationEmail();
      } catch (_) {/* the verification screen has a "Resend" button */}
      return const RegisterResult.ok();
    } on FirebaseAuthException catch (e) {
      return RegisterResult.failed(AuthService.message(e), fixDetails: e.code == 'email-already-in-use' || e.code == 'invalid-email');
    } catch (_) {
      return const RegisterResult.failed('Could not create your account. Please try again.');
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// First-time Google users choose a unique username; the profile is created in a single transaction.
  Future<String?> completeProfile({required String username, required String displayName}) async {
    final uid = firebaseUser?.uid;
    if (uid == null) return 'Please sign in again.';
    try {
      await _users.createProfile(uid: uid, username: username.trim(), displayName: displayName.trim());
      return null;
    } on UsernameTakenException {
      return 'That username is already taken. Please choose another.';
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        // The profile may already exist (e.g. a second tap): reload it instead of showing an error.
        retryProfile();
        return null;
      }
      return 'Could not save your profile. Check your connection and try again.';
    } catch (_) {
      return 'Could not save your profile. Please try again.';
    }
  }

  Future<bool> isUsernameAvailable(String username) => _users.isUsernameAvailable(username);

  /// Changes the IGN. The format, availability and the 14-day cooldown are validated before writing.
  /// Returns an error message, or null on success (the profile stream then updates automatically).
  Future<String?> changeUsername(String rawUsername) async {
    final me = profile;
    if (me == null) return 'Please sign in again.';
    final next = normalizeUsernameInput(rawUsername);
    final invalid = Validators.username(next);
    if (invalid != null) return invalid;
    if (next.toLowerCase() == me.username.toLowerCase()) return null; // nothing to change
    if (!canChangeUsername(me.usernameChangedAt)) {
      return 'You can change your username again in '
          '${formatUsernameCooldown(usernameChangeRemaining(me.usernameChangedAt))}.';
    }
    try {
      await _users.changeUsername(uid: me.uid, newUsername: next);
      return null;
    } on UsernameTakenException {
      return 'That username is already taken. Please choose another.';
    } on UsernameCooldownException catch (e) {
      return 'You can change your username again in ${formatUsernameCooldown(e.remaining)}.';
    } on UsernameUnchangedException {
      return null;
    } on ArgumentError catch (e) {
      return e.message?.toString() ?? 'That username is not valid.';
    } catch (_) {
      return 'Could not change your username. Check your connection and try again.';
    }
  }

  // ------------------------------------------------------ Email verification

  Future<String?> resendVerificationEmail() async {
    try {
      await _auth.sendVerificationEmail();
      return null;
    } on FirebaseAuthException catch (e) {
      return AuthService.message(e);
    } catch (_) {
      return 'Could not send the email. Please try again.';
    }
  }

  /// Re-checks with Firebase whether the user has opened the verification link. Returns true when verified.
  Future<bool> refreshVerification() async {
    try {
      final u = await _auth.reloadUser();
      firebaseUser = u;
      notifyListeners();
      return !_auth.needsEmailVerification;
    } catch (_) {
      return false;
    }
  }

  // ------------------------------------------------------------------ Misc

  Future<String?> resetPassword(String email) async {
    try {
      await _auth.sendReset(email);
      return null;
    } on FirebaseAuthException catch (e) {
      return AuthService.message(e);
    } catch (_) {
      return 'Could not send the reset email.';
    }
  }

  Future<void> signOut() async {
    await _messaging.clear(firebaseUser?.uid);
    await _auth.signOut();
  }

  Future<String?> saveInterests(List<String> interests) => _run(() => _users.setInterests(profile!.uid, interests));

  Future<String?> updateProfile({
    required String displayName,
    required String bio,
    String? photoUrl,
    String? photoPublicId,
  }) =>
      _run(() => _users.updateProfile(profile!.uid,
          displayName: displayName, bio: bio, photoUrl: photoUrl, photoPublicId: photoPublicId));

  Future<String?> updateSettings(Map<String, Object?> changes) =>
      _run(() => _users.updateSettings(profile!.uid, changes));

  Future<String?> _run(Future<void> Function() f) async {
    try {
      await f();
      return null;
    } catch (_) {
      return 'Could not save your changes. Check your connection and try again.';
    }
  }

  /// Re-verifies the user (password, or Google for Google-only accounts), deletes their data from Firestore,
  /// then deletes the sign-in account. Every step can be repeated, so a failed attempt can simply be retried.
  Future<String?> deleteAccount({String? password}) async {
    busy = true;
    notifyListeners();
    try {
      if (_auth.usesGoogleOnly) {
        await _auth.reauthenticateWithGoogle();
      } else {
        await _auth.reauthenticate(password ?? '');
      }
      final uid = firebaseUser!.uid;
      await _collections.removeAllSaves(uid);
      await _users.deleteAllData(uid);
      await _messaging.clear(uid);
      await _auth.deleteCurrentUser();
      return null;
    } catch (e) {
      return _fail(e, 'Could not delete the account. Please try again.');
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _profileSub?.cancel();
    super.dispose();
  }
}
