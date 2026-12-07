import '../../../../core/utils/parse.dart';
import '../../../publishing/data/models/page_look.dart';

/// The signed-in writer: users/{uid}/profile.
class Profile {
  final String uid;
  final String name;
  final String username;
  final String bio;
  final int since;

  /// How the public pages look (Pro).
  final PageLook look;

  Profile({required this.uid, this.name = '', this.username = '', this.bio = '', this.since = 0, PageLook? look})
      : look = look ?? const PageLook();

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

  Profile copyWith({String? name, String? bio, PageLook? look}) => Profile(
        uid: uid,
        name: name ?? this.name,
        username: username,
        bio: bio ?? this.bio,
        since: since,
        look: look ?? this.look,
      );
}
