import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../core/util/dropped_files.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../l10n/app_localizations.dart';
import '../providers/chat_providers.dart';
import '../providers/chat_staged_files_provider.dart';
import 'chat_labels.dart';

/// Files waiting in the composer, over its input: thumbnails, each
/// removable, and what Enter and Esc do with them. Nothing while none wait.
class ChatStagedFiles extends ConsumerWidget {
  const ChatStagedFiles({
    super.key,
    required this.thread,
    required this.onRemoved,
  });

  final ChatThreadKey thread;

  /// After a file is taken out (by its button, which took the focus).
  final VoidCallback onRemoved;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final staged = chatStagedFilesProvider(thread);
    final files = ref.watch(staged);
    if (files.isEmpty) return const SizedBox.shrink();
    final s = context.spacing;
    void remove(int i) {
      ref.read(staged.notifier).state = [...files]..removeAt(i);
      onRemoved();
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(s.lg, s.lg, s.lg, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        spacing: s.sm,
        children: [
          Wrap(
            spacing: s.md,
            runSpacing: s.md,
            children: [
              for (final (i, file) in files.indexed)
                _StagedFile(file: file, onRemove: () => remove(i)),
            ],
          ),
          Text(
            AppL10n.of(context).chatStagedFilesHint,
            style: context.typography.meta.copyWith(
              color: context.colors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

/// One waiting file: an image's thumbnail, else its type glyph and name,
/// with a remove button in the corner.
class _StagedFile extends StatelessWidget {
  const _StagedFile({required this.file, required this.onRemove});

  final DroppedFile file;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    final side = context.sizes.chatAttachmentThumb;
    final decode = (side * MediaQuery.devicePixelRatioOf(context)).round();
    final image = isImageAttachment(file.name);
    return Tooltip(
      message: file.name,
      child: SizedBox.square(
        dimension: side,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(context.radii.md),
              child: ColoredBox(
                color: context.chatColors.inset,
                child: image
                    ? Image.memory(
                        file.bytes,
                        fit: BoxFit.cover,
                        cacheWidth: decode,
                        errorBuilder: (_, _, _) =>
                            Icon(LucideIcons.image300, color: c.textSecondary),
                      )
                    : Padding(
                        padding: EdgeInsets.all(s.xs),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          spacing: s.xs,
                          children: [
                            Icon(
                              isVideoName(file.name)
                                  ? LucideIcons.film300
                                  : LucideIcons.file300,
                              color: c.textSecondary,
                              size: context.sizes.iconLg,
                            ),
                            Text(
                              file.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.typography.meta.copyWith(
                                color: c.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ),
            Positioned(
              top: s.xs,
              right: s.xs,
              // On a scrim chip so it reads over any thumbnail.
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: c.scrim.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(context.radii.sm),
                ),
                child: AppIconButton(
                  icon: LucideIcons.x300,
                  tooltip: AppL10n.of(context).chatRemoveAttachment,
                  size: AppIconButtonSize.small,
                  color: c.onScrim,
                  onPressed: onRemove,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
