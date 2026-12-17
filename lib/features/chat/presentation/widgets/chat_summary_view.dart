import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/chat_summary.dart';

/// An AI summary of a chat, section by section; empty sections are left out.
class ChatSummaryView extends StatelessWidget {
  const ChatSummaryView({super.key, required this.summary});

  final ChatSummary summary;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    final l = AppL10n.of(context);
    return SelectionArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (summary.overview.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(bottom: s.xl3),
              child: Text(
                summary.overview,
                style: context.typography.prose.copyWith(color: c.textPrimary),
              ),
            ),
          if (summary.keyPoints.isNotEmpty)
            _Section(
              title: l.chatAiKeyPoints,
              children: [for (final p in summary.keyPoints) _Point(p)],
            ),
          if (summary.decisions.isNotEmpty)
            _Section(
              title: l.chatAiDecisions,
              children: [for (final d in summary.decisions) _Point(d)],
            ),
          if (summary.actionItems.isNotEmpty)
            _Section(
              title: l.chatAiActionItems,
              children: [
                for (final item in summary.actionItems)
                  _Point(
                    item.task,
                    by: [
                      if (item.owner.isNotEmpty) item.owner,
                      if (item.due.isNotEmpty) l.chatAiDue(item.due),
                    ].join(', '),
                  ),
              ],
            ),
          if (summary.openQuestions.isNotEmpty)
            _Section(
              title: l.chatAiOpenQuestions,
              children: [for (final q in summary.openQuestions) _Point(q)],
            ),
        ],
      ),
    );
  }
}

/// Under a summary: how many messages it covers, the model, and not to take
/// its word for it.
class ChatSummaryNote extends StatelessWidget {
  const ChatSummaryNote({super.key, required this.summary});

  final ChatSummary summary;

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    final model = summary.model;
    return Text(
      [
        model == null
            ? l.chatAiSummaryFooterNoModel(summary.messageCount)
            : l.chatAiSummaryFooter(summary.messageCount, model),
        l.chatAiNote,
      ].join('\n'),
      style: context.typography.paragraphSm.copyWith(
        color: context.colors.textTertiary,
      ),
    );
  }
}

/// [summary] as plain text, to paste into a ticket or another chat.
String chatSummaryAsText(AppL10n l, ChatSummary summary) {
  final out = StringBuffer();
  void section(String title, Iterable<String> lines) {
    if (lines.isEmpty) return;
    if (out.isNotEmpty) out.writeln();
    out.writeln(title);
    for (final line in lines) {
      out.writeln('- $line');
    }
  }

  if (summary.overview.isNotEmpty) out.writeln(summary.overview);
  section(l.chatAiKeyPoints, summary.keyPoints);
  section(l.chatAiDecisions, summary.decisions);
  section(l.chatAiActionItems, [
    for (final item in summary.actionItems)
      [
        if (item.owner.isNotEmpty) '${item.owner}:',
        item.task,
        if (item.due.isNotEmpty) '(${l.chatAiDue(item.due)})',
      ].join(' '),
  ]);
  section(l.chatAiOpenQuestions, summary.openQuestions);
  return out.toString().trim();
}

/// A titled block of the summary.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    return Padding(
      padding: EdgeInsets.only(bottom: s.xl3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: s.md,
        children: [
          Text(
            title,
            style: context.typography.body.copyWith(
              color: context.colors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          ...children,
        ],
      ),
    );
  }
}

/// One point of a section, with who is to do it and by when ([by]) when the
/// chat said.
class _Point extends StatelessWidget {
  const _Point(this.text, {this.by = ''});

  final String text;
  final String by;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        text: text,
        children: [
          if (by.isNotEmpty)
            TextSpan(
              text: '\n$by',
              style: context.typography.bodySmStrong.copyWith(
                color: context.chatColors.ink,
              ),
            ),
        ],
      ),
      style: context.typography.body.copyWith(
        color: context.colors.textSecondary,
        height: 1.5,
      ),
    );
  }
}
