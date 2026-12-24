import 'dart:async';

import 'package:flutter/material.dart' hide Viewport;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/app/app.dart';
import 'package:work_nexus/app/di/service_locator.dart';
import 'package:work_nexus/app/tool_registry.dart';
import 'package:work_nexus/core/database/database.dart';
import 'package:work_nexus/core/di/providers.dart' show ticketsProvider;
import 'package:work_nexus/core/domain/adapters/provider_adapter.dart';
import 'package:work_nexus/core/domain/entities/account.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/ticket_sort.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/core/navigation/navigation_providers.dart';
import 'package:work_nexus/core/navigation/ticket_editor_route.dart';
import 'package:work_nexus/core/platform/desktop_notifier.dart';
import 'package:work_nexus/core/tools/tool_registry_provider.dart';
import 'package:work_nexus/core/util/cancel_signal.dart';
import 'package:work_nexus/features/app_update/domain/entities/available_update.dart';
import 'package:work_nexus/features/app_update/domain/repositories/update_repository.dart';
import 'package:work_nexus/features/app_update/domain/usecases/check_for_update.dart';
import 'package:work_nexus/features/app_update/domain/usecases/download_update.dart';
import 'package:work_nexus/features/app_update/domain/usecases/install_update.dart';
import 'package:work_nexus/features/app_update/presentation/providers/update_controller.dart';
import 'package:work_nexus/features/app_update/presentation/providers/update_state.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_providers.dart';
import 'package:work_nexus/features/connections/presentation/providers/zentao_profile_startup_controller.dart';
import 'package:work_nexus/features/notifications/presentation/providers/notification_providers.dart';
import 'package:work_nexus/shared/board/presentation/widgets/board_refresh_button.dart';
import 'package:work_nexus/shared/detail/presentation/detail_placement.dart';
import 'package:work_nexus/tools/zentao/domain/repositories/zentao_view_pages.dart';
import 'package:work_nexus/tools/zentao/domain/value_objects/zentao_bug_stream.dart';
import 'package:work_nexus/tools/zentao/presentation/list/zentao_list_view.dart';
import 'package:work_nexus/tools/zentao/presentation/providers/zentao_board_providers.dart';
import 'package:work_nexus/tools/zentao/presentation/providers/zentao_bug_streams.dart';
import 'package:work_nexus/tools/zentao/presentation/providers/zentao_data_providers.dart';
import 'package:work_nexus/tools/zentao/presentation/widgets/zentao_find_field.dart';

import '../support/di_test_harness.dart';
import '../support/mini_app_overrides.dart';

class _FakeUpdateRepo implements UpdateRepository {
  @override
  Future<String> currentVersion() async => '1.0.0';

  @override
  Future<Result<UpdateVersionSnapshot?>> fetchLatestStableRelease() async =>
      const Ok(null);

  @override
  Future<Result<String>> download(
    AvailableUpdate update, {
    void Function(double progress)? onProgress,
  }) async => const Ok('');

  @override
  Future<Result<void>> install(String stagedPath) async => const Ok(null);

  @override
  Future<Result<List<ReleaseNote>>> fetchStableReleaseNotes() async =>
      const Ok([]);
}

class _Updates extends UpdateController {
  _Updates()
    : super(
        checkForUpdate: CheckForUpdate(_FakeUpdateRepo()),
        downloadUpdate: DownloadUpdate(_FakeUpdateRepo()),
        installUpdate: InstallUpdate(_FakeUpdateRepo()),
      );

  @override
  UpdateState build() => const UpdateIdle();
}

class _Notifier extends DesktopNotifier {
  @override
  Stream<String> get taps => const Stream.empty();

  @override
  Future<bool> initialize() async => true;

  @override
  Future<bool?> permissionGranted() async => true;
}

class _ProfileStartup implements ZenTaoProfileStartupController {
  @override
  void onAccountsLoaded(List<Account> accounts) {}
}

class _Nav extends AppNavController {
  _Nav(this._start);
  final AppNavState _start;

  @override
  AppNavState build() => _start;
}

/// ZenTao's views, empty; counts the pages asked for.
class _Pages implements ZenTaoViewPages {
  int bugPages = 0;

  /// How long ZenTao takes to answer a page.
  Duration delay = Duration.zero;

  @override
  Future<Result<ViewPage>> syncProductBugsPage({
    required String accountId,
    required String productId,
    required String browseType,
    required int page,
    required int limit,
    TicketSort sort = TicketSort.newest,
    CancelSignal? cancel,
  }) async {
    bugPages++;
    await Future<void>.delayed(delay);
    return const Ok(ViewPage(tickets: [], total: 0, hasMore: false));
  }

  @override
  Future<Result<ViewPage>> syncExecutionTasksPage({
    required String accountId,
    required String executionId,
    required String browseType,
    required int page,
    required int limit,
    TicketSort sort = TicketSort.newest,
    CancelSignal? cancel,
  }) async => const Ok(ViewPage(tickets: [], total: 0, hasMore: false));

