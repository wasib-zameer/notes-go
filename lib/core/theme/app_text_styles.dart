import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_theme.dart';

/// Text style helpers. Patrick Hand for titles, DM Sans for everything you read or tap.
class T {
  T._();

  static TextStyle sans({
    double size = 15,
    FontWeight weight = FontWeight.w400,
    Color? color,
    double? height,
    double? letterSpacing,
    FontStyle? style,
    TextDecoration? decoration,
    Color? decorationColor,
  }) =>
      GoogleFonts.dmSans(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
        fontStyle: style,
        decoration: decoration,
        decorationColor: decorationColor,
      );

  static TextStyle mono({double size = 13, Color? color, double? height}) =>
      GoogleFonts.dmMono(fontSize: size, color: color, height: height);

  /// Handwritten display style. Falls back to plain sans when the user turns
  /// "Handwritten titles" off.
  static TextStyle hand(BuildContext context, {double size = 20, Color? color, double? height}) {
    final font = NgTheme.of(context).titleFont;
    if (font == 'hand') {
      return GoogleFonts.patrickHand(fontSize: size, color: color, height: height, fontWeight: FontWeight.w400);
    }
    if (font == 'serif') {
      return GoogleFonts.lora(fontSize: size * .84, color: color, height: height, fontWeight: FontWeight.w600);
    }
    return GoogleFonts.dmSans(
      fontSize: size * 0.86,
      color: color,
      height: height,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.2,
    );
  }

  /// Patrick Hand regardless of the setting (logo, playful glyphs).
  static TextStyle handAlways({double size = 20, Color? color, double? height}) =>
      GoogleFonts.patrickHand(fontSize: size, color: color, height: height);

  /// 11px uppercase label.
  static TextStyle label({Color color = Ng.pencil, double spacing = .6}) =>
      sans(size: 11, weight: FontWeight.w700, color: color, letterSpacing: spacing);
}
