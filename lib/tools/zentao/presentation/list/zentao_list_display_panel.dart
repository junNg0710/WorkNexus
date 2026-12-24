import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_sizes.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/usecases/pick_zentao_list_columns.dart';
import '../../domain/value_objects/zentao_list_group.dart';
import '../providers/zentao_list_providers.dart';
import '../widgets/zentao_display_rows.dart';
import 'zentao_list_header.dart';

/// What the Display popover offers on a List: how the rows are grouped,
/// then each column the list can show, ticked while it does at [room] (the
/// page's width) or as the reader set it.
class ZenTaoListDisplayPanel extends ConsumerWidget {
  const ZenTaoListDisplayPanel({
    super.key,
    required this.bugs,
    required this.room,
  });

  final bool bugs;
  final double room;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final group = ref.watch(zentaoListGroupProvider(bugs)).group;
    final columns = const PickZenTaoListColumns()(
      bugs: bugs,
      room: room,
      group: group,
      statusRoom: context.sizes.listStatus,
      overrides: ref.watch(zentaoListColumnsProvider(bugs)),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ZenTaoDisplayHeading(l.listGroupBy),
        for (final (choice, label) in [
          (ZenTaoListGroup.status, l.status),
          (ZenTaoListGroup.assignee, l.assignedTo),
          (ZenTaoListGroup.none, l.listGroupNone),
        ])
          ZenTaoDisplayItem(
            label: label,
            picked: group == choice,
            onTap: () =>
                ref.read(zentaoListGroupProvider(bugs).notifier).pick(choice),
          ),
        ZenTaoDisplayHeading(l.listColumns),
        for (final x in columns)
          ZenTaoDisplayItem(
            label: zenTaoListColumnLabel(l, x.column),
            checked: x.shown,
            onTap: () => ref
                .read(zentaoListColumnsProvider(bugs).notifier)
                .flip(x.column, shown: x.shown),
          ),
      ],
    );
  }
}
