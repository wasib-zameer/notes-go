import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/firebase/auth_service.dart';

/// Signing in and out with Google, and who is signed in right now.
class AuthRepository {
  AuthRepository(this._auth);

  final AuthService _auth;

  User? get currentUser => _auth.currentUser;

  Stream<User?> userChanges() => _auth.authStateChanges();

  /// Throws on failure (FirebaseAuthException / PlatformException); returns
  /// quietly when the account picker is cancelled.
  Future<void> signInWithGoogle() => _auth.signInWithGoogle();

  Future<void> signOut() => _auth.signOut();
}

final authRepositoryProvider = Provider<AuthRepository>((ref) => AuthRepository(ref.watch(authServiceProvider)));

/// The signed-in Firebase user (null when signed out). Loading until
/// Firebase reports the first auth state.
final authStateProvider =
    StreamProvider<User?>((ref) => ref.watch(authRepositoryProvider).userChanges());
