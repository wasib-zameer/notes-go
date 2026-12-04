import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../settings/data/models/app_settings.dart';
import '../../data/models/note.dart';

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

/// Default "Tomorrow" / "Later today" times from Settings.
TimeOfDay morningTime(AppSettings s) => TimeOfDay(hour: s.morningMin ~/ 60, minute: s.morningMin % 60);
TimeOfDay eveningTime(AppSettings s) => TimeOfDay(hour: s.eveningMin ~/ 60, minute: s.eveningMin % 60);

/// Colour for an overdue one-time reminder vs. an upcoming one.
Color reminderColor(BuildContext context, Note n) {
  final c = NgTheme.colors(context);
  return n.nextReminder() == null ? c.pencil : c.rust;
}
