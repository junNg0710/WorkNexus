import '../../../../core/domain/entities/provider_entity.dart';

/// File-extension sets shared by the attachment viewer + its header, used to
/// pick the preview widget and the type icon.
const kImageExts = {'png', 'jpg', 'jpeg', 'gif', 'webp', 'bmp', 'heic'};
const kVideoExts = {'mp4', 'mov', 'm4v', 'webm'};

/// Images a comment draws in place. ZenTao answers only these as an image;
/// any other kind opens in the viewer, which takes a plain download.
const kInlineImageExts = {'png', 'jpg', 'jpeg', 'gif'};

/// [file]'s lowercase extension, read off its name when the provider gave
/// none; '' when it has neither.
String attachmentExt(TicketAttachment file) {
  final ext = file.extension;
  if (ext != null) return ext.toLowerCase();
  final dot = file.title.lastIndexOf('.');
  return dot < 0 ? '' : file.title.substring(dot + 1).toLowerCase();
}
