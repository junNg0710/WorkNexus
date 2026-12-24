import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/tools/zentao/domain/usecases/pick_recent_scopes.dart';
import 'package:work_nexus/tools/zentao/domain/usecases/record_recent_scope.dart';

void main() {
  group('RecordRecentScope', () {
    const record = RecordRecentScope();
    String keyOf(String x) => x;

    test('the one opened leads, the one left follows, then the rest', () {
      expect(record(['a', 'b'], opened: 'c', left: 'd', keyOf: keyOf), [
        'c',
        'd',
        'a',
        'b',
      ]);
    });

    test('each shows once, where it was last opened or left', () {
      expect(record(['a', 'b', 'c'], opened: 'b', left: 'c', keyOf: keyOf), [
        'b',
        'c',
        'a',
      ]);
    });

    test('nothing left: only the one opened moves up', () {
      expect(record(['a', 'b'], opened: 'b', keyOf: keyOf), ['b', 'a']);
    });

    test('keeps at most eight', () {
      final kept = record(
        [for (var i = 0; i < 8; i++) '$i'],
        opened: 'new',
        left: 'old',
        keyOf: keyOf,
      );
      expect(kept, hasLength(8));
      expect(kept.take(3), ['new', 'old', '0']);
    });

    test('tells entries apart by their key', () {
      final kept = record(
        [(id: '1', name: 'Old name')],
        opened: (id: '1', name: 'New name'),
        keyOf: (x) => x.id,
      );
      expect(kept, [(id: '1', name: 'New name')]);
    });
  });

  group('PickRecentScopes', () {
    const pick = PickRecentScopes();

    test('leaves out what the pane shows above, newest first', () {
      expect(pick(['a', 'b', 'c', 'd'], shown: {'a', 'c'}.contains), [
        'b',
        'd',
      ]);
    });

    test('shows at most five', () {
      expect(pick([for (var i = 0; i < 8; i++) '$i'], shown: (_) => false), [
        '0',
        '1',
        '2',
        '3',
        '4',
      ]);
    });

    test('the five are counted after leaving out the shown ones', () {
      expect(
        pick([for (var i = 0; i < 8; i++) '$i'], shown: {'0', '1'}.contains),
        ['2', '3', '4', '5', '6'],
      );
    });
  });
}
