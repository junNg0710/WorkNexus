import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/settings/app_settings.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/util/translation_languages.dart';
import '../../../../core/widgets/app_context_menu.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../core/widgets/app_segmented_tabs.dart';
import '../../../../l10n/app_localizations.dart';
import '../detail_providers.dart';
import 'detail_body_text.dart';
import 'detail_section_card.dart';
import 'detail_translated_body.dart';
import 'translation_footer.dart';

/// A ticket's body as a card headed [title], switching between the original
/// and its translation (the language picked beside the switch); [empty]
/// stands in for a body with no text.
class DetailBodyCard extends ConsumerWidget {
  const DetailBodyCard({
    super.key,
    required this.ticket,
    required this.title,
    required this.empty,
  });

  final Ticket ticket;
  final String title;
  final String empty;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final tab = ref.watch(detailTabProvider(ticket.id));
    final translated = tab == DetailTab.translation;
    final lang = translationLanguageFor(
      ref.watch(appSettingsProvider.select((s) => s.translationLang)),
    );
    void show(DetailTab tab) =>
        ref.read(detailTabProvider(ticket.id).notifier).set(tab);
    return DetailSectionCard(
      title: title,
      trailing: [
        AppSegmentedTabs(
          tabs: [
            AppSegmentedTab(
              label: l.original,
              active: !translated,
              onTap: () => show(DetailTab.original),
            ),
            AppSegmentedTab(
              label: lang.nativeName,
              active: translated,
              onTap: () => show(DetailTab.translation),
            ),
          ],
        ),
        const _LanguageButton(),
      ],
      blocks: [
        Padding(
          padding: DetailSectionCard.inset(context),
          child: translated
              ? DetailTranslatedBody(ticket: ticket, empty: empty)
              : DetailBodyText(ticket: ticket, empty: empty),
        ),
        if (translated) TranslationFooter(ticketId: ticket.id, inCard: true),
      ],
    );
  }
}

/// The language a ticket is translated into, picked from a small menu.
class _LanguageButton extends ConsumerWidget {
  const _LanguageButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final code = ref.watch(
      appSettingsProvider.select((s) => s.translationLang),
    );
    return AppIconButton(
      icon: LucideIcons.chevronDown300,
      tooltip: l.translationLanguage,
      onPressed: () async {
        final box = context.findRenderObject() as RenderBox?;
        final at =
            box?.localToGlobal(
              Offset(0, box.size.height + context.spacing.xs),
            ) ??
            Offset.zero;
        final picked = await showAppContextMenu(
          context,
          at: at,
          entries: [
            for (final lang in kTranslationLanguages)
              AppMenuEntry(
                label: '${lang.flag}  ${lang.nativeName}',
                checked: lang.code == code,
              ),
          ],
        );
        if (picked == null || !context.mounted) return;
        ref
            .read(appSettingsProvider.notifier)
            .setTranslationLang(kTranslationLanguages[picked].code);
      },
    );
  }
}
