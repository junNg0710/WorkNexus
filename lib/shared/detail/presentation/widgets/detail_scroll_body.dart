import 'package:flutter/material.dart';

import '../../../../core/settings/app_settings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import 'detail_region_card.dart';

/// Widest a document-layout reading column grows to, so long lines stay legible.
const double kDetailDocMaxWidth = 768;

/// Fixed width of the metadata sidebar in the two-pane layout.
const double kDetailMetaPaneWidth = 320;

/// Below this panel width (a pinned detail, a small window) the two panes
/// would squeeze each other, so the body reads as one column.
const double kTwoPaneBreakpoint = 680;

/// Scrolls a detail tab's body and arranges it per the active [DetailLayout],
/// on a tinted ground with [content] and [activity] each in a
/// [DetailRegionCard]. The [sidebar] brings its own cards, as it may split
/// into several regions.
///
/// - [DetailLayout.twoPane]: [content] fills the remaining width beside a
///   fixed-width [sidebar] pane (when provided).
/// - [DetailLayout.document]: a centered column capped at [kDetailDocMaxWidth],
///   reading [content] → [sidebar] → [activity]. Also what two-pane falls back
///   to below [kTwoPaneBreakpoint].
///
/// [panels] (a merge request's approvals and merge state) bring their own
/// cards and follow [content].
///
/// [activity] (comments, timeline, composer) closes the main column in
/// two-pane. In document it is split off so the metadata sits right after the
/// narrative instead of being buried beneath an open-ended comment thread.
///
/// Tabs with no metadata pane pass [sidebar] as null; they still get the
/// document layout's centered, capped column.
class DetailScrollBody extends StatefulWidget {
  const DetailScrollBody({
    super.key,
    required this.layout,
    required this.content,
    this.panels = const [],
    this.sidebar,
    this.activity,
  });

  final DetailLayout layout;
  final Widget content;
  final List<Widget> panels;
  final Widget? sidebar;
  final Widget? activity;

  @override
  State<DetailScrollBody> createState() => _DetailScrollBodyState();
}

class _DetailScrollBodyState extends State<DetailScrollBody> {
  /// Carries the thread between the two arrangements, so pinning the detail
  /// or switching layout keeps a half-written comment.
  final _activityKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    final activity = widget.activity;
    return ColoredBox(
      // The board's canvas grey: dark enough that the white region cards
      // stand off it in light mode (and lighter cards still do in dark).
      color: context.colors.background,
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(s.xl2, s.xl2, s.xl2, s.xl4),
          child: _Arrangement(
            twoPane:
                widget.layout == DetailLayout.twoPane &&
                constraints.maxWidth >= kTwoPaneBreakpoint,
            lead: [
              DetailRegionCard(child: widget.content),
              ...widget.panels,
            ],
            sidebar: widget.sidebar,
            activity: activity == null
                ? null
                : DetailRegionCard(key: _activityKey, child: activity),
          ),
        ),
      ),
    );
  }
}

/// The regions side by side or in one column, evenly spaced.
class _Arrangement extends StatelessWidget {
  const _Arrangement({
    required this.twoPane,
    required this.lead,
    required this.sidebar,
    required this.activity,
  });

  final bool twoPane;
  final List<Widget> lead;
  final Widget? sidebar;
  final Widget? activity;

  @override
  Widget build(BuildContext context) {
    final gap = context.spacing.xl;
    final sidebar = this.sidebar;
    if (twoPane) {
      final main = Column(
        spacing: gap,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [...lead, ?activity],
      );
      if (sidebar == null) return main;
      return Row(
        spacing: gap,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: main),
          SizedBox(width: kDetailMetaPaneWidth, child: sidebar),
        ],
      );
    }
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: kDetailDocMaxWidth),
        child: Column(
          spacing: gap,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [...lead, ?sidebar, ?activity],
        ),
      ),
    );
  }
}
