import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/result.dart';
import '../../../../core/platform/open_external.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/value_objects/message_content.dart';
import '../../domain/value_objects/sticker_file_name.dart';
import '../providers/chat_providers.dart';
import '../providers/chat_viewer_providers.dart';
import 'attachment_download.dart';
import 'chat_image_context_menu.dart';
import 'chat_image_load.dart';
import 'chat_image_stage.dart';
import 'chat_image_viewer_bar.dart';
import 'chat_image_zoom.dart';
import 'chat_media_source.dart';
import 'chat_media_strip.dart';
import 'chat_media_switch.dart';
import 'chat_media_viewer_frame.dart';
import 'chat_snack.dart';
import 'save_sticker_action.dart';

/// Zoom steps of the viewer's buttons and keys.
const double _kMinScale = 0.25;
const double _kMaxScale = 8;
const double _kZoomStep = 1.25;

/// The image viewer, a smaller window over the app (or, expanded, the whole
/// window; a tap outside closes it): zoom (wheel, pinch, buttons, double-click),
/// pan, rotate, previous/next through the chat's images, copy, save and
/// open in the default app. Keys: ←/→, +/−, 0 (fit), R (rotate), Esc.
class ChatImageViewer extends ConsumerStatefulWidget {
  const ChatImageViewer({
    super.key,
    required this.accountId,
    required this.images,
    required this.initialIndex,
    this.chatGid,
  });

  final String accountId;
  final List<ImageContent> images;
  final int initialIndex;

  /// The chat the images are from: its photos and videos then show in a
  /// strip along the bottom, and previous/next go through all its photos.
  final String? chatGid;

  static Future<void> show(
    BuildContext context, {
    required String accountId,
    required List<ImageContent> images,
    required int initialIndex,
    String? chatGid,
  }) => showDialog<void>(
    context: context,
    barrierColor: context.colors.scrim.withValues(
      alpha: kChatViewerBarrierAlpha,
    ),
    builder: (_) => ChatImageViewer(
      accountId: accountId,
      images: images,
      initialIndex: initialIndex,
      chatGid: chatGid,
    ),
  );

  @override
  ConsumerState<ChatImageViewer> createState() => _ChatImageViewerState();
}

class _ChatImageViewerState extends ConsumerState<ChatImageViewer> {
  final _transform = TransformationController();
  late ImageContent _image = widget.images[widget.initialIndex];
  int _turns = 0;

  /// The images previous/next go through: the chat's, once known.
  List<ImageContent> _images = const [];

  /// Size of the image area (below the bar), for zooming about its centre.
  Size _viewport = Size.zero;

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  void _go(int delta) {
    final next = indexOfChatMedia(_images, _image) + delta;
    if (next >= 0 && next < _images.length) _show(_images[next]);
  }

  void _show(ImageContent image) => setState(() {
    _image = image;
    _turns = 0;
    _transform.value = Matrix4.identity();
  });

  /// A strip pick: another photo shows here; a video opens the player in
  /// this viewer's place.
  void _pick(MessageContent media) {
    if (media case final ImageContent image) return _show(image);
    switchChatViewer(
      context,
      accountId: widget.accountId,
      media: media,
      chatGid: widget.chatGid,
    );
  }

  void _zoom(double factor) {
    final scale = _transform.value.getMaxScaleOnAxis();
    _transform.zoomAbout(
      _viewport.center(Offset.zero),
      factor: (scale * factor).clamp(_kMinScale, _kMaxScale) / scale,
    );
  }

  /// The original's pixel size, when the message says it.
  Size? get _originalSize => switch (_image) {
    ImageContent(:final width?, :final height?) when width > 0 && height > 0 =>
      Size(width.toDouble(), height.toDouble()),
    _ => null,
  };

  void _fit() => _transform.value = Matrix4.identity();

  void _rotate() => setState(() => _turns = (_turns + 1) % 4);

  /// Images saved as stickers while the viewer is open.
  final _stickers = <ImageContent>{};

  Future<void> _saveSticker(ImageContent image) async {
    final saved = await saveImageAsSticker(
      context,
      ref,
      accountId: widget.accountId,
      image: image,
    );
    if (saved && mounted) setState(() => _stickers.add(image));
  }

  Future<void> _copy() =>
      copyChatImage(context, ref, accountId: widget.accountId, image: _image);

