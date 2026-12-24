import 'package:flutter/material.dart';

import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/value_objects/zentao_action.dart';
import '../../../../core/tools/ticket_action.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/usecases/list_zentao_bug_actions.dart';
import '../../domain/usecases/list_zentao_task_actions.dart';
import '../../domain/value_objects/zentao_bug_action.dart';
import 'resolve_dialog.dart';
import 'zentao_action_looks.dart';
import 'zentao_bug_action_dialog.dart';
import 'zentao_task_action_dialog.dart';

/// The status actions ZenTao allows on a bug or task right now, for its card
/// outside the tool: the same ones, names and forms as in its detail (see
/// `ZenTaoActions`). A story has none.
List<ToolTicketAction> zenTaoCardActions(AppL10n l, Ticket ticket) {
  switch ((ticket.externalType ?? '').toLowerCase()) {
    case 'bug':
      final menu = const ListZenTaoBugActions()(ticket);
      return [
        for (final action in menu.actions)
          _action(
            zenTaoBugActionLook(l, action),
            primary: action == menu.primary,
            dialog: (extra) => action == ZenTaoBugAction.resolve
                ? ResolveDialog(ticket: ticket, extra: extra)
                : ZenTaoBugActionDialog(
                    ticket: ticket,
                    action: action,
                    extra: extra,
                  ),
          ),
      ];
    case 'task':
      final menu = const ListZenTaoTaskActions()(ticket);
      return [
        for (final action in menu.actions)
          _action(
            zenTaoTaskActionLook(l, action),
            primary: action == menu.primary,
            destructive: action == ZenTaoTaskAction.cancel,
            dialog: (extra) => ZenTaoTaskActionDialog(
              ticket: ticket,
              action: action,
              extra: extra,
            ),
          ),
      ];
    default:
      return const [];
  }
}

ToolTicketAction _action(
  ZenTaoActionLook look, {
  required bool primary,
  required Widget Function(Widget? extra) dialog,
  bool destructive = false,
}) => ToolTicketAction(
  label: look.label,
  icon: look.icon,
  primary: primary,
  destructive: destructive,
  run: (context, {extra}) async =>
      await showDialog<bool>(context: context, builder: (_) => dialog(extra)) ??
      false,
);
