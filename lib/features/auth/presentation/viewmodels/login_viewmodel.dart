import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/auth_repository.dart';

class LoginState {
  /// "Continue with Google" is waiting for the account picker / Firebase.
  final bool busy;
  const LoginState({this.busy = false});
}

/// Why sign-in didn't finish: the toast text and how long it stays.
class SignInFailure {
  final String message;
  final Duration? duration;
  const SignInFailure(this.message, {this.duration});
}

class LoginViewModel extends Notifier<LoginState> {
  @override
  LoginState build() => const LoginState();

  /// Google sign-in. Returns what to tell the user when it fails, null when
  /// it worked (or the picker was cancelled).
  Future<SignInFailure?> signInWithGoogle() async {
    state = const LoginState(busy: true);
    SignInFailure? failure;
    try {
      await ref.read(authRepositoryProvider).signInWithGoogle();
    } on FirebaseAuthException catch (e) {
      failure = SignInFailure(e.message ?? 'Sign-in failed');
    } on PlatformException catch (e) {
      // Show the Google error code (e.g. ApiException: 10 = app fingerprint not registered).
      debugPrint('NotesGo sign-in: ${e.code} ${e.message}');
      // Android puts the Google status code at the start of the message, e.g. "10: ".
      final detail = RegExp(r'(\d{1,5})').firstMatch('${e.message}')?.group(1);
      failure = SignInFailure('Sign-in didn’t finish (${detail ?? e.code}). Try again.',
          duration: const Duration(seconds: 5));
    } catch (e) {
      failure = const SignInFailure('Sign-in didn’t finish. Try again.');
    }
    if (ref.mounted) state = const LoginState();
    return failure;
  }
}

final loginViewModelProvider = NotifierProvider.autoDispose<LoginViewModel, LoginState>(LoginViewModel.new);
