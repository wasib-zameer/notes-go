import 'dart:convert';

import 'package:crypto/crypto.dart';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _monthsLong = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December'
];
const _days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

/// "Thursday, Nov 26"
String longToday([DateTime? d]) {
  final t = d ?? DateTime.now();
  return '${_days[t.weekday - 1]}, ${_months[t.month - 1]} ${t.day}';
}

/// "Nov 24" (adds the year when it isn't this year).
String shortDate(int ms) {
  if (ms <= 0) return '';
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  final now = DateTime.now();
  final base = '${_months[d.month - 1]} ${d.day}';
  return d.year == now.year ? base : '$base, ${d.year}';
}

/// "Nov 25, 2026"
String fullDate(int ms) {
  if (ms <= 0) return '';
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return '${_months[d.month - 1]} ${d.day}, ${d.year}';
}

/// "November 2026"
String monthYear(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms <= 0 ? DateTime.now().millisecondsSinceEpoch : ms);
  return '${_monthsLong[d.month - 1]} ${d.year}';
}

/// "Nov 2026"
String shortMonthYear(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms <= 0 ? DateTime.now().millisecondsSinceEpoch : ms);
  return '${_months[d.month - 1]} ${d.year}';
}

/// "Just now", "12m ago", "2h ago", "Yesterday", "Nov 24".
String relTime(int ms) {
  if (ms <= 0) return '';
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  final now = DateTime.now();
  final diff = now.difference(d);
  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(d.year, d.month, d.day);
  if (day == today) return '${diff.inHours}h ago';
  if (today.difference(day).inDays == 1) return 'Yesterday';
  return shortDate(ms);
}

/// Strips markdown syntax to plain text.
String mdToPlain(String md) {
  final out = StringBuffer();
  var inCode = false;
  for (var line in md.split('\n')) {
    if (line.trimLeft().startsWith('```')) {
      inCode = !inCode;
      continue;
    }
    if (!inCode) {
      line = line
          .replaceFirst(RegExp(r'^\s{0,3}#{1,6}\s+'), '')
          .replaceFirst(RegExp(r'^\s*>\s?'), '')
          .replaceFirst(RegExp(r'^\s*[-*+]\s+\[[ xX]\]\s+'), '')
          .replaceFirst(RegExp(r'^\s*[-*+]\s+'), '')
          .replaceFirst(RegExp(r'^\s*\d+[.)]\s+'), '')
          .replaceAllMapped(RegExp(r'\[([^\]]+)\]\(([^)]+)\)'), (m) => m[1]!)
          .replaceAll(RegExp(r'\*\*|__'), '')
          .replaceAllMapped(RegExp(r'(^|\W)[*_]([^*_]+)[*_](?=\W|$)'), (m) => '${m[1]}${m[2]}')
          .replaceAll('`', '');
    }
    out.writeln(line);
  }
  return out.toString().trim();
}

/// One-paragraph preview used on cards.
String plainSnippet(String md, int max) {
  final p = mdToPlain(md).replaceAll(RegExp(r'\s+'), ' ').trim();
  if (p.length <= max) return p;
  final cut = p.substring(0, max);
  final sp = cut.lastIndexOf(' ');
  return '${(sp > max * .6 ? cut.substring(0, sp) : cut).trimRight()}…';
}

int readMinutes(String md) {
  final words = mdToPlain(md).split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
  final m = (words / 200).ceil();
  return m < 1 ? 1 : m;
}

String slugify(String s) {
  var t = s.toLowerCase().trim();
  t = t.replaceAll(RegExp(r"['’]"), '');
  t = t.replaceAll(RegExp(r'[^a-z0-9]+'), '-');
  t = t.replaceAll(RegExp(r'-+'), '-').replaceAll(RegExp(r'^-|-$'), '');
  if (t.length > 60) t = t.substring(0, 60).replaceAll(RegExp(r'-$'), '');
  return t.isEmpty ? 'note' : t;
}

/// Tags are short words: lowercase letters, digits, - and _.
String cleanTag(String s) {
  var t = s.trim().toLowerCase().replaceAll('#', '');
  t = t.replaceAll(RegExp(r'\s+'), '-').replaceAll(RegExp(r'[^a-z0-9_\-]'), '');
  return t.length > 30 ? t.substring(0, 30) : t;
}

/// Folder names become database-safe (no . # $ [ ] /).
String cleanFolder(String s) => s.trim().replaceAll(RegExp(r'[.#$\[\]/]'), '').trim();

final usernameRe = RegExp(r'^[a-z0-9_]{3,20}$');

String suggestUsername(String name, String email) {
  var base = name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
  if (base.length < 3) base = email.split('@').first.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '');
  if (base.length > 20) base = base.substring(0, 20);
  return base;
}

/// Key that unlocks a password-protected note. The reader computes the same
/// value from the password they type; it is never stored in readable form.
String lockKeyFor(String slug, String password) =>
    sha256.convert(utf8.encode('notesgo:$slug:$password')).toString();
