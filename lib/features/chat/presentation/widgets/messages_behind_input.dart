import 'package:flutter/material.dart';

import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';

/// The messages of a chat, reaching on a little behind the input under them:
/// a bubble goes out of sight behind the input's rounded top, not at a line
/// above it.
///
/// Only [child] is taller than the room it is given (the input, painted after
/// it, covers the rest), so whatever else is measured by that room, such as
/// where files can be dropped, still ends where the input starts.
class MessagesBehindInput extends StatelessWidget {
  const MessagesBehindInput({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    // The margin over the first thing in the input's area, then behind it.
    final covered = context.spacing.sm + context.sizes.chatBehindInput;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          bottom: -covered,
          child: CoveredListBottom(height: covered, child: child),
        ),
      ],
    );
  }
}

/// How much of the message list's bottom is behind the input; what is placed
/// by the list's bottom edge counts from there up.
class CoveredListBottom extends InheritedWidget {
  const CoveredListBottom({
    super.key,
    required this.height,
    required super.child,
  });

  final double height;

  static double of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CoveredListBottom>()?.height ??
      0;

  /// [of] for callbacks.
  static double read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<CoveredListBottom>()?.height ?? 0;

  /// The part of the scroll view around [context] that can be seen, in global
  /// coordinates; null when there is none. For callbacks, not for `build`.
  static Rect? visibleListOf(BuildContext context) {
    final list = Scrollable.maybeOf(context)?.context;
    final view = list?.findRenderObject();
    if (list == null || view is! RenderBox) return null;
    if (!view.attached || !view.hasSize) return null;
    final size = view.size;
    return view.localToGlobal(Offset.zero) &
        Size(size.width, size.height - read(list));
  }

  @override
  bool updateShouldNotify(CoveredListBottom old) => height != old.height;
}

/// The list's scroll behaviour, with the scrollbar of [scroll] ending above
/// the [covered] part.
class CoveredBottomScrollBehavior extends MaterialScrollBehavior {
  const CoveredBottomScrollBehavior({
    required this.scroll,
    required this.covered,
  });

  final ScrollController scroll;
  final double covered;

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    // A scroll view inside a message has its own, all of it in sight.
    if (details.controller != scroll || covered == 0) {
      return super.buildScrollbar(context, child, details);
    }
    // A scrollbar keeps clear of the window's padding; only it gets this one.
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(
        padding: media.padding + EdgeInsets.only(bottom: covered),
      ),
      child: super.buildScrollbar(
        context,
        MediaQuery(data: media, child: child),
        details,
      ),
    );
  }

  @override
  bool shouldNotify(CoveredBottomScrollBehavior oldDelegate) =>
      scroll != oldDelegate.scroll || covered != oldDelegate.covered;
}
