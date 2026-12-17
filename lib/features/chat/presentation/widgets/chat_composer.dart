import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/settings/app_settings.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/util/dropped_files.dart';
import '../../../../core/widgets/file_drop_target.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/usecases/is_single_emoji.dart';
import '../providers/chat_composer_draft_provider.dart';
import '../providers/chat_providers.dart';
import '../providers/chat_staged_files_provider.dart';
import '../providers/chat_typing_providers.dart';
import '../providers/chat_typing_sender.dart';
import 'chat_column.dart';
import 'chat_composer_box.dart';
import 'chat_composer_controller.dart';
import 'chat_composer_field.dart';
import 'chat_composer_keys.dart';
import 'chat_composer_toolbar.dart';
import 'chat_composer_trays.dart';
import 'chat_draft_send.dart';
import 'chat_mention_overlay.dart';
import 'chat_staged_files.dart';
import 'mention_autocomplete.dart';
import 'reply_draft_banner.dart';

/// Where a message is written: a box over the wallpaper, with suggestions
/// above it. Enter sends, Shift+Enter adds a line; picked, pasted or dropped
/// files wait in it until sent. "Reply" on a message shows it on top and the
/// next send answers it.
class ChatComposer extends ConsumerStatefulWidget {
  const ChatComposer({super.key, required this.thread, this.hint});

  final ChatThreadKey thread;
  final String? hint;

  @override
  ConsumerState<ChatComposer> createState() => _ChatComposerState();
}

class _ChatComposerState extends ConsumerState<ChatComposer> {
  /// Where the unsent text waits while another chat is open.
  late final _draft = ref.read(
    chatComposerDraftProvider(widget.thread).notifier,
  );
  late final _text = ChatComposerController(
    markdown: ref.read(appSettingsProvider).chatSendMarkdown,
    draft: _draft.state,
  );
  final _focus = FocusNode();
  final _mentions = MentionAutocomplete();
  late final ChatTypingSender _typing;
  late final _keys = ChatComposerKeys(
    onMention: (key) => _mentions.handleKey(key, _text),
    onSend: _send,
    onEscape: _dropHeld,
    onPaste: _paste,
    onToggleMarkdown: () => ref
        .read(appSettingsProvider.notifier)
        .setChatSendMarkdown(!ref.read(appSettingsProvider).chatSendMarkdown),
  );

  @override
  void initState() {
    super.initState();
    _typing = chatTypingSenderFor(ref, widget.thread);
    _text.addListener(() {
      _mentions.update(_text.value);
      _typing.changed(_text.value.text);
      // Kept as it changes, not on dispose: a composer rebuilt for the same
      // chat starts before the old one is gone.
      _draft.state = _text.draft;
    });
  }

  @override
  void dispose() {
    _typing.stop();
    _text.dispose();
    _focus.dispose();
    _mentions.dispose();
    super.dispose();
  }

  /// Esc: the waiting files go first, then the reply.
  bool _dropHeld() {
    final files = ref.read(chatStagedFilesProvider(widget.thread).notifier);
    if (files.state.isNotEmpty) {
      files.state = const [];
      return true;
    }
    final reply = ref.read(chatReplyDraftProvider(widget.thread).notifier);
    if (reply.state == null) return false;
    reply.state = null;
    return true;
  }

  Future<void> _paste() async {
    final files = await ref.read(chatClipboardFilesProvider)();
    if (!mounted) return;
    if (files != null) return _stage(files);
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    if (text == null || text.isEmpty || !mounted) return;
    _text.insertText(text);
  }

  /// Holds [files] in the box until sent or removed.
  void _stage(List<DroppedFile> files) {
    // Picked: the chat may be closed by then.
    if (files.isEmpty || !mounted) return;
    ref
        .read(chatStagedFilesProvider(widget.thread).notifier)
        .update((held) => [...held, ...files]);
    _focus.requestFocus();
  }

  void _startMention() {
    _mentions.start(_text);
    _focus.requestFocus();
  }

  /// Sends what the box holds and goes back to typing; a lone emoji goes
  /// large.
  Future<void> _send() async {
    final staged = ref.read(chatStagedFilesProvider(widget.thread).notifier);
    final files = staged.state;
    final blank = _text.isBlank;
    if (blank && files.isEmpty) return;
    final text = blank ? '' : _text.messageText;
    final lone =
        !blank && !_text.hasMentions && const IsSingleEmoji()(_text.plainText);
    staged.state = const [];
    _text.clear();
    _mentions.reset();
    _focus.requestFocus();
    await sendChatDraft(
      context,
      ref,
      thread: widget.thread,
      files: files,
      text: lone ? text.trim() : text,
      loneEmoji: lone,
    );
  }

  Future<void> _like() => sendChatDraft(
    context,
    ref,
    thread: widget.thread,
    text: '👍',
    loneEmoji: true,
  );

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    final thread = widget.thread;
    final markdown = ref.watch(
      appSettingsProvider.select((s) => s.chatSendMarkdown),
    );
    ref.listen(
      appSettingsProvider.select((s) => s.chatSendMarkdown),
      (_, on) => _text.markdown = on,
    );
    ref.listen(chatReplyDraftProvider(thread), (_, next) {
      if (next != null) _focus.requestFocus();
    });
    return FileDropTarget(
      hint: AppL10n.of(context).dropFilesToStage,
      onDrop: (files) async => _stage(files),
      child: ChatColumn(
        child: Padding(
          padding: EdgeInsets.only(top: s.sm, bottom: s.xl3),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ChatComposerTrays(thread: thread, text: _text, focus: _focus),
              ChatMentionOverlay(
                thread: thread,
                mentions: _mentions,
                focus: _focus,
                onPick: (candidate) {
                  _mentions.insert(_text, candidate);
                  _focus.requestFocus();
                },
                child: ChatComposerBox(
                  focus: _focus,
                  children: [
                    ReplyDraftBanner(
                      thread: thread,
                      onCancel: () {
                        ref
                                .read(chatReplyDraftProvider(thread).notifier)
                                .state =
                            null;
                        _focus.requestFocus();
                      },
                    ),
                    ChatStagedFiles(
                      thread: thread,
                      onRemoved: _focus.requestFocus,
                    ),
                    ChatComposerField(
                      controller: _text,
                      focus: _focus,
                      onKey: _keys.handle,
                      autofocus: true,
                      markdown: markdown,
                      hint: widget.hint,
                    ),
                    ChatComposerTools(
                      thread: thread,
                      text: _text,
                      focus: _focus,
                      onStage: _stage,
                      onMention: _startMention,
                      onSend: _send,
                      onLike: _like,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
