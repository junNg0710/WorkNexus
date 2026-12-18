import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/platform/open_external.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/hover_surface.dart';
import '../../../../l10n/app_localizations.dart';

/// The repository a merge or pull request belongs to, in its detail's top bar:
/// "group / project › !42". The path opens the project in the browser.
class RepositoryBreadcrumb extends StatelessWidget {
  const RepositoryBreadcrumb({
    super.key,
    required this.path,
    required this.reference,
    this.projectUrl,
  });

  /// `group/sub/project` or `owner/repo`.
  final String path;

  /// The request's own reference: `!42` on GitLab, `#42` on GitHub.
  final String reference;

  /// The project's web page; without it the path is plain text.
  final String? projectUrl;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = context.typography.secondary.copyWith(color: c.textSecondary);
    final projectUrl = this.projectUrl;
    final label = path.split('/').map((s) => s.trim()).join(' / ');
    final plain = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    return Row(
      children: [
        Icon(
          LucideIcons.folderGit2300,
          size: context.spacing.xl2,
          color: c.textTertiary,
        ),
        SizedBox(width: context.spacing.sm),
        Flexible(
          child: projectUrl == null
              ? plain
              : Tooltip(
                  message: AppL10n.of(context).mrOpenProject,
                  child: HoverRegion(
                    builder: (context, hovered, _) => HoverSurface(
                      onTap: () => openLinkExternally(projectUrl),
                      tintOnHover: false,
                      borderRadius: BorderRadius.circular(context.radii.xs),
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: style.copyWith(
                          decoration: hovered
                              ? TextDecoration.underline
                              : TextDecoration.none,
                          decorationColor: c.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: context.spacing.sm),
          child: Icon(
            LucideIcons.chevronRight300,
            size: context.spacing.xl,
            color: c.textTertiary,
          ),
        ),
        Text(reference, style: style),
      ],
    );
  }
}
