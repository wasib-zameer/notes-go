import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/text.dart';
import '../../../settings/presentation/viewmodels/settings_viewmodel.dart';
import '../../data/auth_repository.dart';
import '../../data/models/profile.dart';
import '../../data/profile_repository.dart';

class SetupProfileState {
  final String name;
  final String username;

  /// Is the @username free? null = not known yet (or couldn't check).
  final bool? free;
  final bool checking;
  final bool busy;
  final String? error;

  const SetupProfileState({
    required this.name,
    required this.username,
    this.free,
    this.checking = false,
    this.busy = false,
    this.error,
  });

  /// The username as it will be saved.
  String get handle => username.trim().toLowerCase();

  bool get canCreate => !busy && usernameRe.hasMatch(handle) && free != false && name.trim().isNotEmpty;
}

/// After the first Google sign-in: pick a name and a public @username.
class SetupProfileViewModel extends Notifier<SetupProfileState> {
  Timer? _check;

  String get _uid => ref.read(authStateProvider).value?.uid ?? '';

  @override
  SetupProfileState build() {
    ref.onDispose(() => _check?.cancel());
    final u = ref.read(authStateProvider).value;
    final name = u?.displayName ?? '';
    final s = _checked(SetupProfileState(name: name, username: suggestUsername(name, u?.email ?? '')));
    _scheduleCheck(s.handle);
    return s;
  }

  /// Clears the old answer; "checking" while the username looks valid.
  static SetupProfileState _checked(SetupProfileState s) => SetupProfileState(
        name: s.name,
        username: s.username,
        checking: usernameRe.hasMatch(s.handle),
        busy: s.busy,
      );

  void setName(String name) => state = SetupProfileState(
        name: name,
        username: state.username,
        free: state.free,
        checking: state.checking,
        busy: state.busy,
        error: state.error,
      );

  void setUsername(String username) {
    state = _checked(SetupProfileState(name: state.name, username: username, busy: state.busy));
    _scheduleCheck(state.handle);
  }

  /// Asks the database once typing stops for a moment.
  void _scheduleCheck(String v) {
    _check?.cancel();
    if (!usernameRe.hasMatch(v)) return;
    _check = Timer(const Duration(milliseconds: 450), () async {
      final r = await ref.read(profileRepositoryProvider).isUsernameFree(_uid, v);
      if (!ref.mounted || state.handle != v) return;
      // Only the check's answer changes; a "Create" error stays on screen.
      state = SetupProfileState(
          name: state.name, username: state.username, free: r, busy: state.busy, error: state.error);
    });
  }

  /// Claims @username and creates the profile. On success the app moves on
  /// by itself (the profile appears).
  Future<void> create() async {
    final s = state;
    state = SetupProfileState(name: s.name, username: s.username, free: s.free, checking: s.checking, busy: true);
    final err = await _create(s.name, s.username);
    if (!ref.mounted) return;
    final now = state;
    state = SetupProfileState(
      name: now.name,
      username: now.username,
      free: err != null && err.contains('taken') ? false : now.free,
      checking: now.checking,
      error: err,
    );
  }

  /// Returns an error message or null.
  Future<String?> _create(String name, String username) async {
    final user = ref.read(authStateProvider).value;
    if (user == null) return 'Please sign in again.';
    final uid = user.uid;
    final un = username.trim().toLowerCase();
    if (!usernameRe.hasMatch(un)) return 'Use 3–20 letters, numbers or _';
    if (name.trim().isEmpty) return 'Tell us your name';
    // Read before any await: this view model goes away as soon as the
    // profile appears.
    final repo = ref.read(profileRepositoryProvider);
    final settings = ref.read(settingsViewModelProvider).toMap();
    try {
      if (!await repo.claimUsername(uid, un)) return '@$un is taken — try another';
      final p = Profile(uid: uid, name: name.trim(), username: un, since: DateTime.now().millisecondsSinceEpoch);
      await repo.create(p, settings: settings);
      return null;
    } catch (e) {
      return 'Could not create your notebook. Check your connection and try again.';
    }
  }

  /// "Use another account".
  Future<void> signOut() => ref.read(authRepositoryProvider).signOut();
}

final setupProfileViewModelProvider =
    NotifierProvider.autoDispose<SetupProfileViewModel, SetupProfileState>(SetupProfileViewModel.new);
