import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../core/services/ads/ads_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/grain.dart';
import '../../core/widgets/icons.dart';
import '../../core/widgets/wobbly.dart';
import '../../features/notes/presentation/views/home_view.dart';
import '../../features/publishing/presentation/views/published_view.dart';
import '../../features/search/presentation/views/search_view.dart';
import '../../features/settings/presentation/views/settings_view.dart';

/// Pushes a page instantly ("state changes are instant — no animation").
Route<R> instantRoute<R>(Widget page) => PageRouteBuilder<R>(
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (context, a1, a2) => page,
    );

/// Height of the tab bar above the system inset.
const double kTabBarHeight = 86;

class Shell extends StatefulWidget {
  const Shell({super.key});

  /// Lets nested screens switch tabs (e.g. avatar → Me, search box → Search).
  static ShellState? of(BuildContext context) => context.findAncestorStateOfType<ShellState>();

  @override
  State<Shell> createState() => ShellState();
}

class ShellState extends State<Shell> with RouteAware {
  int tab = 0;
  final searchKey = GlobalKey<SearchViewState>();
  bool _covered = false;

  void go(int i) {
    // Leaving Search shouldn't leave its keyboard open on another tab.
    if (i != tab) FocusManager.instance.primaryFocus?.unfocus();
    setState(() => tab = i);
    _syncAd();
  }

  /// The banner shows only on the Notes tab with nothing on top of it.
  void _syncAd() => AdsService.I.wantBanner.value = tab == 0 && !_covered;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncAd();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null) AdsService.routeObserver.subscribe(this, route);
  }

  @override
  void dispose() {
    AdsService.routeObserver.unsubscribe(this);
    // Not during teardown: the tree is locked while disposing.
    WidgetsBinding.instance.addPostFrameCallback((_) => AdsService.I.wantBanner.value = false);
    super.dispose();
  }

  @override
  void didPushNext() {
    _covered = true;
    _syncAd();
  }

  @override
  void didPopNext() {
    _covered = false;
    _syncAd();
  }

  void searchFor(String q) {
    setState(() => tab = 1);
    WidgetsBinding.instance.addPostFrameCallback((_) => searchKey.currentState?.setQuery(q));
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && tab != 0) go(0);
      },
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        body: Desk(
          child: Stack(
            children: [
              Positioned.fill(
                child: IndexedStack(
                  index: tab,
                  children: [
                    const HomeView(),
                    SearchView(key: searchKey),
                    const PublishedView(),
                    const SettingsView(),
                  ],
                ),
              ),
              Positioned(left: 0, right: 0, bottom: 0, child: NgTabBar(index: tab, onTap: go)),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabDef {
  final String label;
  final String icon;
  final Color paper;
  final double tilt;
  const _TabDef(this.label, this.icon, this.paper, this.tilt);
}

class NgTabBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;
  const NgTabBar({super.key, required this.index, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = NgTheme.colors(context);
    final inset = MediaQuery.of(context).padding.bottom;
    final tabs = [
      _TabDef('Notes', NgIcons.tabNotes, const Color(0xFFFFF3C4), -3),
      _TabDef('Search', NgIcons.tabSearch, const Color(0xFFDFE9F3), 2.5),
      _TabDef('Published', NgIcons.tabPublished, const Color(0xFFE4EEDA), -2),
      _TabDef('Me', NgIcons.tabMe, const Color(0xFFFBE3D6), 3),
    ];
    String hx(Color col) => '#${(col.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    final edge = '<svg viewBox="0 0 390 12" xmlns="http://www.w3.org/2000/svg" preserveAspectRatio="none">'
        '<path d="M0 6.5c30-3 60 2 95-1s70-3 110 1 80 2 115-1 50-2 70 0" stroke="${hx(c.ink)}" stroke-width="1.7" fill="none" stroke-linecap="round"/>'
        '<path d="M0 9c40-2 80 1 120-1s90-1 140 1 90-1 130 0" stroke="${hx(c.kraft)}" stroke-width="1" fill="none"/>'
        '</svg>';
    return Semantics(
      container: true,
      label: 'Main',
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Desk(
            child: SizedBox(
              height: kTabBarHeight + inset,
              child: Padding(
                padding: EdgeInsets.fromLTRB(8, 12, 8, 10 + inset),
                child: Row(
                  children: [
                    for (var i = 0; i < tabs.length; i++)
                      Expanded(child: _TabItem(def: tabs[i], active: i == index, onTap: () => onTap(i))),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: -6,
            height: 12,
            child: IgnorePointer(child: SvgPicture.string(edge, fit: BoxFit.fill)),
          ),
        ],
      ),
    );
  }
}

class _TabItem extends StatelessWidget {
  final _TabDef def;
  final bool active;
  final VoidCallback onTap;
  const _TabItem({required this.def, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = NgTheme.colors(context);
    final icon = active
        ? WobBox(
            width: 54,
            height: 38,
            color: def.paper,
            borderColor: Ng.ink,
            shadow: const Offset(2, 2),
            rotate: def.tilt,
            alignment: Alignment.center,
            child: NgIcon(def.icon, size: 26, color: Ng.ink),
          )
        : SizedBox(width: 54, height: 38, child: Center(child: NgIcon(def.icon, size: 26, color: c.pencil)));
    return Tap(
      onTap: onTap,
      label: def.label,
      selected: active,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          icon,
          const SizedBox(height: 4),
          Text(def.label, style: T.hand(context, size: 17, color: active ? c.rust : c.pencil, height: 1)),
        ],
      ),
    );
  }
}

/// Standard top-level page: safe area + scroll content that clears the tab bar.
class TabPage extends StatelessWidget {
  final Widget child;
  const TabPage({super.key, required this.child});
  @override
  Widget build(BuildContext context) => SafeArea(bottom: false, child: child);
}
