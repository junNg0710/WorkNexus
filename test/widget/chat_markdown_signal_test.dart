import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_text_labels.dart';

void main() {
  test('a link whose text holds brackets looks like Markdown', () {
    expect(
      chatLooksLikeMarkdown(
        r'[Bug #1 · \[UI\] title](https://x.dev/bug-view-1.html)',
      ),
      isTrue,
    );
  });

  test('a mention is not taken for a Markdown link', () {
    expect(chatLooksLikeMarkdown('[@Thanh](https://x.dev) hi'), isFalse);
  });
}
