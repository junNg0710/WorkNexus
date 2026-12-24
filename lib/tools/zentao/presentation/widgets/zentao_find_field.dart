import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../core/util/command_shortcuts.dart';
import '../../../../core/widgets/app_search_field.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/board/presentation/providers/board_providers.dart';

/// Narrower than this, the window gets the short hint.
const double _kRoomy = 900;

/// ⌘/Ctrl+F finds on the page, as in other apps; ⌘/Ctrl+K as before.
const _findKeys = [LogicalKeyboardKey.keyF, LogicalKeyboardKey.keyK];

/// The toolbar's search on a ZenTao board: it filters the cards already
/// loaded, in place, by title or ID (Cmd/Ctrl+F or K puts the caret in it). The
/// text follows the board's filter, so clearing every filter clears it too.
class ZenTaoFindField extends ConsumerStatefulWidget {
  const ZenTaoFindField({super.key});

  @override
  ConsumerState<ZenTaoFindField> createState() => _ZenTaoFindFieldState();
}

class _ZenTaoFindFieldState extends ConsumerState<ZenTaoFindField> {
  late final _controller = TextEditingController(
    text: ref.read(filterStateProvider).search,
  );
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    // Boards kept mounted off screen hold a field too: only the one on
    // screen takes the shortcut, and not under a dialog.
    if (!isCommandKeyDown(event, _findKeys) ||
        !mounted ||
        !isPageInFront(context)) {
      return false;
    }
    _focus.requestFocus();
    _controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _controller.text.length,
    );
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    ref.listen(filterStateProvider.select((f) => f.search), (_, search) {
      if (search != _controller.text) _controller.text = search;
    });
    final roomy = MediaQuery.sizeOf(context).width >= _kRoomy;
    return AppSearchField(
      controller: _controller,
      focusNode: _focus,
      hint: roomy
          ? l.ticketFindHint(commandShortcutLabel('F'))
          : l.ticketFindHintShort,
      // An outline on the page, as the buttons beside it.
      fillColor: context.chatColors.canvas,
      outlineColor: context.colors.borderStrong,
      onChanged: (q) => ref.read(filterStateProvider.notifier).setSearch(q),
    );
  }
}
