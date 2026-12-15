import 'package:freezed_annotation/freezed_annotation.dart';

import 'provider_entity.dart';

part 'comment.freezed.dart';

/// Where a comment lives: a real provider comment, or a private local note.
enum CommentOrigin { provider, internalNote }

@freezed
abstract class Comment with _$Comment {
  const factory Comment({
    required String id,
    required String ticketId,
    required String authorName,
    required String body,
    required DateTime createdAt,
    @Default(CommentOrigin.provider) CommentOrigin origin,
    @Default(true) bool synced,

    /// Files attached beside the text (ZenTao), not the images inside it.
    @Default(<TicketAttachment>[]) List<TicketAttachment> attachments,
  }) = _Comment;
}
