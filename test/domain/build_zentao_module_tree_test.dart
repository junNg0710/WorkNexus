import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/entities/provider_entity.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/tools/zentao/domain/usecases/build_zentao_module_tree.dart';

Ticket _bug(String id, String module, {String status = 'active'}) => Ticket(
  id: id,
  accountId: 'zt',
  projectId: 'p',
  providerType: ProviderType.zentao,
  externalKey: id,
  title: 'Bug $id',
  body: '',
  priority: Priority.medium,
  status: UnifiedStatus.todo,
  providerStatus: status,
  sourceHash: 'h',
  externalType: 'bug',
  providerEntity: TicketProviderEntity.zentaoBug(module: module),
);

/// The bug board's module tree: named and indented by path, counted from the
/// board's bugs, empty modules hidden on request.
void main() {
  const build = BuildZenTaoModuleTree();
  const paths = {
    '0': '',
    '1': 'Live stream',
    '2': 'Live stream/Share',
    '3': 'Feed',
    '4': 'Location',
  };
  final bugs = [_bug('a', '2'), _bug('b', '2'), _bug('c', '3'), _bug('d', '0')];

  List<String> names(ZenTaoModuleTree tree) => [
    for (final n in tree.nodes) '${'  ' * n.depth}${n.name}:${n.count}',
  ];

  test('names each module by its last path part, indented and counted', () {
    final tree = build(ZenTaoModuleTreeInput(paths: paths, tickets: bugs));
    expect(names(tree), ['Live stream:0', '  Share:2', 'Feed:1', 'Location:0']);
    expect(tree.total, 4);
  });

  test('hiding empty modules keeps parents of busy sub-modules', () {
    expect(
      names(
        build(
          ZenTaoModuleTreeInput(paths: paths, tickets: bugs, hideEmpty: true),
        ),
      ),
      ['Live stream:0', '  Share:2', 'Feed:1'],
    );
  });

  test('the picked module stays even when empty', () {
    expect(
      names(
        build(
          ZenTaoModuleTreeInput(
            paths: paths,
            tickets: bugs,
            hideEmpty: true,
            selected: '4',
          ),
        ),
      ),
      ['Live stream:0', '  Share:2', 'Feed:1', 'Location:0'],
    );
  });

  test('a module counts only the bugs still open', () {
    final tree = build(
      ZenTaoModuleTreeInput(
        paths: paths,
        tickets: [
          _bug('a', '3'),
          _bug('b', '3', status: 'closed'),
          _bug('c', '3', status: 'resolved'),
        ],
      ),
    );
    expect(tree.total, 1);
    expect(tree.nodes.firstWhere((n) => n.id == '3').count, 1);
  });
}
