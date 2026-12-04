import 'dart:ui' show Color;

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/parse.dart';
import '../../../../core/utils/text.dart';

/// k-th ring of a repeating reminder, built on the local wall clock so
/// "every day at 8:00" stays 8:00 across daylight-saving changes.
DateTime reminderOccurrence(DateTime base, String repeat, int k) {
  int daysIn(int y, int m) => DateTime(y, m + 1, 0).day;
  switch (repeat) {
    case 'daily':
      return DateTime(base.year, base.month, base.day + k, base.hour, base.minute);
    case 'weekly':
      return DateTime(base.year, base.month, base.day + 7 * k, base.hour, base.minute);
    case 'monthly':
      final first = DateTime(base.year, base.month + k, 1);
      final d = base.day > daysIn(first.year, first.month) ? daysIn(first.year, first.month) : base.day;
      return DateTime(first.year, first.month, d, base.hour, base.minute);
    case 'yearly':
      final y = base.year + k;
      final d = base.day > daysIn(y, base.month) ? daysIn(y, base.month) : base.day;
      return DateTime(y, base.month, d, base.hour, base.minute);
    default:
      return base;
  }
}

enum NoteVis { private, public, unlisted }

NoteVis visFrom(String? s) => switch (s) {
      'public' => NoteVis.public,
      'unlisted' => NoteVis.unlisted,
      _ => NoteVis.private,
    };

/// One note (users/{uid}/notes/{id}). Immutable: change it with [copyWith].
class Note {
  final String id;
  final String title;
  final String content; // markdown
  final String folder;
  final List<String> tags;
  final String color; // "#RRGGBB"
  final bool pinned;
  final bool fav;
  final NoteVis visibility;
  final bool locked;
  final String lockKey;
  final String slug;
  final int createdAt;
  final int updatedAt;
  final int publishedAt;
  final int trashedAt;

  /// Reminder as local wall-clock time "yyyy-MM-ddTHH:mm" ('' = none).
  /// Kept without a timezone on purpose: 8:00 AM means 8:00 AM wherever
  /// the phone is (Pakistan, America…).
  final String reminderAt;

  /// none | daily | weekly | monthly | yearly
  final String reminderRepeat;

  /// Paper pattern: ruled | plain | graph | dotted
  final String pattern;

  Note({
    required this.id,
    this.title = '',
    this.content = '',
    this.folder = '',
    List<String>? tags,
    this.color = '#FFFEF0',
    this.pinned = false,
    this.fav = false,
    this.visibility = NoteVis.private,
    this.locked = false,
    this.lockKey = '',
    this.slug = '',
    this.createdAt = 0,
    this.updatedAt = 0,
    this.publishedAt = 0,
    this.trashedAt = 0,
    this.reminderAt = '',
    this.reminderRepeat = 'none',
    this.pattern = 'ruled',
  }) : tags = List.unmodifiable(tags ?? const <String>[]);

  Note copyWith({
    String? title,
    String? content,
    String? folder,
    List<String>? tags,
    String? color,
    bool? pinned,
    bool? fav,
    NoteVis? visibility,
    bool? locked,
    String? lockKey,
    String? slug,
    int? createdAt,
    int? updatedAt,
    int? publishedAt,
    int? trashedAt,
    String? reminderAt,
    String? reminderRepeat,
    String? pattern,
  }) =>
      Note(
        id: id,
        title: title ?? this.title,
        content: content ?? this.content,
        folder: folder ?? this.folder,
        tags: tags ?? this.tags,
        color: color ?? this.color,
        pinned: pinned ?? this.pinned,
        fav: fav ?? this.fav,
        visibility: visibility ?? this.visibility,
        locked: locked ?? this.locked,
        lockKey: lockKey ?? this.lockKey,
        slug: slug ?? this.slug,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        publishedAt: publishedAt ?? this.publishedAt,
        trashedAt: trashedAt ?? this.trashedAt,
        reminderAt: reminderAt ?? this.reminderAt,
        reminderRepeat: reminderRepeat ?? this.reminderRepeat,
        pattern: pattern ?? this.pattern,
      );

  bool get isPublished => visibility != NoteVis.private;
  bool get isTrashed => trashedAt > 0;
  bool get isEmpty => title.trim().isEmpty && content.trim().isEmpty;

