import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/services/notifications/notification_service.dart';
import '../../../core/services/storage/preferences.dart';
import '../../../core/utils/text.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/data/models/profile.dart';
import '../../auth/presentation/viewmodels/profile_viewmodel.dart';
import '../presentation/viewmodels/notes_viewmodel.dart';
import 'models/note.dart';

/// Plans note reminders as local notifications on this phone (the plugin
/// calls live in [NotificationService]).
///
/// Times are stored as local wall-clock times, so they ring at the same
/// clock time in whatever timezone the phone is in. Every change to the
/// notes (from this phone or synced from another) re-plans the schedule:
/// cancel all, then the soonest rings up to the platform cap, one re-plan
/// at a time.
class RemindersController with WidgetsBindingObserver {
  RemindersController(this._ref);

  final Ref _ref;

  /// Opens a note by id (set by main.dart; the app owns navigation).
  void Function(String noteId)? openNote;

  NotificationService get _notifications => _ref.read(notificationServiceProvider);
  bool _ready = false;
  String _signature = '';
  String? _pendingOpen;
  int _tzOffset = 0;
  Future<void> _queue = Future.value();

  /// Last scheduling error, for debugging.
  String? lastError;

  static bool get supported => NotificationService.supported;

  Future<void> init() async {
    if (!supported) return;
    try {
      final launchedWith = await _notifications.init(onTap: _tapped);
      if (launchedWith != null) _pendingOpen = launchedWith;
      _ready = true;
      _tzOffset = DateTime.now().timeZoneOffset.inMinutes;
      WidgetsBinding.instance.addObserver(this);
      _ref.listen<AsyncValue<User?>>(authStateProvider, (_, _) => _onState());
      _ref.listen<AsyncValue<Profile?>>(profileViewModelProvider, (_, _) => _onState());
      _ref.listen<NotesState>(notesViewModelProvider, (_, _) => _onState());
      _onState();
    } catch (e) {
      lastError = '$e';
      debugPrint('NotesGo reminders unavailable: $e');
    }
  }

  /// Android 12+: ask once (after the first reminder) for exact alarms, so
  /// reminders ring on the minute instead of a few minutes late.
  Future<bool> shouldOfferExactTimes() async {
    if (!supported || defaultTargetPlatform != TargetPlatform.android) return false;
    if (await canUseExactTimes()) return false;
    final p = _ref.read(sharedPreferencesProvider) ?? await SharedPreferences.getInstance();
    if (p.getBool('ng.askedExact') ?? false) return false;
    await p.setBool('ng.askedExact', true);
    return true;
  }

  // Timezone or clock may change while the app is in the background.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final off = DateTime.now().timeZoneOffset.inMinutes;
    if (off != _tzOffset) {
      _tzOffset = off;
      _signature = '';
    }
    _onState();
  }

  void _tapped(String? noteId) {
    if (noteId == null || noteId.isEmpty) return;
    _pendingOpen = noteId;
    _tryOpen();
  }

  User? get _user => _ref.read(authStateProvider).value;

  Profile? get _profile {
    final p = _ref.read(profileViewModelProvider);
    return p.isLoading ? null : p.value;
  }

  void _tryOpen() {
    final id = _pendingOpen;
    if (id == null || _user == null || _profile == null) return;
    final notes = _ref.read(notesViewModelProvider);
    if (!notes.loaded) return;
    _pendingOpen = null;
    if (notes.byId(id) == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => openNote?.call(id));
    // A tap while the app is open may not be followed by any frame on its
    // own — ask for one so the note opens right away.
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _onState() {
    if (!_ready) return;
    _tryOpen();
    final signedIn = _user != null;
    final state = _ref.read(notesViewModelProvider);
    if (signedIn && !state.loaded) return; // wait for the notes
    final notes = signedIn ? state.active.where((n) => n.hasReminder).toList() : <Note>[];
    final sig = notes.map((n) => '${n.id}|${n.reminderAt}|${n.reminderRepeat}|${n.displayTitle}').join(';');
    if (sig == _signature) return;
    _signature = sig;
    // One re-plan at a time, so quick edits never interleave.
    _queue = _queue.then((_) => _reschedule(notes));
  }

  Future<void> _reschedule(List<Note> notes) async {
    try {
      await _notifications.cancelAll();
      if (notes.isEmpty) return;
      final now = DateTime.now();
      // Upcoming rings across all notes; NotificationService keeps the
      // soonest ones up to the platform cap.
      final rings = <PlannedNotification>[];
      for (final n in notes) {
        final max = switch (n.reminderRepeat) {
          'daily' => 21,
          'weekly' => 10,
          'monthly' => 6,
          'yearly' => 2,
          _ => 1,
        };
        final body = n.snippet.isEmpty ? 'Tap to open your note' : plainSnippet(n.content, 120);
        for (final t in n.upcomingReminders(max, now)) {
          rings.add(PlannedNotification(at: t, title: n.displayTitle, body: body, payload: n.id));
        }
      }
      await _notifications.schedule(rings);
      lastError = null;
    } catch (e) {
      lastError = '$e';
      debugPrint('NotesGo could not schedule reminders: $e');
    }
  }

  /// Exact alarms (Android 12+ needs the "Alarms & reminders" permission).
  Future<bool> canUseExactTimes() => _notifications.canUseExactTimes();

  Future<void> askExactTimes() async {
    await _notifications.requestExactAlarms();
    _signature = '';
    _onState();
  }

  /// null = unknown / unsupported.
  Future<bool?> notificationsAllowed() => _notifications.notificationsAllowed();

  /// Asks for notification permission (first reminder, or from Settings).
  Future<bool> askPermission() => _notifications.askPermission();
}

/// Created once in main.dart (`init`) and kept for the app's lifetime.
final remindersControllerProvider = Provider<RemindersController>((ref) {
  final c = RemindersController(ref);
  ref.onDispose(() => WidgetsBinding.instance.removeObserver(c));
  return c;
});
