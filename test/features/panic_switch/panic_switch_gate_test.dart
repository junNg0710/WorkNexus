import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:work_nexus/core/di/providers.dart';
import 'package:work_nexus/core/domain/entities/account.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/features/panic_switch/domain/entities/panic_conversation.dart';
import 'package:work_nexus/features/panic_switch/domain/entities/panic_switch_config.dart';
import 'package:work_nexus/features/panic_switch/domain/panic_switch_constants.dart';
import 'package:work_nexus/features/panic_switch/domain/repositories/panic_chat_gateway.dart';
import 'package:work_nexus/features/panic_switch/presentation/providers/panic_switch_config_controller.dart';
import 'package:work_nexus/features/panic_switch/presentation/providers/panic_switch_providers.dart';

class _MockChats extends Mock implements PanicChatGateway {}

class _Config extends PanicSwitchConfigController {
  _Config(this._initial);

  final PanicSwitchConfig _initial;

  @override
  Future<PanicSwitchConfig> build() async => _initial;
}

const _zentao = Account(
  id: 'z',
  workspaceId: 'w',
  providerType: ProviderType.zentao,
  handle: 'h',
  baseUrl: PanicSwitchConstants.zentaoBaseUrl,
);

const _team = PanicConversation(
  gid: PanicSwitchConstants.teamGroupGid,
  kind: PanicChatKind.group,
  name: 'VN Mobile+Tester',
);

void main() {
  late _MockChats chats;
  late StreamController<List<PanicConversation>> conversations;

  setUp(() {
    chats = _MockChats();
    conversations = StreamController();
    when(
      () => chats.watchConversations('z'),
    ).thenAnswer((_) => conversations.stream);
  });

  // Not awaited: closing a stream nobody listened to never completes.
  tearDown(() => unawaited(conversations.close()));

  ProviderContainer container({
    List<Account> accounts = const [_zentao],
    PanicSwitchConfig config = const PanicSwitchConfig(),
  }) {
    final c = ProviderContainer(
      overrides: [
        accountsProvider.overrideWith((ref) => Stream.value(accounts)),
        panicChatGatewayProvider.overrideWithValue(chats),
        panicSwitchConfigProvider.overrideWith(() => _Config(config)),
      ],
    );
    addTearDown(c.dispose);
    // Kept alive as the app shell keeps them.
    c.listen(panicSwitchAccountProvider, (_, _) {});
    c.listen(panicGroupToSeedProvider, (_, _) {});
    return c;
  }

  test('is off while the chats load', () async {
    final c = container();
    await pumpEventQueue();

    expect(c.read(panicSwitchAccountProvider), isNull);
  });

  test('is off for a ZenTao user outside the team group, even in a group '
      'named like it', () async {
    final c = container();
    conversations.add(const [
      PanicConversation(gid: 'g', kind: PanicChatKind.group, name: 'Other'),
      PanicConversation(
        gid: 'copy',
        kind: PanicChatKind.group,
        name: 'VN Mobile+Tester',
      ),
    ]);
    await pumpEventQueue();

    expect(c.read(panicSwitchAccountProvider), isNull);
  });

  test('is on for a member, even with the group hidden, and off once '
      'they leave', () async {
    final c = container();
    conversations.add(const [
      PanicConversation(
        gid: PanicSwitchConstants.teamGroupGid,
        kind: PanicChatKind.group,
        name: 'VN Mobile+Tester',
        hidden: true,
      ),
    ]);
    await pumpEventQueue();
    expect(c.read(panicSwitchAccountProvider), _zentao);

    // Leaving or being removed archives the group in chat.
    conversations.add([_team.copyWith(archived: true)]);
    await pumpEventQueue();
    expect(c.read(panicSwitchAccountProvider), isNull);
  });

  test('is off without the ZenTao account, chats unread', () async {
    final c = container(accounts: const []);
    await pumpEventQueue();

    expect(c.read(panicSwitchAccountProvider), isNull);
    verifyNever(() => chats.watchConversations(any()));
  });

  test('counts as on for a member who left it switched on', () async {
    final c = container();
    c.listen(panicSwitchOnProvider, (_, _) {});
    conversations.add(const [_team]);
    await pumpEventQueue();

    expect(c.read(panicSwitchOnProvider), isTrue);
  });

  test('counts as off for a member who switched it off', () async {
    final c = container(config: const PanicSwitchConfig(enabled: false));
    c.listen(panicSwitchOnProvider, (_, _) {});
    conversations.add(const [_team]);
    await pumpEventQueue();

    expect(c.read(panicSwitchOnProvider), isFalse);
  });

  test('counts as off outside the team group, switched on or not', () async {
    final c = container();
    c.listen(panicSwitchOnProvider, (_, _) {});
    conversations.add(const [
      PanicConversation(gid: 'g', kind: PanicChatKind.group, name: 'Other'),
    ]);
    await pumpEventQueue();

    expect(c.read(panicSwitchOnProvider), isFalse);
  });

  test('seeds the team group until one is saved', () async {
    final fresh = container();
    conversations.add(const [_team]);
    await pumpEventQueue();
    expect(
      fresh.read(panicGroupToSeedProvider),
      PanicSwitchConstants.teamGroupGid,
    );
  });

  test('seeds nothing once a group is saved', () async {
    final saved = container(config: const PanicSwitchConfig(chatGid: 'mine'));
    conversations.add(const [_team]);
    await pumpEventQueue();
    expect(saved.read(panicGroupToSeedProvider), isNull);
  });
}
