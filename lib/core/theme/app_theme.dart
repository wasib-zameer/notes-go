import 'package:flutter/material.dart';

import 'app_colors.dart';

export 'app_colors.dart';
export 'app_text_styles.dart';

/// Theme data handed down the tree: palette + "Look & feel" switches.
class NgTheme extends InheritedWidget {
  final NgPalette c;
  final bool dark;
  final bool grain;
  final bool handTitles;

  /// Title font: hand (Patrick Hand) | serif | sans.
  final String titleFont;

  /// Note card style: scrapbook | tidy | bold.
  final String cardStyle;

  const NgTheme({
    super.key,
    required this.c,
    required this.dark,
    required this.grain,
    required this.handTitles,
    String? titleFont,
    this.cardStyle = 'scrapbook',
    required super.child,
  }) : titleFont = titleFont ?? (handTitles ? 'hand' : 'sans');

  static NgTheme of(BuildContext context) {
    final t = context.dependOnInheritedWidgetOfExactType<NgTheme>();
    assert(t != null, 'NgTheme missing');
    return t!;
  }

  static NgPalette colors(BuildContext context) => of(context).c;

  @override
  bool updateShouldNotify(NgTheme old) =>
      old.c != c ||
      old.grain != grain ||
      old.handTitles != handTitles ||
      old.dark != dark ||
      old.titleFont != titleFont ||
      old.cardStyle != cardStyle;
}
