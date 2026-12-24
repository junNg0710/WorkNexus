import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/entities/ci_job.dart';
import 'package:work_nexus/core/domain/entities/ci_job_leg.dart';
import 'package:work_nexus/core/domain/entities/ci_upload.dart';
import 'package:work_nexus/core/domain/value_objects/ci_job_state.dart';
import 'package:work_nexus/core/error/failure.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/core/platform/link_router.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/core/tools/ci_jobs.dart';
import 'package:work_nexus/core/widgets/qr_code_view.dart';
import 'package:work_nexus/features/chat/domain/entities/link_preview.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_providers.dart';
import 'package:work_nexus/features/chat/presentation/widgets/ci_job_card.dart';
import 'package:work_nexus/features/chat/presentation/widgets/link_preview_card.dart';
import 'package:work_nexus/features/chat/presentation/widgets/preview_frame.dart';
import 'package:work_nexus/l10n/app_localizations.dart';

const _url = 'https://ci.example.com/#/jobs/j-472/artifacts';

/// Answers with [preview] and records what is asked of it.
class _Jobs implements CiJobs {
  CiJobPreview answer = (known: true, job: null);
  Result<void> result = const Ok(null);
  final runs = <CiJobCommand>[];

  late final _preview = Provider.family<CiJobPreview, String>(
    (ref, url) => answer,
  );

  /// The set-up server's address, which a link may not repeat.
  String server = 'https://ci.example.com';
  late final _origin = Provider.family<String?, String>((ref, url) => server);

  @override
  ProviderListenable<CiJobPreview> preview(String url) => _preview(url);

  @override
  ProviderListenable<String?> lanOrigin(String url) => Provider((ref) => null);

  @override
  ProviderListenable<String?> origin(String url) => _origin(url);

  @override
  Future<Result<void>> run(String url, CiJobCommand command) async {
    runs.add(command);
    return result;
  }
}

CiJob _job(CiJobState state, {String? failure}) => CiJob(
  id: 'j-472',
  number: 472,
  action: 'Build the app',
  state: state,
  branch: 'feat/sample-branch',
  environment: 'test',
  startedBy: 'Sample Person',
  createdAt: DateTime.now().subtract(const Duration(hours: 3)),
  failure: failure,
  lastLine: 'Archiving',
  legs: [
    CiJobLeg(
      platform: 'android',
      state: CiJobState.succeeded,
      machine: 'Builder-1',
      startedAt: DateTime(2026, 12, 18, 1),
      finishedAt: DateTime(2026, 12, 18, 1, 14),
    ),
    CiJobLeg(
      platform: 'ios',
      state: state,
      machine: 'Builder-2',
      startedAt: DateTime(2026, 12, 18, 1),
      finishedAt: state.active ? null : DateTime(2026, 12, 18, 1, 18),
    ),
  ],
  uploads: [
    const CiUpload(
      file: 'sample-1.0.0-1.apk',
      platform: 'android',
      installUrl: 'https://appdistribution.example.com/i/android',
    ),
    if (state == CiJobState.succeeded)
      const CiUpload(
        file: 'sample-1.0.0-1.ipa',
        platform: 'ios',
        installUrl: 'https://appdistribution.example.com/i/ios',
      ),
  ],
);

