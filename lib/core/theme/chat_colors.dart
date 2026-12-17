import 'package:flutter/material.dart';

import 'app_palette.dart';
import 'contrast.dart';

/// Colour roles of the chat section, on top of the app-wide [AppColors].
///
/// The chat draws its messages on a lighter (dark themes: the same) canvas
/// than the rest of the app and leans on a few accent shades: a quiet
/// selected fill with a darker accent ink on it, and one solid fill for what
/// has to stand out (send, unread counts). They derive from the accent, so a
/// chosen one carries through. Read them with `context.chatColors`.
@immutable
class ChatColors extends ThemeExtension<ChatColors> {
  const ChatColors({
    required this.canvas,
    required this.inset,
    required this.incoming,
    required this.own,
    required this.tile,
    required this.segment,
    required this.ink,
    required this.fill,
    required this.onFill,
    required this.selected,
    required this.reaction,
    required this.searchHit,
    required this.searchHitOther,
    required this.onSearchHit,
  });

  /// [accent] is the effective one: the palette's, or the user's own.
  factory ChatColors.of(AppPalette p, {required Color accent}) {
    final dark = p.brightness == Brightness.dark;
    final canvas = dark ? p.bg : p.card;
    Color over(double alpha, Color base) =>
        Color.alphaBlend(accent.withValues(alpha: alpha), base);
    final own = dark ? over(0.28, p.card) : over(0.16, p.card);
    final selected = over(dark ? 0.22 : 0.13, p.panel);
    final reaction = over(dark ? 0.18 : 0.10, canvas);
    final incoming = dark ? p.card : p.panel2;
    // Darker than the accent on light surfaces, lighter on dark ones; nudged
    // further for a chosen accent (a pastel) that would still not read.
    var ink = dark
        ? Color.lerp(p.onScrim, accent, 0.52)!
        : Color.lerp(p.scrim, accent, 0.72)!;
    for (final surface in [own, selected, incoming, reaction, canvas]) {
      ink = readableOn(ink, surface, towards: p.tx);
    }
    final fill = Color.lerp(p.scrim, accent, dark ? 0.80 : 0.88)!;
    return ChatColors(
      canvas: canvas,
      inset: switch (p.variant) {
        AppThemeVariant.light => p.panel2,
        AppThemeVariant.dark => const Color(0xFF272727),
        AppThemeVariant.midnight => const Color(0xFF1F2532),
      },
      incoming: incoming,
      own: own,
      tile: dark ? p.panel : p.card,
      segment: switch (p.variant) {
        AppThemeVariant.light => p.card,
        AppThemeVariant.dark => const Color(0xFF3F3F3F),
        AppThemeVariant.midnight => const Color(0xFF364055),
      },
      ink: ink,
      fill: fill,
      onFill: contrastRatio(p.onScrim, fill) >= 4.5 ? p.onScrim : p.onColorInk,
      selected: selected,
      reaction: reaction,
      searchHit: const Color(0xFFF5C83C),
      searchHitOther: const Color(0x61F5C83C),
      onSearchHit: const Color(0xFF1C1C1C),
    );
  }

  /// Behind the messages when no wallpaper is picked.
  final Color canvas;

  /// Inputs and quotes set into a panel or the composer.
  final Color inset;

  /// Others' bubbles and the user's own.
  final Color incoming;
  final Color own;

  /// Cards that stand on the canvas: tickets, files, the composer box.
  final Color tile;

  /// The picked segment of a segmented switch.
  final Color segment;

  /// Accent-coloured text and icons, readable on every chat surface.
  final Color ink;

  /// Solid accent for send, unread counts and file badges, and ink on it.
  final Color fill;
  final Color onFill;

  /// A picked row, tab or toggle (under [ink]).
  final Color selected;

  /// A reaction the user took part in.
  final Color reaction;

  /// Words a search in the chat found: the match stepped to, the others, and
  /// the ink on the first.
  final Color searchHit;
  final Color searchHitOther;
  final Color onSearchHit;

  @override
  ChatColors copyWith({Color? canvas}) => ChatColors(
    canvas: canvas ?? this.canvas,
    inset: inset,
    incoming: incoming,
    own: own,
    tile: tile,
    segment: segment,
    ink: ink,
    fill: fill,
    onFill: onFill,
    selected: selected,
    reaction: reaction,
    searchHit: searchHit,
    searchHitOther: searchHitOther,
    onSearchHit: onSearchHit,
  );

  @override
  ChatColors lerp(covariant ChatColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t) ?? a;
    return ChatColors(
      canvas: mix(canvas, other.canvas),
      inset: mix(inset, other.inset),
      incoming: mix(incoming, other.incoming),
      own: mix(own, other.own),
      tile: mix(tile, other.tile),
      segment: mix(segment, other.segment),
      ink: mix(ink, other.ink),
      fill: mix(fill, other.fill),
      onFill: mix(onFill, other.onFill),
      selected: mix(selected, other.selected),
      reaction: mix(reaction, other.reaction),
      searchHit: mix(searchHit, other.searchHit),
      searchHitOther: mix(searchHitOther, other.searchHitOther),
      onSearchHit: mix(onSearchHit, other.onSearchHit),
    );
  }
}

/// Convenience accessor: `context.chatColors`.
extension ChatColorsContext on BuildContext {
  ChatColors get chatColors => Theme.of(this).extension<ChatColors>()!;
}
