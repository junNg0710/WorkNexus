import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/value_objects/translation_state.dart';
import '../../../../core/settings/app_settings.dart';
import '../../../../core/theme/app_borders.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/opencode_not_linked_dialog.dart';
import '../../../../core/widgets/translation_language_control.dart';
import '../../../../features/translation/presentation/translation_providers.dart';

import '../../../../l10n/app_localizations.dart';

/// Sticky footer under the translation tab — the Translate / Retry action.
/// [inCard] draws it as the foot of a card whose header already holds the
/// language: no ground of its own and no language picker.
class TranslationFooter extends ConsumerWidget {
  const TranslationFooter({
    super.key,
    required this.ticketId,
    this.inCard = false,
  });
  final String ticketId;
  final bool inCard;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l = AppL10n.of(context);
    final state = ref.watch(translationStatusProvider(ticketId)).state;
    final loading = state == TranslationState.loading;
    final targetLang = ref.watch(
      appSettingsProvider.select((s) => s.translationLang),
    );

    final backend =
        ref.watch(translationBackendNameProvider) ?? l.translationApiCustom;

    final (AppButtonVariant variant, String label) = switch (state) {
      TranslationState.loading => (
        AppButtonVariant.filled,
        l.translating(backend),
      ),
      TranslationState.error => (AppButtonVariant.error, l.retry),
      TranslationState.none => (AppButtonVariant.filled, l.translate(backend)),
      _ => (AppButtonVariant.filledNeutral, l.retranslate(backend)),
    };

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: context.spacing.xl2,
        vertical: context.spacing.xl,
      ),
      decoration: inCard
          ? null
          : BoxDecoration(
              color: c.surface,
              border: Border(top: context.hairlineSide),
            ),
      child: Row(
        children: [
          AppButton(
            style: variant.style(context),
            isLoading: loading,
            onPressed: loading
                ? null
                : () => translateTicket(context, ref, ticketId),
            child: Text(label),
          ),
          // A run can outlast the user's patience (a queued model, a wedged
          // CLI), so give them a way out instead of only the hard timeout.
          if (loading) ...[
            SizedBox(width: context.spacing.md),
            AppButton.textNeutral(
              onPressed: () => ref
                  .read(translationControllerProvider.notifier)
                  .cancel(ticketId),
              child: Text(l.cancel),
            ),
          ],
          SizedBox(width: context.spacing.lg),
          Expanded(
            child: Text(
              l.machineTranslationNote,
              style: context.typography.captionSm.copyWith(
                color: c.textTertiary,
                height: 1.4,
              ),
            ),
          ),
          if (!inCard) ...[
            SizedBox(width: context.spacing.lg),
            TranslationLanguageControl(
              value: targetLang,
              tooltip: l.translationLanguage,
              onChanged: ref
                  .read(appSettingsProvider.notifier)
                  .setTranslationLang,
            ),
          ],
        ],
      ),
    );
  }
}

/// Runs a translation with the backend in use, first making sure it can run
/// (an API key, or a linked OpenCode).
Future<void> translateTicket(
  BuildContext context,
  WidgetRef ref,
  String ticketId,
) async {
  if (!await ensureOpenCodeLinked(context, ref)) return;
  await ref
      .read(translationControllerProvider.notifier)
      .translate(ticketId, force: true);
}
