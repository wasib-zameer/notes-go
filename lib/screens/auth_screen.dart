import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;

import '../data/app_state.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/text.dart';
import '../core/widgets/common.dart';
import '../core/widgets/grain.dart';
import '../core/widgets/icons.dart';
import '../core/widgets/wobbly.dart';

/// Three tilted notes from the design's log-in collage.
class _Collage extends StatelessWidget {
  const _Collage();

  Widget _note(BuildContext context, String text, String icon, Color color, Wob v, double w, double h, double deg) {
    return WobBox(
      variant: v,
      width: w,
      // Min height (not fixed) so bigger system fonts never overflow.
      constraints: BoxConstraints(minHeight: h),
      rotate: deg,
      padding: const EdgeInsets.all(14),
      color: color,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(text, style: T.handAlways(size: 19, color: Ng.ink, height: 1.1)),
        const SizedBox(height: 10),
        NgIcon(icon, size: 26, color: Ng.ink),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        height: 178,
        child: LayoutBuilder(builder: (context, box) {
          final w = box.maxWidth;
          final double s = w / 342 < .8 ? .8 : (w / 342 > 1.2 ? 1.2 : w / 342);
          return Stack(clipBehavior: Clip.none, children: [
            Positioned(
              left: 6 * s,
              top: 26,
              child: _note(context, 'private by default', NgIcons.lock, const Color(0xFFE4EEDA), Wob.a, 150, 112, -6),
            ),
            Positioned(
              left: 118 * s,
              top: 0,
              child: Stack(clipBehavior: Clip.none, children: [
                _note(context, 'publish in one tap', NgIcons.globe, const Color(0xFFFFF3C4), Wob.b, 150, 118, 3),
                const Positioned(top: -9, left: 48, child: Tape(width: 56, height: 18, rotate: -4)),
              ]),
            ),
            Positioned(
              right: 2,
              top: 56,
              child: _note(context, 'works offline too', NgIcons.cloud, const Color(0xFFFBE3D6), Wob.a, 128, 108, -2),
            ),
          ]);
        }),
      ),
    );
  }
}

class _AuthFrame extends StatelessWidget {
  final List<Widget> children;
  const _AuthFrame({required this.children});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Desk(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              // Vertically centred; still scrolls on small screens / with the keyboard up.
              child: LayoutBuilder(
                builder: (context, box) => SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: (box.maxHeight - 56).clamp(0.0, double.infinity)),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: children,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool busy = false;

  Future<void> _google() async {
    setState(() => busy = true);
    try {
      await AppState.I.signInWithGoogle();
    } on FirebaseAuthException catch (e) {
      if (mounted) showToast(context, e.message ?? 'Sign-in failed', bottom: 40);
    } on PlatformException catch (e) {
      // Show the Google error code (e.g. ApiException: 10 = app fingerprint not registered).
      debugPrint('NotesGo sign-in: ${e.code} ${e.message}');
      // Android puts the Google status code at the start of the message, e.g. "10: ".
      final detail = RegExp(r'(\d{1,5})').firstMatch('${e.message}')?.group(1);
      if (mounted) {
        showToast(context, 'Sign-in didn’t finish (${detail ?? e.code}). Try again.',
            bottom: 40, duration: const Duration(seconds: 5));
      }
    } catch (e) {
      if (mounted) showToast(context, 'Sign-in didn’t finish. Try again.', bottom: 40);
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = NgTheme.colors(context);
    return _AuthFrame(children: [
      const _Collage(),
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
        onTap: _google,
      ),
      const SizedBox(height: 18),
      Text('Every note starts private. Nothing is published unless you choose to.',
          textAlign: TextAlign.center, style: T.sans(size: 12, height: 1.5, color: c.pencil)),
    ]);
  }
}

/// After the first Google sign-in: pick a name and a public @username.
class SetupProfileScreen extends StatefulWidget {
  const SetupProfileScreen({super.key});
  @override
  State<SetupProfileScreen> createState() => _SetupProfileScreenState();
}

class _SetupProfileScreenState extends State<SetupProfileScreen> {
  late final TextEditingController name;
  late final TextEditingController user;
  Timer? _check;
  bool? free; // null = unknown
  bool checking = false;
  bool busy = false;
  String? error;

