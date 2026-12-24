import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:work_nexus/core/di/locator.dart';
import 'package:work_nexus/core/di/providers.dart';
import 'package:work_nexus/core/domain/adapters/ticket_detail_service.dart';
import 'package:work_nexus/core/domain/adapters/zentao_ticket_editor.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/entities/zentao_ticket_form.dart';
import 'package:work_nexus/core/domain/value_objects/comment_receipt.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/error/failure.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/core/util/dropped_files.dart';
import 'package:work_nexus/core/widgets/file_drop_target.dart';
import 'package:work_nexus/core/widgets/rich_text_editor.dart';
import 'package:work_nexus/l10n/app_localizations.dart';
import 'package:work_nexus/shared/detail/presentation/widgets/comment_composer.dart';

class _MockEditor extends Mock implements ZenTaoTicketEditor {}

class _MockDetail extends Mock implements TicketDetailService {}

Ticket _ticket(ProviderType type, {String? kind}) => Ticket(
  id: 'x:1',
  accountId: 'x',
  projectId: 'x:P',
  providerType: type,
  externalKey: '1',
  externalType: kind,
  title: 't',
  body: 'b',
  priority: Priority.medium,
  status: UnifiedStatus.todo,
  providerStatus: 'open',
  sourceHash: 'h',
);

