import 'dart:async';
import 'dart:ui' show Size;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/shell/shell_view.dart' show kTabBarHeight;
import '../../theme/app_theme.dart';
import 'ads_stub.dart' if (dart.library.io) 'ads_mobile.dart';
import 'ads_types.dart';

/// Banner ads on the Notes screen, under the "New note" button.
/// Only shown when an ad actually loaded, never for NotesGo Pro, and never
/// over other screens, sheets or dialogs.
class AdsService {
  AdsService._();
  static final AdsService I = AdsService._();

  /// Lets the Notes screen know when something covers it.
  static final routeObserver = RouteObserver<ModalRoute<dynamic>>();

  final BannerSource _src = createBannerSource();

  /// The Notes tab is on screen and nothing covers it.
  final wantBanner = ValueNotifier<bool>(false);

  /// Height of the banner currently shown (real screen points; 0 = none).
  final visibleHeight = ValueNotifier<double>(0);

  Size? _size;
  bool _loading = false;
  Timer? _retry;
  DateTime? _retryAt;

  // Fed by AdsController (features/pro) from proProvider and the sign-in.
  bool _started = false;
  bool _pro = false;
  bool _signedIn = false;
  bool _hasProfile = false;

  bool get hasAd => _size != null && !_pro;

  void init() {
    if (!_src.supported) return;
    _started = true;
    wantBanner.addListener(_update);
    _onState();
  }

  /// Pro on/off, signed in, and @username picked — re-checks the banner.
  void setAudience({required bool pro, required bool signedIn, required bool hasProfile}) {
    _pro = pro;
    _signedIn = signedIn;
    _hasProfile = hasProfile;
    if (_started) _onState();
  }

  void _onState() {
    if (_pro) {
      if (_size != null) {
        _src.dispose();
        _size = null;
      }
    } else if (_size == null &&
        !_loading &&
        _signedIn &&
        _hasProfile &&
        (_retryAt == null || DateTime.now().isAfter(_retryAt!))) {
      _load();
    }
    _update();
  }

  Future<void> _load() async {
    _loading = true;
    try {
      final view = WidgetsBinding.instance.platformDispatcher.views.first;
      final width = (view.physicalSize.width / view.devicePixelRatio).floor();
      _size = await _src.load(width);
    } catch (e) {
      debugPrint('NotesGo: ads unavailable: $e');
      _size = null;
    }
    _loading = false;
    if (_size == null && !_pro) {
      // No ad right now — try again later.
      _retryAt = DateTime.now().add(const Duration(minutes: 2));
      _retry?.cancel();
      _retry = Timer(const Duration(minutes: 2, seconds: 1), _onState);
    }
    _update();
  }

  void _update() {
    final show = hasAd && wantBanner.value && _signedIn;
    visibleHeight.value = show ? _size!.height : 0;
  }

  /// Banner height in the app's (scaled) layout units, for lifting the FAB
  /// and bottom toasts above it.
  double liftFor(BuildContext context) {
    final h = visibleHeight.value;
    if (h == 0) return 0;
    final scale = MediaQuery.of(context).devicePixelRatio / View.of(context).devicePixelRatio;
    return h / (scale <= 0 ? 1 : scale);
  }
}

final adsServiceProvider = Provider<AdsService>((ref) => AdsService.I);

/// Sits above the whole app (outside the UI scaling, so the ad's native
/// view lines up), just above the tab bar.
class BannerLayer extends StatelessWidget {
  final double scale;
  const BannerLayer({super.key, required this.scale});

  @override
  Widget build(BuildContext context) {
    final ads = AdsService.I;
    return ValueListenableBuilder<double>(
      valueListenable: ads.visibleHeight,
      builder: (context, h, _) {
        if (!ads.hasAd) return const SizedBox.shrink();
        final size = ads._size!;
        final bottom = MediaQuery.of(context).padding.bottom + kTabBarHeight * scale;
        return Positioned(
          left: 0,
          right: 0,
          bottom: bottom,
          height: size.height,
          child: Offstage(
            offstage: h == 0,
            child: ColoredBox(
              color: NgTheme.colors(context).paper,
              child: Center(
                child: SizedBox(width: size.width, height: size.height, child: ads._src.view()),
              ),
            ),
          ),
        );
      },
    );
  }
}