  /// (done, total) tick boxes in the note ("- [x] …" / "- [ ] …").
  (int, int) get checklist {
    var done = 0, total = 0;
    for (final m in RegExp(r'^\s*[-*+]\s+\[([ xX])\]', multiLine: true).allMatches(content)) {
      total++;
      if (m.group(1)!.trim().isNotEmpty) done++;
    }
    return (done, total);
  }

  /// The reminder's first time in the phone's local timezone, or null.
  DateTime? get reminderTime => reminderAt.isEmpty ? null : DateTime.tryParse(reminderAt);
  bool get hasReminder => reminderTime != null;
  bool get repeats => reminderRepeat != 'none' && reminderRepeat.isNotEmpty;

  /// Next time this reminder rings after [now] (null = already rang, no repeat).
  DateTime? nextReminder([DateTime? now]) {
    final base = reminderTime;
    if (base == null) return null;
    final t = now ?? DateTime.now();
    if (!repeats) return base.isAfter(t) ? base : null;
    for (var k = 0; k < 100000; k++) {
      final o = reminderOccurrence(base, reminderRepeat, k);
      if (o.isAfter(t)) return o;
    }
    return null;
  }

  /// The upcoming ring times (at most [max]) after [now].
  List<DateTime> upcomingReminders(int max, [DateTime? now]) {
    final first = nextReminder(now);
    if (first == null) return const [];
    if (!repeats) return [first];
    final base = reminderTime!;
    final out = <DateTime>[];
    var k = 0;
    while (reminderOccurrence(base, reminderRepeat, k).isBefore(first)) {
      k++;
    }
    while (out.length < max) {
      out.add(reminderOccurrence(base, reminderRepeat, k++));
    }
    return out;
  }

  /// A copy with the reminder set to [when] (null removes it).
  Note withReminder(DateTime? when, {String repeat = 'none'}) {
    if (when == null) return copyWith(reminderAt: '', reminderRepeat: 'none');
    String two(int v) => v.toString().padLeft(2, '0');
    return copyWith(
      reminderAt:
          '${when.year.toString().padLeft(4, '0')}-${two(when.month)}-${two(when.day)}T${two(when.hour)}:${two(when.minute)}',
      reminderRepeat: repeat,
    );
  }

  Color get paper => parseHex(color);

  String get displayTitle => title.trim().isEmpty ? 'Untitled note' : title.trim();
  String get category => folder.trim().isEmpty ? 'Note' : folder.trim();
  String get snippet => plainSnippet(content, 160);
  String get privacyLabel => switch (visibility) {
        NoteVis.public => 'Public',
        NoteVis.unlisted => 'Unlisted',
        NoteVis.private => 'Private',
      };

  /// Gentle, stable tilt between −1.5° and +1.5° derived from the id.
  double get tilt {
    var h = 0;
    for (final u in id.codeUnits) {
      h = (h * 31 + u) & 0x7fffffff;
    }
    final v = (h % 260) / 100.0 - 1.3; // −1.3 … +1.3
    return v.abs() < .4 ? (v < 0 ? -.6 : .6) : v;
  }

  factory Note.fromMap(String id, Map<String, dynamic> m) => Note(
        id: id,
        title: asStr(m['title']),
        content: asStr(m['content']),
        folder: asStr(m['folder']),
        tags: asStringList(m['tags']),
        color: asStr(m['color'], Ng.hex(Ng.papers.first.color)),
        pinned: asBool(m['pinned']),
        fav: asBool(m['fav']),
        visibility: visFrom(asStr(m['visibility'])),
        locked: asBool(m['locked']),
        lockKey: asStr(m['lockKey']),
        slug: asStr(m['slug']),
        createdAt: asInt(m['createdAt']),
        updatedAt: asInt(m['updatedAt']),
        publishedAt: asInt(m['publishedAt']),
        trashedAt: asInt(m['trashedAt']),
        reminderAt: asStr(m['reminderAt']),
        reminderRepeat: asStr(m['reminderRepeat'], 'none'),
        pattern: asStr(m['pattern'], 'ruled'),
      );

  Map<String, Object?> toMap() => {
        'title': title,
        'content': content,
        'folder': folder,
        'tags': tags,
        'color': color,
        'pinned': pinned,
        'fav': fav,
        'visibility': visibility.name,
        'locked': locked,
        'lockKey': lockKey,
        'slug': slug,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
        'publishedAt': publishedAt,
        'trashedAt': trashedAt,
        'reminderAt': reminderAt,
        'reminderRepeat': reminderRepeat,
        'pattern': pattern,
      };
}
