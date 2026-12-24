import 'package:flutter/material.dart';

import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/hover_surface.dart';
import 'chat_style.dart';
import 'mini_preview_facts.dart';
import 'preview_ink.dart';

export 'mini_preview_facts.dart' show MiniFact, miniFact;

/// One link in a short preview, in two lines: [lead] (an icon or a site's
/// letter), [reference], [title] and [status] on the first; [facts] on the
/// second, under the words. A [thumb] stands beside both lines instead of a
/// lead. A tap does what the link's card does; the whole title is the
/// tooltip.
class MiniPreviewRow extends StatelessWidget {
  const MiniPreviewRow({
    super.key,
    required this.title,
    required this.tooltip,
    required this.onTap,
    this.lead,
    this.thumb,
    this.reference,
    this.status,
    this.statusColor,
    this.facts = const [],
    this.strongTitle = false,
    this.keepFacts = false,
  });

  final String title;
  final String tooltip;
  final VoidCallback onTap;
  final Widget? lead;
  final Widget? thumb;
  final String? reference;
  final String? status;
  final Color? statusColor;
  final List<MiniFact> facts;

  /// A page's or video's title, which has no reference before it.
  final bool strongTitle;

  /// Keeps the second line's room while its facts are read, so the row does
  /// not grow under the reader once they come.
  final bool keepFacts;

  /// How tall a line of [style] is, as this row sets it.
  static double lineOf(BuildContext context, TextStyle style) =>
      (MediaQuery.textScalerOf(context).scale(style.fontSize ?? 12) *
              kChatLineHeight)
          .ceilToDouble();

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    final z = context.sizes;
    final t = context.typography;
    final ink = PreviewInk.of(context);
    final words = t.listCell.copyWith(color: ink.meta, height: kChatLineHeight);
    final strong = words.copyWith(color: ink.text, fontWeight: FontWeight.w600);
    final small = t.bodySm.copyWith(color: ink.meta, height: kChatLineHeight);
    final lead = this.lead;
    final reference = this.reference;
    final status = this.status;
    final first = Row(
      spacing: s.lg,
      children: [
        if (lead != null)
          SizedBox(
            width: z.miniPreviewLead,
            child: Center(child: lead),
          ),
        if (reference != null) Text(reference, maxLines: 1, style: strong),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: strongTitle ? strong : words,
          ),
        ),
        if (status != null)
          Text(
            status,
            maxLines: 1,
            style: strong.copyWith(
              color: statusColor ?? ink.meta,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
      ],
    );
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: z.miniPreviewLines,
      children: [
        first,
        if (facts.isNotEmpty || keepFacts)
          Padding(
            // Under the words, past the lead.
            padding: EdgeInsets.only(
              left: lead == null ? 0 : z.miniPreviewLead + s.lg,
            ),
            child: SizedBox(
              height: lineOf(context, small),
              child: MiniPreviewFacts(facts: facts, style: small),
            ),
          ),
      ],
    );
    final thumb = this.thumb;
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 400),
      child: HoverSurface(
        onTap: onTap,
        padding: EdgeInsets.symmetric(
          horizontal: s.xl2,
          vertical: z.miniPreviewPad,
        ),
        child: thumb == null
            ? text
            : Row(
                spacing: s.xl,
                children: [
                  thumb,
                  Expanded(child: text),
                ],
              ),
      ),
    );
  }
}
