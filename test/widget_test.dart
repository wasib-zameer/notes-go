import 'package:flutter_test/flutter_test.dart';
import 'package:notes_go/core/utils/text.dart';

void main() {
  test('slugify makes clean public slugs', () {
    expect(slugify('Half-baked app ideas'), 'half-baked-app-ideas');
    expect(slugify("Grandma's chai, measured properly"), 'grandmas-chai-measured-properly');
    expect(slugify('   '), 'note');
  });

  test('markdown is stripped for previews', () {
    expect(mdToPlain('## Title\n- **Bold** and [a link](https://x.y)'), 'Title\nBold and a link');
  });

  test('lock keys depend on slug and password', () {
    expect(lockKeyFor('a', 'pw'), isNot(lockKeyFor('b', 'pw')));
    expect(lockKeyFor('a', 'pw'), lockKeyFor('a', 'pw'));
  });
}
