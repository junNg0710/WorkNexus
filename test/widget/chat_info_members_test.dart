import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:work_nexus/core/error/failure.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/features/chat/domain/repositories/chat_repository.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_providers.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_avatar.dart';

class _MockRepository extends Mock implements ChatRepository {}

const _thread = (accountId: 'acc', chatGid: 'g1');

void main() {
  test('a group\'s members are there at once the next time they show, and '
      'stay while they are read again', () async {
    final repo = _MockRepository();
    var reply = Completer<Result<List<int>>>()..complete(const Ok([1, 2]));
    when(() => repo.members('acc', 'g1')).thenAnswer((_) => reply.future);
    final container = ProviderContainer(
      overrides: [chatRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
    final provider = chatMembersProvider(_thread);

    final shown = container.listen(provider, (_, _) {});
    await container.read(provider.future);
    shown.close();
    await container.pump();

    reply = Completer();
    container.listen(provider, (_, _) {});
    expect(container.read(provider).value?.valueOrNull, [1, 2]);
    container.invalidate(provider);
    expect(container.read(provider).value?.valueOrNull, [1, 2]);
    reply.complete(const Ok([1, 2, 3]));
    await container.read(provider.future);
    expect(container.read(provider).value?.valueOrNull, [1, 2, 3]);
  });

  test('members that could not be had are asked for again', () async {
    final repo = _MockRepository();
    when(
      () => repo.members('acc', 'g1'),
    ).thenAnswer((_) async => const Err(NetworkFailure('offline')));
    final container = ProviderContainer(
      overrides: [chatRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
    final provider = chatMembersProvider(_thread);
    container.listen(provider, (_, _) {}).close();
    await container.pump();
    await container.read(provider.future);
    await container.pump();
    container.listen(provider, (_, _) {});
    await container.read(provider.future);
    verify(() => repo.members('acc', 'g1')).called(greaterThan(1));
  });

  testWidgets('avatars a little different in size share one decoded photo, '
      'which shows without a fade', (tester) async {
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(
          variant: AppThemeVariant.light,
          surface: SurfaceStyle.outline,
          density: AppDensity.comfortable,
        ),
        home: Row(
          children: [
            for (final size in [28.0, 32.0, 40.0])
              ChatAvatar(
                name: 'Dyno',
                imageUrl: 'https://example.com/a.png',
                diameter: size,
              ),
          ],
        ),
      ),
    );
    final pictures = tester
        .widgetList<CachedNetworkImage>(find.byType(CachedNetworkImage))
        .toList();
    expect(pictures, hasLength(3));
    expect(pictures.map((p) => p.memCacheWidth).toSet(), hasLength(1));
    expect(pictures.map((p) => p.fadeInDuration).toSet(), {Duration.zero});
    expect(pictures.map((p) => p.fadeOutDuration).toSet(), {Duration.zero});
  });
}