  @override
  Future<Result<void>> rereadTickets(
    List<Ticket> tickets, {
    required String boardLabel,
  }) async => const Ok(null);
}

/// The app's keyboard shortcuts, sent to the real shell on the 2.0 pages.
void main() {
  late AppDatabase db;
  late _Pages pages;

  setUp(() async {
    db = await setUpTestLocator();
    pages = _Pages();
  });

  tearDown(() async {
    await getIt.reset();
    await db.close().timeout(
      const Duration(milliseconds: 300),
      onTimeout: () {},
    );
  });

  Future<ProviderContainer> pumpShell(
    WidgetTester tester, {
    String section = 'zentao.bugs',
    bool list = false,
    void Function(ProviderContainer)? onStart,
  }) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...miniAppShellOverrides(),
          toolRegistryProvider.overrideWithValue(defaultToolRegistry),
          updateControllerProvider.overrideWith(_Updates.new),
          notificationAccountsProvider.overrideWith((ref) => const []),
          chatAutoConnectProvider.overrideWith((ref) {}),
          selectedChatAccountIdProvider.overrideWithValue(null),
          zenTaoProfileStartupControllerProvider.overrideWith(
            (ref) => _ProfileStartup(),
          ),
          desktopNotifierProvider.overrideWith((ref) => _Notifier()),
          activeWorkspaceIdProvider.overrideWith((ref) => 'compB'),
          zentaoProductsProvider('ztB').overrideWith(
            (ref) => Stream.value(const [
              ProviderProduct(id: '1', name: 'ERP', accountId: 'ztB'),
              ProviderProduct(id: '2', name: 'CRM', accountId: 'ztB'),
            ]),
          ),
          zentaoViewPagesProvider.overrideWithValue(pages),
          appNavProvider.overrideWith(
            () => _Nav(
              AppNavState(
                rail: const RailTarget.account('ztB'),
                userSelectedWorkspace: true,
                locations: {
                  'ztB': ToolLocation(
                    section: SectionId(section),
                    scopeId: '1',
                    viewModes: {
                      if (list) SectionId(section): const ViewModeId('list'),
                    },
                  ),
                },
              ),
            ),
          ),
        ],
        child: const WorkNexusApp(),
      ),
    );
    onStart?.call(
      ProviderScope.containerOf(tester.element(find.byType(WorkNexusApp))),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    // The board picks its product after a frame; its header shows it after
    // another.
    await tester.pump();
    return ProviderScope.containerOf(tester.element(find.byType(WorkNexusApp)));
  }

  Future<void> chord(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    bool shift = false,
  }) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(key);
    if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pump(const Duration(milliseconds: 300));
  }

  bool focusedIn<T extends Widget>() =>
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<T>() !=
      null;

  final mac = TargetPlatformVariant.only(TargetPlatform.macOS);

  /// Pumps until [done], as pages and post-frame work land.
  Future<void> until(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 20 && !done(); i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(done(), isTrue);
  }

  /// The seeded tickets of the ZenTao account, a few of them.
  List<String> seeded(ProviderContainer c) => [
    for (final t in c.read(ticketsProvider).value ?? const <Ticket>[])
      if (t.accountId == 'ztB') t.id,
  ].take(3).toList();

  for (final (key, name) in [
    (LogicalKeyboardKey.keyK, '⌘K'),
    (LogicalKeyboardKey.keyF, '⌘F'),
  ]) {
    for (final (section, list) in [
      ('zentao.bugs', false),
      ('zentao.bugs', true),
      // With no execution picked, Tasks shows the same toolbar in either.
      ('zentao.tasks', false),
    ]) {
      final view = list ? 'List' : 'Board';
      testWidgets('$name puts the caret in the find field: $section $view', (
        tester,
      ) async {
        await pumpShell(tester, section: section, list: list);
        expect(
          find.byType(ZenTaoListView),
          list ? findsOneWidget : findsNothing,
        );
        expect(find.byType(ZenTaoFindField), findsOneWidget);
        expect(focusedIn<ZenTaoFindField>(), isFalse);
        await chord(tester, key);
        expect(focusedIn<ZenTaoFindField>(), isTrue);
        await disposeTree(tester);
      }, variant: mac);
    }
  }

  // Not a shortcut, but the shell is the place to see it: the section's
  // post-frame work (picking the product, the tab) runs only here.
  testWidgets('the bug board opens and switches product without a flash: '
      'a view once loaded never goes back to the stored rows', (tester) async {
    pages.delay = const Duration(milliseconds: 200);
    final seen = <ZenTaoBugStream, List<bool>>{};
    await pumpShell(
      tester,
      onStart: (c) => c.listen(zentaoBugStreamsProvider, (_, next) {
        for (final MapEntry(:key, :value) in next.entries) {
          final changes = seen.putIfAbsent(key, () => []);
          if (changes.lastOrNull != value.started) changes.add(value.started);
        }
      }, fireImmediately: true),
    );
    // Frame by frame: the product is picked after a frame, pages land later.
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    const opening = [
      ZenTaoBugStream.unconfirmed,
      ZenTaoBugStream.unresolved,
      ZenTaoBugStream.toClose,
    ];
    for (final view in opening) {
      expect(seen[view], [false, true], reason: 'opening: $view');
    }

    seen.clear();
    final c = ProviderScope.containerOf(
      tester.element(find.byType(WorkNexusApp)),
    );
    c.read(appNavProvider.notifier).selectScope('2');
    // Frame by frame: the product is picked after a frame, pages land later.
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(c.read(selectedZenTaoProductProvider)?.productId, '2');
    for (final view in opening) {
      expect(seen[view], [false, true], reason: 'switched: $view');
    }
    await disposeTree(tester);
  }, variant: mac);

  testWidgets('⌘R refreshes the board', (tester) async {
    await pumpShell(tester);
    // ⌘R waits while the board loads, as the button does.
    await until(
      tester,
      () => !tester
          .widget<BoardRefreshButton>(find.byType(BoardRefreshButton))
          .loading,
    );
    final before = pages.bugPages;
    expect(before, greaterThan(0));
    await chord(tester, LogicalKeyboardKey.keyR);
    await until(tester, () => pages.bugPages > before);
    await disposeTree(tester);
  }, variant: mac);

  testWidgets('⌘1 opens the workspace, ⌘2 its first account', (tester) async {
    final c = await pumpShell(tester);
    await chord(tester, LogicalKeyboardKey.digit1);
    expect(c.read(appNavProvider).rail, isA<WorkspaceTarget>());
    await chord(tester, LogicalKeyboardKey.digit2);
    expect(c.read(appNavProvider).rail, isA<AccountTarget>());
    await disposeTree(tester);
  }, variant: mac);

  testWidgets('⌘N on Bugs starts a new bug of the open product', (
    tester,
  ) async {
    final c = await pumpShell(tester);
    await chord(tester, LogicalKeyboardKey.keyN);
    expect(
      c.read(ticketEditorProvider),
      const NewBugRoute(accountId: 'ztB', productId: '1'),
    );
    expect(tester.takeException(), isNull);
    await disposeTree(tester);
  }, variant: mac);

  testWidgets('⌘N on Tasks starts a new task', (tester) async {
    final c = await pumpShell(tester, section: 'zentao.tasks');
    await chord(tester, LogicalKeyboardKey.keyN);
    expect(c.read(ticketEditorProvider), isA<NewTaskRoute>());
    expect(tester.takeException(), isNull);
    await disposeTree(tester);
  }, variant: mac);

  testWidgets('on macOS, Ctrl+F and Ctrl+N are left to the caret', (
    tester,
  ) async {
    final c = await pumpShell(tester);
    for (final key in [LogicalKeyboardKey.keyF, LogicalKeyboardKey.keyN]) {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(focusedIn<ZenTaoFindField>(), isFalse);
    expect(c.read(ticketEditorProvider), isNull);
    await disposeTree(tester);
  }, variant: mac);

  testWidgets('under a dialog, ⌘F and ⌘N leave the page alone', (tester) async {
    final c = await pumpShell(tester);
    unawaited(
      showDialog<void>(
        context: tester.element(find.byType(ZenTaoFindField)),
        builder: (_) => const AlertDialog(content: Text('Over the page')),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Over the page'), findsOneWidget);

    await chord(tester, LogicalKeyboardKey.keyF);
    await chord(tester, LogicalKeyboardKey.keyN);
    expect(focusedIn<ZenTaoFindField>(), isFalse);
    expect(c.read(ticketEditorProvider), isNull);
    await disposeTree(tester);
  }, variant: mac);

  for (final pinned in [false, true]) {
    final place = pinned ? 'pinned beside the board' : 'over the board';
    testWidgets('on a ticket $place: J / K step, ⌘[ goes back, Esc closes', (
      tester,
    ) async {
      final c = await pumpShell(tester);
      if (pinned) c.read(detailPinnedProvider.notifier).toggle();
      final ids = seeded(c);
      expect(ids, hasLength(3));
      final nav = c.read(appNavProvider.notifier);
      nav.openTicket(ids[0], among: ids);
      await tester.pump(const Duration(milliseconds: 600));
      expect(
        tester.getSize(find.byType(PinnedDetailSpace)).width,
        pinned ? greaterThan(0) : 0,
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.keyJ);
      await tester.pump(const Duration(milliseconds: 300));
      expect(c.read(openTicketIdProvider), ids[1]);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
      await tester.pump(const Duration(milliseconds: 300));
      expect(c.read(openTicketIdProvider), ids[0]);

      // A ticket opened from this one goes on top; ⌘[ comes back.
      nav.openTicket(ids[2]);
      await tester.pump(const Duration(milliseconds: 300));
      await chord(tester, LogicalKeyboardKey.bracketLeft);
      expect(c.read(openTicketIdProvider), ids[0]);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump(const Duration(milliseconds: 600));
      expect(c.read(openTicketIdProvider), isNull);
      await disposeTree(tester);
    }, variant: mac);
  }
}
