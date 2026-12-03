import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Firebase Auth + Google sign-in. Popup on the web, the Google account
/// picker on phones.
class AuthService {
  AuthService._();
  static final AuthService I = AuthService._();

  FirebaseAuth get _auth => FirebaseAuth.instance;

  User? get currentUser => _auth.currentUser;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  /// Throws [FirebaseAuthException] / PlatformException on failure; returns
  /// quietly when the user cancels the account picker.
  Future<void> signInWithGoogle() async {
    if (kIsWeb) {
      await _auth.signInWithPopup(GoogleAuthProvider());
      return;
    }
    final account = await GoogleSignIn().signIn();
    if (account == null) return; // cancelled
    final ga = await account.authentication;
    final cred = GoogleAuthProvider.credential(idToken: ga.idToken, accessToken: ga.accessToken);
    await _auth.signInWithCredential(cred);
  }

  /// Signs in again with Google (needed before deleting an old session).
  Future<void> reauthenticate() async {
    final u = _auth.currentUser;
    if (u == null) return;
    if (kIsWeb) {
      await u.reauthenticateWithPopup(GoogleAuthProvider());
      return;
    }
    final account = await GoogleSignIn().signIn();
    if (account == null) throw Exception('Cancelled');
    final ga = await account.authentication;
    await u.reauthenticateWithCredential(
        GoogleAuthProvider.credential(idToken: ga.idToken, accessToken: ga.accessToken));
  }

  Future<void> signOut() async {
    if (!kIsWeb) {
      try {
        await GoogleSignIn().signOut();
      } catch (_) {}
    }
    await _auth.signOut();
  }

  /// Deletes the Firebase account [u], re-authenticating once if Firebase
  /// says the sign-in is too old.
  Future<void> deleteUser(User u) async {
    try {
      await u.delete();
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        await reauthenticate();
        await _auth.currentUser?.delete();
      } else {
        rethrow;
      }
    }
  }
}

final authServiceProvider = Provider<AuthService>((ref) => AuthService.I);

/// The signed-in Firebase user (null when signed out).
final authStateProvider = StreamProvider<User?>((ref) => ref.watch(authServiceProvider).authStateChanges());
