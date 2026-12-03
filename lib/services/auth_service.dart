import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

class AuthService {
  final _auth = FirebaseAuth.instance;
  Stream<User?> get authState => _auth.authStateChanges();

  Future<UserCredential> signIn(String email, String pw) =>
      _auth.signInWithEmailAndPassword(email: email.trim(), password: pw);

  Future<UserCredential> register(String email, String pw) =>
      _auth.createUserWithEmailAndPassword(email: email.trim(), password: pw);

  /// Sends Firebase's verification link to the signed-in user's email address.
  Future<void> sendVerificationEmail() => _auth.currentUser!.sendEmailVerification();

  /// Re-reads the account from Firebase so `emailVerified` is current. Returns the refreshed user.
  Future<User?> reloadUser() async {
    await _auth.currentUser?.reload();
    return _auth.currentUser;
  }

  Future<void> deleteCurrentUser() => _auth.currentUser!.delete();

  /// True for accounts that must confirm their address: email/password accounts that are not yet verified.
  bool get needsEmailVerification {
    final u = _auth.currentUser;
    if (u == null || u.emailVerified) return false;
    return u.providerData.any((p) => p.providerId == 'password');
  }

  /// Google through Firebase Authentication: popup on Web, native provider flow on Android/iOS.
  Future<UserCredential> signInWithGoogle() {
    final provider = GoogleAuthProvider()..addScope('email');
    return kIsWeb ? _auth.signInWithPopup(provider) : _auth.signInWithProvider(provider);
  }

  /// Links a pending credential (e.g. Google) to the currently signed-in account.
  Future<UserCredential> linkCredential(AuthCredential credential) => _auth.currentUser!.linkWithCredential(credential);

  Future<void> signOut() => _auth.signOut();
  Future<void> sendReset(String email) => _auth.sendPasswordResetEmail(email: email.trim());

  User? get currentUser => _auth.currentUser;
  String? get email => _auth.currentUser?.email;

  /// True when the account can be re-verified with Google instead of a password.
  bool get usesGoogleOnly {
    final p = _auth.currentUser?.providerData.map((e) => e.providerId).toSet() ?? <String>{};
    return p.contains('google.com') && !p.contains('password');
  }

  Future<void> reauthenticate(String pw) async {
    final u = _auth.currentUser!;
    await u.reauthenticateWithCredential(EmailAuthProvider.credential(email: u.email!, password: pw));
  }

  Future<void> reauthenticateWithGoogle() {
    final provider = GoogleAuthProvider();
    final u = _auth.currentUser!;
    return kIsWeb ? u.reauthenticateWithPopup(provider) : u.reauthenticateWithProvider(provider);
  }

  static bool isCancelled(FirebaseAuthException e) => const {
        'popup-closed-by-user',
        'cancelled-popup-request',
        'web-context-canceled',
        'canceled',
        'user-cancelled',
      }.contains(e.code);

  static String message(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'That email address looks invalid.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Incorrect email or password.';
      case 'email-already-in-use':
        return 'An account already exists for this email.';
      case 'weak-password':
        return 'Choose a stronger password.';
      case 'network-request-failed':
        return 'No internet connection. Please try again.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'requires-recent-login':
        return 'Please sign in again to continue.';
      case 'account-exists-with-different-credential':
        return 'An account already exists with this email. Sign in with your password to link Google.';
      case 'credential-already-in-use':
        return 'That Google account is already linked to another Glimpse account.';
      case 'popup-blocked':
        return 'Your browser blocked the sign-in window. Allow pop-ups for this site and try again.';
      case 'operation-not-allowed':
        return 'This sign-in method is not enabled yet. Enable it in the Firebase console.';
      default:
        return e.message ?? 'Something went wrong. Please try again.';
    }
  }
}
