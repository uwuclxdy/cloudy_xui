// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The iOS 26+ native progress bar and spinner beyond what Dart sends them: one
// screen-reader node each, no drag of their own in either direction, the
// size each view reports, a report neither kind sends, and the test
// override's sizes.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

const _control = 'cloudy_xui/control';

final TargetPlatformVariant _iOS = TargetPlatformVariant.only(
  TargetPlatform.iOS,
);

/// The probe's reply on an iOS 27 simulator that measured both kinds at
/// launch (measured on an iPhone 18 Pro simulator).
const Map<String, Object?> _measured = {
  'available': true,
  'reduceTransparency': false,
  'controls': {
    'spinner': {'width': 20.0, 'height': 20.0},
    'progress': {'width': null, 'height': 4.0},
  },
};

final Finder _views = find.byWidgetPredicate(
  (w) => w is UiKitView && w.viewType == _control,
);

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: child),
);

Widget _bar() => const SizedBox(
  width: 300,
  child: CloudyProgress(value: 0.4, semanticLabel: 'Uploading'),
);

const Widget _spinner = CloudySpinner(semanticLabel: 'Loading results');

GlassNative _native(WidgetTester tester) => GlassNative(tester)
  ..support = Map.of(_measured)
  ..install();

/// Mounts [child], lets the probe answer and builds the created views;
/// Apple's spinner never settles.
Future<void> _mount(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(_app(child));
  await tester.pump(const Duration(milliseconds: 600));
  // The views' creation lands after that frame.
  await tester.pump();
}

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  group('one screen-reader node each', () {
    for (final (name, widget, label) in [
      ('bar', _bar(), 'Uploading'),
      ('spinner', _spinner, 'Loading results'),
    ]) {
      testWidgets("the $name's node is its own Flutter one, UIKit's element "
          'hidden', (tester) async {
        final handle = tester.ensureSemantics();
        final native = _native(tester);
        await _mount(tester, widget);
        expect(_views, findsOneWidget);
        expect(
          find.semantics.byPredicate((node) => node.platformViewId != null),
          findsNothing,
          reason: "the view gives no node: UIKit's element is hidden",
        );
        expect(find.bySemanticsLabel(label), findsOneWidget);
        expect(
          native.barCreated[_control]!.single,
          containsPair('accessibilityHidden', true),
          reason: "UIKit's own element is no second stop",
        );
        handle.dispose();
      }, variant: _iOS);
    }
  });

  testWidgets('a vertical drag starting on the bar or the spinner scrolls '
      'the list it sits in', (tester) async {
    _native(tester);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await _mount(
      tester,
      ListView(
        controller: scroll,
        children: [
          _bar(),
          const SizedBox(height: 300),
          const Center(child: _spinner),
          const SizedBox(height: 2000),
        ],
      ),
    );
    expect(_views, findsNWidgets(2));
    await tester.drag(_views.first, const Offset(0, -120));
    await tester.pump(const Duration(milliseconds: 600));
    final afterBar = scroll.offset;
    expect(afterBar, greaterThan(0), reason: 'the drag on the bar scrolled');
    await tester.drag(_views.last, const Offset(0, -120));
    await tester.pump(const Duration(milliseconds: 600));
    expect(
      scroll.offset,
      greaterThan(afterBar),
      reason: 'the drag on the spinner scrolled',
    );
  }, variant: _iOS);

  // A horizontal drag is a slider's or a switch's by default
  // (CloudyNativeKind.gestures); neither kind here claims it.
  for (final (name, widget) in [('bar', _bar()), ('spinner', _spinner)]) {
    testWidgets('a horizontal drag starting on the $name scrolls the '
        'horizontal list it sits in', (tester) async {
      _native(tester);
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await _mount(
        tester,
        SizedBox(
          height: 100,
          child: ListView(
            controller: scroll,
            scrollDirection: Axis.horizontal,
            children: [
              Center(child: widget),
              const SizedBox(width: 3000),
            ],
          ),
        ),
      );
      expect(_views, findsOneWidget);
      await tester.drag(_views, const Offset(-120, 0));
      await tester.pump(const Duration(milliseconds: 600));
      expect(scroll.offset, greaterThan(0));
    }, variant: _iOS);
  }

  testWidgets("the bar's own size report replaces the launch size", (
    tester,
  ) async {
    final native = _native(tester);
    await _mount(tester, _bar());
    expect(tester.getSize(_views), const Size(300, 4));
    await native.barEvent(_control, 'size', {'width': null, 'height': 6.0});
    await tester.pump();
    expect(tester.getSize(_views), const Size(300, 6));
  }, variant: _iOS);

  group('a report neither kind sends', () {
    testWidgets('a change from the bar is reported, naming the report', (
      tester,
    ) async {
      final native = _native(tester);
      await _mount(tester, _bar());
      final reported = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = reported.add;
      await native.barEvent(_control, 'changed', {'value': 0.5});
      await tester.pump();
      FlutterError.onError = previous;
      expect(reported, hasLength(1));
      expect(reported.single.library, 'cloudy_xui');
      expect(
        reported.single.context.toString(),
        "while reading the native progress's changed report {\"value\": 0.5}",
      );
      // Native goes back to the value the app holds.
      expect(native.bar(_control)['value'], 0.4);
    }, variant: _iOS);

    testWidgets('a press from the spinner is reported, naming the report', (
      tester,
    ) async {
      final native = _native(tester);
      await _mount(tester, _spinner);
      final reported = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = reported.add;
      await native.barEvent(_control, 'pressed');
      await tester.pump();
      FlutterError.onError = previous;
      expect(reported, hasLength(1));
      expect(
        reported.single.context.toString(),
        "while reading the native spinner's pressed report null",
      );
    }, variant: _iOS);
  });

  testWidgets(
    "the test override lays both out at Apple's iOS 27 sizes from the first "
    'frame',
    (tester) async {
      GlassNative(tester).install();
      CloudyGlassSupport.debugOverride(available: true);
      tester.binding.resetFirstFrameSent();
      await tester.pumpWidget(
        _app(
          Column(mainAxisSize: MainAxisSize.min, children: [_bar(), _spinner]),
        ),
      );
      expect(tester.binding.sendFramesToEngine, isTrue);
      expect(tester.getSize(_views.first), const Size(300, 4));
      expect(tester.getSize(_views.last), const Size(20, 20));
    },
    variant: _iOS,
  );
}
