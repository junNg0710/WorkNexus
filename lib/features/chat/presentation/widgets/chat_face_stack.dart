import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../domain/entities/chat_user.dart';
import 'chat_avatar.dart';
import 'chat_labels.dart';

/// People as faces in a row, each covering part of the one before; a ring in
/// the colour they stand on ([surface]) keeps them apart. [more] others are
/// counted in a last circle.
class ChatFaceStack extends StatelessWidget {
  const ChatFaceStack({
    super.key,
    required this.users,
    required this.ids,
    required this.diameter,
    required this.surface,
    this.more = 0,
  });

  final Map<int, ChatUser> users;
  final List<int> ids;
  final double diameter;
  final Color surface;
  final int more;

  /// How far a face is from the next one, as a share of its size.
  static const _step = 0.85;

  @override
  Widget build(BuildContext context) {
    final ring = context.spacing.xxs;
    final whole = diameter + ring * 2;
    final step = whole * _step - ring;
    final faces = [
      for (final id in ids)
        Tooltip(
          message: chatUserName(context, users, id),
          child: ChatAvatar(
            name: chatUserName(context, users, id),
            imageUrl: chatAvatarUrl(users, id),
            diameter: diameter,
          ),
        ),
      if (more > 0) _More(count: more, diameter: diameter),
    ];
    if (faces.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      width: step * (faces.length - 1) + whole,
      height: whole,
      child: Stack(
        children: [
          for (final (i, face) in faces.indexed)
            Positioned(
              left: step * i,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: surface,
                  shape: BoxShape.circle,
                ),
                child: Padding(padding: EdgeInsets.all(ring), child: face),
              ),
            ),
        ],
      ),
    );
  }
}

class _More extends StatelessWidget {
  const _More({required this.count, required this.diameter});

  final int count;
  final double diameter;

  @override
  Widget build(BuildContext context) => Container(
    width: diameter,
    height: diameter,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: context.chatColors.inset,
      shape: BoxShape.circle,
    ),
    child: Text(
      '+$count',
      style: context.typography.captionStrong.copyWith(
        color: context.colors.textSecondary,
      ),
    ),
  );
}
