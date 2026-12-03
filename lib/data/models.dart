import 'dart:ui' show Color;

import '../core/theme/app_theme.dart';
import '../core/utils/text.dart';

Map<String, dynamic> asMap(Object? v) {
  if (v is Map) return v.map((k, val) => MapEntry(k.toString(), val));
  return <String, dynamic>{};
}

List<String> asStringList(Object? v) {
  if (v is List) return v.whereType<Object>().map((e) => e.toString()).toList();
  if (v is Map) return v.values.whereType<Object>().map((e) => e.toString()).toList();
  return const [];
}

int asInt(Object? v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? fallback;
  return fallback;
}

bool asBool(Object? v, [bool fallback = false]) => v is bool ? v : fallback;

String asStr(Object? v, [String fallback = '']) => v == null ? fallback : v.toString();

Color parseHex(String? hex, [Color fallback = const Color(0xFFFFFEF0)]) {
  if (hex == null) return fallback;
  final h = hex.replaceAll('#', '');
  final v = int.tryParse(h, radix: 16);
  if (v == null || h.length != 6) return fallback;
  return Color(0xFF000000 | v);
}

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

class Note {
  final String id;
  String title;
  String content; // markdown
  String folder;
  List<String> tags;
  String color; // "#RRGGBB"
  bool pinned;
  bool fav;
  NoteVis visibility;
  bool locked;
  String lockKey;
  String slug;
  int createdAt;
  int updatedAt;
  int publishedAt;
  int trashedAt;
  /// Reminder as local wall-clock time "yyyy-MM-ddTHH:mm" ('' = none).
  /// Kept without a timezone on purpose: 8:00 AM means 8:00 AM wherever
  /// the phone is (Pakistan, America…).
  String reminderAt;
  /// none | daily | weekly | monthly | yearly
  String reminderRepeat;
  /// Paper pattern: ruled | plain | graph | dotted
  String pattern;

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
  }) : tags = tags ?? <String>[];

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

  void setReminder(DateTime? when, {String repeat = 'none'}) {
    if (when == null) {
      reminderAt = '';
      reminderRepeat = 'none';
      return;
    }
    String two(int v) => v.toString().padLeft(2, '0');
    reminderAt = '${when.year.toString().padLeft(4, '0')}-${two(when.month)}-${two(when.day)}T${two(when.hour)}:${two(when.minute)}';
    reminderRepeat = repeat;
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

  Note copy() => Note.fromMap(id, toMap().map((k, v) => MapEntry(k, v is List ? List<String>.from(v) : v)));
}

class Profile {
  final String uid;
  String name;
  String username;
  String bio;
  int since;

  PageLook look;

  Profile({required this.uid, this.name = '', this.username = '', this.bio = '', this.since = 0, PageLook? look})
      : look = look ?? PageLook();

  factory Profile.fromMap(String uid, Map<String, dynamic> m) => Profile(
        uid: uid,
        name: asStr(m['name']),
        username: asStr(m['username']),
        bio: asStr(m['bio']),
        since: asInt(m['since']),
        look: PageLook.fromMap(asMap(m['look'])),
      );

  Map<String, Object?> toMap() => {'name': name, 'username': username, 'bio': bio, 'since': since};

  String get firstName => name.trim().split(RegExp(r'\s+')).first;
}

class AppSettings {
  bool dark;
  bool grain;
  bool handTitles;
  bool keepOffline;
  bool gridView;
  bool largeLayout;
  int nextColor;
  String desk; // app theme when dark is off: paper | kraft | sage | blush (last three Pro)
  String titleFont; // hand | sans | serif (Pro)
  String cardStyle; // scrapbook | tidy | bold (Pro)
  String defaultPaper; // '' = each new note takes the next colour, else "#RRGGBB"
  String defaultPattern; // ruled | plain | graph (Pro) | dotted (Pro)
  int morningMin; // minutes after midnight for "Tomorrow" reminders
  int eveningMin; // minutes after midnight for "Later today"

  AppSettings({
    this.dark = false,
    this.grain = true,
    this.handTitles = true,
    this.keepOffline = true,
    this.gridView = true,
    this.largeLayout = false,
    this.nextColor = 1,
    this.desk = 'paper',
    this.titleFont = 'hand',
    this.cardStyle = 'scrapbook',
    this.defaultPaper = '',
    this.defaultPattern = 'ruled',
    this.morningMin = 8 * 60,
    this.eveningMin = 18 * 60,
  });

