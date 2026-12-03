import 'dart:async';
import 'dart:ui' show Size;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../../config/app_config.dart';
import 'ads_types.dart';

BannerSource createBannerSource() {
  final phone = defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;
  return phone ? _AdMobBanner() : NoBanner();
}

class _AdMobBanner implements BannerSource {
  BannerAd? _ad;
  bool _started = false;

  @override
  bool get supported => true;

  @override
  Future<Size?> load(int widthDp) async {
    if (!_started) {
      _started = true;
      await MobileAds.instance.initialize();
    }
    final AdSize size = await AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(widthDp) ?? AdSize.banner;
    final done = Completer<Size?>();
    _ad?.dispose();
    _ad = null;
    final ad = BannerAd(
      adUnitId: defaultTargetPlatform == TargetPlatform.iOS ? kAdBannerIos : kAdBannerAndroid,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          if (!done.isCompleted) done.complete(Size(size.width.toDouble(), size.height.toDouble()));
        },
        onAdFailedToLoad: (a, error) {
          debugPrint('NotesGo: banner not loaded: ${error.message}');
          a.dispose();
          if (!done.isCompleted) done.complete(null);
        },
      ),
    );
    _ad = ad;
    await ad.load();
    final result = await done.future;
    if (result == null) _ad = null;
    return result;
  }

  @override
  Widget view() {
    final ad = _ad;
    return ad == null ? const SizedBox.shrink() : AdWidget(ad: ad);
  }

  @override
  void dispose() {
    _ad?.dispose();
    _ad = null;
  }
}
