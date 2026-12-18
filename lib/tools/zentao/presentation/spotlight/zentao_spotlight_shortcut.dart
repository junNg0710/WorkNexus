import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/navigation/navigation_providers.dart';
import '../providers/zentao_spotlight_providers.dart';
import 'show_zentao_spotlight.dart';

bool get _isMac => defaultTargetPlatform == TargetPlatform.macOS;

/// Opens ZenTao Spotlight on ⌘P / Ctrl+P wherever focus is (or when nothing
/// has it), and closes it on the same keys. Takes no room: mount it once in
/// the app shell, under the navigator.
class ZenTaoSpotlightShortcut extends ConsumerStatefulWidget {
  const ZenTaoSpotlightShortcut({super.key});

  @override
  ConsumerState<ZenTaoSpotlightShortcut> createState() =>
      _ZenTaoSpotlightShortcutState();
}

class _ZenTaoSpotlightShortcutState
    extends ConsumerState<ZenTaoSpotlightShortcut> {
  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent || event.logicalKey != LogicalKeyboardKey.keyP) {
      return false;
    }
    final keys = HardwareKeyboard.instance;
    final command = _isMac ? keys.isMetaPressed : keys.isControlPressed;
    if (!command || keys.isShiftPressed || keys.isAltPressed || !mounted) {
      return false;
    }
    if (ref.read(zentaoSpotlightOpenProvider)) {
      Navigator.of(context).pop();
      return true;
    }
    // Nothing to search without a ZenTao account; and leaving the editor or
    // another dialog for a result could drop what is being typed there.
    if (ref.read(zentaoSpotlightAccountsProvider).isEmpty ||
        ref.read(ticketEditorProvider) != null ||
        !(ModalRoute.isCurrentOf(context) ?? true)) {
      return false;
    }
    showZenTaoSpotlight(context, ref);
    return true;
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
