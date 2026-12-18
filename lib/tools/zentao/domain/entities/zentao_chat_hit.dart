import 'package:freezed_annotation/freezed_annotation.dart';

part 'zentao_chat_hit.freezed.dart';

/// A ZenTao chat message stored on this device that matched a search.
@freezed
abstract class ZenTaoChatHit with _$ZenTaoChatHit {
  const factory ZenTaoChatHit({
    required String accountId,
    required String chatGid,

    /// The message as plain text (mentions as `@Name`).
    required String text,
    required DateTime sentAt,

    /// Null when the chat is only known by a generic label.
    String? chatName,
    String? senderName,

    /// The server's id for the message, to scroll to it; null while it is
    /// still being sent.
    int? serverId,
  }) = _ZenTaoChatHit;
}
