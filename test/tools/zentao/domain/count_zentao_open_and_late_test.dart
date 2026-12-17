import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/entities/provider_entity.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/domain/value_objects/zentao_task_column.dart';
import 'package:work_nexus/shared/board/domain/entities/paged_view_state.dart';
import 'package:work_nexus/tools/zentao/domain/usecases/count_zentao_open_and_late.dart';

Ticket _task(String id, String status, {String deadline = ''}) => Ticket(
  id: id,
  accountId: 'a',
  projectId: 'p',
  providerType: ProviderType.zentao,
  externalKey: id,
  title: 'Task $id',
  body: '',
  priority: Priority.medium,
  status: UnifiedStatus.inprogress,
  providerStatus: status,
  sourceHash: 'h',
  externalType: 'task',
  providerEntity: ZenTaoTaskEntity(deadline: deadline),
);

void main() {
  const count = CountZenTaoOpenAndLate();
  final now = DateTime(2026, 10, 14);

  test('counts the open tickets and the late ones among them', () {
    final tickets = [
      _task('1', 'doing', deadline: '2026-10-10'),
      _task('2', 'wait', deadline: '2026-10-20'),
      _task('3', 'done', deadline: '2026-10-01'),
      _task('4', 'pause'),
    ];
    expect(count(tickets, now: now), (open: 3, late: 1));
  });

  test("the server's open count wins over the loaded one", () {
    expect(count([_task('1', 'doing')], now: now, serverOpen: 40), (
      open: 40,
      late: 0,
    ));
  });

  test('a page with no tickets has no counts', () {
    expect(count(const [], now: now), isNull);
  });

  test("the server's count of open tasks waits for every open view", () {
    const loaded = PagedViewState(page: 1, total: 5);
    final views = {
      ZenTaoTaskColumn.notStarted: loaded,
      ZenTaoTaskColumn.inProgress: loaded,
      ZenTaoTaskColumn.doneVerify: const PagedViewState(page: 1, total: 99),
    };
    expect(CountZenTaoOpenAndLate.serverOpenTasks(views), isNull);
    views[ZenTaoTaskColumn.paused] = loaded;
    expect(CountZenTaoOpenAndLate.serverOpenTasks(views), 15);
  });

  test("the server's count of open bugs is the active view's, not mine", () {
    const active = PagedViewState(page: 1, total: 7);
    expect(CountZenTaoOpenAndLate.serverOpenBugs(active, related: false), 7);
    expect(CountZenTaoOpenAndLate.serverOpenBugs(active, related: true), null);
    expect(
      CountZenTaoOpenAndLate.serverOpenBugs(
        const PagedViewState(),
        related: false,
      ),
      isNull,
    );
  });
}
