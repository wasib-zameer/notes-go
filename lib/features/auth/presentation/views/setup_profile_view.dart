import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/text.dart';
import '../../../../core/widgets/common.dart';
import '../../../../core/widgets/wobbly.dart';
import '../../../publishing/data/public_links.dart';
import '../viewmodels/setup_profile_viewmodel.dart';
import '../widgets/auth_frame.dart';

/// After the first Google sign-in: pick a name and a public @username.
class SetupProfileView extends ConsumerStatefulWidget {
  const SetupProfileView({super.key});
  @override
  ConsumerState<SetupProfileView> createState() => _SetupProfileViewState();
}

class _SetupProfileViewState extends ConsumerState<SetupProfileView> {
  late final TextEditingController name;
  late final TextEditingController user;

  @override
  void initState() {
    super.initState();
    final s = ref.read(setupProfileViewModelProvider);
    name = TextEditingController(text: s.name);
    user = TextEditingController(text: s.username);
  }

  @override
  void dispose() {
    name.dispose();
    user.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = NgTheme.colors(context);
    final s = ref.watch(setupProfileViewModelProvider);
    final vm = ref.read(setupProfileViewModelProvider.notifier);
    final v = s.handle;
    Widget status;
    if (v.isEmpty) {
      status = const SizedBox.shrink();
    } else if (!usernameRe.hasMatch(v)) {
      status = Text('3–20 letters, numbers or _', style: T.sans(size: 12, weight: FontWeight.w500, color: c.danger));
    } else if (s.checking || s.free == null) {
      status = Text('Checking @$v…', style: T.sans(size: 12, weight: FontWeight.w500, color: c.pencil));
    } else if (s.free == true) {
      status = Text('✓ @$v is free',
          style: T.sans(
              size: 12, weight: FontWeight.w500, color: NgTheme.of(context).dark ? const Color(0xFF8FC79A) : Ng.ok));
    } else {
      status = Text('@$v is taken — try another', style: T.sans(size: 12, weight: FontWeight.w500, color: c.danger));
    }
    final error = s.error;

    return AuthFrame(children: [
      const AuthCollage(),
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
            onTap: () => vm.signOut(),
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
        onChanged: vm.setName,
      ),
      const SizedBox(height: 12),
      NgField(
        label: 'Username',
        labelExtra: Text(' · your public address', style: T.sans(size: 13, color: c.pencil)),
        controller: user,
        variant: Wob.a,
        prefix: Text('${PublicLinks.host}/@', style: T.sans(size: 14, color: c.pencil)),
        onChanged: vm.setUsername,
      ),
      const SizedBox(height: 5),
      status,
      if (error != null && !error.contains('taken')) ...[
        const SizedBox(height: 8),
        Text(error, style: T.sans(size: 13, color: c.danger)),
      ],
      const SizedBox(height: 16),
      PrimaryButton(
        label: 'Create my notebook',
        variant: Wob.b,
        height: 54,
        fontSize: 23,
        expand: true,
        busy: s.busy,
        onTap: s.canCreate ? vm.create : null,
      ),
      const SizedBox(height: 18),
      Text('Every note starts private. Nothing is published unless you choose to.',
          textAlign: TextAlign.center, style: T.sans(size: 12, height: 1.5, color: c.pencil)),
    ]);
  }
}
