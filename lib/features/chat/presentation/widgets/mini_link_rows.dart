import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/domain/entities/ci_job_leg.dart';
import '../../../../core/domain/value_objects/ci_job_link.dart';
import '../../../../core/domain/value_objects/ci_job_state.dart';
import '../../../../core/platform/open_external.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/tools/ci_jobs.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/usecases/name_linked_page.dart';
import '../../domain/value_objects/web_links.dart';
import '../providers/chat_providers.dart';
import 'chat_links.dart';
import 'chat_video_tile_parts.dart';
import 'ci_job_labels.dart';
import 'link_preview_lines.dart';
import 'mini_preview_row.dart';
import 'preview_ink.dart';

/// A CI build a message links, in a short preview: the build, its branch
/// (the job's name in the tooltip) and state; then each platform's build
/// and who started it, when. A link the CI server set up does not know is a
/// page.
class MiniCiRow extends ConsumerWidget {
  const MiniCiRow({super.key, required this.url});

  final String url;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jobs = ref.watch(ciJobsProvider);
    final link = parseCiJobLink(url);
    if (jobs == null || link == null) return MiniPageRow(url: url);
    final (:known, :job) = ref.watch(jobs.preview(url));
    if (!known) return MiniPageRow(url: url);
    final l = AppL10n.of(context);
    final build = ciBuildName(l, job);
    final action = job?.action.trim() ?? '';
    final branch = job?.branch?.trim() ?? '';
    final title = branch.isNotEmpty ? branch : action;
    final at = job?.createdAt ?? job?.startedAt;
    return MiniPreviewRow(
      lead: Icon(
        LucideIcons.package300,
        size: context.sizes.miniPreviewIcon,
        color: context.colors.ci,
      ),
      reference: build,
      title: title,
      tooltip: action.isNotEmpty ? action : build,
      status: job == null ? null : ciStateName(l, job.state),
      statusColor: job == null ? null : ciStateColor(context, job.state),
      facts: [
        for (final leg in job?.legs ?? const <CiJobLeg>[])
          miniFact(
            l.ciLeg(ciPlatformName(l, leg.platform), switch (leg.state) {
              CiJobState.succeeded =>
                ciDuration(l, leg.startedAt, leg.finishedAt) ??
                    ciStateName(l, leg.state).toLowerCase(),
              _ => ciStateName(l, leg.state).toLowerCase(),
            }),
            color: ciStateColor(context, leg.state),
            weight: FontWeight.w500,
          ),
        if (job?.startedBy case final who?)
          miniFact(
            at == null ? who : l.ciByAgo(who, ciAgo(l, at)),
            shrinks: true,
          ),
      ],
      keepFacts: true,
      onTap: () => openLinkExternally(ciJobWebUrl(link)),
    );
  }
}

/// A web page or a YouTube video a message links, in a short preview. A
/// page with a picture has it small beside its title, then its site and
/// description; one without has the site's letter and name before its
/// title, then the description. A video has its picture with play on it,
/// its title, then YouTube and the channel.
class MiniPageRow extends ConsumerWidget {
  const MiniPageRow({super.key, required this.url});

  final String url;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(chatLinkPreviewProvider(url));
    final preview = state.asData?.value;
    final z = context.sizes;
    final uri = Uri.tryParse(url);
    final description = preview?.description?.trim() ?? '';
    final image = preview?.imageUrl;
    void open() => openChatLink(ref, url);
    if (uri != null && isYouTubeVideo(uri)) {
      final title = preview?.title?.trim() ?? '';
      final name = title.isEmpty ? kYouTubeName : title;
      return MiniPreviewRow(
        thumb: _Thumb(image: image, width: z.miniPreviewVideo, play: true),
        title: name,
        tooltip: name,
        strongTitle: true,
        facts: [
          miniFact(kYouTubeHost),
          if (description.isNotEmpty) miniFact(description, shrinks: true),
        ],
        keepFacts: true,
        onTap: open,
      );
    }
    final (:host, :title) = const NameLinkedPage()(url, title: preview?.title);
    if (image != null) {
      return MiniPreviewRow(
        thumb: _Thumb(image: image, width: z.miniPreviewThumb),
        title: title,
        tooltip: title,
        strongTitle: true,
        facts: [
          miniFact(host),
          if (description.isNotEmpty) miniFact(description, shrinks: true),
        ],
        onTap: open,
      );
    }
    return MiniPreviewRow(
      lead: LinkSiteTile(site: host, size: z.miniPreviewLead),
      reference: host,
      title: title,
      tooltip: title,
      facts: [if (description.isNotEmpty) miniFact(description, shrinks: true)],
      // Whether it says more is known once it is read.
      keepFacts: state.isLoading,
      onTap: open,
    );
  }
}

/// A page's or video's picture beside its row, play on a video's.
class _Thumb extends StatelessWidget {
  const _Thumb({required this.image, required this.width, this.play = false});

  final String? image;
  final double width;
  final bool play;

  @override
  Widget build(BuildContext context) {
    final z = context.sizes;
    final image = this.image;
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(context.radii.sm),
        child: SizedBox(
          width: width,
          height: z.miniPreviewThumbTall,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: PreviewInk.of(context).line),
              if (image != null)
                CachedNetworkImage(
                  imageUrl: image,
                  fit: BoxFit.cover,
                  // Drawn this small, so decoded no bigger.
                  memCacheWidth:
                      (width * MediaQuery.devicePixelRatioOf(context)).ceil(),
                  errorWidget: (_, _, _) => const SizedBox.shrink(),
                ),
              if (play)
                Center(
                  child: ChatVideoDisc(
                    size: z.miniPreviewPlay,
                    child: Icon(
                      LucideIcons.play300,
                      size: z.iconXs,
                      color: context.colors.onScrim,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
