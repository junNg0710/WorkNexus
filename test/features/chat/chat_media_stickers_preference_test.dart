import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:work_nexus/core/database/app_settings_kv_store.dart';
import 'package:work_nexus/core/database/database.dart';
import 'package:work_nexus/core/error/failure.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/features/chat/data/repositories/local_chat_media_stickers_preference.dart';
import 'package:work_nexus/features/chat/domain/repositories/chat_media_stickers_preference.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_media_stickers_providers.dart';

class _MockPreference extends Mock implements ChatMediaStickersPreference {}

void main() {
  group('LocalChatMediaStickersPreference', () {
    late AppDatabase db;
    late LocalChatMediaStickersPreference preference;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      preference = LocalChatMediaStickersPreference(AppSettingsKvStore(db));
    });

    tearDown(() => db.close());

    test('hides stickers before anything is saved', () async {
      expect((await preference.isShown()).valueOrNull, isFalse);
    });

    test('remembers showing and hiding them again', () async {
      await preference.setShown(true);
      expect((await preference.isShown()).valueOrNull, isTrue);

      // A new store over the same database: as after a restart.
      final reopened = LocalChatMediaStickersPreference(AppSettingsKvStore(db));
      expect((await reopened.isShown()).valueOrNull, isTrue);

      await reopened.setShown(false);
      expect((await preference.isShown()).valueOrNull, isFalse);
    });
  });

  group('ChatMediaStickersVisibility', () {
    late _MockPreference preference;

    ProviderContainer container() {
      final c = ProviderContainer(
        overrides: [
          chatMediaStickersPreferenceProvider.overrideWithValue(preference),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    setUp(() => preference = _MockPreference());

    test('starts from the saved choice', () async {
      when(() => preference.isShown()).thenAnswer((_) async => const Ok(true));

      expect(
        await container().read(chatMediaShowsStickersProvider.future),
        isTrue,
      );
    });

    test('hides stickers when the choice cannot be read', () async {
      when(
        () => preference.isShown(),
      ).thenAnswer((_) async => const Err(StorageFailure('locked')));

      expect(
        await container().read(chatMediaShowsStickersProvider.future),
        isFalse,
      );
    });

    test('applies a change at once and saves it', () async {
      when(() => preference.isShown()).thenAnswer((_) async => const Ok(false));
      when(
        () => preference.setShown(true),
      ).thenAnswer((_) async => const Ok(null));
      final c = container();
      await c.read(chatMediaShowsStickersProvider.future);

      final result = await c
          .read(chatMediaShowsStickersProvider.notifier)
          .setShown(true);

      expect(result, isA<Ok<void>>());
      expect(c.read(chatMediaShowsStickersProvider).value, isTrue);
      verify(() => preference.setShown(true)).called(1);
    });

    test('keeps the change for this run when saving fails', () async {
      when(() => preference.isShown()).thenAnswer((_) async => const Ok(false));
      when(
        () => preference.setShown(true),
      ).thenAnswer((_) async => const Err(StorageFailure('disk full')));
      final c = container();
      await c.read(chatMediaShowsStickersProvider.future);

      final result = await c
          .read(chatMediaShowsStickersProvider.notifier)
          .setShown(true);

      expect(result, isA<Err<void>>());
      expect(c.read(chatMediaShowsStickersProvider).value, isTrue);
    });
  });
}
