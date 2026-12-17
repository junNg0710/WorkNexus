import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/core/widgets/ticket_kind_icon.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_user.dart';
import 'package:work_nexus/features/chat/domain/entities/link_preview.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_providers.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_work_providers.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_link_row.dart';
import 'package:work_nexus/features/chat/presentation/widgets/ticket_flow_labels.dart';
import 'package:work_nexus/l10n/app_localizations.dart';

const _users = {
  2: ChatUser(accountId: 'a', userId: 2, account: 'bao', realname: 'Bảo'),
};

const _story = Ticket(
  id: 'z:story:9',
  accountId: 'z',
  projectId: 'z:p',
  providerType: ProviderType.zentao,
  externalKey: '9',
  externalType: 'story',
  title: 'Xem ảnh nhanh hơn',
  body: '',
  priority: Priority.medium,
  status: UnifiedStatus.inprogress,
  providerStatus: 'active',
  sourceHash: '',
);

void main() {
  late int viewed;

  Future<void> pump(
    WidgetTester tester,
    String url, {
    bool isTicket = false,
    LinkPreview? preview,
  }) async {
    viewed = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chatLinkPreviewProvider.overrideWith((ref, url) async => preview),
          chatLinkedTicketProvider.overrideWith(
            (ref, url) => (ticket: _story, loading: false, failure: null),
          ),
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
          home: Scaffold(
            body: ChatLinkRow(
              link: (
                url: url,
                isTicket: isTicket,
                messageId: 7,
                senderId: 2,
                at: DateTime(2024, 5, 29, 9, 56),
              ),
              users: _users,
              onView: () => viewed++,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a page: its title, its site, who sent it and when', (
    tester,
  ) async {
    const url = 'https://www.example.com/guide';
    await pump(
      tester,
      url,
      preview: const LinkPreview(url: url, title: 'The guide'),
    );
    expect(find.text('The guide'), findsOneWidget);
    expect(find.text('example.com'), findsOneWidget);
    expect(find.text('E'), findsOneWidget, reason: 'no picture: a letter');
    expect(find.text('Bảo, May 29, 2024 at 09:56'), findsOneWidget);
  });

  testWidgets('a page that says nothing of itself shows its address', (
    tester,
  ) async {
    await pump(tester, 'https://wiki.example.com/a');
    expect(find.text('wiki.example.com/a'), findsOneWidget);
  });

  testWidgets('a story names itself and its state', (tester) async {
    await pump(
      tester,
      'https://zt.example.com/zentao/story-view-9.html',
      isTicket: true,
    );
    expect(find.text('Xem ảnh nhanh hơn'), findsOneWidget);
    expect(find.textContaining('Story #9, '), findsOneWidget);
  });

  test('the icon of a link is that of what it leads to', () {
    expect(ticketKind('https://zt.example.com/zentao/bug-view-9.html'), 'bug');
    for (final issue in [
      'https://gitlab.example.com/app/mobile/-/issues/3',
      'https://github.com/app/mobile/issues/3',
    ]) {
      expect(ticketKind(issue), 'issue');
      expect(ticketKindGlyph(ticketKind(issue)), LucideIcons.circleDot300);
    }
    expect(
      ticketKind('https://gitlab.example.com/app/mobile/-/merge_requests/3'),
      isNull,
    );
  });

  testWidgets('leads to its message, and copies its address', (tester) async {
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await pump(tester, 'https://wiki.example.com/a');

    await tester.tap(find.byTooltip('View in chat'));
    expect(viewed, 1);
    await tester.tap(find.byTooltip('Copy link'));
    await tester.pump();
    expect(copied, ['https://wiki.example.com/a']);
    expect(find.text('Link copied'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });
}
