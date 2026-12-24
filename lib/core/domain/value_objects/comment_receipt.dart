import '../entities/zentao_ticket_form.dart';

/// Whether a comment sent with files is on the ticket; [unknown] when the
/// ticket could not be read to tell.
enum CommentOutcome { posted, notPosted, unknown }

/// What became of a comment sent with files, and the files a posted one is
/// without.
typedef CommentReceipt = ({CommentOutcome outcome, List<DraftFile> leftOut});
