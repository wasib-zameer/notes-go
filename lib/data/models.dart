// Publishing models (Phase 6 moves them to features/publishing).
// Re-exports the parse helpers and the Note model so older imports of this
// file keep working until their screens move.
import '../core/utils/parse.dart';
import '../features/notes/data/models/note.dart';

export '../core/utils/parse.dart';
export '../features/notes/data/models/note.dart';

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
