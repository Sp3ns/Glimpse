import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../models/app_user.dart';
import '../repositories/user_repository.dart';
import '../services/auth_service.dart';
import '../services/messaging_service.dart';

class AuthProvider extends ChangeNotifier {
  AuthProvider(this._auth, this._users, this._messaging) {
    _authSub = _auth.authState.listen(_onAuth);
  }

  final AuthService _auth;
  final UserRepository _users;
  final MessagingService _messaging;
  StreamSubscription<User?>? _authSub;
  StreamSubscription<AppUser?>? _profileSub;

  User? firebaseUser;
  AppUser? profile;
  bool initialised = false, profileChecked = false, busy = false;

  String? get email => _auth.email;
  AppUser? get readyUser =>
      (firebaseUser != null && profile != null && profile!.onboarded) ? profile : null;

  void _onAuth(User? u) {
    _profileSub?.cancel();
    firebaseUser = u;
    profile = null;
    profileChecked = false;
    initialised = true;
    if (u != null) {
      _profileSub = _users.watchUser(u.uid).listen((p) {
        profile = p;
        profileChecked = true;
        if (p != null && p.onboarded) _messaging.init(p.uid);
        notifyListeners();
      }, onError: (_) {
        profileChecked = true;
        notifyListeners();
      });
    }
    notifyListeners();
  }

  /// All actions return an error message, or null on success.
  Future<String?> signIn(String email, String password) async {
    try {
      await _auth.signIn(email, password);
      return null;
    } on FirebaseAuthException catch (e) {
      return AuthService.message(e);
    } catch (_) {
      return 'Could not sign in. Please try again.';
    }
  }

  Future<String?> register({
    required String email,
    required String password,
    required String username,
    required String displayName,
  }) async {
    busy = true;
    notifyListeners();
    try {
      final cred = await _auth.register(email, password);
      try {
        await _users.createProfile(uid: cred.user!.uid, username: username.trim(), displayName: displayName);
      } on UsernameTakenException {
        await cred.user!.delete();
        return 'That username is already taken. Please choose another.';
      } catch (_) {
        await cred.user!.delete();
        return 'Could not create your profile. Check your connection and try again.';
      }
      return null;
    } on FirebaseAuthException catch (e) {
      return AuthService.message(e);
    } catch (_) {
      return 'Could not create your account. Please try again.';
    } finally {
      busy = false;
      notifyListeners();
    }
  }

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

  Future<String?> updateProfile({required String displayName, required String bio, String? photoUrl}) =>
      _run(() => _users.updateProfile(profile!.uid, displayName: displayName, bio: bio, photoUrl: photoUrl));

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

  Future<String?> deleteAccount(String password) async {
    busy = true;
    notifyListeners();
    try {
      await _auth.reauthenticate(password); // verify before deleting anything
      final uid = firebaseUser!.uid;
      await _users.deleteAllData(uid);
      await _messaging.clear(uid);
      await _auth.deleteCurrentUser();
      return null;
    } on FirebaseAuthException catch (e) {
      return AuthService.message(e);
    } catch (_) {
      return 'Could not delete the account. Please try again.';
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
