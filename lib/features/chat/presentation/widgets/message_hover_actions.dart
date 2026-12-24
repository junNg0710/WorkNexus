import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../l10n/app_localizations.dart';
import 'message_context_menu.dart';
import 'message_hover_bar.dart';
import 'message_later_time.dart';
import 'message_with_bar.dart';

export 'message_hover_bar.dart' show MessageAction;

/// The message's actions as one small bar beside the bubble, at its bottom
/// (see [StickToViewBottom]), shown while the pointer is over the message:
/// like, then the first actions (reply, open thread) as buttons and the rest
/// under "…". It stands outside the bubble, in a space kept while it is hidden
/// so nothing shifts on hover; in a narrow chat, which has no such space to
/// spare, over the message's lower corner.
class MessageHoverActions extends StatefulWidget {
  const MessageHoverActions({
    super.key,
    required this.child,
    required this.actions,
    required this.alignEnd,
    this.buttons = 1,
    this.onReact,
    this.onLike,
    this.bar = true,
    this.beside,
    this.below = const [],
  });

  final Widget child;
  final List<MessageAction> actions;

  /// How many leading actions get a button of their own; the rest go under
  /// "…".
  final int buttons;

  /// Own messages (right side) get the buttons on their left.
  final bool alignEnd;

  /// Reacts to the message: an entry in the menus, given where it was asked
  /// (global) so the choice of emoji opens right there. Null: the message
  /// cannot be reacted to.
  final void Function(Offset anchor)? onReact;

  /// Likes the message (or takes the like back): the first button.
  final VoidCallback? onLike;

  /// Off where there is no room for the bar: the actions are then in the
  /// right-click menu alone, and a small button may show instead ([beside]).
  final bool bar;
  final Widget? beside;

  /// What belongs to the message but stands under it (its previews), from the
  /// top: pointing at it shows the buttons too, which stay level with the
  /// message itself.
  final List<Widget> below;

  @override
  State<MessageHoverActions> createState() => _MessageHoverActionsState();
}

class _MessageHoverActionsState extends State<MessageHoverActions> {
  bool _hover = false;

  /// Keeps the buttons up while the "…" menu is open.
  bool _menuOpen = false;

  /// The buttons exist: from the first hover until they have faded out.
  /// Every message row has these, and the list builds rows as they scroll
  /// in — building buttons and tooltips nobody points at slowed it down.
  bool _built = false;

  /// The pointer is on the buttons, which may hang below the message.
  bool _overBar = false;

  bool get _isVisible => _hover || _overBar || _menuOpen;

  void _setHover(bool on) => setState(() => _hover = on);

  void _setOverBar(bool on) {
    MessagePointed.tell(context, on: on);
    setState(() => _overBar = on);
  }

  /// After the frame: without animations the bar has faded the moment it is
  /// told to, in the middle of a build.
  void _onFaded() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && !_isVisible) setState(() => _built = false);
  });

  @override
  Widget build(BuildContext context) {
    final actions = widget.actions;
    final react = widget.onReact;
    final beside = widget.beside;
    if (actions.isEmpty && react == null && beside == null) {
      return _WithBelow(
        alignEnd: widget.alignEnd,
        message: widget.child,
        below: widget.below,
      );
    }
    final rest = actions.skip(widget.buttons).toList();
    if (_isVisible) _built = true;
    // A raw pointer listener, not a tap recogniser: selectable message text
    // takes part in the gesture arena (it has its own secondary tap) and
    // would win a right-click on the text.
    return Listener(
      onPointerDown: (e) {
        if (e.buttons & kSecondaryMouseButton != 0) {
          _openMenu(actions, e.position);
        }
      },
      child: MouseRegion(
        onEnter: (_) => _setHover(true),
        onExit: (_) => _setHover(false),
        child: _WithBelow(
          alignEnd: widget.alignEnd,
          below: widget.below,
          message: !widget.bar && beside == null
              ? widget.child
              : MessageWithBar(
                  alignEnd: widget.alignEnd,
                  isVisible: _isVisible,
                  isBuilt: _built,
                  onFaded: _onFaded,
                  onHover: _setOverBar,
                  beside: beside,
                  bar: MessageHoverBar(
                    own: actions.take(widget.buttons).toList(),
                    onLike: widget.onLike,
                    onMore: rest.isEmpty && react == null
                        ? null
                        : (at) => _openMenu(rest, at),
                  ),
                  child: widget.child,
                ),
        ),
      ),
    );
  }

  /// Keeps the hover buttons up while a menu of [actions] is open at [at].
  Future<void> _openMenu(List<MessageAction> actions, Offset at) async {
    setState(() => _menuOpen = true);
    final react = widget.onReact;
    final withReact = [
      if (react != null)
        (
          icon: LucideIcons.smilePlus300,
          tooltip: AppL10n.of(context).chatReact,
          destructive: false,
          onTap: () => react(at),
        ),
      ...actions,
    ];
    await showMessageContextMenu(context, actions: withReact, at: at);
    if (mounted) setState(() => _menuOpen = false);
  }
}

/// A message over what belongs [below] it.
class _WithBelow extends StatelessWidget {
  const _WithBelow({
    required this.alignEnd,
    required this.message,
    required this.below,
  });

  final bool alignEnd;

  final Widget message;
  final List<Widget> below;

  @override
  Widget build(BuildContext context) {
    if (below.isEmpty) return message;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: alignEnd
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      // Upwards, as what comes later is drawn over what came before: in a
      // narrow chat the buttons reach down over the first lines below.
      verticalDirection: VerticalDirection.up,
      children: [...below.reversed, message],
    );
  }
}
