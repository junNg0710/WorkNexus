import 'package:flutter/material.dart';

import 'fonts.dart';

/// Named **typography** tokens exposed to the widget tree via [ThemeExtension].
///
/// Styles are **color-agnostic** — apply a color role at the call site, e.g.
/// `context.typography.secondary.copyWith(color: context.colors.textSecondary)`.
/// Sans styles omit `fontFamily` so they inherit [ThemeData.fontFamily] (the
/// user-selected UI font); mono styles pin [kMonoFont]. Read it with the
/// `context.typography` getter.
///
/// Weights are tuned for the bundled Be Vietnam Pro, whose real 500–700 faces
/// read heavier than most UI fonts: 400 for content, 500 for emphasis
/// (`*Strong`, `subtitle`), 600 for titles and small uppercase labels; 700 is
/// left to Markdown bold.
///
/// Nothing a person reads is set below 11px (`captionSm`, `monoSm`); 10.5px is
/// reserved for uppercase labels, counts and one-letter badges.
///
/// The ramp is identical across theme variants, so [lerp]/[copyWith] are no-ops.
@immutable
class AppTypography extends ThemeExtension<AppTypography> {
  const AppTypography();

  // ---- Titles ----
  TextStyle get displayLg =>
      const TextStyle(fontSize: 28, fontWeight: FontWeight.w600);
  TextStyle get display =>
      const TextStyle(fontSize: 22, fontWeight: FontWeight.w600);
  TextStyle get titleLg =>
      const TextStyle(fontSize: 19, fontWeight: FontWeight.w600);

  /// The open ticket's title: the largest text on the detail panel, so it is
  /// what the eye lands on first.
  TextStyle get detailTitle =>
      const TextStyle(fontSize: 19, fontWeight: FontWeight.w600, height: 1.3);
  TextStyle get title =>
      const TextStyle(fontSize: 16, fontWeight: FontWeight.w600);
  TextStyle get titleSm =>
      const TextStyle(fontSize: 15, fontWeight: FontWeight.w600);
  TextStyle get cardTitle => const TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.1,
    height: 1.36,
  );

  /// A 2.0 filter chip's label (a person, a status, a severity).
  TextStyle get filterChip => const TextStyle(fontSize: 12.5);

  /// A 2.0 page's title, like the product a bug page shows.
  TextStyle get pageTitle =>
      const TextStyle(fontSize: 18, fontWeight: FontWeight.w600);

  /// A 2.0 chip's label, like a card's severity.
  TextStyle get chip =>
      const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600);

  /// A 2.0 board column's name.
  TextStyle get columnTitle =>
      const TextStyle(fontSize: 13, fontWeight: FontWeight.w600);

  /// A 2.0 board card's title.
  TextStyle get boardCardTitle => const TextStyle(
    fontSize: 13.5,
    fontWeight: FontWeight.w500,
    height: 1.45,
  );

  /// A 2.0 list's column heading, its rows' titles and cells, and the name
  /// on a group band.
  TextStyle get listHeader =>
      const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500);
  TextStyle get listTitle =>
      const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, height: 1.4);
  TextStyle get listCell => const TextStyle(fontSize: 13.5);
  TextStyle get listBand =>
      const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600);
  TextStyle get subtitle =>
      const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500);

  // ---- Body ----
  TextStyle get body => const TextStyle(fontSize: 13);
  TextStyle get bodyStrong =>
      const TextStyle(fontSize: 13, fontWeight: FontWeight.w500);
  TextStyle get secondary => const TextStyle(fontSize: 12.5);
  TextStyle get secondaryStrong =>
      const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500);
  TextStyle get paragraph => const TextStyle(fontSize: 12.5, height: 1.5);

  /// Long-form reading text, such as a ticket's description: a step above the
  /// UI text around it so the content reads before the chrome.
  TextStyle get prose => const TextStyle(fontSize: 14, height: 1.6);
  TextStyle get paragraphSm => const TextStyle(fontSize: 12, height: 1.5);
  TextStyle get bodySm => const TextStyle(fontSize: 12);
  TextStyle get bodySmStrong =>
      const TextStyle(fontSize: 12, fontWeight: FontWeight.w500);
  TextStyle get meta => const TextStyle(fontSize: 11.5);
  TextStyle get caption => const TextStyle(fontSize: 11);
  TextStyle get captionStrong =>
      const TextStyle(fontSize: 11, fontWeight: FontWeight.w500);
  TextStyle get captionSm => const TextStyle(fontSize: 11);

  // ---- Labels (typically uppercased at the call site) ----
  TextStyle get label => const TextStyle(
    fontSize: 10.5,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.6,
  );
  TextStyle get labelWide => const TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.5,
  );
  TextStyle get labelLoose => const TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    letterSpacing: 1.1,
  );

  // ---- Mono (code and what is copied as code: refs, hashes, branches, paths) ----
  // Not for words: names, statuses and dates are set in the UI font.
  TextStyle get mono => const TextStyle(fontSize: 11, fontFamily: kMonoFont);
  TextStyle get monoSm => const TextStyle(fontSize: 11, fontFamily: kMonoFont);
  TextStyle get monoXs =>
      const TextStyle(fontSize: 10.5, fontFamily: kMonoFont);

  // ---- Counts ----
  /// A number beside a label (unread, assigned, items in a column), its digits
  /// of one width so it does not shift as it changes.
  TextStyle get count => const TextStyle(
    fontSize: 10.5,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  // ---- Badges (tight line height) ----
  TextStyle get badge =>
      const TextStyle(fontSize: 11, fontWeight: FontWeight.w500, height: 1);
  TextStyle get badgeLg =>
      const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, height: 1);

  /// A badge in a prominent spot (the detail header), sized to sit beside a
  /// ticket ref instead of inside a dense card.
  TextStyle get badgeXl =>
      const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, height: 1);
  TextStyle get badgeSm =>
      const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, height: 1);

  @override
  AppTypography copyWith() => const AppTypography();

  @override
  AppTypography lerp(covariant AppTypography? other, double t) => other ?? this;
}

/// Convenience accessor: `context.typography`.
extension AppTypographyContext on BuildContext {
  AppTypography get typography => Theme.of(this).extension<AppTypography>()!;
}
