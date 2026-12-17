import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/app_colors.dart';

/// What kind of ticket something linked in a chat is: a glyph in the one
/// colour that kind has there, whatever its stage (a stage has its own word or
/// bar). `ZenTaoKindIcon` is the tile in ZenTao's own lists.
class TicketKindIcon extends StatelessWidget {
  const TicketKindIcon(this.kind, {super.key, this.size});

  /// A ticket's `externalType`; null for a merge or pull request.
  final String? kind;
  final double? size;

  @override
  Widget build(BuildContext context) {
    return Icon(
      ticketKindGlyph(kind),
      size: size,
      color: ticketKindColor(context.colors, kind),
    );
  }
}

/// The colour of [TicketKindIcon] alone.
Color ticketKindColor(AppColors c, String? kind) =>
    switch (kind?.toLowerCase()) {
      'bug' => c.error,
      'task' => c.task,
      'issue' => c.textSecondary,
      _ => c.info,
    };

/// The glyph of [TicketKindIcon] alone.
IconData ticketKindGlyph(String? kind) => switch (kind?.toLowerCase()) {
  'bug' => LucideIcons.bug300,
  'task' => LucideIcons.squareCheckBig300,
  'story' => LucideIcons.bookOpenText300,
  'issue' => LucideIcons.circleDot300,
  _ => LucideIcons.gitPullRequest300,
};
