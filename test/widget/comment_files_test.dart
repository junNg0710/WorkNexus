import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/entities/comment.dart';
import 'package:work_nexus/core/domain/entities/provider_entity.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/core/widgets/inline_image.dart';
import 'package:work_nexus/core/widgets/rich_body_text.dart';
import 'package:work_nexus/l10n/app_localizations.dart';
import 'package:work_nexus/shared/detail/presentation/detail_providers.dart';
import 'package:work_nexus/shared/detail/presentation/widgets/attachment_video_frame.dart';
import 'package:work_nexus/shared/detail/presentation/widgets/comment_tile.dart';

/// A 1×1 PNG.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
  'WjR9awAAAABJRU5ErkJggg==',
);

void main() {
  const ticket = Ticket(
    id: 'zt:bug:1',
    accountId: 'zt',
    projectId: 'zt:P',
    providerType: ProviderType.zentao,
    externalKey: '1',
    title: 't',
    body: 'b',
    priority: Priority.medium,
    status: UnifiedStatus.todo,
    providerStatus: 'active',
    sourceHash: 'h',
  );
  const image = TicketAttachment(
    id: '9',
    title: 'receive.png',
    url: 'https://zt/file-read-9.png',
    extension: 'png',
  );
  const video = TicketAttachment(
    id: '10',
    title: 'rec.mp4',
    url: 'https://zt/file-download-10.json',
    extension: 'mp4',
  );
  const log = TicketAttachment(
    id: '11',
    title: 'log.txt',
    url: 'https://zt/file-download-11.json',
    extension: 'txt',
  );

  Future<({List<String> loaded, List<TicketAttachment> opened})> pump(
    WidgetTester tester, {
    String body = 'Design (left) vs app (right)',
    List<TicketAttachment> files = const [],
  }) async {
    final loaded = <String>[];
    final opened = <TicketAttachment>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          attachmentThumbnailProvider.overrideWith((ref, key) async => null),
        ],
        child: MaterialApp(
          theme: buildAppTheme(
            variant: AppThemeVariant.dark,
            surface: SurfaceStyle.outline,
            density: AppDensity.comfortable,
          ),
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: CommentTile(
                Comment(
                  id: 'c1',
                  ticketId: ticket.id,
                  authorName: 'Nam',
                  body: body,
                  createdAt: DateTime(2026, 12, 14, 12, 1),
                  attachments: files,
                ),
                html: true,
                ticket: ticket,
                imageLoader: (url) async {
                  loaded.add(url);
                  return _png;
                },
                onOpenFile: opened.add,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    return (loaded: loaded, opened: opened);
  }

  testWidgets('an attached image is drawn under the text', (tester) async {
    final (:loaded, opened: _) = await pump(tester, files: const [image]);

    expect(loaded, [image.url]);
    expect(
      tester.getTopLeft(find.byType(InlineImage)).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(find.byType(RichBodyText)).dy),
    );
  });

  testWidgets('a video draws as a frame and other files as a chip; both open', (
    tester,
  ) async {
    final (loaded: _, :opened) = await pump(tester, files: const [video, log]);

    expect(find.byType(InlineImage), findsNothing);
    await tester.tap(find.byType(AttachmentVideoFrame));
    await tester.tap(find.text('log.txt'));

    expect(opened, [video, log]);
  });

  testWidgets('files alone show without an empty text placeholder', (
    tester,
  ) async {
    await pump(tester, body: '', files: const [image]);

    expect(find.byType(RichBodyText), findsNothing);
    expect(find.byType(InlineImage), findsOneWidget);
  });
}
