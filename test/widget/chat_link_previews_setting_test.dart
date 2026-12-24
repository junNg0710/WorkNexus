import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/database/database.dart';
import 'package:work_nexus/core/settings/app_settings.dart';
import 'package:work_nexus/core/settings/link_preview_mode.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_link_previews_setting.dart';
import 'package:work_nexus/l10n/app_localizations.dart';

import '../support/di_test_harness.dart';

void main() {
  late AppDatabase db;

  setUp(() async => db = await setUpTestLocator());
  tearDown(() async => resetTestLocator(db));

  testWidgets('Off, Minimal, Full: picked at once, each with its own line', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          initialAppSettingsProvider.overrideWithValue(const AppSettings()),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          theme: buildAppTheme(
            variant: AppThemeVariant.light,
            surface: SurfaceStyle.outline,
            density: AppDensity.comfortable,
          ),
          home: const Scaffold(body: ChatLinkPreviewsSetting()),
        ),
      ),
    );
    LinkPreviewMode mode() => ProviderScope.containerOf(
      tester.element(find.byType(ChatLinkPreviewsSetting)),
    ).read(appSettingsProvider).chatLinkPreviews;

    expect(find.text('Link previews'), findsOneWidget);
    expect(mode(), LinkPreviewMode.full);
    expect(find.textContaining('Cards with the picture'), findsOneWidget);

    await tester.tap(find.text('Minimal'));
    await tester.pump();
    expect(mode(), LinkPreviewMode.minimal);
    expect(find.textContaining('A short preview'), findsOneWidget);

    await tester.tap(find.text('Off'));
    await tester.pump();
    expect(mode(), LinkPreviewMode.off);
    expect(find.textContaining('Links stay as text'), findsOneWidget);
    await disposeTree(tester);
  });
}
