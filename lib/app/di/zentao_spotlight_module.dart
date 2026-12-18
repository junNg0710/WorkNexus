import 'package:injectable/injectable.dart';

import '../../core/domain/adapters/zentao_ticket_service.dart';
import '../../core/domain/repositories/ticket_repository.dart';
import '../../features/chat/domain/repositories/chat_repository.dart';
import '../../shared/sync/data/sync_coordinator.dart';
import '../../tools/zentao/data/repositories/classic_zentao_server_search.dart';
import '../../tools/zentao/domain/repositories/zentao_chat_search.dart';
import '../../tools/zentao/domain/repositories/zentao_doc_repository.dart';
import '../../tools/zentao/domain/repositories/zentao_server_search.dart';
import 'chat_zentao_chat_search.dart';

/// Wiring for ZenTao Spotlight, kept out of the main composition root
/// (`service_locator.dart`) so that file stays within its size budget.
@module
abstract class ZenTaoSpotlightModule {
  @lazySingleton
  ZenTaoChatSearch zenTaoChatSearch(ChatRepository chats) =>
      ChatZenTaoChatSearch(chats);

  @lazySingleton
  ZenTaoServerSearch zenTaoServerSearch(
    SyncCoordinator coordinator,
    TicketRepository tickets,
    ZenTaoTicketService ticketService,
    ZenTaoDocRepository docs,
  ) => ClassicZenTaoServerSearch(coordinator, tickets, ticketService, docs);
}