  Future<void> _withFile(Future<void> Function(String path) use) async {
    final path = await ref
        .read(chatControllerProvider)
        .attachmentFile(widget.accountId, _image);
    if (!mounted) return;
    switch (path) {
      case Ok(:final value):
        await use(value);
      case Err(:final failure):
        showChatFailure(context, failure);
    }
  }

  Future<void> _save() => _withFile(
    (_) => saveAttachmentCopyAs(
      context,
      ref,
      accountId: widget.accountId,
      content: _image,
      name: StickerFileName.shown(_image.name),
    ),
  );

  Future<void> _openExternally() => _withFile(openExternally);

  @override
  Widget build(BuildContext context) {
    final load = watchChatImage(
      ref,
      accountId: widget.accountId,
      image: _image,
    );
    final chatGid = widget.chatGid;
    final thread = chatGid == null
        ? null
        : (accountId: widget.accountId, chatGid: chatGid);
    final chatImages = thread == null
        ? const <ImageContent>[]
        : chatMediaOf(ref, thread).whereType<ImageContent>().toList();
    final inChat = indexOfChatMedia(chatImages, _image);
    _images = inChat >= 0 ? chatImages : widget.images;
    final index = inChat >= 0 ? inChat : _images.indexOf(_image);
    final hasPrev = index > 0;
    final hasNext = index >= 0 && index < _images.length - 1;
    final full = ref.watch(chatViewerFullWindowProvider);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _go(-1),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => _go(1),
        const SingleActivator(LogicalKeyboardKey.equal): () =>
            _zoom(_kZoomStep),
        const SingleActivator(LogicalKeyboardKey.add): () => _zoom(_kZoomStep),
        const SingleActivator(LogicalKeyboardKey.minus): () =>
            _zoom(1 / _kZoomStep),
        const SingleActivator(LogicalKeyboardKey.digit0): _fit,
        const SingleActivator(LogicalKeyboardKey.keyR): _rotate,
      },
      child: Focus(
        autofocus: true,
        child: ChatMediaViewerFrame(
          windowed: !full,
          onTapOutside: () => Navigator.of(context).pop(),
          child: Column(
            children: [
              ChatImageViewerBar(
                image: _image,
                source: watchChatMediaSource(
                  context,
                  ref,
                  thread: thread,
                  item: _image,
                ),
                position: _images.length > 1
                    ? AppL10n.of(
                        context,
                      ).chatMediaPosition(index + 1, _images.length)
                    : null,
                transform: _transform,
                onZoomIn: () => _zoom(_kZoomStep),
                onZoomOut: () => _zoom(1 / _kZoomStep),
                onFit: _fit,
                onRotate: _rotate,
                onCopy: load.complete ? _copy : null,
                onSave: _save,
                onSaveSticker: _stickers.contains(_image)
                    ? null
                    : () => _saveSticker(_image),
                onOpenExternally: _openExternally,
                onClose: () => Navigator.of(context).pop(),
                fullWindow: full,
                onToggleFullWindow: () =>
                    ref.read(chatViewerFullWindowProvider.notifier).state =
                        !full,
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    _viewport = constraints.biggest;
                    return ChatImageStage(
                      transform: _transform,
                      bytes: load.bytes,
                      originalSize: _originalSize,
                      turns: _turns,
                      minScale: _kMinScale,
                      maxScale: _kMaxScale,
                      roomForArrows: _images.length > 1,
                      loading: load.loading,
                      progress: load.progress,
                      totalBytes: _image.size,
                      failed: load.failed,
                      onDoubleTap: () =>
                          _transform.value.getMaxScaleOnAxis() > 1.01
                          ? _fit()
                          : _zoom(2),
                      onPrevious: hasPrev ? () => _go(-1) : null,
                      onNext: hasNext ? () => _go(1) : null,
                      onContextMenu: (at) => showChatImageContextMenu(
                        context,
                        at: at,
                        onCopy: load.complete ? _copy : null,
                        onSave: _save,
                        onOpenExternally: _openExternally,
                      ),
                    );
                  },
                ),
              ),
              if (thread != null)
                ChatMediaStrip(thread: thread, current: _image, onPick: _pick),
            ],
          ),
        ),
      ),
    );
  }
}
