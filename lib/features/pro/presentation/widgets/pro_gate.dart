import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/shell/shell_view.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/wobbly.dart';
import '../../pro_provider.dart';
import '../views/pro_view.dart';

/// Opens NotesGo Pro if needed. Returns true when the user is (now) Pro.
Future<bool> requirePro(BuildContext context, {String? feature}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  if (container.read(proProvider)) return true;
  await Navigator.of(context).push(instantRoute<void>(ProView(feature: feature)));
  return container.read(proProvider);
}

/// Small "PRO" tag shown next to locked options.
class ProTag extends StatelessWidget {
  final bool small;
  const ProTag({super.key, this.small = true});
  @override
  Widget build(BuildContext context) {
    return WobBox(
      variant: Wob.b,
      padding: EdgeInsets.symmetric(horizontal: small ? 5 : 8, vertical: small ? 1 : 2),
      color: Ng.rust,
      borderWidth: 0,
      child: Text('PRO',
          style: T.sans(size: small ? 9 : 11, weight: FontWeight.w700, color: Ng.note, letterSpacing: .8)),
    );
  }
}
