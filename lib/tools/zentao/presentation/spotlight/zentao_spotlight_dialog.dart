import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_popup_card.dart';
import '../../domain/entities/zentao_search_hit.dart';
import '../../domain/value_objects/zentao_search_kind.dart';
import '../providers/zentao_spotlight_providers.dart';
import '../providers/zentao_spotlight_view_providers.dart';
import 'zentao_spotlight_empty.dart';
import 'zentao_spotlight_field.dart';
import 'zentao_spotlight_footer.dart';
import 'zentao_spotlight_results.dart';
import 'zentao_spotlight_tabs.dart';

/// ZenTao Spotlight: one field that searches everything of ZenTao kept on this
/// device, results grouped by kind under it and tabs to narrow them to one
/// kind. ↑/↓ move through the results, Tab / Shift+Tab through the tabs,
/// Enter picks a result (the dialog closes with it), Esc clears the field and
/// then closes. However it closed, it reopens on the query, tab and results
/// it was left with, the query selected.
class ZenTaoSpotlightDialog extends ConsumerStatefulWidget {
  const ZenTaoSpotlightDialog({super.key});

  @override
  ConsumerState<ZenTaoSpotlightDialog> createState() =>
      _ZenTaoSpotlightDialogState();
}

class _ZenTaoSpotlightDialogState extends ConsumerState<ZenTaoSpotlightDialog> {
  /// Spotlight sits in the upper part of the screen.
  static const _topFraction = 0.14;
  static const _heightFraction = 0.7;

  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  final _highlightKey = GlobalKey();
  var _highlight = 0;

  /// The results on screen, for the key handler.
  List<ZenTaoSearchHit> _shown = const [];

  @override
  void initState() {
    super.initState();
    // The query it reopens on is selected, so the next keystroke replaces it,
    // as in macOS Spotlight. The field's own select-all-on-focus skips
    // autofocus, so it is set here.
    final query = ref.read(zentaoSpotlightQueryProvider);
    _controller.value = TextEditingValue(
      text: query,
      selection: TextSelection(baseOffset: 0, extentOffset: query.length),
    );
    refreshZenTaoSpotlight(ref);
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    ref.read(zentaoSpotlightQueryProvider.notifier).set(text);
    // A tab narrows a search: the next search starts from All.
    if (text.trim().isEmpty) {
      ref.read(zentaoSpotlightTabProvider.notifier).set(null);
    }
    setState(() => _highlight = 0);
  }

  void _pick(ZenTaoSearchHit hit) => Navigator.of(context).pop(hit);

  void _pickTab(ZenTaoSearchKind? kind) {
    ref.read(zentaoSpotlightTabProvider.notifier).set(kind);
    setState(() => _highlight = 0);
  }

  /// Steps [by] tabs along, round from the last to the first.
  void _stepTab(int by) {
    final tabs = ref.read(zentaoSpotlightTabsProvider);
    final at = tabs.indexOf(ref.read(zentaoSpotlightTabProvider));
    _pickTab(tabs[(at + by) % tabs.length]);
  }

  void _move(int by) {
    if (_shown.isEmpty) return;
    setState(() {
      _highlight = (math.min(_highlight, _shown.length - 1) + by).clamp(
        0,
        _shown.length - 1,
      );
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = _highlightKey.currentContext;
      if (row == null || !row.mounted) return;
      Scrollable.ensureVisible(
        row,
        alignmentPolicy: by > 0
            ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd
            : ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      );
    });
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    // Keys belong to the input method while a word is being composed
    // (Telex, VNI…): Enter commits the word there.
    if (_controller.value.composing.isValid) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowDown) {
      _move(1);
    } else if (key == LogicalKeyboardKey.arrowUp) {
      _move(-1);
    } else if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (_shown.isEmpty) return KeyEventResult.handled;
      _pick(_shown[math.min(_highlight, _shown.length - 1)]);
    } else if (key == LogicalKeyboardKey.tab) {
      if (_controller.text.trim().isEmpty) return KeyEventResult.handled;
      _stepTab(HardwareKeyboard.instance.isShiftPressed ? -1 : 1);
    } else if (key == LogicalKeyboardKey.escape) {
      if (_controller.text.isEmpty) {
        Navigator.of(context).pop();
      } else {
        _controller.clear();
        _onChanged('');
      }
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    final screen = MediaQuery.sizeOf(context);
    final query = ref.watch(zentaoSpotlightQueryProvider).trim();
    final tab = ref.watch(zentaoSpotlightTabProvider);
    final local = [
      ...ref.watch(zentaoSpotlightHitsProvider),
      ...ref.watch(zentaoSpotlightMessageHitsProvider),
    ];
    final hits = [...local, ...ref.watch(zentaoSpotlightServerHitsProvider)];
    _shown = hits;
    // Not while what it reopened with is searched again: that stays on
    // screen, so nothing is missing.
    final searching =
        query.isNotEmpty &&
        [
          ref.watch(zentaoSpotlightMessagesProvider),
          ref.watch(zentaoSpotlightServerProvider),
        ].any((source) => source.isLoading && !source.isRefreshing);

    final Widget body;
    if (query.isEmpty) {
      body = const ZenTaoSpotlightIntro();
    } else if (hits.isNotEmpty) {
      body = ZenTaoSpotlightResults(
        hits: hits,
        highlight: math.min(_highlight, hits.length - 1),
        highlightKey: _highlightKey,
        onPick: _pick,
        grouped: tab == null,
        serverFrom: local.length,
      );
    } else {
      body = searching
          ? const SizedBox.shrink()
          : ZenTaoSpotlightNoResults(query: query);
    }

    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          s.xl5,
          screen.height * _topFraction,
          s.xl5,
          s.xl5,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: context.sizes.dialogLg,
            maxHeight: screen.height * _heightFraction,
          ),
          child: AppPopupCard(
            child: Focus(
              canRequestFocus: false,
              skipTraversal: true,
              onKeyEvent: _onKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ZenTaoSpotlightField(
                    controller: _controller,
                    focusNode: _focusNode,
                    onChanged: _onChanged,
                    searching: searching,
                  ),
                  Divider(height: 1, thickness: 1, color: c.border),
                  if (query.isNotEmpty) ZenTaoSpotlightTabs(onPick: _pickTab),
                  Flexible(child: body),
                  ZenTaoSpotlightFooter(
                    partialFailure: ref.watch(
                      zentaoSpotlightPartialFailureProvider,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
