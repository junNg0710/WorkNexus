import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/shared/board/domain/entities/paged_view_state.dart';
import 'package:work_nexus/tools/zentao/domain/usecases/first_look_of_quiet_column.dart';

/// A rarely worked on column folds at first only while it holds tickets.
void main() {
  const look = FirstLookOfQuietColumn();
  const loading = PagedViewState(loading: true);
  const loaded = PagedViewState(page: 1, ids: {'t1'});

  test('holding tickets: folded, for good', () {
    expect(look(count: 3, view: loading, shown: const {}), (
      folded: true,
      settled: true,
    ));
  });

  test('shown empty by its view: open, for good', () {
    expect(look(count: 0, view: loaded, shown: const {'t1'}), (
      folded: false,
      settled: true,
    ));
    expect(
      look(count: 0, view: const PagedViewState(page: 1), shown: const {}),
      (folded: false, settled: true),
    );
  });

  test('a page the board has not read back yet: open for now', () {
    expect(look(count: 0, view: loaded, shown: const {}), (
      folded: false,
      settled: false,
    ));
  });

  test('empty while its view loads: open for now', () {
    expect(look(count: 0, view: loading, shown: const {}), (
      folded: false,
      settled: false,
    ));
  });

  test('empty while its view waits to be asked: folded for now', () {
    expect(look(count: 0, view: const PagedViewState(), shown: const {}), (
      folded: true,
      settled: false,
    ));
  });
}
