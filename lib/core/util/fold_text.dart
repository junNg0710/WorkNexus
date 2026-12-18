/// Reduces text to the form searches compare: lower case, without Vietnamese
/// diacritics (`Đường` → `duong`) and with runs of whitespace collapsed, so
/// "loi" finds "Lỗi". Both the searched text and the query go through it.
class FoldText {
  const FoldText();

  /// Combining diacritics, for text typed in decomposed form (NFD).
  static final _combining = RegExp('[̀-ͯ]');

  static final _space = RegExp(r'\s+');

  static const _bases = {
    'a': 'àáạảãâầấậẩẫăằắặẳẵ',
    'e': 'èéẹẻẽêềếệểễ',
    'i': 'ìíịỉĩ',
    'o': 'òóọỏõôồốộổỗơờớợởỡ',
    'u': 'ùúụủũưừứựửữ',
    'y': 'ỳýỵỷỹ',
    'd': 'đ',
  };

  static final _baseOf = {
    for (final MapEntry(key: base, value: accented) in _bases.entries)
      for (final rune in accented.runes) rune: base.codeUnitAt(0),
  };

  String call(String text) {
    final out = StringBuffer();
    for (final rune in text.toLowerCase().runes) {
      out.writeCharCode(_baseOf[rune] ?? rune);
    }
    return out
        .toString()
        .replaceAll(_combining, '')
        .replaceAll(_space, ' ')
        .trim();
  }
}

/// [FoldText] that remembers what it folded, for text folded again and again
/// in passes over mostly the same data: thousands of ticket titles take longer
/// than a frame to fold, and looking them up takes a fraction of one.
///
/// [sweep] ends a pass. What the pass did not fold is forgotten then, so the
/// memory holds only the text of the latest pass.
class FoldTextMemo {
  FoldTextMemo([this._fold = const FoldText()]);

  final FoldText _fold;
  var _before = <String, String>{};
  var _now = <String, String>{};

  String call(String text) => _now[text] ??= _before[text] ?? _fold(text);

  void sweep() {
    _before = _now;
    _now = {};
  }
}
