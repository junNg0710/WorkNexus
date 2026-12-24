import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/navigation/person_chip.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/user_avatar.dart';
import 'hover_popover.dart';
import 'person_face.dart';

/// A person on a ticket: what they are to it ("Assigned to") and their login
/// or name; a null [who] is the empty slot of a ticket nobody has.
typedef StackPerson = ({String role, String? who});

/// The people of a ticket as faces lying one over the next, each once; the
/// pointer resting on them names each with their role.
class PeopleStack extends ConsumerWidget {
  const PeopleStack({
    super.key,
    required this.accountId,
    required this.faces,
    required this.roles,
    required this.ring,
    required this.nobody,
  });

  /// The ZenTao account the people belong to, to find their photos.
  final String accountId;

  /// The faces, left to right.
  final List<StackPerson> faces;

  /// Everyone named in the card that opens on hover.
  final List<StackPerson> roles;

  /// What lies behind the stack: each face is cut round in it so the one
  /// under shows its edge.
  final Color ring;

  /// The name of the empty slot.
  final String nobody;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (faces.isEmpty) return const SizedBox.shrink();
    final z = context.sizes;
    final step = z.boardFace - z.boardFaceOverlap;
    final cut = z.boardFaceOverlap / 2.5;
    return HoverPopover(
      popover: (context) =>
          _Roles(accountId: accountId, roles: roles, nobody: nobody),
      child: Semantics(
        label: [
          for (final r in roles) '${r.role} ${r.who ?? nobody}',
        ].join(', '),
        excludeSemantics: true,
        child: SizedBox(
          width: z.boardFace + step * (faces.length - 1),
          height: z.boardFace,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (final (i, person) in faces.indexed)
                Positioned(
                  left: step * i - (i == 0 ? 0 : cut),
                  top: i == 0 ? 0 : -cut,
                  child: Container(
                    padding: EdgeInsets.all(i == 0 ? 0 : cut),
                    decoration: BoxDecoration(
                      color: ring,
                      shape: BoxShape.circle,
                    ),
                    child: PersonFace(
                      accountId: accountId,
                      who: person.who,
                      diameter: z.boardFace,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Who is what on the ticket, a line each.
class _Roles extends ConsumerWidget {
  const _Roles({
    required this.accountId,
    required this.roles,
    required this.nobody,
  });

  final String accountId;
  final List<StackPerson> roles;
  final String nobody;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final t = context.typography;
    final face = context.sizes.ticketAvatar;
    final chip = ref.watch(personChipBuilderProvider);
    return IntrinsicWidth(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: context.spacing.xs,
        children: [
          for (final r in roles)
            Row(
              children: [
                SizedBox(
                  width: context.sizes.peopleRoleLabel,
                  child: Text(
                    r.role,
                    maxLines: 1,
                    style: t.caption.copyWith(color: c.textSecondary),
                  ),
                ),
                switch ((r.who, chip)) {
                  (null, _) => Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: context.spacing.md,
                    children: [
                      PersonFace(
                        accountId: accountId,
                        who: null,
                        diameter: face,
                      ),
                      Text(
                        nobody,
                        style: t.bodySmStrong.copyWith(color: c.textSecondary),
                      ),
                    ],
                  ),
                  (final who?, final chip?) => chip(
                    context,
                    accountId: accountId,
                    name: who,
                    avatarSize: face,
                  ),
                  (final who?, null) => Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: context.spacing.md,
                    children: [
                      UserAvatar(name: who, diameter: face),
                      Text(
                        who,
                        style: t.bodySmStrong.copyWith(color: c.textPrimary),
                      ),
                    ],
                  ),
                },
              ],
            ),
        ],
      ),
    );
  }
}
