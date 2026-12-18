import '../../../../core/database/app_settings_kv_store.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/error/result.dart';
import '../../domain/repositories/chat_media_stickers_preference.dart';

/// [ChatMediaStickersPreference] in the local `app_settings_kv` table.
class LocalChatMediaStickersPreference implements ChatMediaStickersPreference {
  const LocalChatMediaStickersPreference(this._store);

  static const _key = 'chat.media_show_stickers';

  final AppSettingsKvStore _store;

  @override
  Future<Result<bool>> isShown() async {
    try {
      return Ok(await _store.read(_key) == 'true');
    } on Object catch (e) {
      return Err(
        StorageFailure('Could not read the sticker list choice', cause: e),
      );
    }
  }

  @override
  Future<Result<void>> setShown(bool shown) async {
    try {
      await _store.write(_key, '$shown');
      return const Ok(null);
    } on Object catch (e) {
      return Err(
        StorageFailure('Could not save the sticker list choice', cause: e),
      );
    }
  }
}
