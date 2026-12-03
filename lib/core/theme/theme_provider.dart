import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/pro/pro_provider.dart';
import '../../features/settings/presentation/viewmodels/settings_viewmodel.dart';
import 'app_colors.dart';

/// The look actually in use: settings with the Pro-only choices falling
/// back to the free ones while Pro is off.
class AppThemeData {
  final NgPalette palette;
  final bool dark;
  final bool grain;

  /// hand | sans | serif (Serif is Pro).
  final String titleFont;

  /// scrapbook | tidy | bold (Bold is Pro).
  final String cardStyle;

  const AppThemeData({
    required this.palette,
    required this.dark,
    required this.grain,
    required this.titleFont,
    required this.cardStyle,
  });

  bool get handTitles => titleFont == 'hand';

  @override
  bool operator ==(Object other) =>
      other is AppThemeData &&
      other.palette == palette &&
      other.dark == dark &&
      other.grain == grain &&
      other.titleFont == titleFont &&
      other.cardStyle == cardStyle;

  @override
  int get hashCode => Object.hash(palette, dark, grain, titleFont, cardStyle);
}

/// Light and dark are free; the Kraft, Sage and Blush desks, Serif titles
/// and Bold cards are Pro.
final themeProvider = Provider<AppThemeData>((ref) {
  final s = ref.watch(settingsViewModelProvider);
  final pro = ref.watch(proProvider);

  // Desk palette in use (Pro desks fall back to Paper).
  final NgPalette palette;
  if (s.dark) {
    palette = NgPalette.dark;
  } else if (s.desk == 'paper' || !pro) {
    palette = NgPalette.light;
  } else {
    palette = NgPalette.forDesk(s.desk);
  }

  // Title font in use (Serif is Pro).
  final f = s.titleFont;
  final titleFont = f == 'serif' && !pro ? 'hand' : (f == 'sans' || f == 'serif' ? f : 'hand');

  // Note card style in use (Bold is Pro).
  final c = s.cardStyle;
  final cardStyle = c == 'bold' && !pro ? 'scrapbook' : (c == 'tidy' || c == 'bold' ? c : 'scrapbook');

  return AppThemeData(palette: palette, dark: s.dark, grain: s.grain, titleFont: titleFont, cardStyle: cardStyle);
});
