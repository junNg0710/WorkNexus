import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/error/result.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/usecases/is_sticker_attachment.dart';
import '../../domain/value_objects/message_content.dart';
import '../providers/chat_providers.dart';
import '../providers/chat_shared_attachments_providers.dart';
import 'attachment_download.dart';
import 'attachment_download_badge.dart';
import 'chat_image_viewer.dart';
import 'chat_media_frame.dart';

/// Box an inline image is fitted into (its aspect ratio is kept).
const double _kImageMaxSide = 360;

/// Placeholder size while an image loads (keeps the list from jumping).
const double _kImagePlaceholderHeight = 180;
const double _kImagePlaceholderWidth = 280;

/// An image without a bubble, rounded, with a line round it unless it is a
/// sticker. A photo's box is sized from the width and height the message
/// carries before any byte arrives, so the list does not jump. A sticker
/// always takes the same square ([AppSizes.chatSticker]), whatever size it
/// was sent at (the sets went out at 128, 200 or 256), so stickers match. Inline it shows the server's thumbnail when there is one; until the
/// original is downloaded a badge shows its size, and a tap downloads it and
/// then opens the viewer (if the image is still on screen).
class ChatImageBody extends ConsumerWidget {
  const ChatImageBody({
    super.key,
    required this.accountId,
    required this.message,
    required this.image,
  });

  final String accountId;
  final ChatMessage message;
  final ImageContent image;

  /// A photo's display size: scaled down (never up) into the max box, or a
  /// fixed placeholder when the sender did not record a size.
  Size get _photoSize {
    final w = image.width;
    final h = image.height;
    if (w == null || h == null || w <= 0 || h <= 0) {
      return const Size(_kImagePlaceholderWidth, _kImagePlaceholderHeight);
    }
    final scale = [
      1.0,
      _kImageMaxSide / w,
      _kImageMaxSide / h,
    ].reduce((a, b) => a < b ? a : b);
    return Size(w * scale, h * scale);
  }

  /// The chat's loaded images, for previous/next in the viewer.
  void _openViewer(BuildContext context, WidgetRef ref) {
    final messages =
        ref
            .read(
              chatMessagesProvider((
                accountId: accountId,
                chatGid: message.chatGid,
              )),
            )
            .value ??
        const <ChatMessage>[];
    final images = [
      for (final m in messages)
        if (!m.deleted && m.content is ImageContent) m.content as ImageContent,
    ];
    final index = images.indexOf(image);
    ChatImageViewer.show(
      context,
      accountId: accountId,
      images: index < 0 ? [image] : images,
      initialIndex: index < 0 ? 0 : index,
      chatGid: message.chatGid,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final radius = ChatMediaFrame.radiusOf(context);
    final isSticker =
        ref.watch(stickerAttachmentTestProvider).value ??
        const IsStickerAttachment();
    final sticker = isSticker(image);
    final lined = !sticker;
    final size = sticker ? Size.square(context.sizes.chatSticker) : _photoSize;
    // A sticker is shown whole in its square; a photo fills its box.
    final fit = sticker ? BoxFit.contain : BoxFit.cover;
    final cacheWidth = (size.width * MediaQuery.devicePixelRatioOf(context))
        .round();
    // An own image not uploaded yet has no file on the server: it shows the
    // picked bytes while it is sent (no progress over them).
    final local = image.fileId == 0 && message.sendState != SendState.sent
        ? ref.watch(chatPendingUploadBytesProvider(message.gid))
        : null;
    if (local != null) {
      return ChatMediaFrame(
        lined: lined,
        child: SizedBox.fromSize(
          size: size,
          child: Image.memory(
            local,
            fit: fit,
            gaplessPlayback: true,
            cacheWidth: cacheWidth,
          ),
        ),
      );
    }
    final bytes = ref.watch(
      chatAttachmentProvider((
        accountId: accountId,
        content: image,
        thumbnail: true,
      )),
    );
    final Widget child = switch (bytes) {
      // Decoded at display size: full-size decodes of every image passing
      // by make fast scrolling stutter.
      AsyncData(value: Ok(:final value)) => Image.memory(
        value,
        fit: fit,
        gaplessPlayback: true,
        cacheWidth: cacheWidth,
      ),
      AsyncData(value: Err()) || AsyncError() => ColoredBox(
        color: c.surface,
        child: Center(
          child: Icon(LucideIcons.imageOff300, color: c.textTertiary),
        ),
      ),
      _ => ColoredBox(color: c.skeleton),
    };
    return InkWell(
      mouseCursor: WidgetStateMouseCursor.clickable,
      borderRadius: radius,
      onTap: () => openAttachment(
        context,
        ref,
        accountId: accountId,
        content: image,
        open: () async => _openViewer(context, ref),
      ),
      child: ChatMediaFrame(
        lined: lined,
        child: SizedBox.fromSize(
          size: size,
          child: Stack(
            fit: StackFit.expand,
            children: [
              child,
              // Without a server thumbnail the inline image is the original.
              if (image.hasThumb)
                Positioned(
                  left: context.spacing.md,
                  bottom: context.spacing.md,
                  child: AttachmentDownloadBadge(
                    accountId: accountId,
                    content: image,
                    size: image.size,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
