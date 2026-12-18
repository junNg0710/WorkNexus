import 'dart:ui';

/// Colour tokens of the cards under a message for what it links.
abstract final class ChatPreviewColors {
  /// The TBChat style's card: away from the bubble's own fill, so it does not
  /// read as another message.
  static const tbchatLight = Color(0xFFEEF2EF);
  static const tbchatDark = Color(0xFF0C1215);

  /// How much of its kind's colour a card's header has over the fill, and the
  /// line under it.
  static double headerShare(Brightness b) => b == Brightness.dark ? 0.24 : 0.15;
  static double headerLineShare(Brightness b) => headerShare(b) + 0.14;
}

/// YouTube's red, on the tile before a linked video's site: its brand colour
/// in every theme.
const kYouTubeRed = Color(0xFFE62117);

/// A QR code's squares and the white tile under them: dark on light in
/// every theme, as a phone's camera reads it best.
const kQrInk = Color(0xFF111111);
const kQrPaper = Color(0xFFFFFFFF);
