import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notes_go/core/theme/app_theme.dart';
import 'package:notes_go/core/utils/markdown.dart';
import 'package:notes_go/core/widgets/tick_box.dart';

/// "|" marks the caret.
TextEditingValue v(String s) {
  final at = s.indexOf('|');
  return TextEditingValue(
    text: s.replaceFirst('|', ''),
    selection: TextSelection.collapsed(offset: at),
  );
}

String show(TextEditingValue x) =>
    x.selection.isCollapsed ? x.text.replaceRange(x.selection.baseOffset, x.selection.baseOffset, '|') : x.text;

/// What the field ends up with after typing Enter at the caret.
String enter(String s, {bool rich = true}) {
  final c = MarkdownEditingController()..rich = rich;
  final old = v(s);
  final at = old.selection.baseOffset;
  final typed = TextEditingValue(
    text: old.text.replaceRange(at, at, '\n'),
    selection: TextSelection.collapsed(offset: at + 1),
  );
  return show(c.listFormatter.formatEditUpdate(old, typed));
}

/// What the field ends up with after Backspace at the caret.
String backspace(String s, {bool rich = true}) {
  final c = MarkdownEditingController()..rich = rich;
  final old = v(s);
  final at = old.selection.baseOffset;
  final typed = TextEditingValue(
    text: old.text.replaceRange(at - 1, at, ''),
    selection: TextSelection.collapsed(offset: at - 1),
  );
  return show(c.listFormatter.formatEditUpdate(old, typed));
}

