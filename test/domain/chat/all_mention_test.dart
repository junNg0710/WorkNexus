import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/features/chat/domain/value_objects/all_mention.dart';

List<String> _found(String text) => [
  for (final m in allMentionsIn(text)) text.substring(m.start, m.end),
];

void main() {
  test('@all, @All and @ALL on their own call everyone', () {
    expect(_found('@all xem giúp'), ['@all']);
    expect(_found('Nhờ @All review'), ['@All']);
    expect(_found('họp lúc 3h @ALL'), ['@ALL']);
    expect(_found('(@all), @all: @all. @all!'), [
      '@all',
      '@all',
      '@all',
      '@all',
    ]);
    expect(_found('dòng 1\n@all dòng 2'), ['@all']);
  });

  test('not inside a word, an address or a path', () {
    for (final text in [
      'team@all.vn',
      'xin chào@all',
      'cảmơnạ@all',
      '@allen',
      '@alls',
      '@all_hands',
      '@all-hands',
      '@all.vn',
      'docs/@all',
      '@@all',
      '@aLL',
    ]) {
      expect(_found(text), isEmpty, reason: text);
    }
  });

  test('not in code, a link or a web address', () {
    for (final text in [
      'gõ `@all` để gọi',
      '```\n@all\n```',
      '[@all](https://example.com)',
      'https://example.com/u/@all xem',
      '[@All](@#12) xem',
    ]) {
      expect(_found(text), isEmpty, reason: text);
    }
    expect(_found('`code` rồi @all'), ['@all']);
  });
}
