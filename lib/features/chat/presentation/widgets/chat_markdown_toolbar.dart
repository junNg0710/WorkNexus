import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_borders.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/value_objects/markdown_format.dart';
import 'chat_composer_controller.dart';

/// Over the input while Markdown is on: formatting for the selection (lit
/// while the selection has it), undo/redo and a taller input, wrapping in a
/// narrow chat. Its buttons never take focus, so the input keeps its
/// selection while they are clicked.
class ChatMarkdownToolbar extends StatelessWidget {
  const ChatMarkdownToolbar({
    super.key,
    required this.controller,
    required this.onFormat,
    required this.expanded,
    required this.onToggleExpanded,
  });

  final ChatComposerController controller;
  final ValueChanged<MarkdownFormat> onFormat;
  final bool expanded;
  final VoidCallback onToggleExpanded;

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    final s = context.spacing;
    final formats = <List<(IconData, String, MarkdownFormat)>>[
      [
        (LucideIcons.bold300, l.chatFormatBold, MarkdownFormat.bold),
        (LucideIcons.italic300, l.chatFormatItalic, MarkdownFormat.italic),
        (
          LucideIcons.underline300,
          l.chatFormatUnderline,
          MarkdownFormat.underline,
        ),
        (
          LucideIcons.strikethrough300,
          l.chatFormatStrikethrough,
          MarkdownFormat.strikethrough,
        ),
        (LucideIcons.code300, l.chatFormatCode, MarkdownFormat.code),
      ],
      [
        (LucideIcons.heading300, l.chatFormatHeading, MarkdownFormat.heading),
        (LucideIcons.textQuote300, l.chatFormatQuote, MarkdownFormat.quote),
      ],
      [
        (
          LucideIcons.list300,
          l.chatFormatBulletList,
          MarkdownFormat.bulletList,
        ),
        (
          LucideIcons.listOrdered300,
          l.chatFormatNumberedList,
          MarkdownFormat.numberedList,
        ),
        (
          LucideIcons.listIndentDecrease300,
          l.chatFormatOutdent,
          MarkdownFormat.outdent,
        ),
        (
          LucideIcons.listIndentIncrease300,
          l.chatFormatIndent,
          MarkdownFormat.indent,
        ),
      ],
      [
        (
          LucideIcons.removeFormatting300,
          l.chatFormatClear,
          MarkdownFormat.clear,
        ),
      ],
    ];
    final quill = controller.quill;
    return ExcludeFocus(
      child: DecoratedBox(
        decoration: BoxDecoration(border: Border(bottom: context.hairlineSide)),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: s.sm, vertical: s.xs),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ListenableBuilder(
                  listenable: quill,
                  builder: (context, _) => Wrap(
                    runSpacing: s.xxs,
                    children: [
                      for (final group in formats)
                        _Group(
                          children: [
                            for (final (icon, tooltip, format) in group)
                              AppIconButton(
                                icon: icon,
                                tooltip: tooltip,
                                size: AppIconButtonSize.small,
                                selected: controller.isOn(format),
                                onPressed: () => onFormat(format),
                              ),
                          ],
                        ),
                      _Group(
                        last: true,
                        children: [
                          AppIconButton(
                            icon: LucideIcons.undo2300,
                            tooltip: l.chatUndo,
                            size: AppIconButtonSize.small,
                            onPressed: quill.hasUndo ? quill.undo : null,
                          ),
                          AppIconButton(
                            icon: LucideIcons.redo2300,
                            tooltip: l.chatRedo,
                            size: AppIconButtonSize.small,
                            onPressed: quill.hasRedo ? quill.redo : null,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              AppIconButton(
                icon: expanded
                    ? LucideIcons.minimize2300
                    : LucideIcons.maximize2300,
                tooltip: expanded
                    ? l.chatComposerCollapse
                    : l.chatComposerExpand,
                size: AppIconButtonSize.small,
                onPressed: onToggleExpanded,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Buttons that belong together, with a line after them.
class _Group extends StatelessWidget {
  const _Group({required this.children, this.last = false});

  final List<Widget> children;
  final bool last;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      ...children,
      if (!last)
        SizedBox(
          height: context.sizes.controlSm,
          child: VerticalDivider(
            width: context.spacing.lg,
            color: context.colors.borderStrong,
          ),
        ),
    ],
  );
}
