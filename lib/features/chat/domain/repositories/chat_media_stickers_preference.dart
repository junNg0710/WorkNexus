import '../../../../core/error/result.dart';

/// Whether the stickers sent in a chat are listed with its photos and videos
/// ("Files & media"), in every chat on this device.
abstract class ChatMediaStickersPreference {
  /// False until the user shows them.
  Future<Result<bool>> isShown();

  Future<Result<void>> setShown(bool shown);
}
