import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/navigation/navigation_providers.dart';
import '../../../core/settings/app_settings.dart';
import '../../../core/theme/app_sizes.dart';

/// Whether the user pinned the detail beside the view. Kept with the view
/// modes: it is how the detail was last left, like a section's Board / List.
final detailPinnedProvider = NotifierProvider<DetailPinned, bool>(
  DetailPinned.new,
);

class DetailPinned extends Notifier<bool> {
  static const _key = 'detail.panel';
  static const _pinned = 'pinned';

  @override
  bool build() => ref.watch(
    appSettingsProvider.select((s) => s.viewModes[_key] == _pinned),
  );

  void toggle() => ref
      .read(appSettingsProvider.notifier)
      .setViewMode(_key, state ? 'over' : _pinned);
}

/// Where the ticket detail goes: sliding over the view (the default), or
/// pinned beside it, so the list stays in sight and in use.
@immutable
class DetailPlacement {
  const DetailPlacement({
    required this.canPin,
    required this.pinned,
    required this.width,
  });

  factory DetailPlacement.watch(BuildContext context, WidgetRef ref) {
    final screen = MediaQuery.sizeOf(context).width;
    // What a list and the detail share when the place's own pane is open.
    final shared =
        screen - context.sizes.railWidth - context.sizes.toolPaneWidth;
    final canPin = shared >= _minView + _minPinned;
    if (canPin && ref.watch(detailPinnedProvider)) {
      return DetailPlacement(
        canPin: true,
        pinned: true,
        width: (screen * 0.4).clamp(
          _minPinned,
          math.min(_maxPinned, shared - _minView),
        ),
      );
    }
    // Two-pane needs room for the content column plus the metadata sidebar, so
    // the slide-over opens wider than the single-column document layout.
    final layout = ref.watch(appSettingsProvider.select((s) => s.detailLayout));
    final twoPane = layout == DetailLayout.twoPane;
    final beside = (screen - context.sizes.railWidth).clamp(0.0, screen);
    return DetailPlacement(
      canPin: canPin,
      pinned: false,
      width: (screen * (twoPane ? 0.64 : 0.52))
          .clamp(twoPane ? 680.0 : 460.0, twoPane ? 1000.0 : 760.0)
          .clamp(0.0, beside),
    );
  }

  /// The least a list or board is laid out for, and the least and most a
  /// pinned detail takes. A window without room for both cannot pin.
  static const double _minView = 480;
  static const double _minPinned = 480;
  static const double _maxPinned = 660;

  final bool canPin;
  final bool pinned;
  final double width;
}

/// The room a pinned detail takes at the right of the view, which shrinks to
/// make way for it; none while the detail is closed or slides over the view.
class PinnedDetailSpace extends ConsumerWidget {
  const PinnedDetailSpace({super.key});

  /// That room, for what sizes itself by the window.
  static double watch(BuildContext context, WidgetRef ref) {
    final open = ref.watch(openTicketIdProvider.select((id) => id != null));
    final placement = DetailPlacement.watch(context, ref);
    return open && placement.pinned ? placement.width : 0;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      SizedBox(width: watch(context, ref));
}
