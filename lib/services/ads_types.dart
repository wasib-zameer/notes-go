import 'dart:ui' show Size;

import 'package:flutter/widgets.dart';

/// One banner slot. The AdMob implementation lives in ads_mobile.dart;
/// the web and desktop get [NoBanner].
abstract class BannerSource {
  bool get supported;

  /// Loads an adaptive banner for a screen [widthDp] wide.
  /// Returns the banner size, or null when no ad is available.
  Future<Size?> load(int widthDp);

  Widget view();
  void dispose();
}

class NoBanner implements BannerSource {
  @override
  bool get supported => false;
  @override
  Future<Size?> load(int widthDp) async => null;
  @override
  Widget view() => const SizedBox.shrink();
  @override
  void dispose() {}
}
