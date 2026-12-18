import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/app_colors.dart';
import '../theme/app_radii.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'app_popup_card.dart';

/// One row of an [showAppContextMenu].
class AppMenuEntry {
  const AppMenuEntry({
    this.icon,
    required this.label,
    this.destructive = false,
    this.dividerBefore = false,
    this.iconColor,
    this.checked = false,
  });

  /// Left out for a plain-text pick (a view: All, Related to me…).
  final IconData? icon;
  final String label;

  /// Tints the icon (e.g. a status colour); defaults to secondary text.
  final Color? iconColor;

  /// Shows a trailing check: the current choice in a pick-one menu.
  final bool checked;

  /// Drawn in the error colour (delete, retract, remove).
  final bool destructive;

  /// A hairline separates this row from the one above.
  final bool dividerBefore;

  /// The same row starting a new section.
  AppMenuEntry withDivider() => AppMenuEntry(
    icon: icon,
    label: label,
    destructive: destructive,
    dividerBefore: true,
    iconColor: iconColor,
    checked: checked,
  );
}

/// A menu row and what picking it does.
typedef AppMenuAction = ({AppMenuEntry entry, VoidCallback run});

/// Opens a desktop context menu with its top-left corner at [at] (global),
/// flipped to stay on screen, and resolves to the picked entry's index, or
/// null when dismissed (click outside / Esc).
///
/// A custom route rather than `showMenu`: the Material menu's 48px rows and
/// slow grow animation read as sluggish for a desktop context menu.
Future<int?> showAppContextMenu(
  BuildContext context, {
  required Offset at,
  required List<AppMenuEntry> entries,
}) {
  final navigator = Navigator.of(context);
  final box = navigator.context.findRenderObject() as RenderBox?;
  return navigator.push(
    _ContextMenuRoute(
      entries: entries,
      anchor: box?.globalToLocal(at) ?? at,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    ),
  );
}

class _ContextMenuRoute extends PopupRoute<int> {
  _ContextMenuRoute({
    required this.entries,
    required this.anchor,
    required this.barrierLabel,
  });

  final List<AppMenuEntry> entries;
  final Offset anchor;

  @override
  final String barrierLabel;

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 120);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 80);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return CustomSingleChildLayout(
      delegate: _MenuLayout(anchor, margin: context.spacing.md),
      child: AppMenuPanel(
        entries: entries,
        onSelected: (i) => Navigator.of(context).pop(i),
      ),
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOut);
    return FadeTransition(
      opacity: curved,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.96, end: 1).animate(curved),
        alignment: Alignment.topLeft,
        child: child,
      ),
    );
  }
}

/// Puts the menu at the anchor, opening up / left instead when it would
/// run past the bottom / right edge.
class _MenuLayout extends SingleChildLayoutDelegate {
  _MenuLayout(this.anchor, {required this.margin});

  final Offset anchor;
  final double margin;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.loose(constraints.biggest).deflate(EdgeInsets.all(margin));

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    var x = anchor.dx;
    var y = anchor.dy;
    if (x + childSize.width > size.width - margin) x -= childSize.width;
    if (y + childSize.height > size.height - margin) y -= childSize.height;
    return Offset(
      x.clamp(margin, size.width - childSize.width - margin),
      y.clamp(margin, size.height - childSize.height - margin),
    );
  }

  @override
  bool shouldRelayout(_MenuLayout old) =>
      anchor != old.anchor || margin != old.margin;
}

/// The style for a `MenuAnchor` whose menu is an [AppMenuPanel]: the panel
/// draws the card, so Material's own surface stays bare.
const appMenuAnchorStyle = MenuStyle(
  backgroundColor: WidgetStatePropertyAll(Colors.transparent),
  surfaceTintColor: WidgetStatePropertyAll(Colors.transparent),
  shadowColor: WidgetStatePropertyAll(Colors.transparent),
  elevation: WidgetStatePropertyAll(0),
  padding: WidgetStatePropertyAll(EdgeInsets.zero),
);

/// The app's menu card: [entries] as compact rows on a raised panel. Shown
/// by [showAppContextMenu], and usable as a [MenuAnchor]'s only child for a
/// menu anchored to a button.
class AppMenuPanel extends StatelessWidget {
  const AppMenuPanel({
    required this.entries,
    required this.onSelected,
    super.key,
  });

  final List<AppMenuEntry> entries;

  /// Called with the picked entry's index.
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    return IntrinsicWidth(
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: s.xl6 * 5),
        child: AppPopupCard(
          padding: EdgeInsets.all(s.xs),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, e) in entries.indexed) ...[
                if (i > 0 && e.dividerBefore)
                  Container(
                    height: 1,
                    margin: EdgeInsets.symmetric(
                      horizontal: s.md,
                      vertical: s.xs,
                    ),
                    color: c.border,
                  ),
                _MenuItem(entry: e, onTap: () => onSelected(i)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuItem extends StatelessWidget {
  const _MenuItem({required this.entry, required this.onTap});

  final AppMenuEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    final tint = entry.destructive ? c.error : null;
    return InkWell(
      mouseCursor: WidgetStateMouseCursor.clickable,
      onTap: onTap,
      borderRadius: BorderRadius.circular(context.radii.sm),
      hoverColor: (tint ?? c.textPrimary).withValues(alpha: 0.08),
      splashFactory: NoSplash.splashFactory,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: s.lg, vertical: s.md),
        child: Row(
          children: [
            if (entry.icon case final icon?) ...[
              Icon(
                icon,
                size: s.xl3,
                color: tint ?? entry.iconColor ?? c.textSecondary,
              ),
              SizedBox(width: s.lg),
            ],
            Expanded(
              child: Text(
                entry.label,
                style: context.typography.body.copyWith(
                  color: tint ?? c.textPrimary,
                ),
              ),
            ),
            if (entry.checked) ...[
              SizedBox(width: s.lg),
              Icon(LucideIcons.check, size: s.xl3, color: c.textSecondary),
            ],
          ],
        ),
      ),
    );
  }
}
