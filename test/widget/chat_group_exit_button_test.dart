import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/theme/app_colors.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_conversation.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_group_providers.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_group_actions.dart';
import 'package:work_nexus/l10n/app_localizations.dart';

const _thread = (accountId: 'acc', chatGid: 'g1');

void main() {
  Future<void> pump(WidgetTester tester, {required bool owner}) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chatGroupRightsProvider(_thread).overrideWithValue((
            rename: false,
            dismiss: owner,
            addMembers: false,
            removeMembers: false,
            leave: !owner,
            editSettings: false,
            manageAdmins: false,
          )),
        ],
        child: MaterialApp(
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          theme: buildAppTheme(
            variant: AppThemeVariant.dark,
            surface: SurfaceStyle.outline,
            density: AppDensity.comfortable,
          ),
          home: const Scaffold(
            body: ChatGroupExitButton(
              thread: _thread,
              chat: ChatConversation(
                accountId: 'acc',
                gid: 'g1',
                type: ChatType.group,
                name: 'Team',
              ),
              title: 'Team',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('leaving a group is a quiet red line of text, and asks first', (
    tester,
  ) async {
    for (final (owner, label) in [
      (false, 'Leave group'),
      (true, 'Dismiss group'),
    ]) {
      await pump(tester, owner: owner);
      final button = find.widgetWithText(ElevatedButton, label);
      final style = tester.widget<ElevatedButton>(button).style!;
      final context = tester.element(button);
      expect(style.backgroundColor?.resolve({}), Colors.transparent);
      expect(style.foregroundColor?.resolve({}), context.colors.error);

      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget, reason: label);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
    }
  });
}
