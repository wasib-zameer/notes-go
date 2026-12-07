import '../../../../core/utils/parse.dart';
import 'page_look.dart';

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

  const NoteSummary({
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

/// A writer's public page (profiles/{username}), newest note first.
class PublicProfile {
  final String username;
  final String name;
  final String bio;
  final int since;
  final List<NoteSummary> notes;
  final PageLook look;

  const PublicProfile({
    required this.username,
    required this.name,
    required this.bio,
    required this.since,
    required this.notes,
    required this.look,
  });

  factory PublicProfile.fromMap(String username, Map<String, dynamic> m) => PublicProfile(
        username: username,
        name: asStr(m['name']),
        bio: asStr(m['bio']),
        since: asInt(m['since']),
        notes: asMap(m['notes']).entries.map((e) => NoteSummary.fromMap(e.key, asMap(e.value))).toList()
          ..sort((a, b) => b.publishedAt.compareTo(a.publishedAt)),
        look: PageLook.fromMap(asMap(m['look'])),
      );
}
