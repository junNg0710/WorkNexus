import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/hover_surface.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/chat_user.dart';
import '../providers/chat_providers.dart';
import 'chat_labels.dart';
import 'chat_panels.dart';
import 'chat_privacy_mask.dart';

/// One pinned message at a time, newest pin first: a click goes to it in the
/// chat and turns to the next one.
class ChatStripPin extends ConsumerStatefulWidget {
  const ChatStripPin({
    super.key,
    required this.thread,
    required this.pinnedIds,
    required this.users,
  });

  final ChatThreadKey thread;

  /// Newest pin first, never empty.
  final List<int> pinnedIds;
  final Map<int, ChatUser> users;

  @override
  ConsumerState<ChatStripPin> createState() => _ChatStripPinState();
}

class _ChatStripPinState extends ConsumerState<ChatStripPin> {
  int _at = 0;

  /// Pins asked of the server, as they are older than what is stored, and
  /// those it has answered for.
  final _requested = <int>{};
  final _answered = <int>{};

  Future<void> _fetch(int id) async {
    final t = widget.thread;
    await ref.read(chatControllerProvider).fetchMessages(
      t.accountId,
      t.chatGid,
      [id],
    );
    // Still not stored after this, however it went: the strip says so.
    if (mounted) setState(() => _answered.add(id));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    final l = AppL10n.of(context);
    final t = widget.thread;
    final ids = widget.pinnedIds;
    final at = _at % ids.length;
    final id = ids[at];
    final state = ref.watch(chatMessageByIdProvider((chat: t, serverId: id)));
    if (state case AsyncData(value: null) when _requested.add(id)) {
      _fetch(id);
    }
    final message = state.value;
    final sender = message == null
        ? null
        : chatUserName(context, widget.users, message.senderId);
    final body = context.typography.body;
    return HoverSurface(
      onTap: () {
        jumpToChatMessage(ref, t, id);
        setState(() => _at = at + 1);
      },
      semanticLabel: sender == null ? null : l.chatPinnedFrom(sender),
      height: context.sizes.controlMd,
      padding: EdgeInsets.symmetric(horizontal: s.md),
      borderRadius: BorderRadius.circular(context.radii.md),
      child: Row(
        spacing: s.md,
        children: [
          if (ids.length > 1) _Marks(count: ids.length, at: at),
          Icon(
            LucideIcons.pin300,
            size: context.sizes.iconMd,
            color: c.textSecondary,
          ),
          Expanded(
            child: ChatPrivacyFade(
              child: Text.rich(
                TextSpan(
                  children: [
                    if (message == null)
                      TextSpan(
                        text: _answered.contains(id) ? l.chatReplyMissing : '…',
                      )
                    else ...[
                      TextSpan(
                        text: '$sender ',
                        style: body.copyWith(
                          color: c.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      TextSpan(
                        text: message.deleted
                            ? l.chatRetracted
                            : chatPreview(context, message),
                      ),
                    ],
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: body.copyWith(color: c.textSecondary),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Which pin of how many is shown: a bar of up to four pieces.
class _Marks extends StatelessWidget {
  const _Marks({required this.count, required this.at});

  final int count;
  final int at;

  static const _max = 4;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    final pieces = math.min(count, _max);
    return SizedBox(
      width: s.xxs * 1.5,
      height: s.xl5,
      child: Column(
        spacing: s.xxs,
        children: [
          for (var i = 0; i < pieces; i++)
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: i == math.min(at, _max - 1)
                      ? c.accent
                      : c.borderStrong,
                  borderRadius: BorderRadius.circular(context.radii.dot),
                ),
                child: const SizedBox.expand(),
              ),
            ),
        ],
      ),
    );
  }
}
