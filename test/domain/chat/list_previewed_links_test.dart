import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_message.dart';
import 'package:work_nexus/features/chat/domain/usecases/list_previewed_links.dart';
import 'package:work_nexus/features/chat/domain/value_objects/message_content.dart';
import 'package:work_nexus/features/chat/domain/value_objects/web_links.dart';

const _zentao = 'https://zt.example.com/zentao';
const _gitlab = 'https://gitlab.example.com/app/mobile/-';

PreviewedLinks _of(String text, {bool deleted = false}) =>
    const ListPreviewedLinks()(
      ChatMessage(
        accountId: 'a',
        chatGid: 'c',
        gid: 'm',
        senderId: 2,
        sentAt: DateTime(2026, 5),
        content: MessageContent.text(text),
        isMine: false,
        deleted: deleted,
      ),
    );

void main() {
  test('sorts what a message links by the card it gets, whatever the order '
      'it was written in', () {
    final links = _of(
      'https://example.com/doc $_zentao/story-view-9.html '
      '$_gitlab/issues/3 $_zentao/bug-view-1.html https://example.com/two '
      '$_gitlab/merge_requests/4',
    );
    expect(links.flows, [
      '$_zentao/bug-view-1.html',
      '$_gitlab/merge_requests/4',
    ]);
    expect(links.items, ['$_zentao/story-view-9.html', '$_gitlab/issues/3']);
    expect(links.page, 'https://example.com/doc', reason: 'the first alone');
    expect(links.isNotEmpty, isTrue);
  });

  test('a story linked twice, under two addresses, is one card', () {
    final links = _of(
      '$_zentao/story-view-9.html '
      '$_zentao/index.php?m=story&f=view&storyID=9',
    );
    expect(links.items, ['$_zentao/story-view-9.html']);
  });

  test('a GitHub pull request linked as an issue too is one card', () {
    const repo = 'https://github.com/acme/app';
    final links = _of('$repo/issues/12 $repo/pull/12 $repo/issues/13');
    expect(links.flows, ['$repo/pull/12']);
    expect(links.items, ['$repo/issues/13']);
  });

  test('shows a few stories and issues at most', () {
    final links = _of(
      [for (var i = 1; i < 9; i++) '$_gitlab/issues/$i'].join(' '),
    );
    expect(links.items, hasLength(ListPreviewedLinks.maxItems));
  });

  test('has nothing for plain words and for a message taken back', () {
    expect(_of('plain words').isEmpty, isTrue);
    expect(_of('$_zentao/bug-view-1.html', deleted: true).isEmpty, isTrue);
  });

  test('tells a YouTube video from what else is there', () {
    bool video(String url) => isYouTubeVideo(Uri.parse(url));
    for (final url in const [
      'https://youtu.be/abc',
      'https://www.youtube.com/watch?v=abc&t=10',
      'https://m.youtube.com/shorts/abc',
      'https://youtube.com/live/abc',
      'https://www.youtube.com/embed/abc',
    ]) {
      expect(video(url), isTrue, reason: url);
    }
    for (final url in const [
      'https://youtu.be/',
      'https://www.youtube.com/@channel',
      'https://www.youtube.com/watch',
      'https://www.youtube.com/results?search_query=abc',
      'https://www.youtube.com/shorts',
      'https://notyoutube.com/watch?v=abc',
    ]) {
      expect(video(url), isFalse, reason: url);
    }
  });
}
