import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/adapters/provider_adapter.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/util/fold_text.dart';
import 'package:work_nexus/tools/zentao/domain/entities/zentao_person.dart';
import 'package:work_nexus/tools/zentao/domain/usecases/build_zentao_search_index.dart';
import 'package:work_nexus/tools/zentao/domain/value_objects/zentao_search_index.dart';

/// Counts the folds that get past the memo.
class _CountingFold extends FoldText {
  int calls = 0;

  @override
  String call(String text) {
    calls++;
    return super.call(text);
  }
}

const _account = (id: 'a1', label: 'thanh');

/// A new read of the synced tickets: new objects and strings, the same text.
List<Ticket> _tickets({String? firstTitle}) => [
  for (var i = 0; i < 40; i++)
    Ticket(
      id: 'a1:bug:$i',
      accountId: 'a1',
      projectId: 'p',
      providerType: ProviderType.zentao,
      externalKey: '$i',
      externalType: 'bug',
      title: i == 0 && firstTitle != null ? firstTitle : 'Lỗi màn hình số $i',
      body: '',
      priority: Priority.medium,
      status: UnifiedStatus.todo,
      providerStatus: 'active',
      sourceHash: 'h',
    ),
];

ZenTaoSearchIndex _build(BuildZenTaoSearchIndex build, List<Ticket> tickets) =>
    build(
      accounts: const [_account],
      tickets: tickets,
      people: const [
        ZenTaoPerson(accountId: 'a1', userId: 1, login: 'thanh', name: 'Thành'),
      ],
      products: const [
        ProviderProduct(id: 'p1', name: 'Ví điện tử', accountId: 'a1'),
      ],
    );

List<(String, String?)> _folded(ZenTaoSearchIndex index) => [
  for (final e in [...index.tickets, ...index.people, ...index.products])
    (e.text, e.key),
];

void main() {
  group('BuildZenTaoSearchIndex with a memo', () {
    test('builds the same index as without one', () {
      final tickets = _tickets();
      expect(
        _folded(_build(BuildZenTaoSearchIndex(memo: FoldTextMemo()), tickets)),
        _folded(_build(const BuildZenTaoSearchIndex(), tickets)),
      );
    });

    // The index is built again on every change of a source; folding all the
    // synced tickets' titles each time took longer than a frame.
    test('rebuilt over the same data, folds nothing again', () {
      final fold = _CountingFold();
      final build = BuildZenTaoSearchIndex(memo: FoldTextMemo(fold));
      _build(build, _tickets());
      final cold = fold.calls;
      expect(cold, greaterThan(0));

      _build(build, _tickets());
      _build(build, _tickets());
      expect(fold.calls, cold);
    });

    test('rebuilt with one title changed, folds only that title', () {
      final fold = _CountingFold();
      final build = BuildZenTaoSearchIndex(memo: FoldTextMemo(fold));
      _build(build, _tickets());
      final cold = fold.calls;

      final index = _build(build, _tickets(firstTitle: 'Đã sửa lỗi'));
      expect(fold.calls, cold + 1);
      expect(index.tickets.first.text, 'da sua loi');
    });
  });
}
