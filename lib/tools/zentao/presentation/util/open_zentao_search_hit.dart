import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/result.dart';
import '../../../../core/navigation/navigation_providers.dart';
import '../../../../core/navigation/open_zentao_ticket.dart';
import '../../../../core/widgets/app_snack.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/zentao_search_hit.dart';
import '../providers/zentao_board_providers.dart';
import '../providers/zentao_spotlight_providers.dart';
import 'open_execution_board.dart';
import 'open_zentao_doc.dart';
import 'select_bug_board_product.dart';

/// Opens what Spotlight found where the app keeps it. Anything that lives
/// under an account moves the rail to that account's section first, so it
/// opens from wherever the user is.
Future<void> openZenTaoSearchHit(
  BuildContext context,
  WidgetRef ref,
  ZenTaoSearchHit hit,
) async {
  final nav = ref.read(appNavProvider.notifier);
  switch (hit) {
    case ZenTaoTicketHit(:final ticket):
      nav.openTicket(ticket.id);
    case ZenTaoByIdHit(:final accountId, :final type, :final id):
      final failed = AppL10n.of(context).spotlightOpenFailed(id);
      final account = ref
          .read(zentaoSpotlightAccountsProvider)
          .where((a) => a.id == accountId)
          .firstOrNull;
      final res = await openZenTaoTicket(
        ref,
        accountId: accountId,
        host: Uri.tryParse(account?.baseUrl ?? '')?.host ?? '',
        type: type,
        id: id,
      );
      if (res is Err && context.mounted) {
        showAppSnack(context, failed, isError: true);
      }
    case ZenTaoDocHit(:final accountId, :final doc):
      nav.selectAccount(accountId);
      nav.selectSection(const SectionId('zentao.docs'));
      openZenTaoDoc(ref, accountId, doc.libId, doc.id);
    case ZenTaoExecutionHit(:final execution):
      await openExecutionBoard(context, ref, execution);
    case ZenTaoProductHit(:final product):
      nav.selectAccount(product.accountId);
      nav.selectSection(const SectionId('zentao.bugs'));
      selectBugBoardProduct(ref, product);
    case ZenTaoProjectHit(:final project):
      // A project is a group of executions in the Tasks sidebar: show it
      // open there, so its executions are one click away.
      nav.selectAccount(project.accountId);
      nav.selectSection(const SectionId('zentao.tasks'));
      ref
          .read(zentaoExecutionsExpandedProvider.notifier)
          .expand(project.accountId);
      ref
          .read(zentaoExecutionProjectsExpandedProvider.notifier)
          .expand('${project.accountId}:${project.id}');
    case ZenTaoPersonHit(:final person):
      _leaveDetailOverChat(ref);
      await ref.read(openZenTaoPersonProvider)?.call(context, ref, person);
    case ZenTaoMessageHit(:final message):
      _leaveDetailOverChat(ref);
      ref.read(openZenTaoChatMessageProvider)?.call(ref, message);
  }
}

/// A ticket open over the chat would stay on top of the chat a person or
/// message opens; one open on another place waits there.
void _leaveDetailOverChat(WidgetRef ref) {
  if (ref.read(railTargetProvider) is ChatTarget) {
    ref.read(appNavProvider.notifier).closeTicket();
  }
}