  factory AppSettings.fromMap(Map<String, dynamic> m) => AppSettings(
        dark: asBool(m['dark']),
        grain: asBool(m['grain'], true),
        handTitles: asBool(m['handTitles'], true),
        keepOffline: asBool(m['keepOffline'], true),
        gridView: asBool(m['gridView'], true),
        largeLayout: asBool(m['largeLayout']),
        nextColor: asInt(m['nextColor'], 1),
        desk: asStr(m['desk'], 'paper'),
        titleFont: asStr(m['titleFont'], asBool(m['handTitles'], true) ? 'hand' : 'sans'),
        cardStyle: asStr(m['cardStyle'], 'scrapbook'),
        defaultPaper: asStr(m['defaultPaper']),
        defaultPattern: asStr(m['defaultPattern'], 'ruled'),
        morningMin: asInt(m['morningMin'], 8 * 60),
        eveningMin: asInt(m['eveningMin'], 18 * 60),
      );

  Map<String, Object?> toMap() => {
        'dark': dark,
        'grain': grain,
        'handTitles': handTitles,
        'keepOffline': keepOffline,
        'gridView': gridView,
        'largeLayout': largeLayout,
        'nextColor': nextColor,
        'desk': desk,
        'titleFont': titleFont,
        'cardStyle': cardStyle,
        'defaultPaper': defaultPaper,
        'defaultPattern': defaultPattern,
        'morningMin': morningMin,
        'eveningMin': eveningMin,
      };
}

/// How a writer's public pages look (Pro): desk colour, title font and
/// whether the "written in NotesGo" line shows.
class PageLook {
  String desk; // paper | kraft | sage | blush | midnight
  String font; // hand | serif | sans
  bool badge;

  PageLook({this.desk = 'paper', this.font = 'hand', this.badge = true});

  factory PageLook.fromMap(Map<String, dynamic> m) => PageLook(
        desk: asStr(m['desk'], 'paper'),
        font: asStr(m['font'], 'hand'),
        badge: asBool(m['badge'], true),
      );

  Map<String, Object?> toMap() => {'desk': desk, 'font': font, 'badge': badge};

  bool get isDefault => desk == 'paper' && font == 'hand' && badge;
}

/// A note as the world sees it (publicNotes/{username}/{slug}).
class PublicNote {
  final String username;
  final String slug;
  final String title;
  final String content;
  final String authorName;
  final String folder;
  final List<String> tags;
  final String color;
  final bool locked;
  final NoteVis visibility;
  final int publishedAt;
  final int updatedAt;

  PublicNote({
    required this.username,
    required this.slug,
    required this.title,
    required this.content,
    required this.authorName,
    required this.folder,
    required this.tags,
    required this.color,
    required this.locked,
    required this.visibility,
    required this.publishedAt,
    required this.updatedAt,
  });

  factory PublicNote.fromMap(String username, String slug, Map<String, dynamic> m) => PublicNote(
        username: username,
        slug: slug,
        title: asStr(m['title']),
        content: asStr(m['content']),
        authorName: asStr(m['authorName']),
        folder: asStr(m['folder']),
        tags: asStringList(m['tags']),
        color: asStr(m['color'], '#E4EEDA'),
        locked: asBool(m['locked']),
        visibility: visFrom(asStr(m['visibility'])),
        publishedAt: asInt(m['publishedAt']),
        updatedAt: asInt(m['updatedAt']),
      );

  PublicNote withContent(String c) => PublicNote(
        username: username,
        slug: slug,
        title: title,
        content: c,
        authorName: authorName,
        folder: folder,
        tags: tags,
        color: color,
        locked: false,
        visibility: visibility,
        publishedAt: publishedAt,
        updatedAt: updatedAt,
      );
}

/// Summary of a public note on an author's page (profiles/{username}/notes/{slug}).
class NoteSummary {
  final String slug;
  final String title;
  final String excerpt;
  final String folder;
  final String color;
  final int publishedAt;
  final int readMins;
  final bool locked;

  NoteSummary({
    required this.slug,
    required this.title,
    required this.excerpt,
    required this.folder,
    required this.color,
    required this.publishedAt,
    required this.readMins,
    required this.locked,
  });

  factory NoteSummary.fromMap(String slug, Map<String, dynamic> m) => NoteSummary(
        slug: slug,
        title: asStr(m['title']),
        excerpt: asStr(m['excerpt']),
        folder: asStr(m['folder']),
        color: asStr(m['color'], '#E4EEDA'),
        publishedAt: asInt(m['publishedAt']),
        readMins: asInt(m['readMins'], 1),
        locked: asBool(m['locked']),
      );
}

class PublicProfile {
  final String username;
  final String name;
  final String bio;
  final int since;
  final List<NoteSummary> notes;
  final PageLook look;
  PublicProfile({
    required this.username,
    required this.name,
    required this.bio,
    required this.since,
    required this.notes,
    required this.look,
  });
}
