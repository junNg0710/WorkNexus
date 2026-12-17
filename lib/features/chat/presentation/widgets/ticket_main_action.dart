import 'package:flutter/material.dart';

import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/hover_surface.dart';
import 'preview_ink.dart';

/// The action that moves the ticket on, on the chat's quiet accent fill. Out
/// of use while it runs, so a double click does not do it twice.
class TicketMainAction extends StatefulWidget {
  const TicketMainAction({
    super.key,
    required this.label,
    required this.onTap,
    this.compact = false,
  });

  final String label;

  /// A step smaller, for a row and beside the chat.
  final bool compact;
  final Future<void> Function() onTap;

  @override
  State<TicketMainAction> createState() => _TicketMainActionState();
}

class _TicketMainActionState extends State<TicketMainAction> {
  bool _busy = false;

  Future<void> _run() async {
    setState(() => _busy = true);
    try {
      await widget.onTap();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ink = PreviewInk.of(context);
    final t = context.typography;
    return HoverSurface(
      // Still takes a click while it runs: it may stand in a row that opens
      // the ticket.
      onTap: _busy ? () {} : _run,
      enabled: !_busy,
      height: context.sizes.controlSm,
      padding: EdgeInsets.symmetric(
        horizontal: widget.compact ? context.spacing.lg : context.spacing.xl,
      ),
      color: ink.actionFill,
      borderRadius: BorderRadius.circular(context.radii.md),
      child: Center(
        widthFactor: 1,
        child: Text(
          widget.label,
          style: (widget.compact ? t.bodySm : t.secondary).copyWith(
            color: _busy ? ink.meta : ink.actionInk,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
