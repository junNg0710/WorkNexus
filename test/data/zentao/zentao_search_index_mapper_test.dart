import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/tools/zentao/data/mappers/zentao_search_index_mapper.dart';
import 'package:work_nexus/tools/zentao/domain/entities/zentao_server_match.dart';

/// Shaped like a real ZenTao 21.x `search-index.json` view: `results` keyed
/// by search-index row, in rank order, each with the index's lossy title.
Map<String, Object?> _page(Object results) => {
  'title': 'Search',
  'results': results,
  'pager': {'recTotal': 87, 'recPerPage': 10, 'pageID': 1},
  'words': 'lỗi',
};

Map<String, Object?> _row(int row, String type, Object id) => {
  'id': row,
  'objectType': type,
  'objectID': id,
  'title':
      "web  admin :  user  remains  on  the  <span class='text-danger'>"
      'login </span>  page',
  'summary': 'khô ng  gen  mớ i',
};

void main() {
  test('reads the openable matches, best first', () {
    final matches = mapZenTaoSearchIndex(
      _page({
        '36762': _row(36762, 'doc', 102),
        '29003': _row(29003, 'bug', 4788),
        '24100': _row(24100, 'case', 77),
        '24003': _row(24003, 'task', '14256'),
        '19461': _row(19461, 'story', 9),
      }),
      accountId: 'a1',
    );

    expect(matches, const [
      ZenTaoServerMatch(accountId: 'a1', type: 'doc', id: '102'),
      ZenTaoServerMatch(accountId: 'a1', type: 'bug', id: '4788'),
      ZenTaoServerMatch(accountId: 'a1', type: 'task', id: '14256'),
      ZenTaoServerMatch(accountId: 'a1', type: 'story', id: '9'),
    ]);
  });

  test('nothing matched comes as an empty list', () {
    expect(mapZenTaoSearchIndex(_page(<Object>[]), accountId: 'a1'), isEmpty);
  });

  test('an object found twice counts once', () {
    final matches = mapZenTaoSearchIndex(
      _page([_row(1, 'bug', 5), _row(2, 'bug', '5')]),
      accountId: 'a1',
    );
    expect(matches, hasLength(1));
  });

  test('a page that is not the search results reads as none', () {
    expect(mapZenTaoSearchIndex(null, accountId: 'a1'), isNull);
    expect(mapZenTaoSearchIndex('<html>', accountId: 'a1'), isNull);
    expect(mapZenTaoSearchIndex({'title': 'Login'}, accountId: 'a1'), isNull);
  });
}
