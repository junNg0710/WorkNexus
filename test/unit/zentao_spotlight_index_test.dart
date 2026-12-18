import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/di/providers.dart';
import 'package:work_nexus/core/domain/adapters/provider_adapter.dart';
import 'package:work_nexus/core/domain/entities/account.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/tools/zentao/domain/entities/zentao_person.dart';
import 'package:work_nexus/tools/zentao/domain/entities/zentao_search_hit.dart';
import 'package:work_nexus/tools/zentao/domain/value_objects/zentao_search_index.dart';
import 'package:work_nexus/tools/zentao/presentation/providers/zentao_board_providers.dart';
import 'package:work_nexus/tools/zentao/presentation/providers/zentao_spotlight_providers.dart';

const _account = Account(
  id: 'a1',
  workspaceId: 'w1',
  providerType: ProviderType.zentao,
  handle: 'thanh',
);

final _tickets = [
  for (var i = 0; i < 20; i++)
    Ticket(
      id: 'a1:bug:$i',
      accountId: 'a1',
      projectId: 'p',
      providerType: ProviderType.zentao,
      externalKey: '$i',
      externalType: 'bug',
      title: 'Lỗi màn hình số $i',
      body: '',
      priority: Priority.medium,
      status: UnifiedStatus.todo,
      providerStatus: 'active',
      sourceHash: 'h',
    ),
];

void main() {
  late ProviderContainer container;

  setUp(() {
    container = ProviderContainer(
      overrides: [
        ticketsProvider.overrideWith((ref) => Stream.value(_tickets)),
        zentaoSpotlightAccountsProvider.overrideWithValue(const [_account]),
        zentaoSpotlightDocsProvider.overrideWith(
          (ref) async => (docs: const <ZenTaoDocHit>[], failure: null),
        ),
        zentaoSpotlightPeopleProvider.overrideWith(
          (ref) async => (people: const <ZenTaoPerson>[], failure: null),
        ),
        zentaoProductsProvider.overrideWith(
          (ref, id) => Stream.value(const <ProviderProduct>[]),
        ),
        zentaoProjectsProvider.overrideWith(
          (ref, id) => Stream.value(const <ProviderProject>[]),
        ),
      ],
    );
  });
  tearDown(() => container.dispose());

  /// Spotlight open: the index is watched until [close]d, as by the dialog.
  Future<(ZenTaoSearchIndex, void Function())> open() async {
    final sub = container.listen(zentaoSpotlightIndexProvider, (_, _) {});
    await container.read(ticketsProvider.future);
    await container.pump();
    return (container.read(zentaoSpotlightIndexProvider), sub.close);
  }

  // Each opening builds the index anew (it is let go on closing); folding
  // the synced tickets' titles again each time took longer than a frame.
  test('reopened, Spotlight builds its index without folding again', () async {
    final (first, close) = await open();
    expect(first.tickets, hasLength(_tickets.length));
    close();
    await container.pump();

    final (again, _) = await open();
    expect(again, isNot(same(first)));
    for (var i = 0; i < first.tickets.length; i++) {
      // The very strings the first opening folded, not folded anew.
      expect(again.tickets[i].text, same(first.tickets[i].text));
    }
  });
}
