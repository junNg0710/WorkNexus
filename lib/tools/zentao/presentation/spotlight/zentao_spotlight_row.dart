import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/navigation/person_chip.dart';
import '../../../../core/settings/app_settings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/util/relative_time.dart';
import '../../../../core/widgets/hover_surface.dart';
import '../../../../core/widgets/privacy_mask.dart';
import '../../../../core/widgets/zentao_kind_icon.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/detail/presentation/widgets/ticket_status_pill.dart';
import '../../domain/entities/zentao_person.dart';
import '../../domain/entities/zentao_search_hit.dart';

/// One Spotlight result: its kind as a tinted tile (a person's photo), a
/// title and a line of context, and — for a ticket its status, for a message
/// its time.
class ZenTaoSpotlightRow extends ConsumerWidget {
  const ZenTaoSpotlightRow({
    super.key,
    required this.hit,
    required this.selected,
    required this.onTap,
  });

  final ZenTaoSearchHit hit;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final s = context.spacing;
    final l = AppL10n.of(context);
    final (kind, title, detail) = switch (hit) {
      ZenTaoTicketHit(:final ticket) => (
        ticket.externalType,
        ticket.title,
        [
          '#${ticket.externalKey}',
          ?ticket.assignee,
        ].where((part) => part.isNotEmpty).join(' · '),
      ),
      ZenTaoByIdHit(:final type, :final id, :final accountLabel) => (
        type,
        switch (type) {
          'task' => l.spotlightLookupTask(id),
          'story' => l.spotlightLookupStory(id),
          _ => l.spotlightLookupBug(id),
        },
        accountLabel == null
            ? l.spotlightLookupHint
            : l.spotlightLookupHintOn(accountLabel),
      ),
      ZenTaoPersonHit(:final person) => (
        'person',
        person.name,
        ['@${person.login}', ?person.role].join(' · '),
      ),
      ZenTaoDocHit(:final doc, :final libName) => ('doc', doc.title, libName),
      ZenTaoExecutionHit(:final execution, :final projectName) => (
        'execution',
        execution.name,
        projectName,
      ),
      ZenTaoProductHit(:final product) => (
        'product',
        product.name,
        [?product.programName, ?product.lineName].join(' › '),
      ),
      ZenTaoProjectHit(:final project) => (
        'project',
        project.name,
        project.programName,
      ),
      ZenTaoMessageHit(:final message) => (
        'message',
        message.text.replaceAll('\n', ' '),
        [message.chatName ?? l.spotlightChat, ?message.senderName].join(' · '),
      ),
    };
    final privacy = ref.watch(appSettingsProvider.select((s) => s.chatPrivacy));
    final isMessage = hit is ZenTaoMessageHit;
    final titleStyle = context.typography.body.copyWith(color: c.textPrimary);
    final detailStyle = context.typography.caption.copyWith(
      color: c.textTertiary,
    );
    final detailText = detail == null || detail.isEmpty
        ? null
        : Text(
            detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: detailStyle,
          );

    return HoverSurface(
      onTap: onTap,
      selected: selected,
      color: selected ? c.selectionFill : Colors.transparent,
      borderRadius: BorderRadius.circular(context.radii.sm),
      padding: EdgeInsets.symmetric(horizontal: s.md, vertical: s.sm),
      child: Row(
        children: [
          switch (hit) {
            ZenTaoPersonHit(:final person) => _PersonAvatar(person),
            _ => ZenTaoKindIcon(kind),
          },
          SizedBox(width: s.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PrivacyMask(
                  masked: isMessage && privacy.enabled && privacy.hideMessages,
                  mask: Text(kPrivacyMaskText, style: titleStyle),
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: titleStyle,
                  ),
                ),
                if (detailText != null)
                  PrivacyMask(
                    masked:
                        isMessage && privacy.enabled && privacy.hideIdentities,
                    mask: Text(kPrivacyMaskText, style: detailStyle),
                    child: detailText,
                  ),
              ],
            ),
          ),
          _Trailing(hit),
        ],
      ),
    );
  }
}

/// A ticket's status, or when a message was sent; nothing for other kinds.
class _Trailing extends ConsumerWidget {
  const _Trailing(this.hit);

  final ZenTaoSearchHit hit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Widget child;
    switch (hit) {
      case ZenTaoTicketHit(:final ticket):
        child = TicketStatusPill(ticket: ticket);
      case ZenTaoMessageHit(:final message):
        child = Text(
          formatWhen(
            context,
            message.sentAt,
            format: ref.watch(appSettingsProvider.select((s) => s.dateFormat)),
          ),
          style: context.typography.caption.copyWith(
            color: context.colors.textTertiary,
          ),
        );
      default:
        return const SizedBox.shrink();
    }
    return Padding(
      padding: EdgeInsetsDirectional.only(start: context.spacing.md),
      child: child,
    );
  }
}

/// A person's chat photo, the size of the kind tiles beside it; their kind
/// tile when chat is not wired in.
class _PersonAvatar extends ConsumerWidget {
  const _PersonAvatar(this.person);

  final ZenTaoPerson person;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final avatar = ref.watch(personAvatarBuilderProvider);
    if (avatar == null) return const ZenTaoKindIcon('person');
    final s = context.spacing;
    return avatar(
      context,
      accountId: person.accountId,
      name: person.login,
      // The small kind tile's size (see ZenTaoKindIcon).
      diameter: s.xl5 + s.xxs,
    );
  }
}
