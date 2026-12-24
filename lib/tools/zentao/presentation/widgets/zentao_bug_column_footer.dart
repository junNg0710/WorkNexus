import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/value_objects/zentao_bug_column.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/board/presentation/providers/board_providers.dart';
import '../../../../shared/board/presentation/widgets/paged_column_footer.dart';
import '../../domain/value_objects/zentao_bug_stream.dart';
import '../providers/zentao_board_providers.dart';
import '../providers/zentao_bug_streams.dart';
import '../providers/zentao_bug_view_visible_provider.dart';

/// The end of a bug column whose view has more pages: loads the next pages of
/// the view [column] draws on.
class ZenTaoBugColumnFooter extends ConsumerWidget {
  const ZenTaoBugColumnFooter({super.key, required this.column});

  final ZenTaoBugColumn column;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(zentaoBugStreamsProvider.notifier);
    final related = ref.watch(zentaoBugRelatedProvider);
    final view = ZenTaoBugStream.of(column, related: related);
    final visible = ref.watch(zentaoBugViewVisibleProvider(view));
    return PagedColumnFooter(
      stream: ref.watch(zentaoBugColumnStreamProvider(column)),
      visible: visible,
      filtered: ref.watch(filterStateProvider.select((f) => f.narrowsTickets)),
      errorText: AppL10n.of(context).bugTabLoadFailed,
      onLoadMore: () => controller.loadMore(view, visible: visible),
      onRetry: () => controller.retry(view),
      // A switch to another product or execution draws its cards from the
      // database at once; their first page changes them in place.
      quietFirstPage: ref.watch(
        scopedTicketsProvider.select((t) => t.isNotEmpty),
      ),
    );
  }
}
