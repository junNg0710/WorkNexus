import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mocktail/mocktail.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/core/theme/app_colors.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/features/chat/domain/repositories/chat_media_stickers_preference.dart';
import 'package:work_nexus/features/chat/domain/value_objects/message_content.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_media_stickers_providers.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_image_viewer_bar.dart';
import 'package:work_nexus/l10n/app_localizations.dart';

class _Preference extends Mock implements ChatMediaStickersPreference {}

Future<void> _pumpBar(
  WidgetTester tester, {
  String name = 'cat.jpg',
  VoidCallback? onRotate,
  ChatMediaStickersPreference? preference,
}) async {
  final stickers = preference ?? _Preference();
  if (preference == null) {
    when(stickers.isShown).thenAnswer((_) async => const Ok(false));
  }
  tester.view.physicalSize = const Size(1200, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final transform = TransformationController();
  addTearDown(transform.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        chatMediaStickersPreferenceProvider.overrideWithValue(stickers),
      ],
      child: MaterialApp(
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        theme: buildAppTheme(
          variant: AppThemeVariant.dark,
          surface: SurfaceStyle.outline,
          density: AppDensity.comfortable,
        ),
        home: Scaffold(
          body: ChatImageViewerBar(
            image:
                MessageContent.image(fileId: 1, name: name, size: 1000, time: 0)
                    as ImageContent,
            position: '1 / 1',
            transform: transform,
            onZoomIn: () {},
            onZoomOut: () {},
            onFit: () {},
            onRotate: onRotate ?? () {},
            onCopy: () {},
            onSave: () {},
            onSaveSticker: () {},
            onOpenExternally: () {},
            onClose: () {},
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('every action is one click on the bar', (tester) async {
    var rotated = 0;
    await _pumpBar(tester, onRotate: () => rotated++);

    expect(find.byIcon(LucideIcons.zoomIn300), findsOneWidget);
    expect(find.byIcon(LucideIcons.download300), findsOneWidget);
    expect(find.byIcon(LucideIcons.ellipsis300), findsNothing);

    await tester.tap(find.byIcon(LucideIcons.rotateCw300));
    await tester.pumpAndSettle();
    expect(rotated, 1);
  });

  testWidgets('a sticker is titled without its sent mark', (tester) async {
    await _pumpBar(tester, name: 'wn-sticker_cam_on.png');

    expect(find.text('cam_on.png'), findsOneWidget);
    expect(find.textContaining('wn-sticker_'), findsNothing);
  });

  testWidgets('the bar shows stickers among the photos, lit while they '
      'show', (tester) async {
    final preference = _Preference();
    when(preference.isShown).thenAnswer((_) async => const Ok(false));
    when(
      () => preference.setShown(any()),
    ).thenAnswer((_) async => const Ok(null));
    await _pumpBar(tester, preference: preference);
    await tester.pumpAndSettle();
    final button = find.widgetWithIcon(IconButton, LucideIcons.smile300);
    bool lit() =>
        tester.widget<IconButton>(button).color ==
        tester.element(button).colors.accent;

    expect(lit(), isFalse);
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(lit(), isTrue);
    verify(() => preference.setShown(true)).called(1);
  });
}
