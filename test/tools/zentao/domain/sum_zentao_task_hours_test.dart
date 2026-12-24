import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/entities/provider_entity.dart';
import 'package:work_nexus/tools/zentao/domain/usecases/sum_zentao_task_hours.dart';

void main() {
  const sum = SumZenTaoTaskHours();
  const task = ZenTaoTaskEntity(estimate: 16, consumed: 10, left: 9);

  test('an open task has its hours left', () {
    expect(sum(task, open: true), (logged: 10.0, left: 9.0, estimate: 16.0));
  });

  test('a finished task has none left', () {
    expect(sum(task, open: false).left, 0);
  });

  test('missing hours count as none', () {
    expect(sum(const ZenTaoTaskEntity(), open: true), (
      logged: 0.0,
      left: 0.0,
      estimate: 0.0,
    ));
  });
}
