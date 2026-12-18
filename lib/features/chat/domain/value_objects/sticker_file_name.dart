/// The file name a sticker is sent under. The chat server has no sticker
/// message, so a sticker travels as an ordinary image (the official client
/// shows it as one, under this name); its marked name is what tells it from a
/// shared photo.
abstract final class StickerFileName {
  /// Put before a sticker's own file name when it is sent.
  static const prefix = 'wn-sticker_';

  /// [name] marked as a sticker's: once, however often it passes through
  /// (a received sticker kept and sent again).
  static String of(String name) => isMarked(name) ? name : '$prefix$name';

  /// Whether [name] carries the sticker mark, in any letter case.
  static bool isMarked(String name) =>
      name.length >= prefix.length &&
      name.substring(0, prefix.length).toLowerCase() == prefix;

  /// [name] as shown to people: without the sticker mark.
  static String shown(String name) =>
      isMarked(name) ? name.substring(prefix.length) : name;
}
