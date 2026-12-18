import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:work_nexus/core/domain/adapters/provider_adapter.dart';
import 'package:work_nexus/core/domain/entities/account.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/l10n/app_localizations.dart';
import 'package:work_nexus/tools/zentao/domain/entities/zentao_chat_hit.dart';
import 'package:work_nexus/tools/zentao/domain/entities/zentao_doc_summary.dart';
import 'package:work_nexus/tools/zentao/domain/entities/zentao_search_hit.dart';
import 'package:work_nexus/tools/zentao/domain/entities/zentao_server_match.dart';
import 'package:work_nexus/tools/zentao/domain/repositories/zentao_chat_search.dart';
import 'package:work_nexus/tools/zentao/domain/repositories/zentao_server_search.dart';
import 'package:work_nexus/tools/zentao/domain/usecases/build_zentao_search_index.dart';
import 'package:work_nexus/tools/zentao/presentation/providers/zentao_spotlight_providers.dart';
import 'package:work_nexus/tools/zentao/presentation/providers/zentao_spotlight_view_providers.dart';
import 'package:work_nexus/tools/zentao/presentation/spotlight/zentao_spotlight_dialog.dart';

final _index = const BuildZenTaoSearchIndex()(
  accounts: const [(id: 'a1', label: 'thanh')],
  docs: const [
    ZenTaoDocHit(
      accountId: 'a1',
      doc: ZenTaoDocSummary(id: 'd1', title: 'Alpha spec', libId: 'l1'),
      libName: 'Specs',
    ),
  ],
  products: const [
    ProviderProduct(id: 'p1', name: 'Alpha app', accountId: 'a1'),
  ],
);

/// Never called: the messages search is overridden, but the dialog still
/// reads the use case to cap what each tab shows.
class _FakeChatSearch extends Mock implements ZenTaoChatSearch {}

class _FakeServer extends Mock implements ZenTaoServerSearch {}

/// Opens the dialog from a button and records what it closes with.
class _Harness extends StatelessWidget {
  const _Harness({required this.onClosed});

  final ValueChanged<ZenTaoSearchHit?> onClosed;

  @override
  Widget build(BuildContext context) => Center(
    child: TextButton(
      onPressed: () async => onClosed(
        await showDialog<ZenTaoSearchHit>(
          context: context,
          builder: (_) => const ZenTaoSpotlightDialog(),
        ),
      ),
      child: const Text('open'),
    ),
  );
}