  @override
  void initState() {
    super.initState();
    final u = AppState.I.user;
    name = TextEditingController(text: u?.displayName ?? '');
    user = TextEditingController(text: suggestUsername(u?.displayName ?? '', u?.email ?? ''));
    _schedule(initial: true);
  }

  @override
  void dispose() {
    _check?.cancel();
    name.dispose();
    user.dispose();
    super.dispose();
  }

  void _schedule({bool initial = false}) {
    _check?.cancel();
    final v = user.text.trim().toLowerCase();
    free = null;
    error = null;
    checking = usernameRe.hasMatch(v);
    if (!initial) setState(() {});
    if (!usernameRe.hasMatch(v)) return;
    _check = Timer(const Duration(milliseconds: 450), () async {
      final r = await AppState.I.isUsernameFree(v);
      if (!mounted || user.text.trim().toLowerCase() != v) return;
      setState(() {
        free = r;
        checking = false;
      });
    });
  }

  Future<void> _create() async {
    setState(() {
      busy = true;
      error = null;
    });
    final err = await AppState.I.createProfile(name: name.text, username: user.text);
    if (!mounted) return;
    setState(() {
      busy = false;
      error = err;
      if (err != null && err.contains('taken')) free = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = NgTheme.colors(context);
    final v = user.text.trim().toLowerCase();
    Widget status;
    if (v.isEmpty) {
      status = const SizedBox.shrink();
    } else if (!usernameRe.hasMatch(v)) {
      status = Text('3–20 letters, numbers or _', style: T.sans(size: 12, weight: FontWeight.w500, color: c.danger));
    } else if (checking || free == null) {
      status = Text('Checking @$v…', style: T.sans(size: 12, weight: FontWeight.w500, color: c.pencil));
    } else if (free == true) {
      status = Text('✓ @$v is free',
          style: T.sans(
              size: 12, weight: FontWeight.w500, color: NgTheme.of(context).dark ? const Color(0xFF8FC79A) : Ng.ok));
    } else {
      status = Text('@$v is taken — try another', style: T.sans(size: 12, weight: FontWeight.w500, color: c.danger));
    }
    final canGo = !busy && usernameRe.hasMatch(v) && free != false && name.text.trim().isNotEmpty;

    return _AuthFrame(children: [
      const _Collage(),
      const SizedBox(height: 18),
      const Logo(size: 46),
      const SizedBox(height: 4),
      Text('One last thing — pick the name people will see on the notes you choose to share.',
          style: T.sans(size: 15, height: 1.5, color: c.pencil)),
      const SizedBox(height: 18),
      Container(
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.kraft, width: 1.5))),
        child: Row(children: [
          Container(
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.rust, width: 3))),
            child: Text('Sign up', style: T.sans(size: 16, weight: FontWeight.w700, color: c.ink)),
          ),
          const Spacer(),
          Tap(
            onTap: () => AppState.I.signOut(),
            label: 'Use a different Google account',
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text('Use another account',
                  style: T.sans(size: 13, weight: FontWeight.w500, color: c.rust, decoration: TextDecoration.underline, decorationColor: c.rust)),
            ),
          ),
        ]),
      ),
      const SizedBox(height: 18),
      NgField(
        label: 'Your name',
        controller: name,
        hint: 'e.g. Wasib Zameer',
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 12),
      NgField(
        label: 'Username',
        labelExtra: Text(' · your public address', style: T.sans(size: 13, color: c.pencil)),
        controller: user,
        variant: Wob.a,
        prefix: Text('${AppState.publicHost}/@', style: T.sans(size: 14, color: c.pencil)),
        onChanged: (_) => _schedule(),
      ),
      const SizedBox(height: 5),
      status,
      if (error != null && !(error!.contains('taken'))) ...[
        const SizedBox(height: 8),
        Text(error!, style: T.sans(size: 13, color: c.danger)),
      ],
      const SizedBox(height: 16),
      PrimaryButton(
        label: 'Create my notebook',
        variant: Wob.b,
        height: 54,
        fontSize: 23,
        expand: true,
        busy: busy,
        onTap: canGo ? _create : null,
      ),
      const SizedBox(height: 18),
      Text('Every note starts private. Nothing is published unless you choose to.',
          textAlign: TextAlign.center, style: T.sans(size: 12, height: 1.5, color: c.pencil)),
    ]);
  }
}
