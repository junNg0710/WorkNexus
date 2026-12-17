import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/entities/provider_entity.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/util/html_to_markdown.dart';
import 'package:work_nexus/tools/zentao/data/mappers/zentao_action_mapper.dart';
import 'package:work_nexus/tools/zentao/data/mappers/zentao_normalize.dart';
import 'package:work_nexus/tools/zentao/data/models/zentao_models.dart';

void main() {
  group('status mapping', () {
    test('bug: active depends on confirmed', () {
      expect(
        mapZenTaoStatus(ZenTaoType.bug, 'active', confirmed: 0),
        UnifiedStatus.inbox,
      );
      expect(
        mapZenTaoStatus(ZenTaoType.bug, 'active', confirmed: 1),
        UnifiedStatus.todo,
      );
      expect(mapZenTaoStatus(ZenTaoType.bug, 'resolved'), UnifiedStatus.review);
      expect(mapZenTaoStatus(ZenTaoType.bug, 'closed'), UnifiedStatus.done);
    });
    test('task states', () {
      expect(mapZenTaoStatus(ZenTaoType.task, 'wait'), UnifiedStatus.todo);
      expect(
        mapZenTaoStatus(ZenTaoType.task, 'doing'),
        UnifiedStatus.inprogress,
      );
      expect(mapZenTaoStatus(ZenTaoType.task, 'pause'), UnifiedStatus.blocked);
      expect(mapZenTaoStatus(ZenTaoType.task, 'done'), UnifiedStatus.review);
      expect(mapZenTaoStatus(ZenTaoType.task, 'closed'), UnifiedStatus.done);
    });
    test('story states', () {
      expect(mapZenTaoStatus(ZenTaoType.story, 'draft'), UnifiedStatus.inbox);
      expect(
        mapZenTaoStatus(ZenTaoType.story, 'reviewing'),
        UnifiedStatus.review,
      );
      expect(mapZenTaoStatus(ZenTaoType.story, 'active'), UnifiedStatus.todo);
    });
  });

  group('priority mapping', () {
    test('pri 1..4 maps urgent..low; 0/null → medium', () {
      expect(mapZenTaoPriority(1), Priority.urgent);
      expect(mapZenTaoPriority(2), Priority.high);
      expect(mapZenTaoPriority(3), Priority.medium);
      expect(mapZenTaoPriority(4), Priority.low);
      expect(mapZenTaoPriority(0), Priority.medium);
      expect(mapZenTaoPriority(null), Priority.medium);
    });
  });

  test(
    'a closed ticket filed under the `closed` pseudo-account is unassigned',
    () {
      final t = normalizeZenTao(
        ZenTaoEntity.fromJson(const {
          'id': 8801,
          'name': 'Daily report',
          'status': 'closed',
          'assignedTo': 'closed',
        }),
        type: ZenTaoType.task,
        accountId: 'zt',
        baseUrl: 'https://zentao.example.com/',
      );

      expect(t.assignee, isNull);
      expect(assigneeHandle({'account': 'mobile2'}), 'mobile2');
    },
  );

  test('normalizes a REST v1 bug payload', () {
    final json = <String, dynamic>{
      'id': 1092,
      'title': 'Inventory sync fails for warehouse #3',
      'steps': '<p>The sync aborts on a <b>duplicate SKU</b>.</p>',
      'status': 'active',
      'resolution': 'postponed',
      'confirmed': 1,
      'pri': 1,
      'severity': 2,
      'keywords': 'sync,inventory',
      'product': 'Internal ERP',
      'assignedTo': {'account': 'mobile2', 'realname': 'Thanh Nguyen'},
      'openedBy': {'account': 'tester', 'realname': 'QA One'},
      'openedBuild': 'trunk',
      'assignedDate': '2026-07-16T10:00:00Z',
      'resolvedBy': {'account': 'dev', 'realname': 'Dev One'},
      'resolvedDate': '2026-07-17T09:00:00Z',
      'resolvedBuild': '2026.07',
      'closedBy': {'account': 'qa', 'realname': 'QA Close'},
      'closedDate': '2026-07-18T09:00:00Z',
      'deadline': '2026-07-20',
      'type': 'codeerror',
      'os': 'iOS',
      'browser': 'Safari',
      'openedDate': '2026-07-15T09:00:00Z',
      'lastEditedDate': '2026-07-17 08:30:00',
      'projectName': 'Mobile App',
      'executionName': 'Sprint 24',
      'storyTitle': 'Translate social post',
      'taskName': 'Fix mention parser',
      'planName': 'July release',
    };
    final t = normalizeZenTao(
      ZenTaoEntity.fromJson(json),
      type: ZenTaoType.bug,
      accountId: 'ztB',
      baseUrl: 'https://zentao.example.com/',
    );

    expect(t.id, 'ztB:bug:1092');
    expect(t.providerType, ProviderType.zentao);
    expect(t.externalType, 'Bug');
    expect(t.status, UnifiedStatus.todo); // active + confirmed=1
    expect(t.priority, Priority.urgent); // pri 1
    expect(t.severity, 2);
    // Kept as ZenTao's editor wrote it: HTML, shown as HTML.
    expect(t.body, contains('duplicate SKU'));
    expect(t.body, contains('<b>'));
    // Assignee is the account handle (login), not realname, so it stays stable
    // across the bug LIST (bare string) vs DETAIL ({account, realname}) shapes.
    expect(t.assignee, 'mobile2');
    expect(t.labels, containsAll(<String>['sync', 'inventory']));
    expect(t.labels, contains('resolution:postponed'));
    expect(t.url, 'https://zentao.example.com/bug-view-1092.html');
    expect(t.createdAt, isNotNull);
    expect(t.updatedAt, isNotNull);
    final entity = t.providerEntity;
    expect(entity, isA<ZenTaoBugEntity>());
    final bug = entity as ZenTaoBugEntity;
    expect(bug.confirmed, 1);
    expect(bug.resolution, 'postponed');
    expect(bug.openedBy, 'QA One');
    expect(bug.openedBuild, 'trunk');
    expect(bug.assignedDate, DateTime.parse('2026-07-16T10:00:00Z'));
    expect(bug.resolvedBy, 'Dev One');
    expect(bug.resolvedBuild, '2026.07');
    expect(bug.closedBy, 'QA Close');
    expect(bug.deadline, '2026-07-20');
    expect(bug.bugType, 'codeerror');
    expect(bug.os, 'iOS');
    expect(bug.browser, 'Safari');
    expect(bug.projectName, 'Mobile App');
    expect(bug.executionName, 'Sprint 24');
    expect(bug.storyTitle, 'Translate social post');
    expect(bug.taskName, 'Fix mention parser');
    expect(bug.planName, 'July release');
  });

  test('handles the 0000-00-00 date sentinel and bare-string assignee', () {
    final json = <String, dynamic>{
      'id': 5,
      'name': 'A task',
      'status': 'doing',
      'pri': 2,
      'assignedTo': 'mobile2',
      'openedDate': '0000-00-00 00:00:00',
    };
    final t = normalizeZenTao(
      ZenTaoEntity.fromJson(json),
      type: ZenTaoType.task,
      accountId: 'ztB',
      baseUrl: 'https://z',
    );
    expect(t.createdAt, isNull);
    expect(t.assignee, 'mobile2');
    expect(t.status, UnifiedStatus.inprogress);
  });

  test('a bug without a deadline has none, not one in the year -1', () {
    final t = normalizeZenTao(
      ZenTaoEntity.fromJson(const {
        'id': 6,
        'title': 'A bug',
        'status': 'active',
        'deadline': '0000-00-00',
      }),
      type: ZenTaoType.bug,
      accountId: 'ztB',
      baseUrl: 'https://z',
    );
    expect((t.providerEntity! as ZenTaoBugEntity).deadline, isNull);
  });

  test('html <img> keeps its absolute URL (no double-prefix)', () {
    const html =
        '<p>x</p><img src="https://z.example.com/zentao/file-read-18796.png" '
        'width="505" alt="shot.png" />';
    final md = htmlToMarkdown(html);
    expect(md, contains('(https://z.example.com/zentao/file-read-18796.png)'));
    expect(md, isNot(contains('zentao/https://'))); // not mangled
  });

  group('activity descriptions', () {
    test('created / assigned / resolved / closed / edited', () {
      expect(
        zentaoActionText(ZenTaoAction.fromJson({'action': 'opened'})),
        'created',
      );
      expect(
        zentaoActionText(
          ZenTaoAction.fromJson({'action': 'assigned', 'extra': 'thanh'}),
        ),
        'assigned to thanh',
      );
      expect(
        zentaoActionText(
          ZenTaoAction.fromJson({'action': 'resolved', 'extra': 'notrepro'}),
        ),
        'resolved · resolution: Irreproducible',
      );
      expect(
        zentaoActionText(
          ZenTaoAction.fromJson({'action': 'resolved', 'extra': 'fixed'}),
        ),
        'resolved · resolution: Fixed',
      );
      expect(
        zentaoActionText(ZenTaoAction.fromJson({'action': 'closed'})),
        'closed',
      );
      expect(
        zentaoActionText(ZenTaoAction.fromJson({'action': 'edited'})),
        'edited',
      );
    });

    test('assigned target can be an account object (realname)', () {
      expect(
        zentaoActionText(
          ZenTaoAction.fromJson({
            'action': 'assigned',
            'extra': {'account': 'thanh', 'realname': 'Thanh-VN-Flutter'},
          }),
        ),
        'assigned to Thanh-VN-Flutter',
      );
    });
  });

  group('zentaoCommentFiles', () {
    List<TicketAttachment> filesOf(Object? files, {String comment = 'text'}) =>
        zentaoCommentFiles(
          ZenTaoAction.fromJson({
            'id': 792720,
            'action': 'commented',
            'comment': comment,
            'files': files,
          }),
          'https://z.example.com/zentao/',
        );
    const png = {
      'id': 37090,
      'title': 'receive.png',
      'extension': 'png',
      'extra': '',
      'url': '/zentao/file-download-37090.json',
    };

    test('reads an id-keyed object and a plain list alike', () {
      expect(filesOf({'37090': png}).single.id, '37090');
      expect(filesOf([png]).single.id, '37090');
      // PHP sends an empty map as `[]`; older servers send no field.
      expect(filesOf(const <Object>[]), isEmpty);
      expect(filesOf(null), isEmpty);
    });

    test('an image reads through file-read, which answers as an image', () {
      expect(
        filesOf([png]).single.url,
        'https://z.example.com/zentao/file-read-37090.png',
      );
    });

    test('any other file keeps its download url and its stream', () {
      final file = filesOf([
        {
          'id': 37083,
          'title': 'rec.mp4',
          'extension': 'mp4',
          'url': '/zentao/file-download-37083.json',
          'webPath': '/zentao/data/upload/1/202612/14190051',
        },
      ]).single;
      expect(file.url, '/zentao/file-download-37083.json');
      expect(
        file.streamUrl,
        'https://z.example.com/zentao/data/upload/1/202612/14190051',
      );
    });

    test('leaves out images already shown in the text', () {
      // Marked by the web editor.
      expect(
        filesOf([
          {...png, 'extra': 'editor'},
        ]),
        isEmpty,
      );
      // Posted through the API: no mark, but the text shows it.
      final files = filesOf([
        png,
        {...png, 'id': 37091},
      ], comment: '<p><img src="/zentao/file-read-37090.png" /></p>');
      expect(files.map((f) => f.id), ['37091']);
    });
  });

  group('attachments', () {
    test('maps the id-keyed files map onto sorted TicketAttachments', () {
      final json = <String, dynamic>{
        'id': 2668,
        'title': 'A bug',
        'status': 'active',
        'activatedCount': 2,
        'files': {
          '11548': {
            'id': 11548,
            'title': 'bandicam.mp4',
            'extension': 'mp4',
            'size': 5003944,
            'addedBy': 'Ryan',
            'addedDate': '2026-05-21 00:00:00',
            'url': 'https://z.example.com/zentao/file-download-11548.json',
            'webPath': '/zentao/data/upload/1/202605/2114013906a1b2',
          },
          '7931': {
            'id': 7931,
            'title': 'ScreenRecording.MP4',
            'extension': 'mp4',
            'size': 39124123,
            'addedBy': 'Ryan',
          },
        },
      };
      final t = normalizeZenTao(
        ZenTaoEntity.fromJson(json),
        type: ZenTaoType.bug,
        accountId: 'ztB',
        baseUrl: 'https://z.example.com/',
      );
      final bug = t.providerEntity! as ZenTaoBugEntity;
      expect(bug.activatedCount, 2);
      expect(bug.attachments, hasLength(2));
      // Ordered by ascending id (upload order), not map order.
      expect(bug.attachments.first.id, '7931');
      expect(bug.attachments.first.size, 39124123);
      // Missing url falls back to a constructed file-download path.
      expect(
        bug.attachments.first.url,
        'https://z.example.com/file-download-7931.mp4',
      );
      // Present url is preserved verbatim.
      expect(
        bug.attachments.last.url,
        'https://z.example.com/zentao/file-download-11548.json',
      );
      expect(bug.attachments.last.addedDate, isNotNull);
      // webPath (served with byte ranges) becomes the stream URL; without
      // one there is nothing to stream.
      expect(
        bug.attachments.last.streamUrl,
        'https://z.example.com/zentao/data/upload/1/202605/2114013906a1b2',
      );
      expect(bug.attachments.first.streamUrl, isNull);
    });

    test('no files → empty attachments, null activatedCount', () {
      final t = normalizeZenTao(
        ZenTaoEntity.fromJson({'id': 1, 'title': 'x', 'status': 'active'}),
        type: ZenTaoType.bug,
        accountId: 'z',
        baseUrl: 'https://z',
      );
      final bug = t.providerEntity! as ZenTaoBugEntity;
      expect(bug.attachments, isEmpty);
      expect(bug.activatedCount, isNull);
    });
  });

  group('action attachments', () {
    test('splits "Added Files <name>" prefix from the note', () {
      final parsed = zentaoActionAttachments(
        'Added Files 10.mp4\r\n<p>Please recheck on the latest build</p>',
      );
      expect(parsed.files, ['10.mp4']);
      expect(parsed.note, 'Please recheck on the latest build');
    });

    test('a plain comment yields no files and the stripped note', () {
      final parsed = zentaoActionAttachments('<p>Reopening this ticket.</p>');
      expect(parsed.files, isEmpty);
      expect(parsed.note, 'Reopening this ticket.');
    });
  });

  test('a task keeps what its view shows: kind, scope, source and dates', () {
    final t = normalizeZenTao(
      ZenTaoEntity.fromJson({
        'id': 12897,
        'name': 'Notification layer',
        'status': 'doing',
        'type': 'test',
        'execution': 31,
        'executionName': 'VN_Socialfi',
        'story': 0,
        'fromBug': 3218,
        'estStarted': '0000-00-00',
        'deadline': '2026-10-20',
        'realStarted': '2026-10-13 17:48:55',
        'openedBy': {'account': 'kan', 'realname': 'KanDang'},
        'finishedBy': '',
      }),
      type: ZenTaoType.task,
      accountId: 'ztB',
      baseUrl: 'https://z',
    );

    final task = t.providerEntity as ZenTaoTaskEntity;
    expect(task.taskType, 'test');
    expect(task.execution, '31');
    expect(task.executionName, 'VN_Socialfi');
    // ZenTao's "none": no story, no planned start, nobody finished it yet.
    expect(task.story, isNull);
    expect(task.estStarted, isNull);
    expect(task.finishedBy, isNull);
    expect(task.fromBug, '3218');
    expect(task.deadline, '2026-10-20');
    expect(task.realStarted, DateTime(2026, 10, 13, 17, 48, 55));
    expect(task.openedBy, 'KanDang');
  });

  test('a subtask keeps its parent task', () {
    final t = normalizeZenTao(
      ZenTaoEntity.fromJson({
        'id': 12167,
        'name': 'mobile',
        'status': 'wait',
        'parent': '12160',
        'parentName': 'Chat feature',
      }),
      type: ZenTaoType.task,
      accountId: 'ztB',
      baseUrl: 'https://z',
    );

    expect(
      t.providerEntity,
      const TicketProviderEntity.zentaoTask(
        parentId: '12160',
        parentName: 'Chat feature',
      ),
    );
  });

  test('a task with no parent has none, and only a parent is one', () {
    for (final (json, isParent) in [
      ({'parent': 0}, false),
      ({'parent': -1}, true), // 18.x
      ({'parent': 0, 'isParent': '1'}, true), // 20+
    ]) {
      final t = normalizeZenTao(
        ZenTaoEntity.fromJson({'id': 1, 'name': 'x', ...json}),
        type: ZenTaoType.task,
        accountId: 'ztB',
        baseUrl: 'https://z',
      );
      final entity = t.providerEntity! as ZenTaoTaskEntity;
      expect(entity.parentId, isNull, reason: '$json');
      expect(entity.isParent, isParent, reason: '$json');
    }
  });

  test('a task keeps its hours and when it really started', () {
    ZenTaoTaskEntity task(Map<String, Object?> json) =>
        normalizeZenTao(
              ZenTaoEntity.fromJson({'id': 7, 'name': 'x', ...json}),
              type: ZenTaoType.task,
              accountId: 'ztB',
              baseUrl: 'https://z',
            ).providerEntity!
            as ZenTaoTaskEntity;

    final started = task({
      'estimate': '4',
      'consumed': 1.5,
      'left': '2.5',
      'realStarted': '2026-10-01 09:30:00',
    });
    expect(started.estimate, 4);
    expect(started.consumed, 1.5);
    expect(started.left, 2.5);
    expect(started.realStarted, DateTime(2026, 10, 1, 9, 30));
    expect(task({'execution': '31'}).execution, '31');
    expect(
      task({
        'execution': {'id': 31, 'name': 'S3'},
      }).execution,
      '31',
    );
    expect(task({'execution': 0}).execution, isNull);
    expect(task({'project': '7'}).project, '7');
    expect(task({'project': 0}).project, isNull);

    expect(task({'realStarted': '0000-00-00 00:00:00'}).realStarted, isNull);
    // Its finish form hands it back to whoever created it.
    expect(
      task({
        'openedBy': {'account': 'evan', 'realname': 'Evan'},
      }).openedByHandle,
      'evan',
    );
  });

  test('a parent task lists its subtasks', () {
    final t = normalizeZenTao(
      ZenTaoEntity.fromJson({
        'id': 12165,
        'name': 'Notification layer display',
        'parent': -1,
        'children': {
          '12167': {
            'id': 12167,
            'name': 'mobile',
            'status': 'wait',
            'pri': 3,
            'assignedTo': {'account': 'thanh', 'realname': 'Thanh'},
          },
          '12166': {'id': 12166, 'name': 'test', 'status': 'doing'},
        },
      }),
      type: ZenTaoType.task,
      accountId: 'ztB',
      baseUrl: 'https://z',
    );

    final entity = t.providerEntity! as ZenTaoTaskEntity;
    expect(entity.parentId, isNull);
    expect(entity.subtasks, const [
      TicketSubtask(
        id: '12166',
        title: 'test',
        status: UnifiedStatus.inprogress,
      ),
      TicketSubtask(
        id: '12167',
        title: 'mobile',
        status: UnifiedStatus.todo,
        priority: 3,
        assignee: 'Thanh',
      ),
    ]);
  });

  test('each listed subtask keeps its own parent, to nest grandchildren', () {
    final t = normalizeZenTao(
      ZenTaoEntity.fromJson({
        'id': 14429,
        'name': 'Multi-sign',
        'isParent': 1,
        'children': [
          {'id': 14520, 'name': 'Flow 1', 'status': 'wait', 'parent': 14429},
          {
            'id': 14528,
            'name': 'Flow 1 · UI',
            'status': 'wait',
            'parent': 14520,
          },
          {'id': 14530, 'name': 'No parent field', 'status': 'wait'},
        ],
      }),
      type: ZenTaoType.task,
      accountId: 'ztB',
      baseUrl: 'https://z',
    );

    final entity = t.providerEntity! as ZenTaoTaskEntity;
    expect(
      [for (final s in entity.subtasks) s.parentId],
      ['14429', '14520', null],
    );
  });
}