void main() {
  late _Jobs jobs;

  setUp(() => jobs = _Jobs());

  Future<void> pump(
    WidgetTester tester,
    CiJobPreview preview, {
    String url = _url,
  }) async {
    jobs.answer = preview;
    tester.view.physicalSize = const Size(900, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // A fresh scope each time: one kept would keep its first answer.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ciJobsProvider.overrideWithValue(jobs),
          chatLinkPreviewProvider.overrideWith(
            (ref, url) async => const LinkPreview(url: _url, title: 'A page'),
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
              alignment: Alignment.bottomLeft,
              child: SizedBox(
                width: 420,
                child: PreviewFrame(last: true, child: CiJobCard(url: url)),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> openMore(WidgetTester tester) async {
    await tester.tap(find.byTooltip('More for Build #472'));
    await tester.pumpAndSettle();
  }

  testWidgets('a finished build: its legs, uploads and Install', (
    tester,
  ) async {
    await pump(tester, (known: true, job: _job(CiJobState.succeeded)));
    for (final text in [
      'Build #472',
      'Succeeded',
      'Build the app',
      'feat/sample-branch',
      'Android',
      'iOS',
      'Builder-1',
      '14 min',
      'sample-1.0.0-1.apk, on Firebase',
      'Started by Sample Person, 3h ago',
      'Install',
    ]) {
      expect(find.textContaining(text), findsWidgets, reason: text);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('Install shows a real code for each platform', (tester) async {
    await pump(tester, (known: true, job: _job(CiJobState.succeeded)));
    await tester.tap(find.text('Install'));
    await tester.pumpAndSettle();
    final code = tester.widget<QrCodeView>(find.byType(QrCodeView));
    expect(code.data, 'https://appdistribution.example.com/i/android');
    expect(find.text('From Firebase App Distribution'), findsOneWidget);
    expect(find.text('Copy link'), findsOneWidget);
    await tester.tap(find.text('iOS').last);
    await tester.pumpAndSettle();
    expect(
      tester.widget<QrCodeView>(find.byType(QrCodeView)).data,
      'https://appdistribution.example.com/i/ios',
    );
  });

  testWidgets('a finished build\'s menu', (tester) async {
    await pump(tester, (known: true, job: _job(CiJobState.succeeded)));
    await openMore(tester);
    for (final item in [
      'Download sample-1.0.0-1.apk',
      'Download sample-1.0.0-1.ipa',
      'Copy install link',
      'Open in CI',
      'Run again',
    ]) {
      expect(find.text(item), findsOneWidget, reason: item);
    }
  });

  testWidgets('Run again asks first; only a yes reaches the server', (
    tester,
  ) async {
    await pump(tester, (known: true, job: _job(CiJobState.succeeded)));
    await openMore(tester);
    await tester.tap(find.text('Run again'));
    await tester.pumpAndSettle();
    expect(find.text('Run Build #472 again?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(jobs.runs, isEmpty);

    await openMore(tester);
    await tester.tap(find.text('Run again'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Run again').last);
    await tester.pumpAndSettle();
    expect(jobs.runs, [CiJobCommand.retry]);
    expect(find.text('Started again'), findsOneWidget);
  });

  testWidgets('a running build: View log, and cancel after asking', (
    tester,
  ) async {
    await pump(tester, (known: true, job: _job(CiJobState.running)));
    expect(find.text('Running'), findsWidgets);
    expect(find.text('View log'), findsOneWidget);
    expect(find.text('Archiving'), findsOneWidget);
    await openMore(tester);
    expect(find.text('Open in CI'), findsOneWidget);
    expect(find.text('Copy link'), findsOneWidget);
    await tester.tap(find.text('Cancel build'));
    await tester.pumpAndSettle();
    expect(find.text('Cancel Build #472?'), findsOneWidget);
    await tester.tap(find.text('Cancel build').last);
    await tester.pumpAndSettle();
    expect(jobs.runs, [CiJobCommand.cancel]);
  });

  testWidgets('a failed command says why', (tester) async {
    jobs.result = const Err(AuthFailure('No API key'));
    await pump(tester, (known: true, job: _job(CiJobState.queued)));
    expect(find.text('Run now'), findsOneWidget);
    await tester.tap(find.text('Run now'));
    await tester.pumpAndSettle();
    expect(find.text('Run Build #472 now?'), findsOneWidget);
    await tester.tap(find.text('Run now').last);
    await tester.pumpAndSettle();
    expect(jobs.runs, [CiJobCommand.promote]);
    expect(find.textContaining('No API key'), findsOneWidget);
  });

  testWidgets('a failed build: why, View log, and Retry first', (tester) async {
    await pump(tester, (
      known: true,
      job: _job(CiJobState.failed, failure: 'Signing failed'),
    ));
    expect(find.text('Failed'), findsWidgets);
    expect(find.text('Signing failed'), findsOneWidget);
    expect(find.text('View log'), findsOneWidget);
    await openMore(tester);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('while read, the card keeps its room; unknown is a page', (
    tester,
  ) async {
    await pump(tester, (known: true, job: null));
    expect(find.text('Build'), findsOneWidget);
    expect(find.byType(LinkPreviewCard), findsNothing);
    await pump(tester, (known: false, job: null));
    expect(find.byType(LinkPreviewCard), findsOneWidget);
  });

  testWidgets("a build's files come from the set-up server's own address, "
      'though the link names another port', (tester) async {
    final opened = <String>[];
    final catcher = _Opened(opened);
    linkRouter.register(LinkStage.app, catcher);
    addTearDown(() => linkRouter.unregister(LinkStage.app, catcher));
    final job = _job(CiJobState.succeeded).copyWith(
      files: {'sample-1.0.0-1.apk': 2048, 'sample-1.0.0-1-unsigned.ipa': 1},
    );
    await pump(tester, (
      known: true,
      job: job,
    ), url: 'http://ci.example.com:8080/#/jobs/j-472');
    await tester.tap(find.text('Install'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Local'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<QrCodeView>(find.byType(QrCodeView)).data,
      'https://ci.example.com/j-472/sample-1.0.0-1.apk',
    );
    await tester.tapAt(Offset.zero);
    await tester.pumpAndSettle();

    // Every app built has a Download, the unsigned one too: straight from
    // the server when it lists the file, else its artifacts page.
    await openMore(tester);
    await tester.tap(find.text('Download sample-1.0.0-1-unsigned.ipa'));
    await tester.pumpAndSettle();
    await openMore(tester);
    await tester.tap(find.text('Download sample-1.0.0-1.ipa'));
    await tester.pumpAndSettle();
    expect(opened, [
      'https://ci.example.com/j-472/sample-1.0.0-1-unsigned.ipa',
      'https://ci.example.com/#/jobs/j-472/artifacts',
    ]);
  });
}

/// Takes every link opened, so none reaches the browser.
class _Opened implements LinkHandler {
  _Opened(this.urls);

  final List<String> urls;

  @override
  bool handle(String url) {
    urls.add(url);
    return true;
  }
}
