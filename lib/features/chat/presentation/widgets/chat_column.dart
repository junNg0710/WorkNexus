import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';

/// The side margins messages and the composer share. They reach both edges
/// of the chat; how long a line gets is the bubble's to limit.
class ChatColumn extends StatelessWidget {
  const ChatColumn({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(horizontal: context.spacing.xl5),
    child: SizedBox(width: double.infinity, child: child),
  );
}
