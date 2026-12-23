// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The perf drive: pump the bars screen and scroll its body for 10 s while the
// binding records frame timings. Every run reports the glass value the app
// itself probed (so the run's arm is read off the app, never off what the
// launcher set) and the live window size, beside the frame summary.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:cloudy_xui_example/bars.dart';
// The glass core is internal until a chrome surface exports it.
// ignore: implementation_imports
import 'package:cloudy_xui/src/glass.dart';
// ignore: implementation_imports
import 'package:cloudy_xui/src/native_bar.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // benchmarkLive: pumps become plain delays and the binding redraws every
  // vsync, idle included, so the summary counts the idle tail after each
  // fling.
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.benchmarkLive;

  testWidgets('bars screen scrolled for 10 seconds', (
    WidgetTester tester,
  ) async {
    runApp(const BarsApp(dark: true, plate: 'stripes'));
    await tester.pumpAndSettle();
    // The glass and window reads below need the probe's reply and the
    // macOS resize, neither of which the test can await.
    await Future<void>.delayed(const Duration(seconds: 2));

    final finder = find.byType(ListView);
    expect(finder, findsOneWidget);

    binding.reportData ??= <String, dynamic>{};
    final glass = CloudyGlassSupport.instance.value;
    binding.reportData!['glass'] = glass;
    // On iOS 26+ the bars stay Apple's under Reduce Transparency, so
    // `glass` alone cannot tell that arm from Flutter's tonal bars.
    binding.reportData!['glass_available'] =
        CloudyGlassSupport.instance.available;
    binding.reportData!['native_bars'] = cloudyNativeApple();
    final view = binding.platformDispatcher.implicitView!;
    binding.reportData!['window'] = <String, dynamic>{
      'physical_width': view.physicalSize.width,
      'physical_height': view.physicalSize.height,
      'device_pixel_ratio': view.devicePixelRatio,
    };

    await binding.watchPerformance(() async {
      Future<void> scrollOnce(double dy) async {
        await tester.timedDrag(
          finder,
          Offset(0, dy),
          const Duration(milliseconds: 300),
        );
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }

      // A fixed down-and-back-up pattern, never random, so every run carries
      // the same load; a cycle that starts before 10 s finishes, so the
      // window overruns 10 s by up to one cycle.
      final stopwatch = Stopwatch()..start();
      while (stopwatch.elapsed < const Duration(seconds: 10)) {
        await scrollOnce(-300);
        await scrollOnce(300);
      }
    }, reportKey: 'performance');

    expect(
      CloudyGlassSupport.instance.value,
      glass,
      reason:
          'glass support changed during the scroll, so the run measured '
          'both materials; rerun with Reduce Transparency held for the '
          'whole run',
    );
  }, semanticsEnabled: false);
}
