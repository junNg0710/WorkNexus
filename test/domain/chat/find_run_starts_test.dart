import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_message.dart';
import 'package:work_nexus/features/chat/domain/usecases/find_run_starts.dart';
import 'package:work_nexus/features/chat/domain/value_objects/message_content.dart';

/// "7:40" from [sender], under that as its gid.
ChatMessage _at(String time, {int sender = 1, bool notice = false}) {
  final [hour, minute] = time.split(':').map(int.parse).toList();
  return ChatMessage(
    accountId: 'a',
    gid: time,
    chatGid: 'c',
    senderId: sender,
    sentAt: DateTime(2026, 10, 13, hour, minute),
    content: const MessageContent.text('x'),
    isMine: false,
    isNotice: notice,
  );
}

void main() {
  const starts = FindRunStarts();

  test('counted from its first message, a run is five minutes long', () {
    final day = [
      for (final t in ['7:40', '7:41', '7:44', '7:58', '8:24', '8:25']) _at(t),
    ];
    expect(starts(day, fromFirst: true), {'7:40', '7:58', '8:24'});
  });

  test('someone writing every four minutes is one run only where a pause '
      'ends it', () {
    final talk = [
      for (final t in ['7:00', '7:04', '7:08', '7:12', '7:16']) _at(t),
    ];
    expect(starts(talk, fromFirst: false), {'7:00'});
    expect(starts(talk, fromFirst: true), {'7:00', '7:08', '7:16'});
  });

  test('another sender, a notice or something in between ends a run', () {
    expect(
      starts([
        _at('7:00'),
        _at('7:01', sender: 2),
        _at('7:02', sender: 2),
        _at('7:03', sender: 2, notice: true),
        _at('7:04', sender: 2),
        null,
        _at('7:05', sender: 2),
      ], fromFirst: true),
      {'7:00', '7:01', '7:03', '7:04', '7:05'},
    );
  });

  test('older messages loaded over the oldest one count its run from them', () {
    final shown = [_at('7:04'), _at('7:08')];
    expect(starts(shown, fromFirst: true), {'7:04'});
    expect(starts([_at('7:02'), ...shown], fromFirst: true), {'7:02', '7:08'});
  });
}
