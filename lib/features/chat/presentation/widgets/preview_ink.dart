import 'package:flutter/material.dart';

import '../../../../core/domain/value_objects/ticket_flow.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../core/theme/contrast.dart';
import '../../../../core/util/ticket_flow_labels.dart';
import 'chat_style.dart';

/// The colours and corners of the cards for what a message links. Not a theme
/// over them: the menus and dialogs opened from one keep the app's own.
class PreviewInk {
  const PreviewInk({
    required this.fill,
    required this.border,
    required this.line,
    required this.text,
    required this.meta,
    required this.actionFill,
    required this.actionInk,
    this.radius,
  });

  /// The app's, on the tile every card in the chat has.
  factory PreviewInk.fromTheme(BuildContext context) {
    final c = context.colors;
    final chat = context.chatColors;
    return PreviewInk(
      fill: chat.tile,
      border: c.borderStrong,
      line: c.borderStrong,
      text: c.textPrimary,
      meta: c.textSecondary,
      actionFill: chat.selected,
      actionInk: chat.ink,
    );
  }

  /// [style]'s own, for one whose previews have a fill of their own; the
  /// app's for any other.
  factory PreviewInk.forStyle(BuildContext context, ChatStyle style) {
    final fill = style.previewFill;
    if (fill == null) return PreviewInk.fromTheme(context);
    final p = style.palette;
    final line = style.line;
    final action = p.incomingLink.withValues(alpha: 0.16);
    return PreviewInk(
      fill: fill,
      border: p.incomingBorder ?? line,
      line: line,
      text: p.incomingText,
      meta: p.incomingMeta,
      actionFill: action,
      actionInk: readableOn(
        p.incomingLink,
        Color.alphaBlend(action, fill),
        towards: p.incomingText,
      ),
      radius: style.cardRadius,
    );
  }

  static PreviewInk of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PreviewInkScope>()?.ink ??
      PreviewInk.fromTheme(context);

  final Color fill;
  final Color border;

  /// Between rows, and the steps not reached yet.
  final Color line;
  final Color text;
  final Color meta;
  final Color actionFill;
  final Color actionInk;

  /// Null for the corners of the app's setting.
  final double? radius;

  /// A stage's colour made to read as words on [fill].
  Color words(BuildContext context, TicketTone tone) =>
      readableOn(ticketToneColor(context.colors, tone), fill, towards: text);
}

/// Gives the cards under it another [ink] than the app's.
class PreviewInkScope extends InheritedWidget {
  const PreviewInkScope({super.key, required this.ink, required super.child});

  final PreviewInk ink;

  @override
  bool updateShouldNotify(PreviewInkScope old) => ink != old.ink;
}
