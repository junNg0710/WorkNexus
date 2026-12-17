import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/entities/zentao_ticket_form.dart';
import 'package:work_nexus/core/domain/value_objects/comment_receipt.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/error/failure.dart';
import 'package:work_nexus/tools/zentao/data/datasources/zentao_client.dart';
import 'package:work_nexus/tools/zentao/data/repositories/zentao_adapter.dart';

/// A ZenTao whose bug 4302 has [actions]; [onComment] answers a comment.
class _Server implements HttpClientAdapter {
  final actions = <Map<String, Object?>>[
    {
      'id': 10,
      'action': 'commented',
      'actor': 'Thanh Nguyễn',
      'comment': 'older',
      'files': [
        {'id': 1, 'title': 'clip.mp4', 'extension': 'mp4'},
      ],
    },
  ];
  Object Function() onComment = () => {'status': 'success'};
  int commentStatus = 200;
  bool bugGone = false;
  bool emptyBug = false;
  final comments = <RequestOptions>[];

  /// A comment, written by [actor] as ZenTao's REST reply names one: by real
  /// name, whatever the login.
  void add(
    int id, {
    String actor = 'Thanh Nguyễn',
    String comment = 'see',
    List<Map<String, Object?>> files = const [],
  }) => actions.add({
    'id': id,
    'action': 'commented',
    'actor': actor,
    'comment': comment,
    'files': files,
  });

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.path;
    Object body = {'token': 't'};
    var status = 200;
    if (path.contains('action-comment-')) {
      comments.add(options);
      body = onComment();
      status = commentStatus;
    } else if (path.endsWith('/bugs/4302')) {
      if (bugGone) {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
        );
      }
      body = emptyBug
          ? <String, Object?>{}
          : {'id': 4302, 'title': 'Crash', 'actions': actions};
    }
    return ResponseBody.fromString(
      body is String ? body : jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [
          body is String ? 'text/html' : Headers.jsonContentType,
        ],
      },
    );
  }
}

const _bug = Ticket(
  id: 'zt:4302',
  accountId: 'zt',
  projectId: 'zt:P',
  providerType: ProviderType.zentao,
  externalKey: '4302',
  externalType: 'Bug',
  title: 'Crash',
  body: '',
  priority: Priority.medium,
  status: UnifiedStatus.todo,
  providerStatus: 'active',
  sourceHash: 'h',
);

DraftFile _file(String name) =>
    DraftFile(name: name, bytes: Uint8List.fromList([1, 2, 3]));

