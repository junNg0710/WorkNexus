import 'package:flutter/material.dart';

import '../../../../core/theme/app_borders.dart';
import '../../../../core/theme/app_spacing.dart';

/// The inset and closing hairline of every ticket detail's header.
class DetailHeaderFrame extends StatelessWidget {
  const DetailHeaderFrame({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(s.xl3, s.xl, s.xl3, s.xl2),
      decoration: BoxDecoration(border: Border(bottom: context.hairlineSide)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }
}
