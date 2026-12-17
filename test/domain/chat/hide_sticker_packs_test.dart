import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_sticker.dart';
import 'package:work_nexus/features/chat/domain/usecases/hide_sticker_packs.dart';

ChatSticker _sticker(String id, String pack, {bool custom = false}) =>
    ChatSticker(
      id: id,
      pack: pack,
      name: '$id.png',
      location: id,
      custom: custom,
    );

void main() {
  const hide = HideStickerPacks();
  final team = _sticker('ok', 'Team');
  final other = _sticker('wave', 'Animals');
  final imported = _sticker('imp', 'Team', custom: true);
  final mine = _sticker('mine', '', custom: true);

  test('leaves out the bundled sets it is told to hide', () {
    expect(hide([team, other, mine], {'Team'}), [other, mine]);
  });

  test('keeps an imported set that shares a hidden set name', () {
    expect(hide([team, imported], {'Team'}), [imported]);
  });

  test('hides nothing when no set is named', () {
    final all = [team, other, imported, mine];
    expect(hide(all, const {}), same(all));
  });
}
