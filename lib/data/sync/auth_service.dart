import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'firebase_bootstrap.dart';

/// Google and email sign-in (PLAN.md 6.8.1). Every failure becomes a short,
/// human message; nothing throws to the UI.
class AuthService {
  AuthService({this.firebaseAuth});
  AuthService.unavailable() : firebaseAuth = null;

  final FirebaseAuth? firebaseAuth;
  bool _googleReady = false;

  bool get available => firebaseAuth != null && FirebaseBootstrap.available;
  User? get user => firebaseAuth?.currentUser;
  String? get uid => user?.uid;
  String? get email => user?.email;
  String? get displayName => user?.displayName;

  Stream<User?> get changes => firebaseAuth?.authStateChanges() ?? const Stream<User?>.empty();

  bool get isGoogleUser => user?.providerData.any((p) => p.providerId == 'google.com') ?? false;
  bool get isEmailUser => user?.providerData.any((p) => p.providerId == 'password') ?? false;

  /// `null` means success; otherwise a short message for the toast.
  Future<String?> signInWithGoogle() async {
    final fb = firebaseAuth;
    if (fb == null) return unavailableMessage;
    try {
      final google = GoogleSignIn.instance;
      if (!_googleReady) {
        await google.initialize();
        _googleReady = true;
      }
      final account = await google.authenticate();
      // v7 separates authentication (ID token) from authorization.
      final idToken = account.authentication.idToken;
      if (idToken == null) return 'Google did not return an ID token. Try again.';
      await fb.signInWithCredential(GoogleAuthProvider.credential(idToken: idToken));
      return null;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      return _googleMessage(e);
    } on FirebaseAuthException catch (e) {
      return _message(e);
    } on Object catch (e) {
      return 'Google sign-in failed ($e).';
    }
  }

  String _googleMessage(GoogleSignInException e) {
    switch (e.code) {
      case GoogleSignInExceptionCode.clientConfigurationError:
        return 'Google sign-in config error (check SHA-1 / OAuth client).';
      case GoogleSignInExceptionCode.providerConfigurationError:
        return 'Google Play Services or provider not configured.';
      case GoogleSignInExceptionCode.uiUnavailable:
        return 'Google sign-in UI is unavailable right now.';
      case GoogleSignInExceptionCode.interrupted:
        return 'Google sign-in was interrupted. Try again.';
      case GoogleSignInExceptionCode.userMismatch:
        return 'Selected Google account does not match. Try again.';
      case GoogleSignInExceptionCode.canceled:
        return 'Google sign-in canceled.';
      case GoogleSignInExceptionCode.unknownError:
        final desc = e.description;
        return (desc != null && desc.isNotEmpty)
            ? 'Google sign-in failed: $desc'
            : 'Google sign-in failed (${e.code.name}).';
    }
  }

  Future<String?> signInWithEmail(String address, String password) async {
    final fb = firebaseAuth;
    if (fb == null) return unavailableMessage;
    try {
      await fb.signInWithEmailAndPassword(email: address.trim(), password: password);
      return null;
    } on FirebaseAuthException catch (e) {
      return _message(e);
    } on Object {
      return 'Sign-in failed. Check your connection.';
    }
  }

  Future<String?> createWithEmail(String address, String password) async {
    final fb = firebaseAuth;
    if (fb == null) return unavailableMessage;
    try {
      await fb.createUserWithEmailAndPassword(email: address.trim(), password: password);
      return null;
    } on FirebaseAuthException catch (e) {
      return _message(e);
    } on Object {
      return 'Could not create the account. Check your connection.';
    }
  }

  Future<String?> sendPasswordReset(String address) async {
    final fb = firebaseAuth;
    if (fb == null) return unavailableMessage;
    try {
      await fb.sendPasswordResetEmail(email: address.trim());
      return null;
    } on FirebaseAuthException catch (e) {
      return _message(e);
    } on Object {
      return 'Could not send the reset email.';
    }
  }

  Future<void> signOut() async {
    try {
      await GoogleSignIn.instance.signOut();
    } on Object {
      // Google sign-out is best effort.
    }
    await firebaseAuth?.signOut();
  }

  static const String unavailableMessage = "Cloud sync isn't set up in this build.";

  String _message(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'That email address looks wrong.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email or password is incorrect.';
      case 'email-already-in-use':
        return 'An account with that email already exists.';
      case 'weak-password':
        return 'Choose a password with at least 6 characters.';
      case 'too-many-requests':
        return 'Too many attempts. Try again later.';
      case 'network-request-failed':
        return 'No connection. Try again when online.';
      case 'operation-not-allowed':
        return 'That sign-in method is not enabled.';
      default:
        return 'Sign-in failed. Try again.';
    }
  }
}
