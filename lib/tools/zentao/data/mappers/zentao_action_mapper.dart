import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/util/zentao_labels.dart';
import '../models/zentao_models.dart';
import 'zentao_normalize.dart';

final _addedFiles = RegExp(r'^Added Files\s+(.+?)(?:\r?\n|$)');

/// Human-readable phrase for a ZenTao action/history record, rendered after the
/// actor's name (e.g. "assigned to Thanh", "resolved · resolution: Fixed").
/// Mirrors ZenTao's own history descriptions (assignee, resolution, …).
String zentaoActionText(ZenTaoAction action) {
  final a = action.actionType;
  final extra = action.extra;
  final extraStr = extra is String ? extra.trim() : '';
  switch (a) {
    case 'opened':
      return 'created';
    case 'assigned':
    case 'assignedto':
      final to = accountName(extra);
      return (to == null || to.isEmpty) ? 'assigned' : 'assigned to $to';
    case 'resolved':
      final r = zentaoResolutionLabel(extraStr) ?? extraStr;
      return r.isEmpty ? 'resolved' : 'resolved · resolution: $r';
    case 'closed':
      return extraStr.isEmpty ? 'closed' : 'closed ($extraStr)';
    case 'activated':
      return 'activated';
    case 'edited':
      return 'edited';
    case 'confirmed':
    case 'bugconfirmed':
      return 'confirmed the bug';
    case 'commented':
      return 'commented';
    default:
      return a.isEmpty ? 'updated' : a;
  }
}

/// Splits a ZenTao action comment into its attached-file names and the residual
/// note. Reopen/resolve comments often lead with `Added Files <name>\r\n<html>`;
/// we lift the file names onto the activity row as chips and strip that line
/// from the note so it isn't repeated as prose.
({List<String> files, String note}) zentaoActionAttachments(String comment) {
  final trimmed = comment.trimLeft();
  final match = _addedFiles.firstMatch(trimmed);
  if (match == null) return (files: const [], note: stripHtml(comment));
  final names = match
      .group(1)!
      .split(',')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();
  final rest = trimmed.substring(match.end);
  return (files: names, note: stripHtml(rest));
}

/// The image formats ZenTao's `file-read` answers as `image/…`; it sends any
/// other as a bare download.
const _readableImageExts = {'png', 'jpg', 'jpeg', 'gif'};

/// An image in a comment's HTML (`file-read-35664.png`), by its file id.
final _embeddedFile = RegExp(r'file-read-(\d+)');

/// The files attached beside a comment's text. ZenTao also lists the images
/// pasted into the text; those already show there, so they are left out — by
/// their `editor` mark, or by the text showing them, as a comment posted
/// through the API gets no mark.
List<TicketAttachment> zentaoCommentFiles(ZenTaoAction a, String baseUrl) {
  final embedded = {
    for (final m in _embeddedFile.allMatches(a.commentText)) m.group(1),
  };
  final base = zentaoWebRoot(baseUrl);
  final out = <TicketAttachment>[];
  for (final f in a.files) {
    final file = zentaoAttachment(f, baseUrl);
    if (file == null) continue;
    if (f.extra == 'editor' || embedded.contains(file.id)) continue;
    // An image is drawn in place, which takes an `image/…` reply: its own
    // `url` is a download script that never gives one.
    out.add(
      _readableImageExts.contains(file.extension)
          ? file.copyWith(url: '$base/file-read-${file.id}.${file.extension}')
          : file,
    );
  }
  return out;
}
