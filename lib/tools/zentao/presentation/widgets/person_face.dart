import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/navigation/person_chip.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/user_avatar.dart';

/// A ZenTao person's chat photo or initial at [diameter]; a null [who] is
/// the empty dashed ring of nobody.
class PersonFace extends ConsumerWidget {
  const PersonFace({
    super.key,
    required this.accountId,
    required this.who,
    required this.diameter,
  });

  final String accountId;
  final String? who;
  final double diameter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = who;
    if (name == null) {
      return CustomPaint(
        size: Size.square(diameter),
        painter: _DashedRing(context.colors.textTertiary),
      );
    }
    return switch (ref.watch(personAvatarBuilderProvider)) {
      final avatar? => avatar(
        context,
        accountId: accountId,
        name: name,
        diameter: diameter,
      ),
      null => UserAvatar(name: name, diameter: diameter),
    };
  }
}

/// A dashed circle: a place for a person nobody fills.
class _DashedRing extends CustomPainter {
  _DashedRing(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const dashes = 12;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final rect = Offset.zero & size;
    const sweep = 2 * math.pi / dashes;
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(rect.deflate(0.5), i * sweep, sweep * 0.55, false, paint);
    }
  }

  @override
  bool shouldRepaint(_DashedRing old) => old.color != color;
}
