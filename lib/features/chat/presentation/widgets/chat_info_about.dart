import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../core/widgets/privacy_mask.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/chat_conversation.dart';
import '../../domain/entities/chat_user.dart';
import '../../domain/value_objects/chat_privacy_part.dart';
import '../providers/chat_providers.dart';
import 'chat_labels.dart';
import 'chat_privacy_mask.dart';
import 'chat_side_panel_frame.dart';
import 'chat_snack.dart';

typedef _Fact = ({IconData icon, String label, String value, bool copyable});

/// A group's owner and age, or the other person's role and how to reach them.
class ChatInfoAbout extends ConsumerWidget {
  const ChatInfoAbout({
    super.key,
    required this.thread,
    required this.chat,
    required this.users,
  });

  final ChatThreadKey thread;
  final ChatConversation chat;
  final Map<int, ChatUser> users;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final facts = chat.type == ChatType.one2one
        ? _person(context, ref, l)
        : _group(context, l);
    if (facts.isEmpty) return const SizedBox.shrink();
    return ChatPanelCard(
      padding: EdgeInsets.symmetric(vertical: context.spacing.xs),
      child: Column(
        children: [
          for (final f in facts)
            _Row(
              icon: f.icon,
              label: f.label,
              value: f.value,
              copyable: f.copyable,
            ),
        ],
      ),
    );
  }

  List<_Fact> _person(BuildContext context, WidgetRef ref, AppL10n l) {
    // My Cloud's "peer" is you: your own contact details are left out.
    final peer = chat.isMyCloud ? null : users[chat.peerUserId];
    if (peer == null) return const [];
    final role = peer.role?.trim() ?? '';
    return [
      if (role.isNotEmpty)
        (
          icon: LucideIcons.idCard300,
          label: l.chatRole,
          value: chatRoleLabel(
            context,
            role,
            serverNames:
                ref.watch(chatRoleNamesProvider(thread.accountId)).value ??
                const {},
          ),
          copyable: false,
        ),
      for (final (icon, label, value) in [
        (LucideIcons.mail300, l.chatEmail, peer.email),
        (LucideIcons.smartphone300, l.chatMobile, peer.mobile),
        (LucideIcons.phone300, l.chatPhone, peer.phone),
      ])
        if (value != null && value.trim().isNotEmpty)
          (icon: icon, label: label, value: value, copyable: true),
    ];
  }

  List<_Fact> _group(BuildContext context, AppL10n l) {
    final account = chat.ownerAccount;
    final owner = users.values.where((u) => u.account == account).firstOrNull;
    final created = chat.createdAt;
    return [
      if (account != null && account.isNotEmpty)
        (
          icon: LucideIcons.shieldCheck300,
          label: l.chatOwner,
          value: owner?.realname ?? account,
          copyable: false,
        ),
      if (created != null)
        (
          icon: LucideIcons.calendar300,
          label: l.chatCreatedOn,
          value: DateFormat.yMMMd(
            Localizations.localeOf(context).toString(),
          ).format(created),
          copyable: false,
        ),
    ];
  }
}

/// One labelled detail; [copyable] ones end in a copy button.
class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.label,
    required this.value,
    this.copyable = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool copyable;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    final l = AppL10n.of(context);
    final style = context.typography.body.copyWith(color: c.textPrimary);
    return Padding(
      padding: EdgeInsets.only(
        left: s.xl2,
        right: s.md,
        top: s.sm,
        bottom: s.sm,
      ),
      child: Row(
        children: [
          Icon(icon, size: context.sizes.iconMd, color: c.textSecondary),
          SizedBox(width: s.xl),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: context.typography.bodySm.copyWith(
                    color: c.textSecondary,
                  ),
                ),
                ChatPrivacyMask(
                  part: ChatPrivacyPart.identity,
                  mask: Text(kPrivacyMaskText, style: style),
                  child: SelectableText(value, maxLines: 1, style: style),
                ),
              ],
            ),
          ),
          if (copyable)
            AppIconButton(
              icon: LucideIcons.copy300,
              tooltip: l.chatCopyDetail(label.toLowerCase()),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: value));
                showChatSnack(context, l.chatCopied);
              },
            ),
        ],
      ),
    );
  }
}
