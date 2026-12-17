import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/features/chat/domain/usecases/identify_linked_ticket.dart';

void main() {
  const identify = IdentifyLinkedTicket();

  test('every spelling of a link names the same ticket', () {
    const zentao = 'https://zt.example.com/zentao';
    final bug = identify('$zentao/bug-view-6466.html');
    expect(bug, isNotNull);
    expect(identify('$zentao/index.php?m=bug&f=view&bugID=6466'), bug);
    expect(identify('$zentao/task-view-6466.html'), isNot(bug));
    expect(
      identify('https://other.example.com/zentao/bug-view-6466.html'),
      isNot(bug),
    );

    const gitlab = 'https://gitlab.example.com';
    final request = identify('$gitlab/App/mobile/-/merge_requests/482');
    expect(request, isNotNull);
    expect(identify('$gitlab/app/mobile/-/merge_requests/482/diffs'), request);
    expect(identify('$gitlab/app/mobile/-/issues/482'), isNot(request));
  });

  test('GitHub leads to one item by either address', () {
    const repo = 'https://github.com/acme/app';
    expect(identify('$repo/issues/12'), identify('$repo/pull/12'));
  });

  test('a page that is no ticket has no identity', () {
    expect(identify('https://example.com/doc'), isNull);
  });
}
