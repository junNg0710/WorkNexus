import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../l10n/app_localizations.dart';
import '../domain/entities/provider_entity.dart';
import '../domain/entities/zentao_ticket_form.dart';
import '../theme/app_spacing.dart';
import 'app_button.dart';
import 'editor_chip.dart';

/// The files on the bug or task — those already there ([files], removable) and
/// those to add when it is saved ([newFiles]).
class AttachmentsInput extends StatefulWidget {
  const AttachmentsInput({
    super.key,
    required this.files,
    required this.newFiles,
    required this.onFilesChanged,
    required this.onNewFilesChanged,
  });

  final List<TicketAttachment> files;
  final List<DraftFile> newFiles;
  final ValueChanged<List<TicketAttachment>> onFilesChanged;
  final ValueChanged<List<DraftFile>> onNewFilesChanged;

  @override
  State<AttachmentsInput> createState() => _AttachmentsInputState();
}

class _AttachmentsInputState extends State<AttachmentsInput> {
  Future<void> _add() async {
    final picked = [
      for (final f in await openFiles())
        DraftFile(name: f.name, bytes: await f.readAsBytes()),
    ];
    if (picked.isEmpty || !mounted) return;
    // Added to the files there are by now: a large one takes a while to read.
    widget.onNewFilesChanged([...widget.newFiles, ...picked]);
  }

  @override
  Widget build(BuildContext context) {
    final AttachmentsInput(
      :files,
      :newFiles,
      :onFilesChanged,
      :onNewFilesChanged,
    ) = widget;
    final s = context.spacing;
    return Wrap(
      spacing: s.sm,
      runSpacing: s.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final f in files)
          EditorChip(
            icon: LucideIcons.paperclip300,
            label: f.title,
            maxWidth: s.xl6 * 7,
            onRemove: () => onFilesChanged([
              for (final x in files)
                if (x != f) x,
            ]),
          ),
        for (final f in newFiles)
          EditorChip(
            icon: LucideIcons.upload300,
            label: f.name,
            maxWidth: s.xl6 * 7,
            onRemove: () => onNewFilesChanged([
              for (final x in newFiles)
                if (x != f) x,
            ]),
          ),
        AppButton.text(
          size: AppButtonSize.small,
          icon: LucideIcons.plus300,
          onPressed: _add,
          child: Text(AppL10n.of(context).addFiles),
        ),
      ],
    );
  }
}
