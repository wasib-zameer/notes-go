import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../../../../core/widgets/wobbly.dart';
import '../viewmodels/login_viewmodel.dart';
import '../widgets/auth_frame.dart';

/// Log in: the collage and "Continue with Google".
class LoginView extends ConsumerWidget {
  const LoginView({super.key});

  Future<void> _google(BuildContext context, WidgetRef ref) async {
    final failure = await ref.read(loginViewModelProvider.notifier).signInWithGoogle();
    if (failure != null && context.mounted) {
      showToast(context, failure.message, bottom: 40, duration: failure.duration);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NgTheme.colors(context);
    final busy = ref.watch(loginViewModelProvider.select((s) => s.busy));
    return AuthFrame(children: [
      const AuthCollage(),
      const SizedBox(height: 18),
      const Logo(size: 46),
      const SizedBox(height: 4),
      Text('A notebook for your private thoughts — and a small stage for the ones you want to share.',
          style: T.sans(size: 15, height: 1.5, color: c.pencil)),
      const SizedBox(height: 26),
      PrimaryButton(
        label: 'Continue with Google',
        variant: Wob.b,
        height: 54,
        fontSize: 23,
        expand: true,
        busy: busy,
        onTap: () => _google(context, ref),
      ),
      const SizedBox(height: 18),
      Text('Every note starts private. Nothing is published unless you choose to.',
          textAlign: TextAlign.center, style: T.sans(size: 12, height: 1.5, color: c.pencil)),
    ]);
  }
}
