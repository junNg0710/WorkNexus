import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/widgets/hover_surface.dart';
import '../providers/chat_providers.dart';
import 'chat_labels.dart';
import 'chat_links.dart';
import 'link_preview_page.dart';
import 'link_preview_video.dart';
import 'preview_frame.dart';

/// The web page a message links, under it: its site, then its title,
/// description and picture; a YouTube video is shown by its picture. How tall
/// it is follows from the address alone, so the list does not jump when the
/// preview arrives (or turns out empty).
class LinkPreviewCard extends ConsumerWidget {
  const LinkPreviewCard({super.key, required this.url});

  final String url;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(chatLinkPreviewProvider(url));
    final preview = state.asData?.value;
    final loading = state.isLoading;
    final uri = Uri.tryParse(url);
    final video = uri != null && isYouTubeVideo(uri);
    return HoverSurface(
      onTap: () => openChatLink(ref, url),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          PreviewHeader(
            icon: video ? LucideIcons.play300 : LucideIcons.link300,
            name:
                preview?.siteName ?? (video ? kYouTubeName : chatLinkSite(url)),
          ),
          if (video)
            LinkPreviewVideo(url: url, preview: preview, loading: loading)
          else
            LinkPreviewPage(url: url, preview: preview, loading: loading),
        ],
      ),
    );
  }
}
