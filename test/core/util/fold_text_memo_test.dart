import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/util/fold_text.dart';

/// Counts the folds that get past the memo.
class _CountingFold extends FoldText {
  int calls = 0;

  @override
  String call(String text) {
    calls++;
    return super.call(text);
  }
}

/// A fresh copy of [text], as the next read of the data brings.
String _copy(String text) => String.fromCharCodes(text.codeUnits);

void main() {
  test('folds as FoldText does', () {
    const text = '  Lỗi   Đăng nhập ';
    expect(FoldTextMemo()(text), const FoldText()(text));
  });

  test('folds a text once, however many passes fold it again', () {
    final fold = _CountingFold();
    final memo = FoldTextMemo(fold);
    for (var pass = 0; pass < 3; pass++) {
      memo(_copy('Lỗi đăng nhập'));
      memo(_copy('Swap'));
      memo(_copy('Swap'));
      memo.sweep();
    }
    expect(fold.calls, 2);
  });

  test('forgets what the latest pass did not fold', () {
    final fold = _CountingFold();
    final memo = FoldTextMemo(fold);
    memo('Swap');
    memo.sweep();
    memo('Wallet');
    memo.sweep();

    memo('Wallet');
    expect(fold.calls, 2);
    memo('Swap');
    expect(fold.calls, 3);
  });
}
