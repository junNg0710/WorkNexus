import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:work_nexus/core/di/hidden_sticker_packs.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_sticker.dart';
import 'package:work_nexus/features/chat/domain/repositories/sticker_repository.dart';
import 'package:work_nexus/features/chat/presentation/providers/sticker_providers.dart';

class _MockStickers extends Mock implements StickerRepository {}

const _team = ChatSticker(id: 'a', pack: 'Team', name: 'a.png', location: 'a');
const _other = ChatSticker(
  id: 'b',
  pack: 'Animals',
  name: 'b.png',
  location: 'b',
);

void main() {
  late _MockStickers stickers;

  setUp(() {
    stickers = _MockStickers();
    when(
      () => stickers.stickers(),
    ).thenAnswer((_) async => const Ok([_team, _other]));
  });

  Future<List<ChatSticker>?> read(Set<String> hidden) async {
    final container = ProviderContainer(
      overrides: [
        stickerRepositoryProvider.overrideWithValue(stickers),
        hiddenStickerPacksProvider.overrideWithValue(hidden),
      ],
    );
    addTearDown(container.dispose);
    final sub = container.listen(chatStickersProvider, (_, _) {});
    addTearDown(sub.close);
    return (await container.read(chatStickersProvider.future)).valueOrNull;
  }

  test('the sticker panel leaves out a hidden bundled set', () async {
    expect(await read({'Team'}), [_other]);
  });

  test('the sticker panel shows every set when none is hidden', () async {
    expect(await read(const {}), [_team, _other]);
  });
}
