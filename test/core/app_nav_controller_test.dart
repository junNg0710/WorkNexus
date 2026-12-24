import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/app/tool_registry.dart';
import 'package:work_nexus/core/domain/entities/account.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/navigation/navigation_providers.dart';
import 'package:work_nexus/core/navigation/ticket_editor_route.dart';
import 'package:work_nexus/core/tools/tool_module.dart';

void main() {
  late ProviderContainer container;
  AppNavController nav() => container.read(appNavProvider.notifier);
  AppNavState state() => container.read(appNavProvider);

  setUp(() {
    container = ProviderContainer();
    addTearDown(container.dispose);
  });

  const editRoute = EditBugRoute(accountId: 'acc', bugId: '7', ticketId: 't1');

  group('workspace and account navigation', () {
    test(
      'selectWorkspaceSection updates rail target and workspace section',
      () {
        nav().selectAccount('acc_1');
        expect(
          container.read(railTargetProvider),
          const RailTarget.account('acc_1'),
        );

        nav().selectWorkspaceSection(WorkspaceSection.members);

        expect(
          container.read(railTargetProvider),
          const RailTarget.workspace(),
        );
        expect(
          container.read(workspaceSectionProvider),
          WorkspaceSection.members,
        );
      },
    );

    test(
      'selectAccount switches to account target and seeds default section',
      () {
        nav().selectAccount('acc_1');

        expect(
          container.read(railTargetProvider),
          const RailTarget.account('acc_1'),
        );
        expect(
          container.read(currentToolLocationProvider)?.section,
          const SectionId('default'),
        );
      },
    );

    test(
      'selectSection updates section and resets scope when scope kinds differ',
      () {
        nav().selectAccount('acc_1');
        nav().selectScope('proj_1');
        expect(container.read(currentToolLocationProvider)?.scopeId, 'proj_1');

        nav().selectSection(
          const SectionId('bugs'),
          oldScopeKind: ScopeKind.project,
          newScopeKind: ScopeKind.product,
        );

        expect(
          container.read(currentToolLocationProvider)?.section,
          const SectionId('bugs'),
        );
        expect(container.read(currentToolLocationProvider)?.scopeId, isNull);
      },
    );

    test('selectScope records recents newest first capped at 5', () {
      nav().selectAccount('acc_1');

      nav().selectScope('s1');
      nav().selectScope('s2');
      nav().selectScope('s3');
      nav().selectScope('s4');
      nav().selectScope('s5');
      nav().selectScope('s6');

      final loc = container.read(currentToolLocationProvider)!;
      expect(loc.scopeId, 's6');
      expect(loc.recentScopeIds, ['s6', 's5', 's4', 's3', 's2']);
    });
  });

  group('chat', () {
    const zentao = Account(
      id: 'zt',
      workspaceId: 'ws',
      providerType: ProviderType.zentao,
      handle: 'me',
    );

    test('the shell picking a default app leaves the chat open', () {
      nav().selectChat();

      // The shell asks this after every build.
      nav().selectDefaultAppIfApplicable(
        accounts: const [zentao],
        registry: defaultToolRegistry,
      );

      expect(state().rail, const RailTarget.chat());
    });

    test('a workspace switch still moves on to its first app', () {
      nav().selectChat();

      nav().onWorkspaceSwitched(
        newAccounts: const [zentao],
        registry: defaultToolRegistry,
      );

      expect(state().rail, const RailTarget.account('zt'));
    });
  });

  group('notifications', () {
    test('toggleNotifications opens and closes the notifications panel', () {
      expect(container.read(notificationsPanelOpenProvider), isFalse);

      nav().toggleNotifications();
      expect(container.read(notificationsPanelOpenProvider), isTrue);

      nav().toggleNotifications();
      expect(container.read(notificationsPanelOpenProvider), isFalse);
    });

    test('closeNotifications ensures notifications are closed', () {
      nav().toggleNotifications();
      expect(container.read(notificationsPanelOpenProvider), isTrue);

      nav().closeNotifications();
      expect(container.read(notificationsPanelOpenProvider), isFalse);
    });
  });

  group('editor', () {
    test('opening closes notifications and hides the detail', () {
      nav()
        ..openTicket('t1')
        ..toggleNotifications()
        ..openEditor(editRoute);

      expect(state().notificationsOpen, isFalse);
      expect(state().editor, editRoute);
      expect(container.read(ticketEditorProvider), editRoute);
      expect(container.read(openTicketIdProvider), isNull);
    });

    test('cancelling returns to the ticket it was opened from', () {
      nav()
        ..openTicket('t1')
        ..openEditor(editRoute);

      nav().closeEditor();

      expect(container.read(openTicketIdProvider), 't1');
    });

    test('saving an edit reopens the ticket without a duplicate entry', () {
      nav()
        ..openTicket('t1')
        ..openEditor(editRoute)
        ..closeEditor()
        ..openTicket('t1');

      expect(state().ticketHistory, ['t1']);
      expect(container.read(ticketCanGoBackProvider), isFalse);
    });

    test('saving a new bug from a ticket can go back to that ticket', () {
      nav()
        ..openTicket('t1')
        ..openEditor(const NewBugRoute(accountId: 'acc', copyOf: '7'))
        ..closeEditor()
        ..openTicket('t2');

      expect(container.read(openTicketIdProvider), 't2');
      nav().back();
      expect(container.read(openTicketIdProvider), 't1');
    });
  });

  group('stepping through a list', () {
    const list = ['t1', 't2', 't3'];

    test('moves along the list it was opened from, stopping at the ends', () {
      nav().openTicket('t2', among: list);
      expect(state().ticketPosition, 1);

      nav().stepTicket(1);
      expect(state().openTicketId, 't3');
      nav().stepTicket(1);
      expect(state().openTicketId, 't3');

      nav()
        ..stepTicket(-1)
        ..stepTicket(-1)
        ..stepTicket(-1);
      expect(state().openTicketId, 't1');
      // Walking a list is not a trail to go back along.
      expect(state().canGoBack, isFalse);
    });

    test('another row of the list replaces the ticket shown', () {
      nav()
        ..openTicket('t1', among: list)
        ..openTicket('t3', among: list);
      expect(state().ticketHistory, ['t3']);
    });

    test('a ticket opened from the detail is off the list until back', () {
      nav()
        ..openTicket('t1', among: list)
        ..openTicket('parent');
      expect(state().ticketPosition, -1);
      nav().stepTicket(1);
      expect(state().openTicketId, 'parent');

      nav().back();
      expect(state().ticketPosition, 0);
    });

    test('closing forgets the list', () {
      nav()
        ..openTicket('t1', among: list)
        ..closeTicket()
        ..openTicket('t1');
      expect(state().ticketSequence, isEmpty);
    });

    test('each place keeps its own list', () {
      nav()
        ..selectAccount('zentao')
        ..openTicket('t1', among: list)
        ..selectChat()
        ..openTicket('t9');
      expect(state().ticketSequence, isEmpty);
      nav().selectAccount('zentao');
      expect(state().ticketSequence, list);
    });
  });

  group('ticket history', () {
    test('the detail waits on its place while the rail is elsewhere', () {
      nav()
        ..selectAccount('zentao')
        ..openTicket('t1')
        ..selectChat();

      expect(container.read(openTicketIdProvider), isNull);

      nav().selectAccount('zentao');
      expect(container.read(openTicketIdProvider), 't1');
    });

    test('Bugs and Tasks of one account keep their own detail', () {
      nav()
        ..selectAccount('zentao')
        ..selectSection(const SectionId('zentao.bugs'))
        ..openTicket('bug1')
        ..selectSection(const SectionId('zentao.tasks'));

      expect(container.read(openTicketIdProvider), isNull);
      nav().openTicket('task1');

      nav().selectSection(const SectionId('zentao.bugs'));
      expect(container.read(openTicketIdProvider), 'bug1');
      nav().selectSection(const SectionId('zentao.tasks'));
      expect(container.read(openTicketIdProvider), 'task1');
    });

    test('each place keeps its own detail', () {
      nav()
        ..selectAccount('zentao')
        ..openTicket('t1')
        ..selectChat()
        ..openTicket('t2');

      expect(container.read(openTicketIdProvider), 't2');
      nav().selectAccount('zentao');
      expect(container.read(openTicketIdProvider), 't1');

      // Closing one leaves the other waiting.
      nav()
        ..closeTicket()
        ..selectChat();
      expect(container.read(openTicketIdProvider), 't2');
      nav().closeAllTickets();
      expect(container.read(openTicketIdProvider), isNull);
    });

    test('a ticket opened from the detail goes back to the previous one', () {
      nav()
        ..openTicket('parent')
        ..openTicket('child');

      expect(container.read(ticketCanGoBackProvider), isTrue);
      nav().back();

      expect(container.read(openTicketIdProvider), 'parent');
      expect(container.read(ticketCanGoBackProvider), isFalse);
    });

    test('back on the first ticket keeps it open', () {
      nav()
        ..openTicket('t1')
        ..back();

      expect(container.read(openTicketIdProvider), 't1');
    });

    test('closing forgets the history; the next open starts fresh', () {
      nav()
        ..openTicket('t1')
        ..openTicket('t2')
        ..closeTicket()
        ..openTicket('t3');

      expect(state().ticketHistory, ['t3']);
    });
  });
}
