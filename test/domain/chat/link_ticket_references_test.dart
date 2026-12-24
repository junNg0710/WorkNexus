import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/features/chat/domain/usecases/link_ticket_references.dart';
import 'package:work_nexus/features/chat/domain/value_objects/ticket_reference.dart';

void main() {
  List<TicketReference?> found(String text) => [
    for (final m in RegExp(ticketReferencePattern).allMatches(text))
      ticketReferenceOf(m),
  ];

  group('a ticket named in text', () {
    test('is found however it is written', () {
      for (final text in [
        'Bug 1092 đã sửa xong',
        'xem giúp em bug #1092 nhé',
        'BUG#1092,',
        '(bug-1092)',
        'Đã fix bug 1092.',
      ]) {
        expect(found(text), [(type: 'bug', id: '1092')], reason: text);
      }
      expect(found('task 11548, story 301'), [
        (type: 'task', id: '11548'),
        (type: 'story', id: '301'),
      ]);
    });

    test('is not mistaken for other numbers and words', () {
      for (final text in [
        'bug 1, bug 2',
        'còn 1092 bug',
        'debug 1092',
        'bug 1092.5',
        'bug 10921092109',
        'https://zt.example.com/bug-1092',
        'bugs 1092',
        'bug\n1092',
      ]) {
        expect(found(text), isEmpty, reason: text);
      }
    });
  });

  group('LinkTicketReferences', () {
    const link = LinkTicketReferences();

    test('links a named ticket, keeping its words', () {
      expect(
        link('**Bug 1092** xong, còn task #11548'),
        '**[Bug 1092](@bug#1092)** xong, còn [task #11548](@task#11548)',
      );
    });

    test('leaves code, addresses and links as written', () {
      for (final text in [
        '`bug 1092`',
        '``a ` bug 1092``',
        '```\nbug 1092\n```',
        '```\nbug 1092',
        '[Bug 1092](https://zt.example.com/bug-view-1092.html)',
        '[\\[UI\\] bug 1092](https://zt.example.com/a "bug 1092")',
        '<https://zt.example.com/?q=bug 1092>'.replaceAll(' ', '-'),
        'https://zt.example.com/bug-1092',
        'không có gì',
      ]) {
        expect(link(text), text, reason: text);
      }
    });

    test('reads its own links back, and no others', () {
      expect(LinkTicketReferences.parse('@bug#1092'), (
        type: 'bug',
        id: '1092',
      ));
      expect(LinkTicketReferences.parse('@#24'), isNull);
      expect(LinkTicketReferences.parse('https://a.com'), isNull);
    });
  });
}
