import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/locator.dart';
import '../../../../core/di/providers.dart';
import '../../../../core/domain/adapters/ticket_detail_service.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/entities/zentao_ticket_form.dart';
import '../../../../core/domain/value_objects/comment_receipt.dart';
import '../../../../core/domain/value_objects/provider_type.dart';
import '../../../../core/error/result.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/util/dropped_files.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_snack.dart';
import '../../../../core/widgets/attachments_input.dart';
import '../../../../core/widgets/html_editing_controller.dart';
import '../../../../core/widgets/rich_text_editor.dart';
import '../../../../l10n/app_localizations.dart';

/// Writes a comment and posts it to the provider; the refreshed thread
/// (written to drift by the detail sync) then shows it.
///
/// ZenTao comments are HTML, so they get the rich editor — formatting plus
/// pasted / picked / dropped images uploaded to ZenTao — and, but for a
/// story's, can carry files. GitLab / GitHub take Markdown, written as plain
/// text.
class CommentComposer extends ConsumerStatefulWidget {
  const CommentComposer({
    super.key,
    required this.ticket,
    this.compact = false,
  });

  final Ticket ticket;

  /// A small box kept at the foot of a page: its toolbar waits until it is
  /// first used, and a long comment scrolls inside it.
  final bool compact;

  @override
  ConsumerState<CommentComposer> createState() => _CommentComposerState();
}

class _CommentComposerState extends ConsumerState<CommentComposer> {
  final _text = TextEditingController();
  final _html = HtmlEditingController();
  // ZenTao files uploads under a form id; one per composer is enough.
  final _uid = DateTime.now().microsecondsSinceEpoch.toRadixString(16);
  List<DraftFile> _files = const [];
  bool _posting = false;

  /// Images on their way into the text.
  int _uploads = 0;

  bool get _rich => widget.ticket.providerType == ProviderType.zentao;

  /// ZenTao's own form takes none on a story.
  bool get _takesFiles => _rich && widget.ticket.externalType != 'Story';

  @override
  void dispose() {
    _text.dispose();
    _html.dispose();
    super.dispose();
  }

  Future<String?> _uploadImage(Uint8List bytes, String name) async {
    setState(() => _uploads++);
    final res = await ref
        .read(zenTaoTicketEditorProvider)
        .uploadImage(widget.ticket.accountId, _uid, bytes, name);
    if (mounted) setState(() => _uploads--);
    return res is Ok<String> ? res.value : null;
  }

  void _dropFiles(List<DroppedFile> dropped) => setState(
    () => _files = [
      ..._files,
      for (final f in dropped) DraftFile(name: f.name, bytes: f.bytes),
    ],
  );

  Future<void> _post() async {
    final body = _rich ? _html.html : _text.text.trim();
    if (_posting || (body.isEmpty && _files.isEmpty)) return;
    // Told even when the ticket was closed meanwhile: a video takes a while.
    final messenger = ScaffoldMessenger.of(context);
    _setPosting(true);
    String? problem;
    try {
      problem = _files.isEmpty
          ? await _postText(body)
          : await _postWithFiles(body);
    } finally {
      if (mounted) _setPosting(false);
    }
    if (problem != null) showAppSnackOn(messenger, problem, isError: true);
  }

  /// What is typed while a comment is sent would be cleared with it.
  void _setPosting(bool posting) => setState(() {
    _posting = posting;
    _html.quill.readOnly = posting;
  });

  /// What to tell the user, or null once posted.
  Future<String?> _postText(String body) async {
    final failed = AppL10n.of(context).commentPostFailed;
    final res = await getIt<TicketDetailService>().postComment(
      widget.ticket,
      body,
    );
    if (!res.isOk) return failed;
    if (mounted) _rich ? _html.quill.clear() : _text.clear();
    return null;
  }

  Future<String?> _postWithFiles(String body) async {
    final l = AppL10n.of(context);
    final sent = _files;
    final res = await ref
        .read(zenTaoTicketEditorProvider)
        .postCommentWithFiles(widget.ticket, body, sent);
    if (res is! Ok<CommentReceipt>) return l.commentPostFailed;
    final (:outcome, :leftOut) = res.value;
    switch (outcome) {
      case CommentOutcome.notPosted:
        return l.commentFilesNotTaken;
      case CommentOutcome.unknown:
        return l.commentMaybePosted;
      case CommentOutcome.posted:
        if (mounted) {
          // The text is posted: sent again with the files left, it would be
          // there twice. A file picked meanwhile was not part of it.
          _html.quill.clear();
          setState(
            () => _files = [
              ...leftOut,
              for (final f in _files)
                if (!sent.any((s) => identical(s, f))) f,
            ],
          );
        }
        return leftOut.isEmpty
            ? null
            : l.commentFilesLeftOut(leftOut.map((f) => f.name).join(', '));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (_rich)
          IgnorePointer(
            ignoring: _posting,
            child: RichTextEditor(
              controller: _html,
              compact: widget.compact,
              minHeight: widget.compact ? context.spacing.xl6 : 96,
              maxHeight: widget.compact ? context.sizes.commentBoxMax : null,
              placeholder: l.writeCommentHint,
              imageLoader: (url) => getIt<TicketDetailService>()
                  .fetchTicketImage(widget.ticket, url),
              onUploadImage: _uploadImage,
              onDropFiles: _takesFiles ? _dropFiles : null,
            ),
          )
        else
          _PlainField(controller: _text, hint: l.writeCommentHint),
        SizedBox(height: context.spacing.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: context.spacing.md,
          children: [
            Expanded(
              child: _takesFiles
                  ? IgnorePointer(
                      ignoring: _posting,
                      child: AttachmentsInput(
                        files: const [],
                        newFiles: _files,
                        onFilesChanged: (_) {},
                        onNewFilesChanged: (v) => setState(() => _files = v),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            if (_posting && _files.isNotEmpty)
              SizedBox(
                height: AppButtonSize.small.height,
                child: Center(
                  child: Text(
                    l.commentSendingFiles,
                    style: context.typography.bodySm.copyWith(
                      color: context.colors.textSecondary,
                    ),
                  ),
                ),
              ),
            AppButton.filled(
              size: AppButtonSize.small,
              isLoading: _posting,
              onPressed: _uploads > 0 ? null : _post,
              child: Text(l.commentAction),
            ),
          ],
        ),
      ],
    );
  }
}

/// The Markdown composer for providers whose comments are not HTML.
class _PlainField extends StatelessWidget {
  const _PlainField({required this.controller, required this.hint});

  final TextEditingController controller;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(context.radii.md),
      borderSide: BorderSide(color: color),
    );
    return TextField(
      controller: controller,
      minLines: 2,
      maxLines: 8,
      style: context.typography.body.copyWith(color: c.textPrimary),
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: c.surfaceSubtle,
        hintText: hint,
        hintStyle: context.typography.body.copyWith(color: c.textTertiary),
        border: border(c.border),
        enabledBorder: border(c.border),
        // The caret alone shows the focus: the box keeps its outline.
        focusedBorder: border(c.border),
      ),
    );
  }
}
