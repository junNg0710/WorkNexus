import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/features/chat/domain/repositories/chat_media_stickers_preference.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_media_stickers_providers.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_media_stickers_switch.dart';
import 'package:work_nexus/l10n/app_localizations.dart';

class _Preference extends Mock implements ChatMediaStickersPreference {}

void main() {
  testWidgets('the row shows stickers and saves the choice', (tester) async {
    final preference = _Preference();
    when(preference.isShown).thenAnswer((_) async => const Ok(false));
    when(
      () => preference.setShown(any()),
    ).thenAnswer((_) async => const Ok(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chatMediaStickersPreferenceProvider.overrideWithValue(preference),
        ],
        child: MaterialApp(
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          theme: buildAppTheme(
            variant: AppThemeVariant.light,
            surface: SurfaceStyle.outline,
            density: AppDensity.comfortable,
          ),
          home: const Scaffold(body: ChatMediaStickersSwitch()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    bool on() => tester.widget<Switch>(find.byType(Switch)).value;

    expect(find.text('Show stickers'), findsOneWidget);
    expect(on(), isFalse);

    await tester.tap(find.text('Show stickers'));
    await tester.pumpAndSettle();

    expect(on(), isTrue);
    verify(() => preference.setShown(true)).called(1);
  });
}