void main() {
  late _MockEditor editor;
  late _MockDetail detail;
  final open = ValueNotifier(true);

  setUpAll(() {
    registerFallbackValue(_ticket(ProviderType.zentao));
    registerFallbackValue(const <DraftFile>[]);
    registerFallbackValue(Uint8List(0));
  });

  setUp(() {
    editor = _MockEditor();
    detail = _MockDetail();
    getIt.registerSingleton<TicketDetailService>(detail);
  });

  tearDown(getIt.reset);

  Future<void> pump(
    WidgetTester tester,
    ProviderType type, {
    String? kind,
  }) async {
    open.value = true;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [zenTaoTicketEditorProvider.overrideWithValue(editor)],
        child: MaterialApp(
          theme: buildAppTheme(
            variant: AppThemeVariant.dark,
            surface: SurfaceStyle.outline,
            density: AppDensity.comfortable,
          ),
          localizationsDelegates: const [
            ...AppL10n.localizationsDelegates,
            FlutterQuillLocalizations.delegate,
          ],
          supportedLocales: AppL10n.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: ValueListenableBuilder(
                valueListenable: open,
                builder: (_, shown, _) => shown
                    ? CommentComposer(ticket: _ticket(type, kind: kind))
                    : const SizedBox(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a ZenTao comment is written in the rich editor (images)', (
    tester,
  ) async {
    await pump(tester, ProviderType.zentao);
    expect(find.byType(RichTextEditor), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('a GitHub comment stays a plain Markdown field', (tester) async {
    await pump(tester, ProviderType.github);
    expect(find.byType(RichTextEditor), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('files can be attached to a ZenTao bug or task, not to a story '
      'or elsewhere', (tester) async {
    for (final (type, kind, takes) in [
      (ProviderType.zentao, 'Bug', true),
      (ProviderType.zentao, 'Task', true),
      (ProviderType.zentao, 'Story', false),
      (ProviderType.github, null, false),
    ]) {
      await pump(tester, type, kind: kind);
      expect(
        find.text('Add files'),
        takes ? findsOneWidget : findsNothing,
        reason: '$type $kind',
      );
      if (type != ProviderType.zentao) continue;
      expect(
        tester.widget<RichTextEditor>(find.byType(RichTextEditor)).onDropFiles,
        takes ? isNotNull : isNull,
        reason: '$kind',
      );
    }
  });

  group('with a file', () {
    final clip = (name: 'clip.mp4', bytes: Uint8List.fromList([1]));
    final log = (name: 'run.log', bytes: Uint8List.fromList([2]));

    QuillController quill(WidgetTester tester) => tester
        .widget<RichTextEditor>(find.byType(RichTextEditor))
        .controller
        .quill;

    Future<void> drop(WidgetTester tester, List<DroppedFile> files) async {
      tester.widget<RichTextEditor>(find.byType(RichTextEditor)).onDropFiles!(
        files,
      );
      await tester.pump();
    }

    Future<Completer<Result<CommentReceipt>>> send(WidgetTester tester) async {
      final reply = Completer<Result<CommentReceipt>>();
      when(
        () => editor.postCommentWithFiles(any(), any(), any()),
      ).thenAnswer((_) => reply.future);
      await tester.tap(find.text('Comment'));
      await tester.pump();
      return reply;
    }

    Future<void> answer(
      WidgetTester tester,
      Completer<Result<CommentReceipt>> reply,
      Result<CommentReceipt> result,
    ) async {
      reply.complete(result);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    testWidgets('it is sent with the text, which cannot change meanwhile', (
      tester,
    ) async {
      await pump(tester, ProviderType.zentao, kind: 'Bug');
      quill(tester).document.insert(0, 'see the clip');
      await drop(tester, [clip, log]);
      expect(find.text('clip.mp4'), findsOneWidget);
      await tester.tap(find.byTooltip('Remove').last);
      await tester.pump();
      expect(find.text('run.log'), findsNothing);

      final reply = await send(tester);
      expect(find.text('Sending files…'), findsOneWidget);
      expect(quill(tester).readOnly, isTrue);
      expect(
        tester.widget<FileDropTarget>(find.byType(FileDropTarget)).enabled,
        isFalse,
      );
      // One whose reading only ends now was not part of it.
      await drop(tester, [log]);

      await answer(
        tester,
        reply,
        const Ok((outcome: CommentOutcome.posted, leftOut: [])),
      );
      expect(find.text('clip.mp4'), findsNothing);
      expect(find.text('run.log'), findsOneWidget);
      expect(find.text('Sending files…'), findsNothing);
      expect(quill(tester).document.toPlainText().trim(), isEmpty);
      expect(quill(tester).readOnly, isFalse);
      final sent = verify(
        () => editor.postCommentWithFiles(any(), captureAny(), captureAny()),
      ).captured;
      expect(sent.first, contains('see the clip'));
      expect((sent.last as List<DraftFile>).single.name, 'clip.mp4');
      verifyNever(() => detail.postComment(any(), any()));
    });

    testWidgets('a long name fits beside the button in a narrow panel', (
      tester,
    ) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(360, 700);
      addTearDown(tester.view.reset);
      await pump(tester, ProviderType.zentao, kind: 'Bug');
      await drop(tester, [
        (
          name: 'Screen Recording 2026-12-17 at 10.30.45 on the test phone.mov',
          bytes: clip.bytes,
        ),
      ]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('what became of it is told though the ticket was closed', (
      tester,
    ) async {
      await pump(tester, ProviderType.zentao, kind: 'Bug');
      await drop(tester, [clip]);
      final reply = await send(tester);
      open.value = false;
      await tester.pump();
      expect(find.byType(CommentComposer), findsNothing);
      await answer(tester, reply, const Err(NetworkFailure('offline')));
      expect(find.text("Couldn't post comment"), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('no comment goes while an image is still on its way into it', (
      tester,
    ) async {
      final url = Completer<Result<String>>();
      when(
        () => editor.uploadImage(any(), any(), any(), any()),
      ).thenAnswer((_) => url.future);
      await pump(tester, ProviderType.zentao, kind: 'Bug');
      await drop(tester, [clip]);
      final upload = tester
          .widget<RichTextEditor>(find.byType(RichTextEditor))
          .onUploadImage!(Uint8List(1), 'a.png');
      await tester.pump();
      await tester.tap(find.text('Comment'));
      await tester.pump();
      verifyNever(() => editor.postCommentWithFiles(any(), any(), any()));
      url.complete(const Ok('https://z.example.com/file-read-1.png'));
      await upload;
      await tester.pump();
      await send(tester);
      verify(() => editor.postCommentWithFiles(any(), any(), any())).called(1);
    });

    testWidgets('it can go without any text', (tester) async {
      await pump(tester, ProviderType.zentao, kind: 'Task');
      await drop(tester, [clip]);
      final reply = await send(tester);
      await answer(
        tester,
        reply,
        const Ok((outcome: CommentOutcome.posted, leftOut: [])),
      );
      verify(() => editor.postCommentWithFiles(any(), '', any())).called(1);
    });

    testWidgets('a file ZenTao left out stays, without the text already '
        'posted', (tester) async {
      await pump(tester, ProviderType.zentao, kind: 'Bug');
      quill(tester).document.insert(0, 'see');
      await drop(tester, [clip, log]);
      final reply = await send(tester);
      final files =
          verify(
                () => editor.postCommentWithFiles(any(), any(), captureAny()),
              ).captured.single
              as List<DraftFile>;
      await answer(
        tester,
        reply,
        Ok((outcome: CommentOutcome.posted, leftOut: [files.first])),
      );
      expect(find.textContaining('left out clip.mp4'), findsOneWidget);
      expect(find.text('clip.mp4'), findsOneWidget);
      expect(find.text('run.log'), findsNothing);
      expect(quill(tester).document.toPlainText().trim(), isEmpty);
    });

    testWidgets('what was not posted is all kept', (tester) async {
      for (final (result, told) in <(Result<CommentReceipt>, String)>[
        (
          const Ok((outcome: CommentOutcome.notPosted, leftOut: [])),
          'take the comment',
        ),
        (
          const Ok((outcome: CommentOutcome.unknown, leftOut: [])),
          'Check ZenTao',
        ),
        (const Err(NetworkFailure('offline')), "Couldn't post comment"),
      ]) {
        await pump(tester, ProviderType.zentao, kind: 'Bug');
        quill(tester).document.insert(0, 'see');
        await drop(tester, [clip]);
        final reply = await send(tester);
        await answer(tester, reply, result);
        expect(find.textContaining(told), findsOneWidget);
        expect(find.text('clip.mp4'), findsOneWidget);
        expect(quill(tester).document.toPlainText(), contains('see'));
        expect(quill(tester).readOnly, isFalse);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  testWidgets('a comment without files goes the way it did', (tester) async {
    when(
      () => detail.postComment(any(), any()),
    ).thenAnswer((_) async => const Ok(null));
    await pump(tester, ProviderType.zentao, kind: 'Bug');
    tester
        .widget<RichTextEditor>(find.byType(RichTextEditor))
        .controller
        .quill
        .document
        .insert(0, 'plain');
    await tester.tap(find.text('Comment'));
    await tester.pumpAndSettle();
    verify(
      () => detail.postComment(any(), any(that: contains('plain'))),
    ).called(1);
    verifyNever(() => editor.postCommentWithFiles(any(), any(), any()));
  });
}
