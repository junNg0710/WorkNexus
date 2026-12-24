import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/features/chat/domain/usecases/name_linked_page.dart';

void main() {
  const name = NameLinkedPage();

  test("keeps the page's own title, and the host without www", () {
    expect(name('https://www.example.com/a/b', title: 'A sample page'), (
      host: 'example.com',
      title: 'A sample page',
    ));
  });

  test('without a title, names it by its path', () {
    expect(name('https://wiki.example.com/mobile/release-4-8'), (
      host: 'wiki.example.com',
      title: 'mobile/release-4-8',
    ));
    expect(name('https://wiki.example.com/mobile/release-4-8/', title: ' '), (
      host: 'wiki.example.com',
      title: 'mobile/release-4-8',
    ));
  });

  test('a title that is only the address counts as none', () {
    for (final title in [
      'https://wiki.example.com/docs/start',
      'wiki.example.com/docs/start',
      'http://www.wiki.example.com/docs/start/',
    ]) {
      expect(
        name('https://wiki.example.com/docs/start', title: title).title,
        'docs/start',
        reason: title,
      );
    }
  });

  test('decodes the path', () {
    expect(
      name('https://example.com/t%C3%A0i%20li%E1%BB%87u').title,
      'tài liệu',
    );
  });

  test('a broken escape is shown as written', () {
    expect(name('https://example.com/100%zz').title, '100%zz');
  });

  test('the host when there is no path', () {
    expect(name('https://www.example.com/'), (
      host: 'example.com',
      title: 'example.com',
    ));
  });
}
