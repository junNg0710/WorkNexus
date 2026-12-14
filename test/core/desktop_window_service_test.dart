import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:window_manager/window_manager.dart';
import 'package:work_nexus/core/platform/desktop_window_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Windows uses a hidden title bar and WorkNexus window title', () {
    final options = DesktopWindowService.windowOptionsFor(isWindows: true);

    expect(options.title, 'WorkNexus');
    expect(options.titleBarStyle, TitleBarStyle.hidden);
    expect(options.windowButtonVisibility, isFalse);
  });

  test('macOS keeps the custom hidden title bar', () {
    final options = DesktopWindowService.windowOptionsFor(isWindows: false);

    expect(options.title, 'WorkNexus');
    expect(options.titleBarStyle, TitleBarStyle.hidden);
    expect(options.windowButtonVisibility, isTrue);
  });

  group('initialize on a window already on screen', () {
    const channel = MethodChannel('window_manager');
    late List<MethodCall> calls;

    setUp(() {
      calls = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            return call.method == 'isVisible' ? true : null;
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    // Regression: window_manager's Windows side keeps the native title bar
    // until told to hide it, so a window shown before Dart started kept it.
    test('still hides the native title bar', () async {
      await const DesktopWindowService().initialize();

      final style = calls.singleWhere((c) => c.method == 'setTitleBarStyle');
      expect(
        (style.arguments as Map)['titleBarStyle'],
        TitleBarStyle.hidden.name,
      );
      expect(calls.map((c) => c.method), contains('setMinimumSize'));
    });

    test('leaves its size and place alone', () async {
      await const DesktopWindowService().initialize();

      final methods = calls.map((c) => c.method);
      for (final method in [
        'waitUntilReadyToShow',
        'setSize',
        'setAlignment',
        'unmaximize',
        'maximize',
        'show',
      ]) {
        expect(methods, isNot(contains(method)), reason: method);
      }
    });
  });
}
