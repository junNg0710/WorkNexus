import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/zentao_search_hit.dart';
import '../providers/zentao_spotlight_providers.dart';
import '../util/open_zentao_search_hit.dart';
import 'zentao_spotlight_dialog.dart';

bool get _isMac => defaultTargetPlatform == TargetPlatform.macOS;

/// Spotlight's shortcut as shown to the user.
String get zentaoSpotlightShortcutLabel => _isMac ? '⌘P' : 'Ctrl+P';

/// Light enough that the screen behind stays readable, as Spotlight leaves it.
const _barrierAlpha = 0.2;

/// Shows ZenTao Spotlight over the app and opens what the user picks in it.
/// [context] must outlive the dialog (the shell, a title-bar button): a
/// look-up by number reports a failure on it after Spotlight has closed.
Future<void> showZenTaoSpotlight(BuildContext context, WidgetRef ref) async {
  final open = ref.read(zentaoSpotlightOpenProvider.notifier);
  if (ref.read(zentaoSpotlightOpenProvider)) return;
  open.set(true);
  final hit = await showDialog<ZenTaoSearchHit>(
    context: context,
    barrierColor: context.colors.scrim.withValues(alpha: _barrierAlpha),
    builder: (_) => const ZenTaoSpotlightDialog(),
  );
  open.set(false);
  if (hit == null || !context.mounted) return;
  await openZenTaoSearchHit(context, ref, hit);
}
