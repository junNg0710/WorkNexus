import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/adapters/provider_adapter.dart';
import 'package:work_nexus/core/domain/entities/provider_entity.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/ticket_sort.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/tools/zentao/data/datasources/zentao_client.dart';
import 'package:work_nexus/tools/zentao/data/repositories/zentao_adapter.dart';

/// A minimal ZenTao bug ticket for detail/comment fetches.
Ticket _bugTicket() => const Ticket(
  id: 'zt:4302',
  accountId: 'zt',
  projectId: 'zt:ERP',
  providerType: ProviderType.zentao,
  externalKey: '4302',
  externalType: 'Bug',
  title: 'stale',
  body: 'stale',
  priority: Priority.medium,
  status: UnifiedStatus.todo,
  providerStatus: 'active',
  sourceHash: 'h',
);

/// A fake dio adapter that records requests and returns canned JSON.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);
  final ResponseBody Function(RequestOptions) handler;
  final requests = <RequestOptions>[];

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return handler(options);
  }
}

ResponseBody _json(Object body) => ResponseBody.fromString(
  jsonEncode(body),
  200,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

ZenTaoClient _client(_FakeAdapter fake) {
  final dio = Dio()..httpClientAdapter = fake;
  return ZenTaoClient(
    baseUrl: 'https://zentao.example.com',
    account: 'me',
    password: 'pw',
    dio: dio,
  );
}

void main() {
  test('authenticate posts to /tokens and returns the account', () async {
    final fake = _FakeAdapter((opts) {
      if (opts.path.endsWith('/tokens')) return _json({'token': 'tok123'});
      return _json({});
    });
    final account = await _client(fake).authenticate();
    expect(account, 'me');
    expect(fake.requests.single.uri.path, contains('/api.php/v1/tokens'));
  });

  test('v1 requests carry the Token header after auth', () async {
    final fake = _FakeAdapter((opts) {
      if (opts.path.endsWith('/tokens')) return _json({'token': 'tok123'});
      return _json({'id': 1});
    });
    final client = _client(fake);
    await client.entity('bugs', '1');
    final getReq = fake.requests.firstWhere((r) => r.path.contains('bugs/1'));
    expect(getReq.headers['Token'], 'tok123');
  });

  test(
    'listAssignedTickets parses the v1 /user response into unified tickets',
    () async {
      final fake = _FakeAdapter((opts) {
        if (opts.uri.path.endsWith('/tokens')) return _json({'token': 't'});
        if (opts.uri.path.endsWith('/api.php/v1/user')) {
          return _json({
            'profile': {'account': 'me'},
            'bug': {
              'total': 1,
              'bugs': [
                {
                  'id': 1092,
                  'title': 'Inventory sync fails',
                  'status': 'active',
                  'confirmed': 1,
                  'pri': 1,
                  'assignedTo': 'me',
                  'productName': 'ERP',
                  'lastEditedDate': '2026-07-16 10:00:00',
                },
              ],
            },
            'task': {'total': 0, 'tasks': []},
            'story': {'total': 0, 'stories': []},
          });
        }
        return _json(const {});
      });

      final adapter = ZenTaoAdapter(accountId: 'zt', client: _client(fake));
      final res = await adapter.listAssignedTickets();

      expect(res, isA<Ok<dynamic>>());
      final tickets = res.valueOrNull!.tickets;
      expect(tickets.length, 1);
      final t = tickets.single;
      expect(t.providerType, ProviderType.zentao);
      expect(t.externalKey, '1092');
      expect(t.externalType, 'Bug');
      expect(t.status, UnifiedStatus.todo); // active + confirmed
      expect(t.title, 'Inventory sync fails');
      expect(t.url, 'https://zentao.example.com/bug-view-1092.html');
    },
  );

  test(
    'listAssignedTickets pages through the /user total (no drops)',
    () async {
      final fake = _FakeAdapter((opts) {
        if (opts.uri.path.endsWith('/tokens')) return _json({'token': 't'});
        if (opts.uri.path.endsWith('/api.php/v1/user')) {
          final fields = opts.uri.queryParameters['fields'];
          final page = opts.uri.queryParameters['page'];
          if (fields == 'bug') {
            // total = 2, but the server hands out one bug per page.
            final id = page == '1' ? 1871 : 3259;
            return _json({
              'bug': {
                'total': 2,
                'bugs': [
                  {'id': id, 'title': 'Bug $id', 'status': 'active', 'pri': 2},
                ],
              },
            });
          }
          return _json({
            'task': {'total': 0, 'tasks': []},
          });
        }
        return _json(const {});
      });

      final adapter = ZenTaoAdapter(accountId: 'zt', client: _client(fake));
      final res = await adapter.listAssignedTickets();

      expect(res, isA<Ok<dynamic>>());
      final tickets = res.valueOrNull!.tickets;
      expect(tickets.map((t) => t.externalKey).toSet(), {'1871', '3259'});
    },
  );

  test(
    'detail, comments and activity share one detail request per adapter',
    () async {
      final fake = _FakeAdapter((opts) {
        if (opts.uri.path.endsWith('/tokens')) return _json({'token': 't'});
        if (opts.uri.path.endsWith('/api.php/v1/bugs/4302')) {
          return _json({
            'id': 4302,
            'title': 'Login loops',
            'status': 'active',
            'pri': 2,
            'actions': [
              {
                'id': 1,
                'action': 'commented',
                'actor': 'thanh',
                'comment': 'Looking into it',
                'date': '2026-07-16 10:00:00',
              },
            ],
          });
        }
        return _json(const {});
      });

      final adapter = ZenTaoAdapter(accountId: 'zt', client: _client(fake));
      await adapter.getTicket(_bugTicket());
      await adapter.listComments(_bugTicket());
      await adapter.listActivity(_bugTicket());

      final detailCalls = fake.requests.where(
        (r) => r.uri.path.endsWith('/api.php/v1/bugs/4302'),
      );
      expect(detailCalls, hasLength(1));
    },
  );

  test('getTicket reads the classic page when v1 answers empty', () async {
    final fake = _FakeAdapter((opts) {
      if (opts.uri.path.endsWith('/tokens')) return _json({'token': 't'});
      if (opts.uri.path.endsWith('/api.php/v1/bugs/4302')) {
        return ResponseBody.fromString(
          '',
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      }
      if (opts.uri.path.endsWith('/bug-view-4302.json')) {
        return _json({
          'status': 'success',
          'data': jsonEncode({
            'bug': {'id': 4302, 'title': 'Login loops', 'status': 'active'},
          }),
        });
      }
      return _json(const {});
    });

    final adapter = ZenTaoAdapter(accountId: 'zt', client: _client(fake));
    final res = await adapter.getTicket(_bugTicket());

    final t = (res as Ok<Ticket>).value;
    expect(t.externalKey, '4302');
    expect(t.title, 'Login loops');
  });

  test('getTicket fetches v1 detail and keeps its HTML steps', () async {
    final fake = _FakeAdapter((opts) {
      if (opts.uri.path.endsWith('/tokens')) return _json({'token': 't'});
      if (opts.uri.path.endsWith('/api.php/v1/bugs/4302')) {
        return _json({
          'id': 4302,
          'title': 'Login loops',
          'status': 'resolved',
          'pri': 2,
          'steps':
              '<p>Open <strong>login</strong></p><ol><li>step one</li></ol>',
          'productName': 'ERP',
        });
      }
      return _json(const {});
    });

    final adapter = ZenTaoAdapter(accountId: 'zt', client: _client(fake));
    final res = await adapter.getTicket(_bugTicket());

    expect(res, isA<Ok<dynamic>>());
    final t = res.valueOrNull!;
    expect(t.title, 'Login loops');
    expect(t.status, UnifiedStatus.review); // resolved → review
    // Kept as HTML, to be shown as HTML.
    expect(
      t.body,
      '<p>Open <strong>login</strong></p><ol><li>step one</li></ol>',
    );
  });

  // The write actions use the classic `index.php` channel — this ZenTao build
  // has no `/bugs/{id}/<action>` REST endpoints (they 404).

  test('assignTicket POSTs to the classic {type}-assignTo action', () async {
    final fake = _FakeAdapter((opts) {
      if (opts.uri.path.endsWith('/tokens')) return _json({'token': 't'});
      return _json({'result': 'success'});
    });
    final adapter = ZenTaoAdapter(accountId: 'zt', client: _client(fake));
    final res = await adapter.assignTicket(
      _bugTicket(),
      assignee: 'thanh',
      comment: 'please',
    );

    expect(res, isA<Ok<bool>>());
    final req = fake.requests.firstWhere(
      (r) => r.path.contains('bug-assignTo-4302'),
    );
    expect(req.method, 'POST');
    expect((req.data as Map)['assignedTo'], 'thanh');
    expect((req.data as Map)['comment'], 'please');
  });

  test(
    'assigning a task names its execution and keeps its hours left',
    () async {
      final fake = _FakeAdapter((opts) {
        if (opts.uri.path.endsWith('/tokens')) return _json({'token': 't'});
        return _json({'result': 'success'});
      });
      final adapter = ZenTaoAdapter(accountId: 'zt', client: _client(fake));
      final task = _bugTicket().copyWith(
        externalKey: '12',
        externalType: 'Task',
        providerEntity: const TicketProviderEntity.zentaoTask(
          execution: '7',
          left: 2.5,
        ),
      );
      final res = await adapter.assignTicket(task, assignee: 'thanh');

      expect(res, isA<Ok<bool>>());
      // `task::assignTo($executionID, $taskID)`: the id alone is read as the
      // execution, and ZenTao answers HTML for task 0.
      final req = fake.requests.firstWhere(
        (r) => r.path.contains('task-assignTo-7-12'),
      );
      // ZenTao 20+ resets the hours left to 0 when the field is missing.
      expect((req.data as Map)['left'], '2.5');
    },
  );

  test('assigning a task sends the hours left typed in', () async {
    final fake = _FakeAdapter((opts) {
      if (opts.uri.path.endsWith('/tokens')) return _json({'token': 't'});
      return _json({'result': 'success'});
    });
    final adapter = ZenTaoAdapter(accountId: 'zt', client: _client(fake));
    final task = _bugTicket().copyWith(
      externalKey: '12',
      externalType: 'Task',
      providerEntity: const TicketProviderEntity.zentaoTask(execution: '7'),
    );
    final res = await adapter.assignTicket(task, assignee: 'thanh', left: 4);

    expect(res, isA<Ok<bool>>());
    final req = fake.requests.firstWhere(
      (r) => r.path.contains('task-assignTo-7-12'),
    );
    // ZenTao refuses an unfinished task assigned with no hours left.
    expect((req.data as Map)['left'], '4');
  });

  test('resolveBug POSTs resolution + default build to bug-resolve', () async {
    final fake = _FakeAdapter((opts) {
      if (opts.uri.path.endsWith('/tokens')) return _json({'token': 't'});
      return _json({'result': 'success'});
    });
    final adapter = ZenTaoAdapter(accountId: 'zt', client: _client(fake));
    final res = await adapter.resolveBug(_bugTicket(), resolution: 'fixed');

    expect(res, isA<Ok<bool>>());
    final req = fake.requests.firstWhere(
      (r) => r.path.contains('bug-resolve-4302'),
    );
    expect(req.method, 'POST');
    expect((req.data as Map)['resolution'], 'fixed');
    expect((req.data as Map)['resolvedBuild'], 'trunk');
    expect((req.data as Map).containsKey('resolvedDate'), isTrue);
  });

  test('activateBug POSTs default openedBuild to bug-activate', () async {
    final fake = _FakeAdapter((opts) {
      if (opts.uri.path.endsWith('/tokens')) return _json({'token': 't'});
      return _json({'result': 'success'});
    });
    final adapter = ZenTaoAdapter(accountId: 'zt', client: _client(fake));
    final res = await adapter.activateBug(_bugTicket());

    expect(res, isA<Ok<bool>>());
    final req = fake.requests.firstWhere(
      (r) => r.path.contains('bug-activate-4302'),
    );
    expect(req.method, 'POST');
    // ZenTao wants openedBuild as a non-empty string (not an array).
    expect((req.data as Map)['openedBuild'], 'trunk');
  });

  test(
    'confirmBug on 18.x POSTs to bug-confirmBug (no bug-confirm form)',
    () async {
      final fake = _FakeAdapter((opts) {
        if (opts.uri.path.endsWith('/tokens')) return _json({'token': 't'});
        return _json({'result': 'success'});
      });
      final adapter = ZenTaoAdapter(accountId: 'zt', client: _client(fake));
      final res = await adapter.confirmBug(_bugTicket());

      expect(res, isA<Ok<bool>>());
      // No REST bug-action endpoints, so confirm uses the classic action and
      // keeps the bug on the acting user (client account) so a confirmed bug
      // stays on their board.
      final req = fake.requests.singleWhere(
        (r) => r.method == 'POST' && r.path.contains('bug-confirm'),
      );
      expect(req.path, contains('bug-confirmBug-4302'));
      expect((req.data as Map)['assignedTo'], 'me');
    },
  );

  test(
    'confirmBug on 20+ POSTs to bug-confirm with the bug\'s own fields',
    () async {
      // 20+ renamed the action and writes a field left out of the POST with its
      // default, so the bug's priority, type, deadline and CC list go along.
      final fake = _FakeAdapter((opts) {
        if (opts.uri.path.endsWith('/tokens')) return _json({'token': 't'});
        if (opts.method == 'GET' &&
            opts.uri.path.contains('bug-confirm-4302')) {
          return _json({
            'bug': {
              'id': 4302,
              'pri': 1,
              'status': 'active',
              'type': 'codeerror',
              'deadline': '2026-10-20',
              'mailto': 'an,binh',
            },
          });
        }
        return _json({'result': 'success'});
      });
      final adapter = ZenTaoAdapter(accountId: 'zt', client: _client(fake));
      final res = await adapter.confirmBug(_bugTicket(), comment: 'ok');

      expect(res, isA<Ok<bool>>());
      final req = fake.requests.singleWhere(
        (r) => r.method == 'POST' && r.path.contains('bug-confirm'),
      );
      expect(req.path, contains('bug-confirm-4302'));
      final form = req.data as Map;
      expect(form['assignedTo'], 'me');
      expect(form['pri'], '1');
      expect(form['status'], 'active');
      expect(form['type'], 'codeerror');
      expect(form['deadline'], '2026-10-20');
      expect(form['mailto[]'], ['an', 'binh']);
      expect(form['comment'], 'ok');
    },
  );

  test('confirmBug fails loudly when ZenTao returns HTML, not JSON', () async {
    // A POST ZenTao did not process comes back as the action page's HTML (or a
    // login redirect); that must surface as a failure, not a silent success.
    final fake = _FakeAdapter((opts) {
      if (opts.uri.path.endsWith('/tokens')) return _json({'token': 't'});
      return ResponseBody.fromString(
        '<!DOCTYPE html><html><body>login</body></html>',
        200,
        headers: {
          Headers.contentTypeHeader: ['text/html'],
        },
      );
    });
    final adapter = ZenTaoAdapter(accountId: 'zt', client: _client(fake));
    final res = await adapter.confirmBug(_bugTicket());

    expect(res, isA<Err<bool>>());
  });

  test(
    'classic actions carry site Origin/Referer + a uid (ZenTao CSRF)',
    () async {
      // ZenTao rejects state-changing POSTs whose Origin/Referer host doesn't
      // match the site; the web client also sends a form uid. Without these the
      // action silently bounced to the login page.
      final fake = _FakeAdapter((opts) {
        if (opts.uri.path.endsWith('/tokens')) return _json({'token': 't'});
        return _json({'result': 'success'});
      });
      final adapter = ZenTaoAdapter(accountId: 'zt', client: _client(fake));
      await adapter.confirmBug(_bugTicket());

      final req = fake.requests.singleWhere(
        (r) => r.method == 'POST' && r.path.contains('bug-confirm'),
      );
      final headers = req.headers.map(
        (k, v) => MapEntry(k.toLowerCase(), '$v'),
      );
      expect(headers['origin'], 'https://zentao.example.com');
      expect(headers['referer'], 'https://zentao.example.com/index.html');
      expect((req.data as Map).containsKey('uid'), isTrue);
    },
  );

  test('listUsers parses /users into sorted ProviderUsers', () async {
    final fake = _FakeAdapter((opts) {
      if (opts.uri.path.endsWith('/tokens')) return _json({'token': 't'});
      if (opts.uri.path.endsWith('/api.php/v1/users')) {
        return _json({
          'total': 2,
          'users': [
            {'account': 'zoe', 'realname': 'Zoe'},
            {'account': 'amy', 'realname': 'Amy'},
          ],
        });
      }
      return _json(const {});
    });
    final adapter = ZenTaoAdapter(accountId: 'zt', client: _client(fake));
    final res = await adapter.listUsers();

    expect(res, isA<Ok<dynamic>>());
    final users = res.valueOrNull!;
    expect(users.map((u) => u.displayName).toList(), ['Amy', 'Zoe']); // sorted
    expect(users.first.account, 'amy');
  });

  test('listProducts asks for the tree and files products under their '
      'program and line', () async {
    final fake = _FakeAdapter((opts) {
      if (opts.uri.path.endsWith('/tokens')) return _json({'token': 't'});
      if (opts.uri.path.endsWith('/api.php/v1/products')) {
        return _json({
          'total': 2,
          'products': [
            {
              'id': 1,
              'name': 'VN Program',
              'type': 'program',
              'children': [
                {
                  'id': 3,
                  'name': 'Mobile',
                  'type': 'line',
                  'children': [
                    {'id': 8, 'name': 'Wallet', 'type': 'normal'},
                  ],
                },
              ],
            },
            {'id': 9, 'name': 'Daily', 'type': 'normal'},
          ],
        });
      }
      return _json(const {});
    });
    final adapter = ZenTaoAdapter(accountId: 'zt', client: _client(fake));

    final products = (await adapter.listProducts()).valueOrNull!;

    expect(
      fake.requests
          .firstWhere((r) => r.uri.path.endsWith('/products'))
          .uri
          .queryParameters['mergeChildren'],
      '1',
    );
    expect(
      [for (final p in products) (p.id, p.programName, p.lineName)],
      [('8', 'VN Program', 'Mobile'), ('9', null, null)],
    );
  });

  test(
    'listProducts falls back to the plain list when the tree fails',
    () async {
      final fake = _FakeAdapter((opts) {
        if (opts.uri.path.endsWith('/tokens')) return _json({'token': 't'});
        if (opts.uri.path.endsWith('/api.php/v1/products')) {
          if (opts.uri.queryParameters.containsKey('mergeChildren')) {
            return ResponseBody.fromString('boom', 500);
          }
          return _json({
            'total': 1,
            'products': [
              {'id': 8, 'name': 'Wallet'},
            ],
          });
        }
        return _json(const {});
      });
      final adapter = ZenTaoAdapter(accountId: 'zt', client: _client(fake));

      final products = (await adapter.listProducts()).valueOrNull!;

      expect([for (final p in products) (p.id, p.programId)], [('8', null)]);
    },
  );

  test('listProjects names each project\'s program (its parent) from '
      '/programs', () async {
    final fake = _FakeAdapter((opts) {
      if (opts.uri.path.endsWith('/tokens')) return _json({'token': 't'});
      if (opts.uri.path.endsWith('/api.php/v1/projects')) {
        return _json({
          'total': 2,
          'projects': [
            {'id': 7, 'name': 'Wallet', 'parent': 3},
            {'id': 8, 'name': 'Daily', 'parent': 0},
          ],
        });
      }
      if (opts.uri.path.endsWith('/api.php/v1/programs')) {
        return _json({
          'total': 1,
          'programs': [
            {'id': 3, 'name': 'VN Program'},
          ],
        });
      }
      return _json(const {});
    });
    final adapter = ZenTaoAdapter(accountId: 'zt', client: _client(fake));

    final projects = (await adapter.listProjects()).valueOrNull!;

    expect(
      [for (final p in projects) (p.id, p.programId, p.programName)],
      [('7', '3', 'VN Program'), ('8', null, null)],
    );
  });

  test('listProjects leaves programs unnamed when /programs fails', () async {
    final fake = _FakeAdapter((opts) {
      if (opts.uri.path.endsWith('/tokens')) return _json({'token': 't'});
      if (opts.uri.path.endsWith('/api.php/v1/projects')) {
        return _json({
          'total': 1,
          'projects': [
            {'id': 7, 'name': 'Wallet', 'parent': 3},
          ],
        });
      }
      if (opts.uri.path.endsWith('/api.php/v1/programs')) {
        return ResponseBody.fromString('boom', 500);
      }
      return _json(const {});
    });
    final adapter = ZenTaoAdapter(accountId: 'zt', client: _client(fake));

    final projects = (await adapter.listProjects()).valueOrNull!;

    expect([for (final p in projects) (p.id, p.programName)], [('7', null)]);
  });

  test('listProducts parses /products into provider products', () async {
    final fake = _FakeAdapter((opts) {
      if (opts.uri.path.endsWith('/tokens')) return _json({'token': 't'});
      if (opts.uri.path.endsWith('/api.php/v1/products')) {
        return _json({
          'total': 2,
          'products': [
            {'id': 8, 'name': 'VN_Socialfi'},
            {'id': 9, 'name': 'VN_IM_Chat'},
          ],
        });
      }
      return _json(const {});
    });
    final adapter = ZenTaoAdapter(accountId: 'zt', client: _client(fake));
    final res = await adapter.listProducts();

    expect(res, isA<Ok<dynamic>>());
    final products = res.valueOrNull!;
    expect(products.map((p) => p.id).toList(), ['8', '9']);
    expect(products.map((p) => p.name).toList(), ['VN_Socialfi', 'VN_IM_Chat']);
  });

  test('listProductBugs fetches all bugs for a ZenTao product', () async {
    final fake = _FakeAdapter((opts) {
      if (opts.uri.path.endsWith('/tokens')) return _json({'token': 't'});
      if (opts.uri.path.endsWith('/api.php/v1/products/8/bugs')) {
        return _json({
          'total': 1,
          'bugs': [
            {
              'id': 1092,
              'title': 'Product bug',
              'status': 'active',
              'confirmed': 1,
              'pri': 2,
              'productName': 'VN_Socialfi',
            },
          ],
        });
      }
      return _json(const {});
    });
    final adapter = ZenTaoAdapter(accountId: 'zt', client: _client(fake));
    final res = await adapter.listProductBugs('8');

    expect(res, isA<Ok<TicketPage>>());
    final tickets = (res as Ok<TicketPage>).value.tickets;
    expect(tickets.single.externalKey, '1092');
    expect(tickets.single.labels, contains('zentao-product:8'));
    final req = fake.requests.firstWhere(
      (r) => r.uri.path.endsWith('/api.php/v1/products/8/bugs'),
    );
    expect(req.uri.queryParameters['page'], '1');
    expect(req.uri.queryParameters['limit'], '500');
  });

  test('listProjects parses /projects into provider projects', () async {
    final fake = _FakeAdapter((opts) {
      if (opts.uri.path.endsWith('/tokens')) return _json({'token': 't'});
      if (opts.uri.path.endsWith('/api.php/v1/projects')) {
        return _json({
          'total': 2,
          'projects': [
            {'id': 3, 'name': 'Mobile App'},
            {'id': 4, 'name': 'Backend API'},
          ],
        });
      }
      return _json(const {});
    });
    final adapter = ZenTaoAdapter(accountId: 'zt', client: _client(fake));
    final res = await adapter.listProjects();

    expect(res, isA<Ok<List<ProviderProject>>>());
    final projects = (res as Ok<List<ProviderProject>>).value;
    expect(projects.map((p) => p.id).toList(), ['3', '4']);
    expect(projects.map((p) => p.name).toList(), ['Mobile App', 'Backend API']);
  });

  test('listProjectExecutions parses /projects/{id}/executions', () async {
    final fake = _FakeAdapter((opts) {
      if (opts.uri.path.endsWith('/tokens')) return _json({'token': 't'});
      if (opts.uri.path.endsWith('/api.php/v1/projects/3/executions')) {
        return _json({
          'total': 2,
          'executions': [
            {'id': 12, 'name': 'Sprint 12'},
            {'id': 11, 'name': 'Sprint 11'},
          ],
        });
      }
      return _json(const {});
    });
    final adapter = ZenTaoAdapter(accountId: 'zt', client: _client(fake));
    final res = await adapter.listProjectExecutions('3');

    expect(res, isA<Ok<List<ProviderExecution>>>());
    final executions = (res as Ok<List<ProviderExecution>>).value;
    expect(executions.map((e) => e.id).toList(), ['12', '11']);
    expect(executions.every((e) => e.projectId == '3'), isTrue);
  });

  test(
    'listExecutionTasksPage fetches one page of a task status view',
    () async {
      final fake = _FakeAdapter((opts) {
        if (opts.uri.path.endsWith('/tokens')) return _json({'token': 't'});
        if (opts.uri.path.contains('execution-task-')) {
          return _json({
            'status': 'success',
            'data': jsonEncode({
              'tasks': {
                '8801': {
                  'id': 8801,
                  'name': 'Wire the task board',
                  'status': 'done',
                  'children': {
                    '8802': {'id': 8802, 'name': 'Sub', 'status': 'done'},
                  },
                },
                '8800': {'id': 8800, 'name': 'Older', 'status': 'done'},
              },
              'pager': {'recTotal': 5},
            }),
          });
        }
        return _json(const {});
      });
      final adapter = ZenTaoAdapter(accountId: 'zt', client: _client(fake));

      final second = await adapter.listExecutionTasksPage(
        '12',
        browseType: 'done',
        page: 2,
        limit: 2,
      );
      final last = await adapter.listExecutionTasksPage(
        '12',
        browseType: 'done',
        page: 3,
        limit: 2,
        sort: const TicketSort(TicketSortField.priority),
      );

      expect(
        fake.requests.map((r) => r.uri.path).where((p) => p.contains('task')),
        [
          contains('execution-task-12-done-0-id_desc-0-2-2.json'),
          // A sort goes to ZenTao as the list's orderBy.
          contains('execution-task-12-done-0-pri_asc-0-2-3.json'),
        ],
      );
      final page = (second as Ok<ViewPage>).value;
      // A parent task is followed by its subtasks.
      expect(page.tickets.map((t) => t.externalKey), ['8801', '8802', '8800']);
      expect(page.tickets.first.externalType, 'Task');
      expect(
        page.tickets.every((t) => t.labels.contains('zentao-execution:12')),
        isTrue,
      );
      expect(page.total, 5);
      expect(page.hasMore, isTrue);
      // ZenTao answers past the end with page 1 again: the total ends it.
      expect((last as Ok<ViewPage>).value.hasMore, isFalse);
    },
  );

  test(
    'listExecutionTasksPage fails on a reply that carries no task list',
    () async {
      var expired = true;
      final fake = _FakeAdapter((opts) {
        if (opts.uri.path.endsWith('/tokens')) return _json({'token': 't'});
        if (opts.uri.path.contains('execution-task-')) {
          return _json({
            'status': 'success',
            'data': jsonEncode(
              expired
                  // 18.x answers an expired session by sending it to log in.
                  ? {'locate': '/user-login.html'}
                  : {
                      'tasks': <Object>[],
                      'pager': {'recTotal': 0},
                    },
            ),
          });
        }
        return _json(const {});
      });
      final adapter = ZenTaoAdapter(accountId: 'zt', client: _client(fake));
      Future<Result<ViewPage>> load() => adapter.listExecutionTasksPage(
        '12',
        browseType: 'wait',
        page: 1,
        limit: 50,
      );

      // Not an empty view: that would hide the column's cached tasks.
      expect(await load(), isA<Err<ViewPage>>());

      expired = false;
      final empty = await load();
      expect((empty as Ok<ViewPage>).value.tickets, isEmpty);
      expect(empty.value.hasMore, isFalse);
    },
  );

  test('listComments parses actions given as an id-keyed object', () async {
    final fake = _FakeAdapter((opts) {
      if (opts.uri.path.endsWith('/tokens')) return _json({'token': 't'});
      if (opts.uri.path.endsWith('/api.php/v1/bugs/4302')) {
        return _json({
          'id': 4302,
          'title': 'Login loops',
          'status': 'active',
          // ZenTao often returns `actions` as an object keyed by action id.
          'actions': {
            '2': {
              'id': 2,
              'action': 'commented',
              'actor': {'account': 'thanh', 'realname': 'Thanh'},
              'comment': '<p>Fixed in <code>auth.dart</code></p>',
              'date': '2026-07-16 09:00:00',
            },
            '1': {
              'id': 1,
              'action': 'opened',
              'actor': 'system',
              'comment': '',
              'date': '2026-07-15 08:00:00',
            },
          },
        });
      }
      return _json(const {});
    });

    final adapter = ZenTaoAdapter(accountId: 'zt', client: _client(fake));
    final res = await adapter.listComments(_bugTicket());

    expect(res, isA<Ok<dynamic>>());
    final comments = res.valueOrNull!;
    // Only the `commented` action becomes a comment (the empty 'opened' drops).
    expect(comments.length, 1);
    expect(comments.single.authorName, 'Thanh');
    expect(comments.single.body, '<p>Fixed in <code>auth.dart</code></p>');
    expect(comments.single.attachments, isEmpty);
  });

  test('listComments keeps the files attached beside a comment', () async {
    final fake = _FakeAdapter((opts) {
      if (opts.uri.path.endsWith('/tokens')) return _json({'token': 't'});
      if (opts.uri.path.endsWith('/api.php/v1/bugs/4302')) {
        return _json({
          'id': 4302,
          'title': 'Login loops',
          'status': 'active',
          // The bug itself has none: they belong to the comments.
          'files': <Object>[],
          'actions': [
            {
              'id': 1,
              'action': 'commented',
              'actor': 'nam',
              'comment': 'Design (left) vs app (right)',
              'date': '2026-12-14 12:01:41',
              'files': {
                '9': {'id': 9, 'title': 'receive.png', 'extension': 'png'},
              },
            },
            {
              'id': 2,
              'action': 'commented',
              'actor': 'nam',
              'comment': '',
              'date': '2026-12-14 12:02:00',
              'files': {
                '10': {'id': 10, 'title': 'log.txt', 'extension': 'txt'},
              },
            },
          ],
        });
      }
      return _json(const {});
    });

    final adapter = ZenTaoAdapter(accountId: 'zt', client: _client(fake));
    final comments = (await adapter.listComments(_bugTicket())).valueOrNull!;

    expect(comments, hasLength(2));
    expect(comments.first.body, 'Design (left) vs app (right)');
    expect(comments.first.attachments.single.title, 'receive.png');
    expect(comments.last.attachments.single.title, 'log.txt');
  });

  group('detectBaseUrl', () {
    ResponseBody html404() => ResponseBody.fromString(
      '<h1>Not Found</h1>',
      404,
      headers: {
        Headers.contentTypeHeader: ['text/html'],
      },
    );
    ResponseBody badLogin() => ResponseBody.fromString(
      jsonEncode({'error': 'bad login'}),
      400,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

    test('appends /zentao when the host root has no API', () async {
      final fake = _FakeAdapter((opts) {
        if (opts.uri.path == '/zentao/api.php/v1/tokens') {
          final body = opts.data;
          if (body is Map && body.isEmpty) return badLogin();
          return _json({'token': 'tok'});
        }
        return html404();
      });
      final client = _client(fake);

      expect(await client.detectBaseUrl(), 'https://zentao.example.com/zentao');
      expect(client.baseUrl, 'https://zentao.example.com/zentao');

      await client.authenticate();
      expect(fake.requests.last.uri.path, '/zentao/api.php/v1/tokens');
    });

    test('keeps the entered URL when it already serves the API', () async {
      final fake = _FakeAdapter((_) => badLogin());
      final client = _client(fake);

      expect(await client.detectBaseUrl(), 'https://zentao.example.com');
      expect(fake.requests, hasLength(1));
    });

    test('keeps the entered URL when no candidate serves the API', () async {
      final client = _client(_FakeAdapter((_) => html404()));

      expect(await client.detectBaseUrl(), 'https://zentao.example.com');
    });

    test('does not double the /zentao suffix', () {
      expect(ZenTaoClient.candidateBaseUrls('host.example.com/zentao/'), [
        'https://host.example.com/zentao',
      ]);
    });
  });

  test(
    'listProductBugsPage fetches one page of a bug view and its total',
    () async {
      final fake = _FakeAdapter((opts) {
        if (opts.uri.path.endsWith('/tokens')) return _json({'token': 't'});
        if (opts.uri.path.contains('bug-browse-')) {
          return _json({
            'status': 'success',
            'data': jsonEncode({
              'bugs': {
                '12': {'id': 12, 'title': 'A', 'status': 'resolved'},
                '11': {'id': 11, 'title': 'B', 'status': 'resolved'},
              },
              'pager': {'recTotal': 5},
            }),
          });
        }
        return _json(const {});
      });
      final adapter = ZenTaoAdapter(accountId: 'zt', client: _client(fake));

      final second = await adapter.listProductBugsPage(
        '4',
        browseType: 'toclosed',
        page: 2,
        limit: 2,
      );
      final last = await adapter.listProductBugsPage(
        '4',
        browseType: 'toclosed',
        page: 3,
        limit: 2,
      );

      expect(
        fake.requests.map((r) => r.uri.path).where((p) => p.contains('bug')),
        [
          contains('bug-browse-4-0-toclosed-0-id_desc-0-2-2.json'),
          contains('bug-browse-4-0-toclosed-0-id_desc-0-2-3.json'),
        ],
      );
      final page = (second as Ok<ViewPage>).value;
      expect(page.tickets.map((t) => t.externalKey), ['12', '11']);
      expect(page.tickets.first.labels, contains('zentao-product:4'));
      expect(page.total, 5);
      expect(page.hasMore, isTrue);
      // ZenTao answers past the end with page 1 again: the total ends it.
      expect((last as Ok<ViewPage>).value.hasMore, isFalse);
    },
  );

  group('listTaskBugs', () {
    /// Serves the execution bug view: [pages] of bugs, given by their task
    /// ids, out of [total].
    (_FakeAdapter, ZenTaoAdapter) serve(
      List<List<int>> pages, {
      required int total,
    }) {
      var id = 100;
      final fake = _FakeAdapter((opts) {
        if (opts.uri.path.endsWith('/tokens')) return _json({'token': 't'});
        if (opts.uri.path.contains('execution-bug-')) {
          final match = RegExp(r'-(\d+)\.json$').firstMatch(opts.uri.path);
          final page = int.parse(match?.group(1) ?? '1');
          return _json({
            'status': 'success',
            'data': jsonEncode({
              'bugs': [
                for (final task in pages[page - 1])
                  {
                    'id': id++,
                    'title': 'Bug',
                    'status': 'active',
                    'task': task,
                  },
              ],
              'pager': {'recTotal': total},
            }),
          });
        }
        return _json(const {});
      });
      return (fake, ZenTaoAdapter(accountId: 'zt', client: _client(fake)));
    }

    Iterable<String> bugPaths(_FakeAdapter fake) => fake.requests
        .map((r) => Uri.decodeFull(r.uri.path))
        .where((p) => p.contains('execution-bug'));

    Future<TaskBugsRead> read(
      ZenTaoAdapter adapter, {
      required int taskId,
      required int limit,
      int maxPages = 5,
    }) async {
      final res = await adapter.listTaskBugs(
        '31',
        taskId: taskId,
        limit: limit,
        maxPages: maxPages,
      );
      return (res as Ok<TaskBugsRead>).value;
    }

    test('sorted by task, it stops at the first lower task', () async {
      final (fake, adapter) = serve([
        [12000, 11548, 11548],
        [11548, 11000, 0],
        [0, 0, 0],
      ], total: 9);

      final got = await read(adapter, taskId: 11548, limit: 3);

      expect(bugPaths(fake), [
        contains('execution-bug-31-0-all-task_desc,id_desc-0-all-0-0-3-1.json'),
        contains('execution-bug-31-0-all-task_desc,id_desc-0-all-0-0-3-2.json'),
      ]);
      expect(
        got.bugs.map((b) => (b.providerEntity as ZenTaoBugEntity?)?.task),
        ['12000', '11548', '11548', '11548', '11000', '0'],
      );
      expect(got.complete, isFalse);
      expect(got.above, 0);
    });

    test('a list read to its end covers every task', () async {
      final (_, adapter) = serve([
        [9, 8],
      ], total: 2);

      expect((await read(adapter, taskId: 5, limit: 3)).complete, isTrue);
    });

    test('unsorted, it reads on to the end', () async {
      final (fake, adapter) = serve([
        [5, 9, 1],
        [7, 2, 3],
        [4],
      ], total: 7);

      final got = await read(adapter, taskId: 8, limit: 3);

      expect(bugPaths(fake), hasLength(3));
      expect(got.bugs, hasLength(7));
      expect(got.complete, isTrue);
    });

    test('unsorted past its last page, it covers no range', () async {
      final (_, adapter) = serve([
        [5, 9],
        [7, 2],
      ], total: 10);

      final got = await read(adapter, taskId: 8, limit: 2, maxPages: 2);

      expect(got.complete, isFalse);
      expect(got.above, isNull);
    });
  });

  test(
    'streamRequest hands a player the session for an on-server file',
    () async {
      final fake = _FakeAdapter((opts) {
        if (opts.path.endsWith('/tokens')) return _json({'token': 'tok123'});
        return _json({});
      });
      final client = _client(fake);

      final req = await client.streamRequest('/file-download-7.mp4');

      expect(req?.uri.host, 'zentao.example.com');
      expect(req?.uri.queryParameters['zentaosid'], 'tok123');
      expect(req?.headers, {'Cookie': 'zentaosid=tok123', 'Token': 'tok123'});
      // Another host never receives the session.
      expect(
        await client.streamRequest('https://cdn.example.org/a.mp4'),
        isNull,
      );
    },
  );
}
