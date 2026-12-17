import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Draws a ZenTao person (avatar + [name]) of account [accountId]; [name] is
/// their display name or login handle.
typedef PersonChipBuilder =
    Widget Function(
      BuildContext context, {
      required String accountId,
      required String name,
      required double avatarSize,
    });

/// The chat-aware person chip (photo, "verified" check, tap to chat), which
/// the app wires in from the chat feature so a ticket screen can show one
/// without importing chat. Null (tests, no chat) means a plain avatar.
final personChipBuilderProvider = Provider<PersonChipBuilder?>((ref) => null);

/// Draws just a ZenTao person's avatar (no name, no tap) at [diameter] — for a
/// spot that has its own tap target, like a board card.
typedef PersonAvatarBuilder =
    Widget Function(
      BuildContext context, {
      required String accountId,
      required String name,
      required double diameter,
    });

/// The person's chat photo, wired in from the chat feature like
/// [personChipBuilderProvider]. Null means an initial-letter avatar.
final personAvatarBuilderProvider = Provider<PersonAvatarBuilder?>(
  (ref) => null,
);

/// Draws a "message" button that opens a direct chat with ZenTao person
/// [name] (login handle or display name) of account [accountId], or nothing
/// when chat doesn't know them — for a popup listing people.
typedef PersonChatButtonBuilder =
    Widget Function(
      BuildContext context, {
      required String accountId,
      required String name,
    });

/// Wired in from the chat feature like [personChipBuilderProvider]. Null
/// (tests, no chat) means no button.
final personChatButtonBuilderProvider = Provider<PersonChatButtonBuilder?>(
  (ref) => null,
);

/// Draws the name a ZenTao person goes by, as chat knows them, in [style]
/// on one line; [name] is their login or name.
typedef PersonNameBuilder =
    Widget Function(
      BuildContext context, {
      required String accountId,
      required String name,
      TextStyle? style,
    });

/// Wired in from the chat feature like [personChipBuilderProvider]. Null
/// (tests, no chat) means [name] as it is.
final personNameBuilderProvider = Provider<PersonNameBuilder?>((ref) => null);

/// Builds what [builder] returns, handing it a tap that opens a direct chat
/// with ZenTao person [name] (login or name) of account [accountId], or null
/// when chat doesn't know them: for a person shown as a whole tappable block.
typedef PersonChatLinkBuilder =
    Widget Function(
      BuildContext context, {
      required String accountId,
      required String name,
      required Widget Function(VoidCallback? openChat) builder,
    });

/// Wired in from the chat feature like [personChipBuilderProvider]. Null
/// (tests, no chat) means no tap.
final personChatLinkBuilderProvider = Provider<PersonChatLinkBuilder?>(
  (ref) => null,
);
