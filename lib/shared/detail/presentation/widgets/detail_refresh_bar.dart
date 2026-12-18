import 'package:flutter/material.dart';

import '../../../../core/theme/app_borders.dart';

/// The thin bar shown while a detail is [refreshing]. It overlays the top edge
/// of the body rather than reserving a strip, which would show as a band of
/// the panel's colour above the body's tinted ground.
class DetailRefreshBar extends StatelessWidget {
  const DetailRefreshBar({
    super.key,
    required this.refreshing,
    required this.child,
  });

  final bool refreshing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(child: child),
        if (refreshing)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: LinearProgressIndicator(
              minHeight: context.borders.thick,
              backgroundColor: Colors.transparent,
            ),
          ),
      ],
    );
  }
}
