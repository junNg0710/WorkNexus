import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/features/app_update/domain/usecases/clean_release_notes.dart';

void main() {
  const clean = CleanReleaseNotes();

  test('drops who made each change and the links to the repository', () {
    const notes = '''
## What's Changed
* fix(chat): keep the scroll position by @someone in https://github.com/acme/app/pull/12
* feat: a new board view by @other-dev in https://github.com/acme/app/pull/13


**Full Changelog**: https://github.com/acme/app/compare/v1.0.0...v1.1.0''';

    expect(
      clean(notes),
      "## What's Changed\n"
      '* fix(chat): keep the scroll position\n'
      '* feat: a new board view',
    );
  });

  test('drops the new contributors section', () {
    const notes = '''
## What's Changed
* fix: faster start by @someone in https://github.com/acme/app/pull/3

## New Contributors
* @someone made their first contribution in https://github.com/acme/app/pull/3

**Full Changelog**: https://github.com/acme/app/compare/v1.0.0...v1.0.1''';

    expect(clean(notes), "## What's Changed\n* fix: faster start");
  });

  test('drops the lines about the team-only feature', () {
    const notes = '''
## What's Changed
* feat(panic-switch): a sticker switches apps by @someone in https://github.com/acme/app/pull/7
* feat: Thầy vô follow-ups and settings pages by @someone in https://github.com/acme/app/pull/8
* fix(chat): stickers at a smaller size by @someone in https://github.com/acme/app/pull/9''';

    expect(
      clean(notes),
      "## What's Changed\n* fix(chat): stickers at a smaller size",
    );
  });

  test('a release with nothing left says nothing', () {
    const notes = '''
## What's Changed
* feat(panic-switch): a sticker switches apps by @someone in https://github.com/acme/app/pull/7


**Full Changelog**: https://github.com/acme/app/compare/v1.0.0...v1.1.0''';

    expect(clean(notes), isEmpty);
  });

  test('leaves hand-written notes as they are', () {
    const notes = '- Faster sync\n- Fixed the tray icon';
    expect(clean(notes), notes);
  });
}
