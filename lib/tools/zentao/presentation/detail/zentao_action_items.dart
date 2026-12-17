import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/value_objects/zentao_action.dart';
import '../../../../core/navigation/navigation_providers.dart';
import '../../../../core/navigation/ticket_editor_route.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/detail/presentation/widgets/assign_dialog.dart';
import '../../domain/usecases/list_zentao_bug_actions.dart';
import '../../domain/usecases/list_zentao_create_actions.dart';
import '../../domain/usecases/list_zentao_task_actions.dart';
import '../../domain/usecases/pick_zentao_step_action.dart';
import '../../domain/value_objects/zentao_bug_action.dart';
import '../../domain/value_objects/zentao_create_action.dart';
import 'resolve_dialog.dart';
import 'zentao_action_looks.dart';
import 'zentao_bug_action_dialog.dart';
import 'zentao_task_action_dialog.dart';
import 'zentao_task_assign_dialog.dart';

/// One ZenTao action on a ticket: how it shows and what it does.
typedef ZenTaoItem = ({ZenTaoActionLook look, VoidCallback run});

/// The actions ZenTao allows on a bug or task now: the one that moves it on
/// ([primary]), the other status actions ([others]), and those used now and
/// then ([more]: cancelling a task, what can be started from it).
typedef ZenTaoActionItems = ({
  bool canAssign,
  ZenTaoItem? primary,
  List<ZenTaoItem> others,
  List<ZenTaoItem> more,
});

ZenTaoActionItems listZenTaoActionItems(
  BuildContext context,
  WidgetRef ref,
  Ticket ticket,
) {
  final l = AppL10n.of(context);
  final kind = (ticket.externalType ?? '').toLowerCase();
  final bug = kind == 'bug' ? const ListZenTaoBugActions()(ticket) : null;
  final task = kind == 'task' ? const ListZenTaoTaskActions()(ticket) : null;

  final primary = switch ((bug?.primary, task?.primary)) {
    (final b?, _) => zenTaoBugItem(context, l, ticket, b),
    (_, final t?) => zenTaoTaskItem(context, l, ticket, t),
    _ => null,
  };
  return (
    canAssign: bug?.canAssign ?? task?.canAssign ?? true,
    primary: primary,
    others: [
      for (final a in bug?.actions ?? const <ZenTaoBugAction>[])
        if (a != bug?.primary) zenTaoBugItem(context, l, ticket, a),
      for (final a in task?.actions ?? const <ZenTaoTaskAction>[])
        if (a != task?.primary && a != ZenTaoTaskAction.cancel)
          zenTaoTaskItem(context, l, ticket, a),
    ],
    more: [
      // Rarely wanted and undoes the work, so it waits a click further away.
      if (task?.actions.contains(ZenTaoTaskAction.cancel) ?? false)
        zenTaoTaskItem(context, l, ticket, ZenTaoTaskAction.cancel),
      for (final action in const ListZenTaoCreateActions()(ticket))
        _createItem(l, ref, ticket, action),
    ],
  );
}

/// Starting [action] from [ticket], or null where ZenTao doesn't allow it.
ZenTaoItem? zenTaoCreateItem(
  BuildContext context,
  WidgetRef ref,
  Ticket ticket,
  ZenTaoCreateAction action,
) => const ListZenTaoCreateActions()(ticket).contains(action)
    ? _createItem(AppL10n.of(context), ref, ticket, action)
    : null;

ZenTaoItem _createItem(
  AppL10n l,
  WidgetRef ref,
  Ticket ticket,
  ZenTaoCreateAction action,
) => (
  look: zenTaoCreateActionLook(l, action),
  // The editor takes the screen; the new one opens on save.
  run: () => ref
      .read(appNavProvider.notifier)
      .openEditor(_editorRoute(action, ticket)),
);

/// What a step of the status track does, or null where it does nothing.
ZenTaoItem? zenTaoStepItem(BuildContext context, Ticket ticket, int step) {
  final l = AppL10n.of(context);
  return switch (const PickZenTaoStepAction()(ticket, step)) {
    (bug: final b?, task: _) => zenTaoBugItem(context, l, ticket, b),
    (bug: _, task: final t?) => zenTaoTaskItem(context, l, ticket, t),
    _ => null,
  };
}

ZenTaoItem zenTaoBugItem(
  BuildContext context,
  AppL10n l,
  Ticket ticket,
  ZenTaoBugAction action,
) => (
  look: zenTaoBugActionLook(l, action),
  run: () => openZenTaoDialog(
    context,
    action == ZenTaoBugAction.resolve
        ? ResolveDialog(ticket: ticket)
        : ZenTaoBugActionDialog(ticket: ticket, action: action),
  ),
);

ZenTaoItem zenTaoTaskItem(
  BuildContext context,
  AppL10n l,
  Ticket ticket,
  ZenTaoTaskAction action,
) => (
  look: zenTaoTaskActionLook(l, action),
  run: () => openZenTaoDialog(
    context,
    ZenTaoTaskActionDialog(ticket: ticket, action: action),
  ),
);

/// Opens the list to give [ticket] to someone else.
void assignZenTaoTicket(BuildContext context, Ticket ticket) =>
    openZenTaoDialog(
      context,
      (ticket.externalType ?? '').toLowerCase() == 'task'
          ? ZenTaoTaskAssignDialog(ticket: ticket)
          : AssignDialog(ticket: ticket),
    );

void openZenTaoDialog(BuildContext context, Widget dialog) =>
    showDialog<void>(context: context, builder: (_) => dialog);

/// The editor that starts [action] from [ticket].
TicketEditorRoute _editorRoute(ZenTaoCreateAction action, Ticket ticket) {
  final execution = switch (ticket.providerEntity) {
    ZenTaoTaskEntity(:final execution) => execution,
    _ => null,
  };
  return switch (action) {
    ZenTaoCreateAction.copyBug => NewBugRoute(
      accountId: ticket.accountId,
      productId: switch (ticket.providerEntity) {
        ZenTaoBugEntity(:final product?) => product,
        _ => '0',
      },
      copyOf: ticket.externalKey,
    ),
    ZenTaoCreateAction.copyTask => NewTaskRoute(
      accountId: ticket.accountId,
      executionId: execution ?? '0',
      copyOf: ticket.externalKey,
    ),
    ZenTaoCreateAction.subtask => NewTaskRoute(
      accountId: ticket.accountId,
      executionId: execution ?? '0',
      parentId: ticket.externalKey,
    ),
    ZenTaoCreateAction.bugFromTask => NewBugRoute(
      accountId: ticket.accountId,
      executionId: execution,
      taskId: ticket.externalKey,
    ),
  };
}
