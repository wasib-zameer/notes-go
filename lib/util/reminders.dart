import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/services/notifications/notification_service.dart';
import '../data/app_state.dart';
import '../data/models.dart';
import '../features/settings/data/models/app_settings.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/text.dart';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

const repeatLabels = {
  'none': 'Doesn’t repeat',
  'daily': 'Daily',
  'weekly': 'Weekly',
  'monthly': 'Monthly',
  'yearly': 'Yearly',
};

/// "8:00 AM" (or "08:00" when the phone uses 24-hour time).
String clockLabel(int hour, int minute, {bool h24 = false}) {
  final mm = minute.toString().padLeft(2, '0');
  if (h24) return '${hour.toString().padLeft(2, '0')}:$mm';
  final h = hour % 12 == 0 ? 12 : hour % 12;
  return '$h:$mm ${hour < 12 ? 'AM' : 'PM'}';
}

/// "Today, 6:00 PM" · "Tomorrow, 8:00 AM" · "Mon, Dec 7, 8:00 AM" · "Dec 7, 2027, 8:00 AM"
String reminderLabel(DateTime t, {bool h24 = false, DateTime? now}) {
  final n = now ?? DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  final day = DateTime(t.year, t.month, t.day);
  final diff = day.difference(today).inDays;
  final clock = clockLabel(t.hour, t.minute, h24: h24);
  if (diff == 0) return 'Today, $clock';
  if (diff == 1) return 'Tomorrow, $clock';
  if (diff == -1) return 'Yesterday, $clock';
  if (diff > 1 && diff < 7) return '${_wd[t.weekday - 1]}, $clock';
  final date = '${_months[t.month - 1]} ${t.day}';
  if (t.year != n.year) return '$date, ${t.year}, $clock';
  return '${_wd[t.weekday - 1]}, $date, $clock';
}

/// Chip text for a note: next ring (+ repeat), or the past time when done.
String noteReminderLabel(Note n, {bool h24 = false}) {
  final next = n.nextReminder();
  final t = next ?? n.reminderTime;
  if (t == null) return '';
  final base = reminderLabel(t, h24: h24);
  return n.repeats ? '$base · ${repeatLabels[n.reminderRepeat]}' : base;
}

/// Plans note reminders as local notifications on this phone (the actual
/// plugin calls live in [NotificationService]).
///
/// Times are stored as local wall-clock times, so they ring at the same
/// clock time in whatever timezone the phone is in. Every change to the
/// notes (from this phone or synced from another) re-plans the schedule.
class ReminderService with WidgetsBindingObserver {
  ReminderService._();
  static final ReminderService I = ReminderService._();

  /// Lets a tapped notification open its note from anywhere.
  static final navigatorKey = GlobalKey<NavigatorState>();

  /// Opens a note by id (set by the app; avoids an import cycle).
  void Function(String noteId)? openNote;

  NotificationService get _notifications => NotificationService.I;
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
      AppState.I.addListener(_onState);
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
    final p = await SharedPreferences.getInstance();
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

  void _tryOpen() {
    final id = _pendingOpen;
    final s = AppState.I;
    if (id == null || s.user == null || s.profile == null || !s.notesLoaded) return;
    _pendingOpen = null;
    if (s.noteById(id) == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => openNote?.call(id));
  }

  void _onState() {
    if (!_ready) return;
    final s = AppState.I;
    _tryOpen();
    if (s.user != null && !s.notesLoaded) return; // wait for the notes
    final notes = s.user == null ? <Note>[] : s.activeNotes.where((n) => n.hasReminder).toList();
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

/// Default "Tomorrow" / "Later today" times from Settings.
TimeOfDay morningTime(AppSettings s) => TimeOfDay(hour: s.morningMin ~/ 60, minute: s.morningMin % 60);
TimeOfDay eveningTime(AppSettings s) => TimeOfDay(hour: s.eveningMin ~/ 60, minute: s.eveningMin % 60);

/// Colour for an overdue one-time reminder vs. an upcoming one.
Color reminderColor(BuildContext context, Note n) {
  final c = NgTheme.colors(context);
  return n.nextReminder() == null ? c.pencil : c.rust;
}
