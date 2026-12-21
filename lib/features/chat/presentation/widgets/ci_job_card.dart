import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/domain/value_objects/ci_job_link.dart';
import '../../../../core/platform/open_external.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/tools/ci_jobs.dart';
import '../../../../core/widgets/hover_surface.dart';
import '../../../../l10n/app_localizations.dart';
import 'ci_job_footer.dart';
import 'ci_job_labels.dart';
import 'ci_job_legs.dart';
import 'link_preview_card.dart';
import 'preview_frame.dart';
import 'preview_ink.dart';

/// Under a message, a link to a CI job: which build it is and where it
/// stands, each platform's leg, who started it, and what to do next. A link
/// to a server no CI server in Settings is set up for, or one whose job
/// cannot be read, is an ordinary page.
class CiJobCard extends ConsumerWidget {
  const CiJobCard({super.key, required this.url});

  final String url;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jobs = ref.watch(ciJobsProvider);
    final link = parseCiJobLink(url);
    if (jobs == null || link == null) return LinkPreviewCard(url: url);
    final (:known, :job) = ref.watch(jobs.preview(url));
    if (!known) return LinkPreviewCard(url: url);
    // What the card does with the build (its files, its pages) goes to the
    // server set up for it, at its own address, whatever the link says.
    final served = (
      host: link.host,
      origin: ref.watch(jobs.origin(url)) ?? link.origin,
      id: link.id,
    );
    final l = AppL10n.of(context);
    final s = context.spacing;
    final ink = PreviewInk.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        HoverSurface(
          // The build's page: in the CI/CD mini app when one is set up for
          // its site, else the browser.
          onTap: () => openLinkExternally(ciJobWebUrl(link)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              PreviewHeader(
                icon: LucideIcons.package300,
                tint: context.colors.ci,
                name: ciBuildName(l, job),
                meta: l.ciKind,
                trailing: job == null
                    ? null
                    : Text(
                        ciStateName(l, job.state),
                        style: context.typography.bodySm.copyWith(
                          color: ciStateColor(context, job.state),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
              if (job != null && job.action.isNotEmpty)
                Padding(
                  padding: EdgeInsets.fromLTRB(s.xl, s.md, s.xl, s.lg),
                  child: Text(
                    job.action,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.typography.cardTitle.copyWith(
                      color: ink.text,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                )
              else if (job != null)
                SizedBox(height: s.lg),
            ],
          ),
        ),
        if (job == null)
          // Being read for the first time: the room a build takes.
          SizedBox(height: context.sizes.ciJobLoading)
        else
          Padding(
            padding: EdgeInsets.fromLTRB(s.xl, 0, s.xl, s.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              spacing: s.lg,
              children: [
                if (job.branch != null || job.environment != null)
                  CiBranchRow(job: job),
                if (job.legs.isNotEmpty) CiJobLegs(job: job),
                CiJobFooter(url: url, link: served, job: job),
              ],
            ),
          ),
      ],
    );
  }
}
