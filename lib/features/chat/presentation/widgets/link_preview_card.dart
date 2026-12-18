import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/hover_surface.dart';
import '../../domain/value_objects/web_links.dart';
import '../providers/chat_providers.dart';
import 'chat_links.dart';
import 'link_preview_page.dart';
import 'link_preview_video.dart';

/// The web page a message links, under it: a page is not a ticket, so no
/// band of a kind's colour over it. A page leads with its picture, or has a
/// globe tile beside its words; a YouTube video shows its picture with play
/// over it.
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
      child: video
          ? LinkPreviewVideo(url: url, preview: preview, loading: loading)
          : LinkPreviewPage(url: url, preview: preview, loading: loading),
    );
  }
}
