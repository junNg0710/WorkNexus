import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/value_objects/translation_state.dart';
import '../../../../core/settings/app_settings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/util/translation_languages.dart';
import '../../../../core/widgets/badges.dart';
import '../../../../features/translation/presentation/translation_providers.dart';
import '../../../../l10n/app_localizations.dart';
import 'detail_body_text.dart';

/// The translated side of a ticket's body, in each state a translation goes
/// through: none yet, running, done, outdated (the original changed since),
/// failed. [empty] is shown when the translation has no text.
class DetailTranslatedBody extends ConsumerWidget {
  const DetailTranslatedBody({
    super.key,
    required this.ticket,
    required this.empty,
  });

  final Ticket ticket;
  final String empty;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l = AppL10n.of(context);
    final s = context.spacing;
    final status = ref.watch(translationStatusProvider(ticket.id));
    final record = status.record;
    final failure = ref.watch(
      translationControllerProvider.select((m) => m[ticket.id]?.error),
    );
    final lang = translationLanguageFor(
      ref.watch(appSettingsProvider.select((s) => s.translationLang)),
    );
    final backend =
        ref.watch(translationBackendNameProvider) ?? l.translationApiCustom;
    final body = record == null
        ? null
        : DetailBodyText(
            ticket: ticket,
            markdown: record.translatedBody,
            empty: empty,
          );
    return switch (status.state) {
      TranslationState.none => _NotYet(
        title: l.notTranslated,
        text: l.runAiToTranslate(backend, lang.nativeName),
      ),
      TranslationState.loading => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: s.md,
        children: [
          const SkeletonBox(width: 200, height: 14),
          for (var i = 0; i < 2; i++)
            const SkeletonBox(width: double.infinity, height: 11),
          const SkeletonBox(width: 260, height: 11),
        ],
      ),
      TranslationState.error => _Note(
        hue: c.error,
        text: failure == null
            ? l.translationFailed
            : l.translationFailedWithReason(failure),
      ),
      TranslationState.outdated => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: s.xl,
        children: [
          _Note(hue: c.warning, text: l.translationOutdatedBanner),
          ?body,
        ],
      ),
      TranslationState.done => body ?? const SizedBox.shrink(),
    };
  }
}

/// No translation yet: what it would be and who would make it.
class _NotYet extends StatelessWidget {
  const _NotYet({required this.title, required this.text});

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.typography;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: context.spacing.lg),
      child: Column(
        spacing: context.spacing.xs,
        children: [
          Text(
            title,
            style: t.bodyStrong.copyWith(
              color: c.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            text,
            textAlign: TextAlign.center,
            style: t.body.copyWith(color: c.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// A tinted note over the body: why the translation is old or failed.
class _Note extends StatelessWidget {
  const _Note({required this.hue, required this.text});

  final Color hue;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: context.spacing.xl,
        vertical: context.spacing.md,
      ),
      decoration: BoxDecoration(
        color: c.mixT(hue, 0.11),
        borderRadius: BorderRadius.circular(context.radii.md),
        border: Border.all(color: c.mixT(hue, 0.4)),
      ),
      child: Text(
        text,
        style: context.typography.body.copyWith(color: c.textPrimary),
      ),
    );
  }
}