void main() {
  late _Server server;
  late ZenTaoAdapter adapter;
  final clip = _file('clip.mp4');
  final log = _file('run & stop.log');

  setUp(() {
    server = _Server();
    adapter = ZenTaoAdapter(
      accountId: 'zt',
      client: ZenTaoClient(
        baseUrl: 'https://z.example.com/zentao',
        account: 'Me',
        password: 'pw',
        dio: Dio()..httpClientAdapter = server,
      ),
    );
  });

  test('files go with the comment as ZenTao\'s form sends them', () async {
    server.onComment = () {
      server.add(
        11,
        files: [
          {'id': 2, 'title': 'clip.mp4', 'extension': 'mp4'},
          {'id': 3, 'title': 'run &amp; stop.log', 'extension': 'txt'},
        ],
      );
      // What it answers a comment with outside its own dialogs.
      return '<script>parent.location.reload()</script>';
    };
    final res = await adapter.postCommentWithFiles(_bug, '<p>see</p>', [
      clip,
      log,
    ]);
    expect(res.valueOrNull?.outcome, CommentOutcome.posted);
    expect(res.valueOrNull?.leftOut, isEmpty);

    final sent = server.comments.single;
    expect(sent.path, endsWith('/action-comment-bug-4302.json'));
    final form = sent.data as FormData;
    expect(form.files.map((f) => f.value.filename), [clip.name, log.name]);
    expect(
      form.files.map((f) => f.key.split('[').first),
      everyElement('files'),
    );
    final fields = {for (final f in form.fields) f.key: f.value};
    expect(fields['comment'], '<p>see</p>');
    expect(fields['uid'], isNotEmpty);
    expect(
      form.fields.where((f) => f.key.startsWith('labels')).map((f) => f.value),
      [clip.name, log.name],
    );
  });

  test('a file ZenTao drops without a word is told', () async {
    server.onComment = () {
      server.add(
        11,
        files: [
          {'id': 3, 'title': 'run &amp; stop.log', 'extension': 'txt'},
        ],
      );
      return {'status': 'success'};
    };
    final res = await adapter.postCommentWithFiles(_bug, 'see', [clip, log]);
    expect(res.valueOrNull?.outcome, CommentOutcome.posted);
    expect(res.valueOrNull?.leftOut, [clip]);
  });

  test('a ZenTao that takes none posts the text alone', () async {
    server.onComment = () {
      // An image in the text is listed as a file, and is none of those sent.
      server.add(
        11,
        comment: '<p>see <img src="file-read-7.png" /></p>',
        files: [
          {'id': 7, 'title': 'pasted.png', 'extension': 'png'},
        ],
      );
      return {'status': 'success'};
    };
    final res = await adapter.postCommentWithFiles(_bug, 'see', [clip]);
    expect(res.valueOrNull?.outcome, CommentOutcome.posted);
    expect(res.valueOrNull?.leftOut, [clip]);
  });

  test('the comment is known by its words, or by the login the classic reply '
      'names', () async {
    for (final (body, actor, comment, outcome) in [
      (
        '<p>see <b>this</b></p>',
        'Thanh Nguyễn',
        '<p>see  this</p>',
        CommentOutcome.posted,
      ),
      // Files alone: ZenTao writes their names.
      ('', 'Thanh Nguyễn', 'clip.mp4', CommentOutcome.posted),
      ('see', 'me', 'something else', CommentOutcome.posted),
      // Someone else's, at the same moment.
      ('see', 'Sam Roe', 'ok', CommentOutcome.unknown),
    ]) {
      server
        ..actions.removeRange(1, server.actions.length)
        ..onComment = () {
          server.add(
            server.actions.length + 20,
            actor: actor,
            comment: comment,
            files: [
              {'id': 4, 'title': 'clip.mp4', 'extension': 'mp4'},
            ],
          );
          return {'status': 'success'};
        };
      final res = await adapter.postCommentWithFiles(_bug, body, [clip]);
      expect(res.valueOrNull?.outcome, outcome, reason: '$body by $actor');
    }
  });

  test('no new comment at all is nothing posted', () async {
    final res = await adapter.postCommentWithFiles(_bug, 'see', [clip]);
    expect(res.valueOrNull?.outcome, CommentOutcome.notPosted);
  });

  test('a file too large for the web server is told as such', () async {
    server
      ..commentStatus = 413
      ..onComment = () => '<html>413</html>';
    final res = await adapter.postCommentWithFiles(_bug, 'see', [clip]);
    expect(res.valueOrNull?.outcome, CommentOutcome.notPosted);
  });

  test('a refusal is a failure', () async {
    server.onComment = () => {'result': 'fail', 'message': 'Access denied'};
    final res = await adapter.postCommentWithFiles(_bug, 'see', [clip]);
    expect(res.failureOrNull, isA<NetworkFailure>());
    expect(res.failureOrNull?.message, contains('Access denied'));
  });

  test('a failure once it is sent is looked up before it is told', () async {
    for (final (type, status) in [
      (DioExceptionType.receiveTimeout, 200),
      (DioExceptionType.connectionError, 200),
      // A proxy that gave up waiting for ZenTao.
      (null, 504),
    ]) {
      void fail() {
        server.commentStatus = status;
        if (type == null) return;
        throw DioException(requestOptions: RequestOptions(), type: type);
      }

      server.onComment = () {
        fail();
        return '<html>504</html>';
      };
      final lost = await adapter.postCommentWithFiles(_bug, 'see', [clip]);
      expect(lost.failureOrNull, isA<NetworkFailure>(), reason: '$type');

      server.onComment = () {
        server.add(
          server.actions.length + 10,
          files: [
            {'id': 5, 'title': 'clip.mp4', 'extension': 'mp4'},
          ],
        );
        fail();
        return '<html>504</html>';
      };
      final posted = await adapter.postCommentWithFiles(_bug, 'see', [clip]);
      expect(
        posted.valueOrNull?.outcome,
        CommentOutcome.posted,
        reason: '$type',
      );
    }
  });

  test(
    'a comment that cannot be read back is neither posted nor not',
    () async {
      for (final gone in [
        () => server.bugGone = true,
        () => server.emptyBug = true,
      ]) {
        server.onComment = () {
          gone();
          return {'status': 'success'};
        };
        final res = await adapter.postCommentWithFiles(_bug, 'see', [clip]);
        expect(res.valueOrNull?.outcome, CommentOutcome.unknown);
        server
          ..bugGone = false
          ..emptyBug = false;
      }
    },
  );

  test('nothing is sent for a ticket that cannot be read', () async {
    server.emptyBug = true;
    final res = await adapter.postCommentWithFiles(_bug, 'see', [clip]);
    expect(res.isOk, isFalse);
    expect(server.comments, isEmpty);
  });

  test('a comment posted a moment before is not taken for this one', () async {
    await adapter.listComments(_bug);
    server
      ..add(11, comment: 'clip.mp4')
      ..onComment = () => {'status': 'success'};
    final res = await adapter.postCommentWithFiles(_bug, '', [clip]);
    expect(res.valueOrNull?.outcome, CommentOutcome.notPosted);
  });

  test('which file is missing is not guessed from a changed name', () async {
    server.onComment = () {
      server.add(
        11,
        files: [
          {'id': 2, 'title': 'clip (1).mp4', 'extension': 'mp4'},
        ],
      );
      return {'status': 'success'};
    };
    final res = await adapter.postCommentWithFiles(_bug, 'see', [clip, log]);
    expect(res.valueOrNull?.leftOut, [clip, log]);
  });

  test('the thread read right after it has the comment', () async {
    await adapter.listComments(_bug);
    server.onComment = () {
      server.add(
        11,
        files: [
          {'id': 2, 'title': 'clip.mp4', 'extension': 'mp4'},
        ],
      );
      return {'status': 'success'};
    };
    await adapter.postCommentWithFiles(_bug, 'see', [clip]);
    final thread = await adapter.listComments(_bug);
    expect(thread.valueOrNull?.last.attachments.single.title, 'clip.mp4');
  });

  test('a comment without files is sent as before', () async {
    final res = await adapter.postComment(_bug, 'hi');
    expect(res.isOk, isTrue);
    final sent = server.comments.single;
    expect(sent.data, isA<Map<String, String>>());
    expect((sent.data as Map)['comment'], 'hi');
    expect(sent.contentType, Headers.formUrlEncodedContentType);
  });
}
