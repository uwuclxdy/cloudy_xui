// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The Foundations page's swatches: a tap copies the hex and confirms with
// the app's toast everywhere but Android 13 (API 33) and later, which shows
// its own confirmation.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/gallery_foundations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/gallery_page.dart';

/// The activity's channel: `MainActivity.kt` answers `apiLevel` with
/// `Build.VERSION.SDK_INT`.
const _android = MethodChannel('cloudy_xui_example/android');

/// Records every clipboard write and answers the rest of the platform
/// channel with null.
List<String?> _clipboard(WidgetTester tester) {
  final copied = <String?>[];
  final messenger = tester.binding.defaultBinaryMessenger
    ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add(
          (call.arguments as Map<Object?, Object?>)['text'] as String?,
        );
      }
      return null;
    });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return copied;
}

/// Answers the Android channel with [level] and counts its calls.
List<MethodCall> _androidLevel(WidgetTester tester, {int? level}) {
  final calls = <MethodCall>[];
  final messenger = tester.binding.defaultBinaryMessenger
    ..setMockMethodCallHandler(_android, (call) async {
      calls.add(call);
      return call.method == 'apiLevel' ? level : null;
    });
  addTearDown(() => messenger.setMockMethodCallHandler(_android, null));
  return calls;
}

Finder _swatch(String name) =>
    find.byWidgetPredicate((w) => w is CloudySwatch && w.label == name);

/// Taps the `bg` swatch and lets the copy and its confirmation land.
Future<void> _tapSwatch(WidgetTester tester) async {
  await tester.ensureVisible(_swatch('bg'));
  await settleGallery(tester, const Duration(milliseconds: 200));
  await tester.tap(_swatch('bg'));
  await settleGallery(tester, const Duration(milliseconds: 400));
}

void main() {
  setUp(() => CloudyGlassSupport.debugOverride(available: false));
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets('an Android 12 swatch copies its hex and shows the toast', (
    tester,
  ) async {
    final copied = _clipboard(tester);
    _androidLevel(tester, level: 32);
    await pumpGalleryPage(tester, const FoundationsPage());
    await _tapSwatch(tester);
    expect(copied.single, startsWith('#'), reason: 'the copy ran');
    expect(find.text('Copied bg'), findsOneWidget, reason: 'the toast');
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('an Android 13 swatch copies its hex and shows no toast of its '
      'own', (tester) async {
    final copied = _clipboard(tester);
    _androidLevel(tester, level: 33);
    await pumpGalleryPage(tester, const FoundationsPage());
    await _tapSwatch(tester);
    expect(copied.single, startsWith('#'), reason: 'the copy still runs');
    expect(find.byType(CloudyToast), findsNothing, reason: 'no second pill');
    expect(find.text('Copied bg'), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  for (final platform in [TargetPlatform.iOS, TargetPlatform.macOS]) {
    testWidgets('a ${platform.name} swatch copies its hex and shows the toast, '
        'asking Android nothing', (tester) async {
      final copied = _clipboard(tester);
      final level = _androidLevel(tester, level: 33);
      await pumpGalleryPage(tester, const FoundationsPage());
      await _tapSwatch(tester);
      expect(copied.single, startsWith('#'), reason: 'the copy ran');
      expect(level, isEmpty, reason: 'no Android level on ${platform.name}');
      expect(find.text('Copied bg'), findsOneWidget, reason: 'the toast');
    }, variant: TargetPlatformVariant.only(platform));
  }
}