void main() {
  late List<ZenTaoSearchHit?> closedWith;

  /// Opens Spotlight; with [chats] (or [server]), messages (or the servers)
  /// are searched for real in it, for one ZenTao account, rather than
  /// finding none.
  Future<void> open(
    WidgetTester tester, {
    ZenTaoChatSearch? chats,
    ZenTaoServerSearch? server,
  }) async {
    closedWith = [];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          zentaoSpotlightIndexProvider.overrideWithValue(_index),
          zentaoSpotlightPartialFailureProvider.overrideWithValue(false),
          zentaoChatSearchProvider.overrideWithValue(
            chats ?? _FakeChatSearch(),
          ),
          if (chats == null)
            zentaoSpotlightMessagesProvider.overrideWith(
              (ref) async => (hits: const <ZenTaoChatHit>[], failure: null),
            )
          else
            openZenTaoChatMessageProvider.overrideWithValue((_, _) {}),
          zentaoServerSearchProvider.overrideWithValue(server ?? _FakeServer()),
          if (server == null)
            zentaoSpotlightServerProvider.overrideWith(
              (ref) async =>
                  (query: '', hits: const <ZenTaoSearchHit>[], failure: null),
            ),
          if (chats != null || server != null)
            zentaoSpotlightAccountsProvider.overrideWithValue(const [
              Account(
                id: 'a1',
                workspaceId: 'w1',
                providerType: ProviderType.zentao,
                handle: 'thanh',
              ),
            ]),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          theme: buildAppTheme(
            variant: AppThemeVariant.light,
            surface: SurfaceStyle.outline,
            density: AppDensity.comfortable,
          ),
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          home: Scaffold(body: _Harness(onClosed: closedWith.add)),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('explains itself until something is typed', (tester) async {
    await open(tester);
    expect(find.textContaining('Type a number'), findsOneWidget);
  });

  testWidgets('arrow keys move through the results; Enter picks', (
    tester,
  ) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), 'alpha');
    await tester.pumpAndSettle();

    expect(find.text('DOCS'), findsOneWidget);
    expect(find.text('PRODUCTS'), findsOneWidget);
    expect(find.text('Specs'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(closedWith, hasLength(1));
    expect(closedWith.single, isA<ZenTaoProductHit>());
  });

  testWidgets('says when nothing matches', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No results for “zzz”'), findsOneWidget);
  });

  testWidgets('Esc clears the query first, then closes', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), 'alpha');
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Alpha spec'), findsNothing);
    expect(closedWith, isEmpty);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(closedWith, [null]);
  });

  testWidgets('Enter is left to the input method while a word is composed', (
    tester,
  ) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), 'alpha');
    await tester.pumpAndSettle();
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'alpha',
        selection: TextSelection.collapsed(offset: 5),
        composing: TextRange(start: 0, end: 5),
      ),
    );
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(closedWith, isEmpty);
  });

  testWidgets('tabs narrow the results to one kind', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), 'alpha');
    await tester.pumpAndSettle();

    // All, then the two kinds found; nothing for kinds without a match.
    expect(find.text('All'), findsOneWidget);
    expect(find.text('Docs'), findsOneWidget);
    expect(find.text('Products'), findsOneWidget);
    expect(find.text('Executions'), findsNothing);

    await tester.tap(find.text('Products'));
    await tester.pumpAndSettle();
    expect(find.text('Alpha app'), findsOneWidget);
    expect(find.text('Alpha spec'), findsNothing);
    // One kind on screen: no heading over it.
    expect(find.text('PRODUCTS'), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(closedWith.single, isA<ZenTaoProductHit>());
  });

  testWidgets('Tab steps through the tabs, round to All', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), 'alpha');
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(find.text('Alpha app'), findsNothing);
    expect(find.text('Alpha spec'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(find.text('Alpha app'), findsOneWidget);
    expect(find.text('Alpha spec'), findsOneWidget);
  });

  testWidgets('switching tabs shows the found messages without a new search', (
    tester,
  ) async {
    final chats = _FakeChatSearch();
    when(
      () => chats.search('a1', 'alpha', limit: any(named: 'limit')),
    ).thenAnswer(
      (_) async => Ok([
        for (var d = 1; d <= 7; d++)
          ZenTaoChatHit(
            accountId: 'a1',
            chatGid: 'c1',
            text: 'alpha note $d',
            sentAt: DateTime(2026, 12, d),
          ),
      ]),
    );
    // Tall enough for every found row: the list builds only what shows.
    tester.view
      ..physicalSize = const Size(1200, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await open(tester, chats: chats);
    await tester.enterText(find.byType(TextField), 'alpha');
    // Past the pause in typing that the message search waits for.
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.textContaining('alpha note'), findsNWidgets(5));

    await tester.tap(find.text('Messages'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.pumpAndSettle();
    expect(find.textContaining('alpha note'), findsNWidgets(7));

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(find.textContaining('alpha note'), findsNWidgets(5));
    verify(
      () => chats.search('a1', 'alpha', limit: any(named: 'limit')),
    ).called(1);
  });

  /// Closes Spotlight from outside it, as a click beside it does.
  Future<void> clickOutside(WidgetTester tester) async {
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(find.byType(ZenTaoSpotlightDialog), findsNothing);
  }

  testWidgets('reopens on the query, tab and results it was closed with', (
    tester,
  ) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), 'alpha');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Products'));
    await tester.pumpAndSettle();
    await clickOutside(tester);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller?.text, 'alpha');
    expect(find.text('Alpha app'), findsOneWidget);
    expect(find.text('Alpha spec'), findsNothing);
  });

  testWidgets('reopened, the query is selected: one Backspace clears it', (
    tester,
  ) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), 'alpha');
    await tester.pumpAndSettle();
    await clickOutside(tester);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.focusNode?.hasFocus, isTrue);
    expect(
      field.controller?.selection,
      const TextSelection(baseOffset: 0, extentOffset: 5),
    );

    if (defaultTargetPlatform == TargetPlatform.macOS) {
      // macOS hands editing keys to the field as selectors.
      tester
          .state<EditableTextState>(find.byType(EditableText))
          .performSelector('deleteBackward:');
    } else {
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    }
    await tester.pumpAndSettle();
    expect(field.controller?.text, isEmpty);
    expect(find.textContaining('Type a number'), findsOneWidget);
  }, variant: TargetPlatformVariant.desktop());

  testWidgets('clearing the query brings the next search back to All', (
    tester,
  ) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), 'alpha');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Products'));
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.enterText(find.byType(TextField), 'alpha');
    await tester.pumpAndSettle();
    expect(find.text('Alpha app'), findsOneWidget);
    expect(find.text('Alpha spec'), findsOneWidget);
  });

  testWidgets('reopened, the found messages show at once and are searched '
      'again', (tester) async {
    final chats = _FakeChatSearch();
    when(
      () => chats.search('a1', 'alpha', limit: any(named: 'limit')),
    ).thenAnswer(
      (_) async => Ok([
        ZenTaoChatHit(
          accountId: 'a1',
          chatGid: 'c1',
          text: 'alpha note',
          sentAt: DateTime(2026, 12, 2),
        ),
      ]),
    );
    await open(tester, chats: chats);
    await tester.enterText(find.byType(TextField), 'alpha');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    await clickOutside(tester);

    await tester.tap(find.text('open'));
    await tester.pump();
    expect(find.text('alpha note'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('alpha note'), findsOneWidget);
    verify(
      () => chats.search('a1', 'alpha', limit: any(named: 'limit')),
    ).called(2);
  });

  testWidgets('what the servers find shows under its own heading and tab, '
      'without what is found here already', (tester) async {
    final server = _FakeServer();
    const bug = Ticket(
      id: 'a1:bug:9',
      accountId: 'a1',
      projectId: 'a1:bug',
      providerType: ProviderType.zentao,
      externalKey: '9',
      externalType: 'Bug',
      title: 'Wallet crash on start',
      body: '',
      priority: Priority.medium,
      status: UnifiedStatus.todo,
      providerStatus: 'active',
      sourceHash: 'h',
    );
    const bugMatch = ZenTaoServerMatch(accountId: 'a1', type: 'bug', id: '9');
    const docMatch = ZenTaoServerMatch(accountId: 'a1', type: 'doc', id: 'd1');
    when(
      () => server.find('a1', 'alpha'),
    ).thenAnswer((_) async => const Ok([bugMatch, docMatch]));
    when(
      () => server.load(bugMatch),
    ).thenAnswer((_) async => const Ok(ZenTaoSearchHit.ticket(bug)));
    when(() => server.load(docMatch)).thenAnswer(
      (_) async => const Ok(
        ZenTaoDocHit(
          accountId: 'a1',
          doc: ZenTaoDocSummary(id: 'd1', title: 'Alpha spec', libId: 'l1'),
        ),
      ),
    );
    await open(tester, server: server);
    await tester.enterText(find.byType(TextField), 'alpha');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(find.text('ON SERVER'), findsOneWidget);
    expect(find.text('Wallet crash on start'), findsOneWidget);
    // The document is found here too: it shows once, with the documents.
    expect(find.text('Alpha spec'), findsOneWidget);

    await tester.tap(find.text('On server'));
    await tester.pumpAndSettle();
    expect(find.text('Alpha spec'), findsNothing);
    expect(find.text('Wallet crash on start'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(closedWith.single, const ZenTaoSearchHit.ticket(bug));
  });
}
