import '../entities/chat_sticker.dart';

/// The stickers without the bundled sets named in [hidden]. The user's own
/// stickers and imported sets always stay.
class HideStickerPacks {
  const HideStickerPacks();

  List<ChatSticker> call(List<ChatSticker> stickers, Set<String> hidden) =>
      hidden.isEmpty
      ? stickers
      : [
          for (final sticker in stickers)
            if (sticker.custom || !hidden.contains(sticker.pack)) sticker,
        ];
}
