import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/data/auth_repository.dart';
import '../../data/models/app_settings.dart';
import '../../data/settings_repository.dart';

/// Look & feel and note defaults. Starts from the copy cached on the phone,
/// then follows users/{uid}/settings while someone is signed in.
///
/// Pro checks (Kraft/Sage/Blush, Serif, Bold, Pro papers, Graph/Dotted) stay
/// in the views and in `themeProvider`: the stored choice is kept even when
/// Pro ends, and only the look in use falls back.
class SettingsViewModel extends Notifier<AppSettings> {
  late SettingsRepository _repo;
  StreamSubscription<AppSettings>? _sub;
  String? _uid;

  @override
  AppSettings build() {
    _repo = ref.watch(settingsRepositoryProvider);
    _uid = null;
    ref.onDispose(() {
      _sub?.cancel();
      _sub = null;
    });
    final cached = _repo.loadCached();
    ref.listen<String?>(authStateProvider.select((a) => a.value?.uid), (_, uid) => _onUser(uid, state));
    // Usually someone is already signed in by the first frame (the auth
    // state arrives before it), and the listener above only hears later
    // changes — so follow that account right away.
    final uid = ref.read(authStateProvider).value?.uid;
    if (uid != null) _onUser(uid, cached);
    return cached;
  }

  /// Follows users/{uid}/settings (nothing while signed out). [current] is
  /// the look in use right now.
  void _onUser(String? uid, AppSettings current) {
    if (uid == _uid) return;
    _sub?.cancel();
    _sub = null;
    _uid = uid;
    if (uid == null) return;
    _sub = _repo.watch(uid).listen((s) {
      state = s;
      _repo.cache(s);
      _repo.keepNotesOffline(uid, s.keepOffline);
    });
    _repo.keepNotesOffline(uid, current.keepOffline);
  }

  /// Applies [change], caches it on the phone and saves it for the account.
  void update(AppSettings Function(AppSettings s) change) {
    final next = change(state);
    state = next.copyWith(handTitles: next.titleFont == 'hand'); // older app versions read handTitles
    _repo.cache(state);
    final uid = _uid;
    if (uid == null) return;
    _repo.keepNotesOffline(uid, state.keepOffline);
    _repo.save(uid, state);
  }

  // ─────────────────────────── actions ───────────────────────────

  void toggleDark() => update((s) => s.copyWith(dark: !s.dark));

  /// App theme tile: 'dark' (Night) or a desk (paper | kraft | sage | blush).
  void setAppTheme(String theme) =>
      update((s) => theme == 'dark' ? s.copyWith(dark: true) : s.copyWith(dark: false, desk: theme));

  void setTitleFont(String font) => update((s) => s.copyWith(titleFont: font));

  void setCardStyle(String style) => update((s) => s.copyWith(cardStyle: style));

  /// '' = each new note takes the next colour, else "#RRGGBB".
  void setDefaultPaper(String hex) => update((s) => s.copyWith(defaultPaper: hex));

  void setDefaultPattern(String pattern) => update((s) => s.copyWith(defaultPattern: pattern));

  void toggleGrain() => update((s) => s.copyWith(grain: !s.grain));

  void toggleLargeLayout() => update((s) => s.copyWith(largeLayout: !s.largeLayout));

  void setGridView(bool on) => update((s) => s.copyWith(gridView: on));

  void setKeepOffline(bool on) => update((s) => s.copyWith(keepOffline: on));

  /// "Tomorrow" reminder time, minutes after midnight.
  void setMorningMin(int min) => update((s) => s.copyWith(morningMin: min));

  /// "Later today" reminder time, minutes after midnight.
  void setEveningMin(int min) => update((s) => s.copyWith(eveningMin: min));

  /// Moves on to the next paper colour after a new note is saved and returns
  /// it. The caller writes users/{uid}/settings/nextColor together with the
  /// note in one multi-path update.
  int advanceNextColor() {
    final next = (state.nextColor + 1) % Ng.papers.length;
    state = state.copyWith(nextColor: next);
    return next;
  }
}

final settingsViewModelProvider =
    NotifierProvider<SettingsViewModel, AppSettings>(SettingsViewModel.new);
