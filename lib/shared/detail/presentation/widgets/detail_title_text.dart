import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/value_objects/translation_state.dart';
import '../../../../features/translation/presentation/translation_providers.dart';
import '../detail_providers.dart';

/// Builds [builder] with a ticket's title as its page shows it: translated
/// while the page shows the translation and one is there, else as written.
class DetailTitleText extends ConsumerWidget {
  const DetailTitleText({
    super.key,
    required this.ticket,
    required this.builder,
  });

  final Ticket ticket;
  final Widget Function(BuildContext context, String title) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(detailTabProvider(ticket.id)) == DetailTab.translation) {
      final status = ref.watch(translationStatusProvider(ticket.id));
      final title = status.record?.translatedTitle.trim() ?? '';
      final shown =
          status.state == TranslationState.done ||
          status.state == TranslationState.outdated;
      if (shown && title.isNotEmpty) return builder(context, title);
    }
    return builder(context, ticket.title);
  }
}
