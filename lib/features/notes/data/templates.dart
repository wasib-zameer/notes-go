import 'dart:ui' show Color;

import '../../../core/utils/text.dart';

/// Starting points for new notes (NotesGo Pro).
class NoteTemplate {
  final String name;
  final Color paper;
  final bool checklist;
  final (String, String) Function(DateTime now) build; // (title, markdown)
  const NoteTemplate(this.name, this.paper, this.build, {this.checklist = false});
}

final noteTemplates = <NoteTemplate>[
  NoteTemplate(
    'Journal',
    const Color(0xFFFFF3C4),
    (now) => (
      'Journal · ${longToday(now)}',
      '## How I feel\n\n\n'
          '## Three good things\n1. \n2. \n3. \n\n'
          '## On my mind\n\n',
    ),
  ),
  NoteTemplate(
    'Meeting notes',
    const Color(0xFFDFE9F3),
    (now) => (
      'Meeting · ${shortDate(now.millisecondsSinceEpoch)}',
      '**Who:** \n**About:** \n\n'
          '## Agenda\n- \n\n'
          '## Notes\n\n\n'
          '## Decisions\n- \n\n'
          '## Action items\n- [ ] \n- [ ] \n',
    ),
    checklist: true,
  ),
  NoteTemplate(
    'To-do',
    const Color(0xFFE4EEDA),
    (now) => ('To-do', '- [ ] \n- [ ] \n- [ ] \n'),
    checklist: true,
  ),
  NoteTemplate(
    'Recipe',
    const Color(0xFFFBE3D6),
    (now) => (
      'New recipe',
      '**Serves:**  · **Time:** \n\n'
          '## Ingredients\n- [ ] \n- [ ] \n- [ ] \n\n'
          '## Steps\n1. \n2. \n3. \n\n'
          '## Notes\n\n',
    ),
    checklist: true,
  ),
];
