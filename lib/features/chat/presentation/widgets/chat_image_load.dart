import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/result.dart';
import '../../domain/value_objects/message_content.dart';
import '../providers/chat_providers.dart';

/// How far an image's original has come: the best copy to show meanwhile
/// ([bytes]: its preview, then itself) and the share downloaded (0–1; null
/// before the first bytes).
typedef ChatImageLoad = ({
  Uint8List? bytes,
  bool loading,
  bool complete,
  bool failed,
  double? progress,
});

ChatImageLoad watchChatImage(
  WidgetRef ref, {
  required String accountId,
  required ImageContent image,
}) {
  Result<Uint8List>? load({required bool thumbnail}) => ref
      .watch(
        chatAttachmentProvider((
          accountId: accountId,
          content: image,
          thumbnail: thumbnail,
        )),
      )
      .value;
  final full = load(thumbnail: false);
  final preview = load(thumbnail: true);
  final loading = full == null;
  return (
    bytes: full?.valueOrNull ?? preview?.valueOrNull,
    loading: loading,
    complete: full is Ok,
    failed: full is Err,
    progress: loading
        ? ref
              .watch(
                chatDownloadProgressProvider((
                  accountId: accountId,
                  content: image,
                )),
              )
              .value
        : null,
  );
}
