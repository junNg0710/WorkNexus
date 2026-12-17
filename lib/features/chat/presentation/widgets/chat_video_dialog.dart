import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:video_player/video_player.dart';

import '../../../../core/error/result.dart';
import '../../../../core/platform/desktop_window_service.dart';
import '../../../../core/platform/open_external.dart';
import '../../../../core/platform/video_playback_hold.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/value_objects/message_content.dart';
import '../providers/chat_providers.dart';
import '../providers/chat_video_playback.dart';
import 'attachment_download.dart';
import 'chat_labels.dart';
import 'chat_media_source.dart';
import 'chat_media_strip.dart';
import 'chat_media_switch.dart';
import 'chat_media_viewer_bar.dart';
import 'chat_media_viewer_frame.dart';
import 'chat_video_controls.dart';
import 'chat_video_overlays.dart';

/// Player for a video sent in chat, in the image viewer's dark style. The file is played from the local cache: the platform player
/// cannot trust xxd's pinned self-signed certificate. Click toggles play;
/// keys: Space, ←/→ (±10 s), ↑/↓ (volume), M (mute), F (full screen), Esc.
class ChatVideoDialog extends ConsumerStatefulWidget {
  const ChatVideoDialog({
    super.key,
    required this.accountId,
    required this.video,
    this.chatGid,
    this.startAt,
    this.onClosed,
  });

  final String accountId;
  final FileContent video;

  /// Where to start (the frame it took over from was there); the start when
  /// null.
  final Duration? startAt;

  /// Told where playback stood when the viewer closes, however it closes.
  final ValueChanged<Duration?>? onClosed;

  /// The chat the video is from: its photos and videos then show in a strip
  /// along the bottom to switch to.
  final String? chatGid;

  static Future<void> show(
    BuildContext context, {
    required String accountId,
    required FileContent video,
    String? chatGid,
    Duration? startAt,
    ValueChanged<Duration?>? onClosed,
  }) => showDialog<void>(
    context: context,
    barrierColor: context.colors.scrim.withValues(
      alpha: kChatViewerBarrierAlpha,
    ),
    builder: (_) => ChatVideoDialog(
      accountId: accountId,
      video: video,
      chatGid: chatGid,
      startAt: startAt,
      onClosed: onClosed,
    ),
  );

  @override
  ConsumerState<ChatVideoDialog> createState() => _ChatVideoDialogState();
}

class _ChatVideoDialogState extends ConsumerState<ChatVideoDialog> {
  final _window = const DesktopWindowService();
  VideoPlayerController? _player;
  String? _path;

  /// Stops [_player] holding the network while it streams.
  void Function()? _release;
  String? _error;

  /// The window went full screen for the video: the viewer fills it.
  bool _fullScreen = false;

  Future<void> _toggleFullScreen() async {
    setState(() => _fullScreen = !_fullScreen);
    await _window.toggleFullScreen();
  }

