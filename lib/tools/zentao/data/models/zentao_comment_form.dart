import 'package:dio/dio.dart';

import '../../../../core/domain/entities/zentao_ticket_form.dart';
import '../../../../core/domain/value_objects/comment_receipt.dart';
import '../../../../core/util/html_entities.dart';
import '../datasources/zentao_client.dart';
import '../mappers/zentao_action_mapper.dart';
import '../mappers/zentao_normalize.dart';
import 'zentao_action_result.dart';
import 'zentao_form_files.dart';
import 'zentao_models.dart';

/// A ZenTao comment with files attached, as its web form posts one.
///
/// ZenTao takes files in a comment from 21.5 on, but never says whether it
/// did: an older one ignores them, and any drops a file over PHP's size limit,
/// with the same reply as for success. So the ticket is read before and after.
class ZenTaoCommentForm {
  const ZenTaoCommentForm(this._client, {required this.read});

  final ZenTaoClient _client;

  /// The ticket with its history, as it is now.
  final Future<ZenTaoEntity> Function() read;

  /// Posts [body] with [files] on [object] (`bug-4302`).
  Future<CommentReceipt> post(
    String object,
    String body,
    List<DraftFile> files,
  ) async {
    final before = await read();
    if (before.idString.isEmpty) {
      throw FormatException('ZenTao $object could not be read');
    }
    final path = 'action-comment-$object';
    // A failure from here on does not mean that nothing was posted: a proxy
    // may give up on ZenTao, or the connection drop, after it all arrived.
    DioException? failure;
    try {
      final resp = await _client.classicPost(
        path,
        zentaoFormData({'uid': _client.formUid(), 'comment': body}, files),
      );
      // Too large for the web server in front of ZenTao.
      if (resp.statusCode == 413) return _notPosted;
      ensureZenTaoNotRefused(resp, path);
    } on DioException catch (e) {
      if ((e.response?.statusCode ?? 500) < 500) rethrow;
      failure = e;
    }
    final after = await _readBack();
    if (after == null) return _unknown;
    final receipt = zentaoCommentReceipt(
      before: before,
      after: after,
      me: _client.account,
      body: body,
      files: files,
      baseUrl: _client.baseUrl,
    );
    if (failure != null && receipt.outcome == CommentOutcome.notPosted) {
      throw failure;
    }
    return receipt;
  }

  /// The ticket after the comment; null when it cannot be read, whatever the
  /// reason, or lacks the history every ticket has.
  Future<ZenTaoEntity?> _readBack() async {
    try {
      final after = await read();
      return after.idString.isEmpty || after.actions.isEmpty ? null : after;
    } catch (_) {
      return null;
    }
  }
}

const CommentReceipt _notPosted = (
  outcome: CommentOutcome.notPosted,
  leftOut: [],
);
const CommentReceipt _unknown = (outcome: CommentOutcome.unknown, leftOut: []);

/// What became of the comment [me] just sent, [body] with [files], read off the
/// ticket as it was [before] and as it is [after].
CommentReceipt zentaoCommentReceipt({
  required ZenTaoEntity before,
  required ZenTaoEntity after,
  required String me,
  required String body,
  required List<DraftFile> files,
  required String baseUrl,
}) {
  final known = {for (final a in before.actions) '${a.id}'};
  final added = [
    for (final a in after.actions)
      if (a.actionType == 'commented' && !known.contains('${a.id}')) a,
  ];
  if (added.isEmpty) return _notPosted;
  // The REST reply names the author by real name, the classic one by login,
  // so the words tell it too: ZenTao writes the names of the files when
  // there are none.
  final said = _words(body.isEmpty ? files.map((f) => f.name).join(',') : body);
  final comment = added
      .where(
        (a) =>
            accountHandle(a.actor)?.toLowerCase() == me.toLowerCase() ||
            _words(a.commentText) == said,
      )
      .lastOrNull;
  // Someone else's, or one whose words ZenTao changed beyond recognition.
  if (comment == null) return _unknown;
  final kept = [
    for (final f in zentaoCommentFiles(comment, baseUrl))
      decodeHtmlEntities(f.title),
  ];
  return (
    outcome: CommentOutcome.posted,
    // ZenTao may tidy a name, so the names are only looked at once the count
    // says that some are missing.
    leftOut: kept.length >= files.length
        ? const []
        : [
            for (final f in files)
              if (!kept.remove(f.name)) f,
          ],
  );
}

/// [html]'s words alone, to compare one comment with another.
String _words(String html) => decodeHtmlEntities(
  stripHtml(html),
).replaceAll(RegExp(r'\s+'), '').toLowerCase();
