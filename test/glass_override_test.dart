// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A consumer's widget test: it imports only the public API, runs under iOS
// and answers the glass probe through `CloudyGlassSupport.debugOverride`, so
// no channel call, first-frame hold or timer starts.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app() => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(
    child: CloudyToggle(value: true, onChanged: (_) {}, semanticLabel: 'Wi-Fi'),
  ),
);

final Finder _track = find.byKey(const ValueKey('cloudyToggleTrack'));

void main() {
  tearDown(CloudyGlassSupport.debugReset);

  group('no Liquid Glass', () {
    setUp(() => CloudyGlassSupport.debugOverride(available: false));

    testWidgets('the drawn toggle', (tester) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      expect(_track, findsOneWidget);
      expect(find.byType(UiKitView), findsNothing);
      expect(CloudyGlassSupport.instance.available, isFalse);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });

  group('Liquid Glass', () {
    setUp(() => CloudyGlassSupport.debugOverride(available: true));

    testWidgets("Apple's switch", (tester) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      expect(_track, findsNothing);
      expect(find.byType(UiKitView), findsOneWidget);
      expect(CloudyGlassSupport.instance.value, isTrue);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets("Apple's controls at the sizes iOS 27 gives them", (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          home: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CloudyToggle(
                  value: true,
                  onChanged: (_) {},
                  semanticLabel: 'Wi-Fi',
                ),
                SizedBox(
                  width: 300,
                  child: CloudySlider(
                    value: 30,
                    onChanged: (_) {},
                    showValue: false,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // Measured on the iOS 27.0 simulator: the switch draws 63 wide, its
      // 61pt alignment rect plus a 2pt track overhang on the right.
      expect(tester.getSize(find.byType(UiKitView).at(0)), const Size(63, 28));
      expect(tester.getSize(find.byType(UiKitView).at(1)), const Size(300, 34));
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('Reduce Transparency keeps the native control', (tester) async {
      CloudyGlassSupport.debugOverride(
        available: true,
        reduceTransparency: true,
      );
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      expect(find.byType(UiKitView), findsOneWidget);
      expect(CloudyGlassSupport.instance.value, isFalse);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });
}
