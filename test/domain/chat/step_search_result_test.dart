import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/features/chat/domain/usecases/step_search_result.dart';

void main() {
  const step = StepSearchResult();

  test('starts at the newest, or going to newer ones at the oldest', () {
    expect(step(count: 3, at: -1, by: 1, hasMore: false), 0);
    expect(step(count: 3, at: -1, by: -1, hasMore: true), 2);
  });

  test('goes to the next one, round at the ends', () {
    expect(step(count: 3, at: 0, by: 1, hasMore: false), 1);
    expect(step(count: 3, at: 2, by: 1, hasMore: false), 0);
    expect(step(count: 3, at: 0, by: -1, hasMore: false), 2);
    expect(step(count: 1, at: 0, by: 1, hasMore: false), 0);
  });

  test('goes on to what is not loaded yet rather than round', () {
    expect(step(count: 3, at: 2, by: 1, hasMore: true), 3);
    expect(step(count: 3, at: 0, by: -1, hasMore: true), 2);
  });

  test('nothing found is nothing to go to', () {
    expect(step(count: 0, at: -1, by: 1, hasMore: false), isNull);
  });
}
