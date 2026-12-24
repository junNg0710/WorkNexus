import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/settings/app_settings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../l10n/app_localizations.dart';
import 'detail_layout_toggle_button.dart';
import 'detail_refresh_bar.dart';
import 'detail_region_card.dart';
import 'detail_scroll_body.dart';
import 'detail_underline_tabs.dart';

/// The shared shell for a merge-request / pull-request two-pane detail: a fixed
/// header, a tab strip (Overview · Commits · Changed files), then the tab body.
///
/// The Overview tab is the [DetailScrollBody] every ticket's detail uses, in
/// the layout picked for them all; the Commits / Changes tabs render [commits]
/// / [changes] full-width. Keeping the code-review sections behind their own
/// tabs mirrors the GitLab / GitHub web layout and keeps the overview focused
/// on the conversation.
class TwoPaneTabbedDetail extends ConsumerStatefulWidget {
  const TwoPaneTabbedDetail({
    super.key,
    required this.header,
    required this.isSyncing,
    required this.description,
    required this.panels,
    required this.activity,
    required this.sidebar,
    required this.commits,
    required this.changes,
    this.overviewCount,
    this.changesCount,
  });

  final Widget header;
  final bool isSyncing;

  /// The Overview content column, top to bottom: description, then the
  /// approval and merge [panels] (each its own card), then the thread.
  final Widget description;
  final List<Widget> panels;
  final Widget activity;

  /// The metadata sidebar shown on the Overview tab.
  final Widget sidebar;
  final Widget commits;
  final Widget changes;

  /// Tab counts, where known: the conversation size and the changed files.
  final int? overviewCount;
  final int? changesCount;

  @override
  ConsumerState<TwoPaneTabbedDetail> createState() =>
      _TwoPaneTabbedDetailState();
}

enum _DetailPaneTab { overview, commits, changes }

class _TwoPaneTabbedDetailState extends ConsumerState<TwoPaneTabbedDetail> {
  _DetailPaneTab _tab = _DetailPaneTab.overview;

  /// Tabs the user has opened at least once. An [IndexedStack] keeps every
  /// visited tab alive, so switching away and back preserves its state (loaded
  /// commits / diffs, expanded rows, scroll position). Unvisited tabs render
  /// nothing so their loaders stay lazy until first opened.
  final Set<_DetailPaneTab> _visited = {_DetailPaneTab.overview};

  void _select(_DetailPaneTab tab) => setState(() {
    _tab = tab;
    _visited.add(tab);
  });

  Widget _lazy(_DetailPaneTab tab, Widget child) =>
      _visited.contains(tab) ? child : const SizedBox.shrink();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = AppL10n.of(context);
    final layout = ref.watch(appSettingsProvider.select((s) => s.detailLayout));
    return Material(
      color: c.card,
      child: Column(
        children: [
          widget.header,
          DetailUnderlineTabs<_DetailPaneTab>(
            labels: {
              _DetailPaneTab.overview: l.overview,
              _DetailPaneTab.commits: l.commits,
              _DetailPaneTab.changes: l.changedFiles,
            },
            counts: {
              _DetailPaneTab.overview: ?widget.overviewCount,
              _DetailPaneTab.changes: ?widget.changesCount,
            },
            current: _tab,
            onSelect: _select,
            trailing: _tab == _DetailPaneTab.overview
                ? const DetailLayoutToggleButton()
                : null,
          ),
          Expanded(
            child: DetailRefreshBar(
              refreshing: widget.isSyncing,
              child: IndexedStack(
                sizing: StackFit.expand,
                index: _tab.index,
                children: [
                  _lazy(
                    _DetailPaneTab.overview,
                    DetailScrollBody(
                      layout: layout,
                      content: widget.description,
                      panels: widget.panels,
                      sidebar: widget.sidebar,
                      activity: widget.activity,
                    ),
                  ),
                  _lazy(
                    _DetailPaneTab.commits,
                    _TabBody(child: widget.commits),
                  ),
                  _lazy(
                    _DetailPaneTab.changes,
                    _TabBody(child: widget.changes),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A code tab's content in one full-width card, on the ground the Overview
/// tab has.
class _TabBody extends StatelessWidget {
  const _TabBody({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    return ColoredBox(
      color: context.colors.background,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(s.xl2, s.xl2, s.xl2, s.xl4),
        child: DetailRegionCard(child: child),
      ),
    );
  }
}
