import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/core/theme/chat_preview_colors.dart';
import 'package:work_nexus/features/chat/domain/entities/link_preview.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_providers.dart';
import 'package:work_nexus/features/chat/presentation/widgets/link_preview_card.dart';
import 'package:work_nexus/features/chat/presentation/widgets/link_preview_lines.dart';
import 'package:work_nexus/features/chat/presentation/widgets/preview_frame.dart';
import 'package:work_nexus/l10n/app_localizations.dart';

const _width = 420.0;

void main() {
  Future<void> pump(
    WidgetTester tester,
    String url, {
    AsyncValue<LinkPreview?> page = const AsyncData(null),
  }) async {
    // A fresh scope each time: one kept would keep its first answer.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chatLinkPreviewProvider.overrideWith(
            (ref, url) => switch (page) {
              AsyncData(:final value) => value,
              _ => Completer<LinkPreview?>().future,
            },
          ),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          theme: buildAppTheme(
            variant: AppThemeVariant.dark,
            surface: SurfaceStyle.outline,
            density: AppDensity.comfortable,
          ),
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: _width,
                child: PreviewFrame(
                  last: true,
                  child: LinkPreviewCard(url: url),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  double height(WidgetTester tester) =>
      tester.getSize(find.byType(PreviewFrame)).height;

  testWidgets('a page has no band over it, unlike a ticket', (tester) async {
    for (final url in ['https://example.com/a', 'https://youtu.be/sample']) {
      await pump(tester, url);
      expect(find.byType(PreviewHeader), findsNothing, reason: url);
    }
  });

  testWidgets('a picture leads at the width of the card, then the site with '
      'its letter, the title and the description', (tester) async {
    await pump(
      tester,
      'https://www.docs.example.com/guide/start',
      page: const AsyncData(
        LinkPreview(
          url: 'https://www.docs.example.com/guide/start',
          siteName: 'Sample Docs',
          title: 'Getting started with the sample app',
          description: 'What changes when you raise the target version',
          imageUrl: 'https://docs.example.com/share.png',
        ),
      ),
    );
    final picture = tester.getRect(find.byType(CachedNetworkImage));
    final frame = tester.getRect(find.byType(PreviewFrame));
    expect(picture.top, moreOrLessEquals(frame.top, epsilon: 1));
    expect(picture.width, moreOrLessEquals(_width, epsilon: 2));
    expect(
      picture.width / picture.height,
      moreOrLessEquals(1.91, epsilon: 0.01),
    );
    // Decoded no wider than the card is drawn.
    final image = tester.widget<CachedNetworkImage>(
      find.byType(CachedNetworkImage),
    );
    expect(image.memCacheWidth, lessThanOrEqualTo(_width * 3));
    expect(image.fit, BoxFit.cover);

    final host = find.text('docs.example.com');
    final title = find.text('Getting started with the sample app');
    final about = find.text('What changes when you raise the target version');
    for (final text in [host, title, about]) {
      expect(text, findsOneWidget);
    }
    expect(find.text('S'), findsOneWidget, reason: "the site's letter");
    expect(tester.getTopLeft(host).dy, greaterThan(picture.bottom));
    expect(
      tester.getTopLeft(title).dy,
      greaterThan(tester.getTopLeft(host).dy),
    );
    expect(
      tester.getTopLeft(about).dy,
      greaterThan(tester.getTopLeft(title).dy),
    );
    expect(tester.widget<Text>(title).maxLines, 2);
    expect(tester.widget<Text>(about).maxLines, 2);
    expect(find.byIcon(LucideIcons.globe300), findsNothing);
  });

  testWidgets("a site's letter keeps its colour from card to card", (
    tester,
  ) async {
    Color tile() =>
        (tester
                    .widget<Container>(
                      find
                          .ancestor(
                            of: find.text('S'),
                            matching: find.byType(Container),
                          )
                          .first,
                    )
                    .decoration!
                as BoxDecoration)
            .color!;
    const page = LinkPreview(
      url: 'https://example.com/a',
      siteName: 'Sample',
      title: 'One',
      imageUrl: 'https://example.com/a.png',
    );
    await pump(tester, page.url, page: const AsyncData(page));
    final first = tile();
    await pump(
      tester,
      'https://example.com/b',
      page: AsyncData(
        page.copyWith(url: 'https://example.com/b', title: 'Two'),
      ),
    );
    expect(tile(), first);
  });

  testWidgets('without a picture: a globe tile beside the words', (
    tester,
  ) async {
    await pump(
      tester,
      'https://wiki.example.com/team/notes',
      page: const AsyncData(
        LinkPreview(
          url: 'https://wiki.example.com/team/notes',
          title: 'Team notes',
        ),
      ),
    );
    final globe = find.byIcon(LucideIcons.globe300);
    expect(globe, findsOneWidget);
    expect(find.byType(CachedNetworkImage), findsNothing);
    expect(
      tester.getCenter(globe).dx,
      lessThan(tester.getTopLeft(find.text('Team notes')).dx),
    );
    expect(find.text('wiki.example.com'), findsOneWidget);
  });

  testWidgets('a page without a title is named by its path, never by its '
      'whole address again', (tester) async {
    const url = 'https://wiki.example.com/mobile/release-4-8';
    for (final page in <AsyncValue<LinkPreview?>>[
      const AsyncData(null),
      const AsyncData(LinkPreview(url: url, title: url)),
    ]) {
      await pump(tester, url, page: page);
      expect(find.text('mobile/release-4-8'), findsOneWidget);
      expect(find.text('wiki.example.com'), findsOneWidget);
      expect(find.textContaining('https://'), findsNothing);
    }
    await pump(tester, 'https://www.example.com/');
    expect(find.text('example.com'), findsNWidgets(2));
  });

  testWidgets('while it is read, the compact outline holds its place', (
    tester,
  ) async {
    const url = 'https://wiki.example.com/team/notes';
    await pump(tester, url, page: const AsyncLoading());
    final loading = height(tester);
    expect(find.byType(LinkPreviewSkeleton), findsOneWidget);
    await pump(tester, url);
    expect(height(tester), loading);
    await pump(
      tester,
      url,
      page: const AsyncData(LinkPreview(url: url, title: 'Team notes')),
    );
    expect(height(tester), loading);
  });

  testWidgets('a YouTube video: 16:9 with play, then YouTube, the title and '
      'the channel; as tall while it loads', (tester) async {
    const url = 'https://youtu.be/sample-01';
    await pump(tester, url, page: const AsyncLoading());
    final loading = height(tester);
    await pump(
      tester,
      url,
      page: const AsyncData(
        LinkPreview(
          url: url,
          siteName: 'YouTube',
          title: 'Opening the app faster',
          description: 'Sample Channel',
          imageUrl: 'https://img.example.com/v.jpg',
        ),
      ),
    );
    final picture = tester.getRect(find.byType(CachedNetworkImage));
    expect(picture.width / picture.height, moreOrLessEquals(16 / 9));
    expect(find.text('youtube.com'), findsOneWidget);
    expect(find.text('Opening the app faster'), findsOneWidget);
    expect(find.text('Sample Channel'), findsOneWidget);
    final red = find.byWidgetPredicate(
      (w) =>
          w is Container &&
          (w.decoration as BoxDecoration?)?.color == kYouTubeRed,
    );
    expect(red, findsOneWidget);
    expect(
      find.descendant(of: red, matching: find.byIcon(LucideIcons.play300)),
      findsOneWidget,
    );
    // Within a pixel: a line is as tall as its font says.
    expect(height(tester), moreOrLessEquals(loading, epsilon: 1));
  });

  testWidgets('fits with very large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.4;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final (url, page) in <(String, AsyncValue<LinkPreview?>)>[
      ('https://example.com/a', const AsyncLoading()),
      (
        'https://example.com/a',
        const AsyncData(
          LinkPreview(url: 'u', title: 'A page', description: 'About it'),
        ),
      ),
      ('https://youtu.be/sample-01', const AsyncLoading()),
    ]) {
      await pump(tester, url, page: page);
      expect(tester.takeException(), isNull);
    }
  });
}
