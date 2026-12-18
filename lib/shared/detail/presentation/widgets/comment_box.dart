import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../l10n/app_localizations.dart';

/// The foot of every ticket's thread: the [field] a comment is written in over
/// the Comment button, with the ticket's other [actions] (Close, Reopen)
/// before it.
class CommentBox extends StatelessWidget {
  const CommentBox({
    super.key,
    required this.field,
    required this.posting,
    required this.onPost,
    this.actions = const [],
  });

  final Widget field;
  final bool posting;
  final VoidCallback onPost;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (focused) {
        if (focused) _reveal(context);
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          field,
          SizedBox(height: s.md),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: s.md,
            runSpacing: s.md,
            children: [
              ...actions,
              AppButton.filled(
                size: AppButtonSize.small,
                isLoading: posting,
                onPressed: posting ? null : onPost,
                child: Text(AppL10n.of(context).commentAction),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Scrolls the whole box into view, its button included, once the field has
  /// grown for writing.
  void _reveal(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) return;
      Scrollable.ensureVisible(
        context,
        duration: AppMotion.base,
        curve: AppMotion.enter,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }
}

/// The comment field of the providers that take Markdown (GitLab, GitHub),
/// boxed like the rich editor ZenTao's comments are written in.
class PlainCommentField extends StatelessWidget {
  const PlainCommentField({super.key, required this.controller});

  final TextEditingController controller;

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
        fillColor: c.surface,
        contentPadding: EdgeInsets.all(context.spacing.lg),
        hintText: AppL10n.of(context).writeCommentHint,
        hintStyle: context.typography.body.copyWith(color: c.textTertiary),
        border: border(c.border),
        enabledBorder: border(c.border),
        focusedBorder: border(c.accent),
      ),
    );
  }
}
