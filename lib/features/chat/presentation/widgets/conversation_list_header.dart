import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/navigation/open_account_profile.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../l10n/app_localizations.dart';
import 'chat_list_filter_button.dart';
import 'chat_search_field.dart';
import 'chat_self_avatar_button.dart';
import 'new_chat_dialog.dart';

/// Top of the chat list: your own picture (profile, presence, My Cloud), the
/// search box, the category filter and starting a new chat.
class ConversationListHeader extends StatelessWidget {
  const ConversationListHeader({
    super.key,
    required this.accountId,
    required this.compact,
    required this.onMove,
    required this.onSubmitted,
    this.onViewProfile,
  });

  final String accountId;
  final bool compact;
  final OpenAccountProfile? onViewProfile;

  /// See [ChatSearchField].
  final ValueChanged<int> onMove;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    final l = AppL10n.of(context);
    return Container(
      height: context.sizes.chatHeader,
      padding: EdgeInsets.only(left: compact ? s.lg : s.xl3, right: s.lg),
      child: Row(
        children: [
          ChatSelfAvatarButton(
            accountId: accountId,
            onViewProfile: onViewProfile,
          ),
          SizedBox(width: s.md),
          Expanded(
            child: ChatSearchField(
              hint: l.chatSearch,
              onMove: onMove,
              onSubmitted: onSubmitted,
            ),
          ),
          SizedBox(width: compact ? 0 : s.xs),
          const ChatListFilterButton(),
          AppIconButton(
            icon: LucideIcons.squarePen300,
            tooltip: l.chatNewChat,
            onPressed: () => NewChatDialog.show(context, accountId),
          ),
        ],
      ),
    );
  }
}
