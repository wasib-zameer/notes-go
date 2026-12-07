import '../../../../core/utils/parse.dart';

/// How a writer's public pages look (Pro): desk colour, title font and
/// whether the "written in NotesGo" line shows.
class PageLook {
  final String desk; // paper | kraft | sage | blush | midnight
  final String font; // hand | serif | sans
  final bool badge;

  const PageLook({this.desk = 'paper', this.font = 'hand', this.badge = true});

  factory PageLook.fromMap(Map<String, dynamic> m) => PageLook(
        desk: asStr(m['desk'], 'paper'),
        font: asStr(m['font'], 'hand'),
        badge: asBool(m['badge'], true),
      );

  Map<String, Object?> toMap() => {'desk': desk, 'font': font, 'badge': badge};

  PageLook copyWith({String? desk, String? font, bool? badge}) =>
      PageLook(desk: desk ?? this.desk, font: font ?? this.font, badge: badge ?? this.badge);

  bool get isDefault => desk == 'paper' && font == 'hand' && badge;
}
