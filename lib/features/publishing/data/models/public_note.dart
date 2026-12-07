import '../../../../core/utils/parse.dart';
import '../../../notes/data/models/note.dart';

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

  const PublicNote({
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

  /// The owner's own note shown as a reader would see it ("Preview"):
  /// always unlocked, with the latest text.
  factory PublicNote.preview(Note n, {required String username, required String slug, required String authorName}) =>
      PublicNote(
        username: username,
        slug: slug,
        title: n.displayTitle,
        content: n.content,
        authorName: authorName,
        folder: n.folder,
        tags: n.tags,
        color: n.color,
        locked: false,
        visibility: n.visibility,
        publishedAt: n.publishedAt > 0 ? n.publishedAt : n.updatedAt,
        updatedAt: n.updatedAt,
      );

  /// The unlocked note, once the right password gave us its [content].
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