  /// A strip pick: the photo or video opens in this viewer's place.
  void _pick(MessageContent media) {
    if (indexOfChatMedia([widget.video], media) >= 0) return;
    switchChatViewer(
      context,
      accountId: widget.accountId,
      media: media,
      chatGid: widget.chatGid,
    );
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Streams the video (it plays while it downloads; the file on disk when
  /// it is here), falling back to downloading it whole.
  Future<void> _load() async {
    final chats = ref.read(chatControllerProvider);
    final stream = await chats.videoStream(widget.accountId, widget.video);
    if (!mounted) return;
    var player = switch (stream) {
      Ok(:final value) => await openChatVideo(value),
      Err() => null,
    };
    if (!mounted) return player?.dispose();
    if (player == null) {
      final path = await chats.attachmentFile(widget.accountId, widget.video);
      if (!mounted) return;
      switch (path) {
        case Ok(:final value):
          player = await openChatVideo(Uri.file(value));
        case Err(:final failure):
          setState(() => _error = failure.message);
          return;
      }
      if (!mounted) return player?.dispose();
      if (player == null) {
        setState(() => _error = AppL10n.of(context).chatVideoFailed);
        return;
      }
    }
    if (widget.startAt case final at?) await player.seekTo(at);
    if (!mounted) return player.dispose();
    final source = player.dataSource;
    _release = holdWhileLoading(player);
    setState(() {
      _player = player;
      // "Open with" needs the file itself: only when it plays from disk.
      _path = source.startsWith('file://')
          ? Uri.parse(source).toFilePath()
          : null;
    });
    await player.play();
  }

  @override
  void dispose() {
    widget.onClosed?.call(_player?.value.position);
    _release?.call();
    _player?.dispose();
    // Leaving the player leaves full screen too.
    _window.exitFullScreen();
    super.dispose();
  }

  void _togglePlay() {
    final p = _player;
    if (p == null) return;
    p.value.isPlaying ? p.pause() : p.play();
  }

  void _seek(Duration delta) {
    final p = _player;
    if (p != null) p.seekTo(p.value.position + delta);
  }

  void _volume(double delta) {
    final p = _player;
    if (p != null) p.setVolume((p.value.volume + delta).clamp(0, 1));
  }

  Future<void> _save() async {
    if (_player == null) return;
    await saveAttachmentCopyAs(
      context,
      ref,
      accountId: widget.accountId,
      content: widget.video,
      name: widget.video.name,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = AppL10n.of(context);
    final player = _player;
    final path = _path;
    final size = player?.value.size;
    final thread = switch (widget.chatGid) {
      final gid? => (accountId: widget.accountId, chatGid: gid),
      null => null,
    };
    final source = watchChatMediaSource(
      context,
      ref,
      thread: thread,
      item: widget.video,
    );
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.space): _togglePlay,
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            _seek(-kChatVideoSeekStep),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            _seek(kChatVideoSeekStep),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () => _volume(0.1),
        const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
            _volume(-0.1),
        const SingleActivator(LogicalKeyboardKey.keyM): () =>
            player?.setVolume(player.value.volume == 0 ? 1 : 0),
        const SingleActivator(LogicalKeyboardKey.keyF): _toggleFullScreen,
      },
      child: Focus(
        autofocus: true,
        child: ChatMediaViewerFrame(
          expanded: _fullScreen,
          child: Column(
            children: [
              ChatMediaViewerBar(
                title: source?.title ?? widget.video.name,
                details: [
                  if (source != null) widget.video.name,
                  if (widget.video.size > 0) formatFileSize(widget.video.size),
                  if (size != null && size.width > 0)
                    '${size.width.round()}×${size.height.round()}',
                  if (player != null) formatVideoTime(player.value.duration),
                ],
                onViewInChat: source?.viewInChat,
                onClose: () => Navigator.of(context).pop(),
                actions: [
                  ChatViewerButton(
                    icon: LucideIcons.download300,
                    tooltip: l.chatSaveAs,
                    onPressed: player == null ? null : _save,
                  ),
                  ChatViewerButton(
                    icon: LucideIcons.squareArrowOutUpRight300,
                    tooltip: l.chatOpenWith,
                    onPressed: path == null ? null : () => openExternally(path),
                  ),
                ],
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.all(context.spacing.xl3),
                  child: Center(
                    child: switch ((player, _error)) {
                      (_, final String error) => ChatVideoFailure(
                        detail: error,
                      ),
                      (null, _) => CircularProgressIndicator(color: c.onScrim),
                      (final VideoPlayerController p, _) => MouseRegion(
                        cursor: WidgetStateMouseCursor.clickable,
                        child: GestureDetector(
                          onTap: _togglePlay,
                          onDoubleTap: _toggleFullScreen,
                          child: AspectRatio(
                            aspectRatio: p.value.aspectRatio,
                            child: VideoPlayer(p),
                          ),
                        ),
                      ),
                    },
                  ),
                ),
              ),
              if (player != null)
                ChatVideoControls(
                  player: player,
                  onToggleFullScreen: _toggleFullScreen,
                ),
              if (thread != null)
                ChatMediaStrip(
                  thread: thread,
                  current: widget.video,
                  onPick: _pick,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
