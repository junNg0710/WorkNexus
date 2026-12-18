import '../../core/error/failure.dart';
import '../../core/error/result.dart';
import '../../features/chat/domain/entities/chat_message.dart';
import '../../features/chat/domain/entities/chat_user.dart';
import '../../features/chat/domain/repositories/chat_repository.dart';
import '../../features/chat/domain/usecases/preview_message_text.dart';
import '../../features/chat/domain/usecases/resolve_chat_title.dart';
import '../../features/chat/domain/value_objects/message_content.dart';
import '../../tools/zentao/domain/entities/zentao_chat_hit.dart';
import '../../tools/zentao/domain/entities/zentao_person.dart';
import '../../tools/zentao/domain/repositories/zentao_chat_search.dart';

/// Lets ZenTao Spotlight search the chat's stored messages and people without
/// depending on the chat feature: the composition root is the one place that
/// knows both.
class ChatZenTaoChatSearch implements ZenTaoChatSearch {
  const ChatZenTaoChatSearch(this._chats);

  final ChatRepository _chats;

  @override
  Future<Result<List<ZenTaoChatHit>>> search(
    String accountId,
    String query, {
    required int limit,
  }) async {
    final found = await _chats.searchMessages(
      accountId,
      query: query,
      limit: limit,
    );
    switch (found) {
      case Err(:final failure):
        return Err(failure);
      case Ok(value: final messages):
        if (messages.isEmpty) return const Ok([]);
        try {
          final chats = await _chats.watchConversations(accountId).first;
          final users = await _chats.watchUsers(accountId).first;
          final chatsById = {for (final c in chats) c.gid: c};
          final usersById = {for (final u in users) u.userId: u};
          return Ok([
            for (final m in messages)
              if (_text(m) case final text?)
                ZenTaoChatHit(
                  accountId: accountId,
                  chatGid: m.chatGid,
                  text: text,
                  sentAt: m.sentAt,
                  chatName: switch (chatsById[m.chatGid]) {
                    final chat? => const ResolveChatTitle()(chat, usersById),
                    null => null,
                  },
                  senderName: switch (usersById[m.senderId]) {
                    final ChatUser user => ResolveChatTitle.nameOf(user),
                    null => null,
                  },
                  serverId: m.serverId,
                ),
          ]);
        } on Exception catch (error) {
          return Err(
            StorageFailure('Could not read chats and members', cause: error),
          );
        }
    }
  }

  @override
  Future<Result<List<ZenTaoPerson>>> people(String accountId) async {
    try {
      final users = await _chats.watchUsers(accountId).first;
      return Ok([
        for (final u in users)
          if (!u.deleted)
            ZenTaoPerson(
              accountId: accountId,
              userId: u.userId,
              login: u.account,
              name: ResolveChatTitle.nameOf(u),
              avatarUrl: u.avatarUrl,
              role: u.role,
            ),
      ]);
    } on Exception catch (error) {
      return Err(StorageFailure('Could not read chat members', cause: error));
    }
  }

  /// The message on one line, as the chat list previews it.
  static String? _text(ChatMessage m) => switch (m.content) {
    TextContent(:final text, :final markdown) => const PreviewMessageText()(
      text,
      markdown: markdown,
    ),
    _ => null,
  };
}
