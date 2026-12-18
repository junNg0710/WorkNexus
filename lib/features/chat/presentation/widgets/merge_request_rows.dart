import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/contrast.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/usecases/describe_merge_request_change.dart';
import 'chat_style.dart';
import 'merge_request_change_parts.dart';
import 'preview_ink.dart';

/// Under a merge request's title: the branch it goes from and into, then how
/// big its change is, what holds it back and its approvals. A part its
/// provider did not report is left out, and a row with nothing to say too.
class MergeRequestRows extends StatelessWidget {
  const MergeRequestRows({super.key, required this.change});

  final MergeRequestChange change;

  /// How tall a row is, so a loading card can keep the room for both.
  static double rowHeight(BuildContext context) =>
      (MediaQuery.textScalerOf(
                context,
              ).scale(context.typography.bodySm.fontSize ?? 12) *
              kChatLineHeight)
          .ceilToDouble() +
      2 * context.spacing.xxs;

  /// Both rows and the room between them.
  static double heightOf(BuildContext context) =>
      2 * rowHeight(context) + context.spacing.sm;

  @override
  Widget build(BuildContext context) {
    final c = change;
    final branches = c.source != null || c.target != null;
    final changes =
        c.files != null ||
        c.additions != null ||
        c.deletions != null ||
        c.flag != null ||
        c.approvals != null;
    final height = rowHeight(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: context.spacing.sm,
      children: [
        if (branches)
          SizedBox(
            height: height,
            child: _BranchRow(source: c.source, target: c.target),
          ),
        if (changes)
          SizedBox(
            height: height,
            child: _ChangeRow(change: c),
          ),
      ],
    );
  }
}

class _BranchRow extends StatelessWidget {
  const _BranchRow({required this.source, required this.target});

  final String? source;
  final String? target;

  @override
  Widget build(BuildContext context) {
    final ink = PreviewInk.of(context);
    final s = context.spacing;
    final icon = context.sizes.iconSm;
    return LayoutBuilder(
      builder: (context, constraints) => Row(
        spacing: s.sm,
        children: [
          Icon(LucideIcons.gitBranch300, size: icon, color: ink.meta),
          if (source case final source?) Flexible(child: _BranchChip(source)),
          if (source != null && target != null)
            Icon(
              LucideIcons.arrowRight300,
              size: icon,
              color: ink.meta,
              semanticLabel: AppL10n.of(context).chatMrInto,
            ),
          // Short as a rule (develop, main); only a long one gives way.
          if (target case final target?)
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth / 2),
              child: _BranchChip(target),
            ),
        ],
      ),
    );
  }
}

class _BranchChip extends StatelessWidget {
  const _BranchChip(this.name);

  final String name;

  @override
  Widget build(BuildContext context) {
    final ink = PreviewInk.of(context);
    final t = context.typography;
    return Tooltip(
      message: name,
      waitDuration: const Duration(milliseconds: 500),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: context.spacing.sm,
          vertical: context.spacing.xxs,
        ),
        decoration: BoxDecoration(
          color: ink.meta.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(context.radii.xs),
        ),
        child: Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: t.mono.copyWith(fontSize: t.meta.fontSize, color: ink.text),
        ),
      ),
    );
  }
}

class _ChangeRow extends StatelessWidget {
  const _ChangeRow({required this.change});

  final MergeRequestChange change;

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    final c = context.colors;
    final ink = PreviewInk.of(context);
    final quiet = context.typography.bodySm.copyWith(color: ink.meta);
    Color on(Color color) => readableOn(color, ink.fill, towards: ink.text);
    final number = quiet.copyWith(
      fontWeight: FontWeight.w600,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final (
      :files,
      :additions,
      :deletions,
      :flag,
      :approvals,
      source: _,
      target: _,
    ) = change;
    final cells = DescribeMergeRequestChange.addedCells(additions, deletions);
    final lines = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: context.spacing.sm,
      children: [
        if (additions != null)
          Text('+$additions', style: number.copyWith(color: on(c.success))),
        // A minus sign, as wide as the plus.
        if (deletions != null)
          Text('\u2212$deletions', style: number.copyWith(color: on(c.error))),
        if (cells != null)
          MergeRequestChangeBar(
            added: cells,
            plus: on(c.success),
            minus: on(c.error),
          ),
      ],
    );
    final s = context.spacing;
    return Row(
      spacing: s.lg,
      children: [
        if (files != null) Text(l.chatMrFiles(files), style: quiet),
        if (additions != null && deletions != null)
          Tooltip(message: l.chatMrLines(additions, deletions), child: lines)
        else if (additions != null || deletions != null)
          lines,
        // What holds it back and its approvals give way in a narrow card,
        // the numbers do not.
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            spacing: s.lg,
            children: [
              if (flag != null)
                Flexible(
                  child: Text(
                    switch (flag) {
                      MergeRequestFlag.conflicts => l.chatMrConflicts,
                      MergeRequestFlag.draft => l.chatMrDraft,
                    },
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: quiet.copyWith(
                      fontWeight: FontWeight.w600,
                      color: flag == MergeRequestFlag.conflicts
                          ? on(c.error)
                          : null,
                    ),
                  ),
                ),
              if (approvals != null)
                Flexible(
                  child: MergeRequestApprovalsLabel(
                    approvals: approvals,
                    style: quiet,
                    color: approvals.done ? on(c.success) : ink.meta,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
