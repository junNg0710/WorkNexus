import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../l10n/app_localizations.dart';
import '../../domain/value_objects/markdown_format.dart';
import 'chat_composer_controller.dart';
import 'chat_composer_input.dart';
import 'chat_composer_plain_input.dart';
import 'chat_markdown_toolbar.dart';

/// Rows the input starts with in Markdown mode, and holds when expanded.
const int _kMarkdownLines = 3;
const int _kExpandedLines = 14;

/// The composer's input. Plain: one growing line of a plain text field.
/// Markdown: a taller rich-text input under its formatting toolbar.
class ChatComposerField extends StatefulWidget {
  const ChatComposerField({
    super.key,
    required this.controller,
    required this.focus,
    required this.autofocus,
    required this.markdown,
    this.onKey,
    this.hint,
  });

  final ChatComposerController controller;
  final FocusNode focus;
  final bool autofocus;
  final bool markdown;
  final ChatComposerKeyHandler? onKey;
  final String? hint;

  @override
  State<ChatComposerField> createState() => _ChatComposerFieldState();
}

class _ChatComposerFieldState extends State<ChatComposerField> {
  bool _expanded = false;

  /// Applies a toolbar format to the selection and goes back to typing.
  void _format(MarkdownFormat format) {
    widget.controller.apply(format);
    widget.focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.markdown) {
      return ChatComposerPlainInput(
        controller: widget.controller.plain,
        focus: widget.focus,
        autofocus: widget.autofocus,
        onKey: widget.onKey,
        hint: widget.hint,
      );
    }
    final shortcut = defaultTargetPlatform == TargetPlatform.macOS
        ? 'Cmd + Shift + X'
        : 'Ctrl + Shift + X';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChatMarkdownToolbar(
          controller: widget.controller,
          onFormat: _format,
          expanded: _expanded,
          onToggleExpanded: () {
            setState(() => _expanded = !_expanded);
            widget.focus.requestFocus();
          },
        ),
        ChatComposerInput(
          controller: widget.controller,
          focus: widget.focus,
          autofocus: widget.autofocus,
          onKey: widget.onKey,
          hint: AppL10n.of(context).chatMarkdownHint(shortcut),
          minLines: _expanded ? _kExpandedLines : _kMarkdownLines,
          maxLines: _expanded ? _kExpandedLines : null,
        ),
      ],
    );
  }
}