void main() {
  group('Enter continues lists', () {
    test('bullets, tick boxes, numbers and quotes', () {
      expect(enter('- milk|'), '- milk\n- |');
      expect(enter('* milk|'), '* milk\n* |');
      expect(enter('- [x] eggs|'), '- [x] eggs\n- [ ] |', reason: 'the new box starts unticked');
      expect(enter('- [ ] eggs|'), '- [ ] eggs\n- [ ] |');
      expect(enter('9. nine|'), '9. nine\n10. |');
      expect(enter('1) one|'), '1) one\n2) |');
      expect(enter('> said|'), '> said\n> |');
      expect(enter('  - nested|'), '  - nested\n  - |');
    });

    test('splits an item at the caret', () {
      expect(enter('- ab|cd'), '- ab\n- |cd');
      expect(enter('- [ ] ab|cd'), '- [ ] ab\n- [ ] |cd');
    });

    test('numbers after the new item move up', () {
      expect(enter('1. a|\n2. b\n3. c\n\nafter'), '1. a\n2. |\n3. b\n4. c\n\nafter');
      expect(enter('1. a|\n   - sub\n2. b'), '1. a\n2. |\n   - sub\n3. b', reason: 'nested lines are skipped');
    });

    test('Enter on an empty item ends the list, or steps out one level', () {
      expect(enter('- milk\n- |'), '- milk\n|');
      expect(enter('- milk\n- [ ] |'), '- milk\n|');
      expect(enter('1. a\n2. |'), '1. a\n|');
      expect(enter('> |'), '|');
      expect(enter('- a\n  - |'), '- a\n- |');
    });

    test('plain lines and a caret before the marker get a plain newline', () {
      expect(enter('hello|'), 'hello\n|');
      expect(enter('|- milk'), '\n|- milk');
      expect(enter('## Title|'), '## Title\n|');
    });

    test('also works in Markdown mode', () {
      expect(enter('- milk|', rich: false), '- milk\n- |');
    });
  });

  group('Backspace after a marker removes all of it', () {
    test('tick boxes and bullets go in one press', () {
      expect(backspace('- [ ] |milk'), '|milk');
      expect(backspace('- [x] |milk'), '|milk');
      expect(backspace('- |milk'), '|milk');
      expect(backspace('a\n- [ ] |'), 'a\n|');
      expect(backspace('  - |milk'), '  |milk', reason: 'the indent stays');
    });

    test('numbers and quotes only from the first word', () {
      expect(backspace('2. |two'), '|two');
      expect(backspace('> |q'), '|q');
      expect(backspace('12|. x'), '1|. x', reason: 'editing the number itself is normal');
    });

    test('everything else is a normal Backspace', () {
      expect(backspace('- milk|'), '- mil|');
      expect(backspace('- a\n|- b'), '- a|- b', reason: 'joining lines');
      expect(backspace('hello|'), 'hell|');
      expect(backspace('- [ ] |milk', rich: false), '- [ ]|milk', reason: 'Markdown mode shows the characters');
    });
  });

  group('caret', () {
    test('never rests inside a drawn bullet or tick box', () {
      final c = MarkdownEditingController(text: 'x\n- [ ] milk');
      c.selection = const TextSelection.collapsed(offset: 5); // between "[" and " "
      expect(c.selection.baseOffset, 8, reason: 'lands before "milk"');
      c.selection = const TextSelection.collapsed(offset: 7); // moving left from "milk"
      expect(c.selection.baseOffset, 2, reason: 'jumps before the box');
      c.selection = const TextSelection.collapsed(offset: 3); // moving right from there
      expect(c.selection.baseOffset, 8);
    });

    test('is left alone in Markdown mode and inside numbers', () {
      final c = MarkdownEditingController(text: '- [ ] milk')..rich = false;
      c.selection = const TextSelection.collapsed(offset: 3);
      expect(c.selection.baseOffset, 3);
      final n = MarkdownEditingController(text: '12. x');
      n.selection = const TextSelection.collapsed(offset: 1);
      expect(n.selection.baseOffset, 1);
    });
  });

  group('toolbar', () {
    test('toggleCheckAt ticks one line and keeps the caret', () {
      final c = MarkdownEditingController(text: 'Shop\n- [ ] milk\n- [x] eggs');
      c.selection = const TextSelection.collapsed(offset: 2);
      c.toggleCheckAt(5);
      expect(c.text, 'Shop\n- [x] milk\n- [x] eggs');
      c.toggleCheckAt(16);
      expect(c.text, 'Shop\n- [x] milk\n- [ ] eggs');
      expect(c.selection.baseOffset, 2);
      c.toggleCheckAt(2); // not a line start
      expect(c.text, 'Shop\n- [x] milk\n- [ ] eggs');
    });

    test('bullets replace tick boxes; tick boxes keep indents', () {
      final c = MarkdownEditingController(text: '- [ ] milk');
      c.togglePrefix('- ');
      expect(c.text, '- milk');
      c.togglePrefix('- ');
      expect(c.text, 'milk');

      final d = MarkdownEditingController(text: 'a\n\n  - b');
      d.selection = TextSelection(baseOffset: 0, extentOffset: d.text.length);
      d.toggleChecklist();
      expect(d.text, '- [ ] a\n\n  - [ ] b', reason: 'blank lines in a selection stay blank');
      d.selection = TextSelection(baseOffset: 0, extentOffset: d.text.length);
      d.toggleChecklist();
      expect(d.text, 'a\n\n  b');

      final e = MarkdownEditingController(text: 'one\ntwo');
      e.selection = TextSelection(baseOffset: 0, extentOffset: e.text.length);
      e.togglePrefix('1. ', numbered: true);
      expect(e.text, '1. one\n2. two');
    });
  });

  group('hidden markdown marks (Write mode)', () {
    test('Backspace deletes the letter you see, not a hidden mark', () {
      expect(backspace('**bold**|'), '**bol|**');
      expect(backspace('a **|bold**'), 'a|**bold**');
      expect(backspace('[link](https://x.y)|'), '[lin|](https://x.y)');
      expect(backspace('**bold** and|'), '**bold** an|');
      expect(backspace('**bold**|', rich: false), '**bold*|', reason: 'Markdown mode shows the characters');
    });

    test('deleting the last letter removes the whole format', () {
      expect(backspace('**b**|'), '|');
      expect(backspace('x `c`|'), 'x |');
      expect(backspace('x [l](u)|'), 'x |');
      expect(backspace('- **b**|'), '- |');
    });

    test('Backspace at the start of a heading or item removes its marker', () {
      expect(backspace('## |Title'), '|Title');
      expect(backspace('- **|bold**'), '|**bold**');
      expect(backspace('1. **|bold**'), '|**bold**');
    });

    test('Enter keeps formats whole', () {
      expect(enter('**bo|ld**'), '**bo**\n**|ld**');
      expect(enter('_it|al_'), '_it_\n_|al_');
      expect(enter('**bold|**'), '**bold**\n|');
      expect(enter('- **bold|**'), '- **bold**\n- |');
      expect(enter('[li|nk](u)'), '[li\n|nk](u)', reason: 'links are not split');
    });

    test('Enter at the start of a heading adds a line above it', () {
      expect(enter('## |Title'), '\n## |Title');
      expect(enter('## |'), '|');
      expect(enter('## Ti|tle'), '## Ti\n|tle');
    });

    test('the caret steps over hidden marks', () {
      final c = MarkdownEditingController(text: 'x\n**bold**');
      c.selection = const TextSelection.collapsed(offset: 3);
      expect(c.selection.baseOffset, 4, reason: 'after the opening **');
      c.selection = const TextSelection.collapsed(offset: 3);
      expect(c.selection.baseOffset, 2, reason: 'moving left: before it');

      final h = MarkdownEditingController(text: 'x\n## Title');
      h.selection = const TextSelection.collapsed(offset: 2);
      expect(h.selection.baseOffset, 5, reason: 'never in front of the hidden ##');
      h.selection = const TextSelection.collapsed(offset: 4);
      expect(h.selection.baseOffset, 1, reason: 'moving left: up to the line above');
    });

    test('code fences', () {
      expect(backspace('```|\n\n```'), '|', reason: 'an empty block goes away');
      expect(backspace('```\nx\n```|'), '```\nx|\n```', reason: 'into the block');
      expect(backspace('```|\nx\n```'), '|```\nx\n```', reason: 'a block with code stays');
      expect(backspace('a\n|```\nx\n```'), 'a|\n```\nx\n```', reason: 'never glued to the line above');
      expect(backspace('```\nx\n```\n|y'), '```\nx\n```|\ny');
      expect(backspace('```py|\nx\n```'), '```p|\nx\n```', reason: 'the language is plain text');
      expect(enter('```\nx|\n```'), '```\nx\n|\n```', reason: 'no list tricks inside code');
    });

    test('B / I / code toggle off the format around the caret', () {
      final c = MarkdownEditingController(text: 'a **bold** b');
      c.selection = const TextSelection.collapsed(offset: 8); // end of "bold"
      c.wrap('**');
      expect(c.text, 'a **bold** b');
      expect(c.selection.baseOffset, 10, reason: 'typing after it is plain');
      c.selection = const TextSelection.collapsed(offset: 6);
      c.wrap('**');
      expect(c.text, 'a bold b');
      expect(c.selection.baseOffset, 4, reason: 'same letter');

      final d = MarkdownEditingController(text: '**bold**');
      d.selection = const TextSelection(baseOffset: 0, extentOffset: 8);
      d.wrap('**');
      expect(d.text, 'bold');
      expect((d.selection.start, d.selection.end), (0, 4));

      final e = MarkdownEditingController(text: 'say hi');
      e.selection = const TextSelection(baseOffset: 4, extentOffset: 6);
      e.insertCode();
      expect(e.text, 'say `hi`');
      e.insertCode();
      expect(e.text, 'say hi');
    });
  });

  testWidgets('Write mode never shows markdown characters, and offsets still line up', (tester) async {
    const md = '## Head\n**b** _i_ `c` [l](https://u.v)\n- [ ] t\n- d\n> q\n```\ncode\n```\nend';
    final c = MarkdownEditingController(text: md);
    late TextSpan span;
    await tester.pumpWidget(NgTheme(
      c: NgPalette.light,
      dark: false,
      grain: false,
      handTitles: true,
      child: Builder(builder: (context) {
        span = c.buildTextSpan(context: context, withComposing: false);
        return const SizedBox();
      }),
    ));
    expect(span.toPlainText(includeSemanticsLabels: false).length, md.length,
        reason: 'one character per stored character (drawn marks count as one)');
    final shown = StringBuffer();
    span.visitChildren((s) {
      if (s is TextSpan && s.text != null && s.style?.fontSize != hiddenMarkStyle.fontSize) shown.write(s.text);
      return true;
    });
    expect(shown.toString(), isNot(anyOf(contains('**'), contains('`'), contains('#'), contains(']('), contains('['))));
    expect(shown.toString(), contains('code'));
  });

  testWidgets('tapping a drawn tick box ticks it without focusing the field', (tester) async {
    final c = MarkdownEditingController(text: 'Shop\n- [ ] milk\n- [x] eggs\n- bread');
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: TextField(
          controller: c,
          focusNode: focus,
          maxLines: null,
          inputFormatters: [c.listFormatter],
        ),
      ),
    ));
    final boxes = find.byType(TickBox);
    expect(boxes, findsNWidgets(2));
    expect(tester.widget<TickBox>(boxes.first).done, isFalse);

    await tester.tap(boxes.first);
    await tester.pump();
    expect(c.text, 'Shop\n- [x] milk\n- [x] eggs\n- bread');
    expect(focus.hasFocus, isFalse, reason: 'no keyboard for a tick');
    expect(tester.widget<TickBox>(find.byType(TickBox).first).done, isTrue);

    await tester.tap(find.byType(TickBox).last);
    await tester.pump();
    expect(c.text, 'Shop\n- [x] milk\n- [ ] eggs\n- bread');
  });
}
