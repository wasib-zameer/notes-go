import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../data/models/page_look.dart';

/// Dresses a public page in its writer's chosen look (NotesGo Pro).
/// The default look leaves the reader's own app theme alone.
class PageLookTheme extends StatelessWidget {
  final PageLook? look;
  final Widget child;
  const PageLookTheme({super.key, required this.look, required this.child});

  @override
  Widget build(BuildContext context) {
    final l = look;
    if (l == null || (l.desk == 'paper' && l.font == 'hand')) return child;
    final base = NgTheme.of(context);
    return NgTheme(
      c: l.desk == 'paper' ? base.c : NgPalette.forDesk(l.desk),
      dark: l.desk == 'paper' ? base.dark : l.desk == 'midnight',
      grain: base.grain,
      handTitles: l.font == 'hand',
      titleFont: l.font,
      cardStyle: base.cardStyle,
      child: child,
    );
  }
}
