import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../../core/domain/adapters/provider_adapter.dart';
import '../../../../core/domain/entities/ticket.dart';
import 'zentao_chat_hit.dart';
import 'zentao_doc_summary.dart';
import 'zentao_person.dart';

part 'zentao_search_hit.freezed.dart';

/// One thing ZenTao Spotlight found; choosing it opens it.
@freezed
sealed class ZenTaoSearchHit with _$ZenTaoSearchHit {
  /// A synced bug, task or story: opens in the detail slide-over.
  const factory ZenTaoSearchHit.ticket(Ticket ticket) = ZenTaoTicketHit;

  /// ZenTao [type] (`bug`, `task`, `story`) number [id], not synced: fetched
  /// from [accountId]'s server when chosen. [accountLabel] tells the accounts
  /// apart when there are several.
  const factory ZenTaoSearchHit.byId({
    required String accountId,
    required String type,
    required String id,
    String? accountLabel,
  }) = ZenTaoByIdHit;

  /// A ZenTao user: opens the one-to-one chat with them.
  const factory ZenTaoSearchHit.person(ZenTaoPerson person) = ZenTaoPersonHit;

  /// A cached document: opens in its account's Docs reader.
  const factory ZenTaoSearchHit.doc({
    required String accountId,
    required ZenTaoDocSummary doc,
    String? libName,
  }) = ZenTaoDocHit;

  /// An execution: opens its task board.
  const factory ZenTaoSearchHit.execution(
    ProviderExecution execution, {
    String? projectName,
  }) = ZenTaoExecutionHit;

  /// A product: opens its bug board.
  const factory ZenTaoSearchHit.product(ProviderProduct product) =
      ZenTaoProductHit;

  /// A project: shows its executions in the Tasks sidebar.
  const factory ZenTaoSearchHit.project(ProviderProject project) =
      ZenTaoProjectHit;

  /// A stored chat message: opens the chat at it.
  const factory ZenTaoSearchHit.message(ZenTaoChatHit message) =
      ZenTaoMessageHit;
}
