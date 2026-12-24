import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/entities/ci_job.dart';
import 'package:work_nexus/core/domain/entities/ci_upload.dart';
import 'package:work_nexus/core/domain/value_objects/ci_job_state.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/core/widgets/qr_code_view.dart';
import 'package:work_nexus/features/chat/presentation/widgets/ci_install_panel.dart';
import 'package:work_nexus/l10n/app_localizations.dart';

const _link = (
  host: 'ci.example.com',
  origin: 'https://ci.example.com',
  id: 'j-472',
);
const _firebase = 'https://appdistribution.example.com/i/android';
const _apk = 'https://ci.example.com/j-472/sample-1.0.0.apk';

/// Android built and uploaded to Firebase; iOS built, not uploaded.
const _job = CiJob(
  id: 'j-472',
  state: CiJobState.succeeded,
  files: {'sample-1.0.0.apk': 2097152, 'sample-1.0.0.ipa': 1048576},
  uploads: [
    CiUpload(
      file: 'sample-1.0.0.apk',
      platform: 'android',
      installUrl: _firebase,
    ),
  ],
);

void main() {
  Future<void> pump(
    WidgetTester tester, {
    bool shown = true,
    String? lanOrigin,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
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
            body: Center(
              child: shown
                  ? CiInstallPanel(link: _link, job: _job, lanOrigin: lanOrigin)
                  : const SizedBox(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  QrCodeView code(WidgetTester tester) =>
      tester.widget<QrCodeView>(find.byType(QrCodeView));

  /// The code, its file, where it leads and the line under it, which a
  /// screen reader hears for the code.
  void expectShows(
    WidgetTester tester, {
    required String data,
    required String file,
    required String from,
    required String hint,
  }) {
    expect(code(tester).data, data);
    expect(find.text(file), findsOneWidget);
    expect(find.text(from), findsOneWidget);
    expect(find.text(hint), findsOneWidget);
    expect(code(tester).semanticLabel, hint);
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pump();
  }

  testWidgets('the platform and source toggles change the code, the file, '
      'where it comes from and how to scan it', (tester) async {
    await pump(tester);
    expectShows(
      tester,
      data: _firebase,
      file: 'sample-1.0.0.apk',
      from: 'From Firebase App Distribution',
      hint:
          'Scan with an Android phone to install from Firebase. It works on '
          'any network, for testers signed in to Firebase.',
    );
    expect(find.text('2.0 MB'), findsOneWidget);

    await tap(tester, 'Local');
    expectShows(
      tester,
      data: _apk,
      file: 'sample-1.0.0.apk',
      from: 'From ci.example.com on this network',
      hint:
          'Scan with an Android phone on the same network to download the '
          'APK straight from the CI server.',
    );

    await tap(tester, 'iOS');
    expect(code(tester).data, startsWith('itms-services://'));
    expectShows(
      tester,
      data: code(tester).data,
      file: 'sample-1.0.0.ipa',
      from: 'From ci.example.com on this network',
      hint:
          'Scan with an iPhone on the same network to install straight from '
          'the CI server. The phone must trust its certificate.',
    );
    expect(find.text('1.0 MB'), findsOneWidget);
  });

  testWidgets('Firebase is off for a build not uploaded there: Local, as a '
      'screen reader hears it too', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);
    await tap(tester, 'iOS');
    expect(code(tester).data, startsWith('itms-services://'));
    expect(
      tester.getSemantics(find.text('Firebase')),
      isSemantics(isButton: true, isEnabled: false, isSelected: false),
    );
    expect(
      tester.getSemantics(find.text('Local')),
      isSemantics(isButton: true, isEnabled: true, isSelected: true),
    );
    await tap(tester, 'Firebase');
    expect(code(tester).data, startsWith('itms-services://'));
    semantics.dispose();
  });

  testWidgets('opened again, Install shows what was picked last', (
    tester,
  ) async {
    await pump(tester);
    await tap(tester, 'Local');
    await pump(tester, shown: false);
    await pump(tester);
    expect(code(tester).data, _apk);
    // Back on a platform with both, the source picked stays.
    await tap(tester, 'iOS');
    await tap(tester, 'Android');
    expect(code(tester).data, _apk);
  });

  testWidgets('Copy link copies the link the code shows', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await pump(tester);
    await tap(tester, 'Copy link');
    expect(copied, _firebase);
    await tap(tester, 'Local');
    await tap(tester, 'Copy link');
    expect(copied, _apk);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets("on the server's network address, the Android code still says "
      'the CI host set up', (tester) async {
    await pump(tester, lanOrigin: 'http://10.0.0.5:8080');
    await tap(tester, 'Local');
    expect(code(tester).data, 'http://10.0.0.5:8080/j-472/sample-1.0.0.apk');
    expect(find.text('From ci.example.com on this network'), findsOneWidget);
  });
}
