import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  final _auth = FirebaseAuth.instance;
  Stream<User?> get authState => _auth.authStateChanges();

  Future<UserCredential> register(String email, String pw) =>
      _auth.createUserWithEmailAndPassword(email: email.trim(), password: pw);
  Future<UserCredential> signIn(String email, String pw) =>
      _auth.signInWithEmailAndPassword(email: email.trim(), password: pw);
  Future<void> signOut() => _auth.signOut();
  Future<void> sendReset(String email) => _auth.sendPasswordResetEmail(email: email.trim());

  Future<void> reauthenticate(String pw) async {
    final u = _auth.currentUser!;
    await u.reauthenticateWithCredential(EmailAuthProvider.credential(email: u.email!, password: pw));
  }

  Future<void> deleteCurrentUser() => _auth.currentUser!.delete();
  String? get email => _auth.currentUser?.email;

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
      default:
        return e.message ?? 'Something went wrong. Please try again.';
    }
  }
}
