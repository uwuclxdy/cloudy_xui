// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The strip's action on iOS 26+ with Liquid Glass: Apple's UIButton in its
// plain configuration through the native control host, never a public button
// variant: the drawn `.btn-primary` rest label as its tint per theme, Apple's
// small size laid out from the launch probe's plain metrics (measured on the
// iOS 27.0 simulator, iPhone 18 Pro), its own Flutter node, its 44 ring
// kept; off glass the drawn ghost. From the frame the strip starts leaving
// the view takes no new touch (the framework rejects a touch it did not hit),
// so a `pressed` native sends while the strip stands came from a touch begun
// before, and runs once.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/glass.dart' show cloudyMeasuredButtonMetrics;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';
import 'helpers/pixel_grid.dart';

const _control = 'cloudy_xui/control';

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

/// Apple's plain small button as the iOS 27.0 simulator measured it.
const Map<String, Object> _plainSmall = {
  'font': 12.0,
  'title': {'width': 20.2394, 'height': 25.3333},
  'glyphTitle': {'width': 48.2394, 'height': 30.0},
  'spinnerTitle': {'width': 46.2394, 'height': 28.0},
  'glyph': {'width': 40.0, 'height': 30.0},
};

int _retries = 0;

Widget _app(Widget child, {Brightness brightness = Brightness.dark}) =>
    MaterialApp(
      theme: buildCloudyTheme(brightness: brightness),
      builder: (context, child) => CloudyHitAreaRouter(child: child!),
      home: Align(
        alignment: Alignment.topLeft,
        child: Padding(
          padding: const EdgeInsets.only(top: 100),
          child: SizedBox(
            width: 393,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                child,
                // Clear of the action's ring.
                const SizedBox(height: 40),
                // The oracle: the title as Apple sets it, Onest 500 at 12.
                Text(
                  'Retry',
                  key: const ValueKey('oracle'),
                  semanticsLabel: 'the oracle',
                  textScaler: TextScaler.noScaling,
                  style: CloudyType.base.copyWith(
                    fontSize: 12,
                    fontWeight: CloudyType.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

CloudyCallout _strip({bool shown = true}) => CloudyCallout(
  key: const ValueKey('strip'),
  strip: true,
  variant: CloudyCalloutVariant.warning,
  body: 'Could not check for missed messages',
  shown: shown,
  actions: [
    CloudyButton(
      key: const ValueKey('retry'),
      label: 'Retry',
      onPressed: () => _retries++,
    ),
  ],
);

/// The drawn `.btn-primary` rest label as the iOS 27.0 simulator's strip
/// capture read Apple's plain title: dark `#77CFFF` (accentText), light
/// `#025478` (the web's 50/50 mix of accent and text on their declared
/// channels).
Color _label(Brightness b) =>
    b == Brightness.dark ? const Color(0xFF77CFFF) : const Color(0xFF025478);

final Finder _view = find.descendant(
  of: find.byKey(const ValueKey('retry')),
  matching: find.byType(UiKitView),
);

/// The view at Apple's plain small title shape plus the oracle's title, on
/// the 3x pixel grid; the package keeps the measure to a thousandth.
void _expectMeasured(WidgetTester tester) {
  final oracle = tester.getSize(find.byKey(const ValueKey('oracle'))).width;
  final size = tester.getSize(_view);
  expect(size.width, closeTo(onPixelGrid(20.2394 + oracle), 1e-3));
  expect(size.height, closeTo(25.3333, 1e-3));
}

List<String> _gestureCalls(GlassNative native) => [
  for (final c in native.viewCalls)
    if (c.method == 'acceptGesture' || c.method == 'rejectGesture') c.method,
];

SemanticsOwner _owner(WidgetTester tester) =>
    tester.binding.renderViews.first.owner!.semanticsOwner!;

SemanticsNode? _node(WidgetTester tester, String label) {
  SemanticsNode? found;
  void walk(SemanticsNode n) {
    if (n.label == label) found = n;
    n.visitChildren((c) {
      walk(c);
      return true;
    });
  }

  walk(_owner(tester).rootSemanticsNode!);
  return found;
}

void main() {
  setUp(() async {
    _retries = 0;
    await CloudyGlassSupport.debugReset();
  });
  tearDown(CloudyGlassSupport.debugReset);

  test('#20 the measured small tier carries the plain configuration', () {
    final small = cloudyMeasuredButtonMetrics['small']! as Map<String, Object?>;
    final plain = small['plain']! as Map<String, Object?>;
    expect(plain['font'], _plainSmall['font']);
    for (final shape in ['title', 'glyphTitle', 'spinnerTitle', 'glyph']) {
      final want = _plainSmall[shape]! as Map<String, double>;
      final got = plain[shape]! as Map<String, Object?>;
      expect(got['width'], closeTo(want['width']!, 1e-3));
      expect(got['height'], closeTo(want['height']!, 1e-3));
    }
    expect(
      GlassNative.measuredButtonMetrics,
      same(cloudyMeasuredButtonMetrics),
    );
  });

  group('#13 the plain action', () {
    for (final brightness in Brightness.values) {
      testWidgets("is Apple's plain button, tinted the drawn primary label "
          '(${brightness.name})', (tester) async {
        final native = GlassNative(tester)..install();
        await tester.pumpWidget(_app(_strip(), brightness: brightness));
        await tester.pumpAndSettle();
        final params = native.bar(_control);
        expect(params, containsPair('kind', 'button'));
        expect(params, containsPair('style', 'plain'));
        expect(params, containsPair('size', 'small'));
        expect(params, containsPair('title', 'Retry'));
        expect(params, containsPair('enabled', true));
        expect(params, containsPair('dark', brightness == Brightness.dark));
        final tint = Color(params['tint']! as int);
        final want = _label(brightness);
        for (final (a, b) in [
          (tint.r, want.r),
          (tint.g, want.g),
          (tint.b, want.b),
        ]) {
          expect((a - b).abs() * 255, lessThanOrEqualTo(1));
        }
      }, variant: _iOS);
    }

    testWidgets('lays out at the measured plain size, its own node runs the '
        'press, and its 44 ring is kept', (tester) async {
      final semantics = tester.ensureSemantics();
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(_app(_strip()));
      await tester.pumpAndSettle();
      _expectMeasured(tester);
      final node = _node(tester, 'Retry')!;
      expect(node.flagsCollection.isButton, isTrue);
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      _owner(tester).performAction(node.id, SemanticsAction.tap);
      await tester.pump();
      expect(_retries, 1, reason: "the node's tap");
      // A touch on the view is native's: Flutter hands it over.
      final view = tester.getRect(_view);
      await tester.tapAt(view.center);
      await tester.pumpAndSettle();
      expect(_gestureCalls(native), ['acceptGesture']);
      expect(_retries, 1, reason: 'native reports its own press');
      await native.barEvent(_control, 'pressed');
      expect(_retries, 2);
      // The ring around it is Flutter's.
      for (final at in [
        Offset(view.center.dx, view.top - 6),
        Offset(view.center.dx, view.bottom + 6),
      ]) {
        await tester.tapAt(at);
        await tester.pumpAndSettle();
      }
      expect(_retries, 4, reason: 'two ring taps');
      expect(_gestureCalls(native), ['acceptGesture']);
      await tester.tapAt(Offset(view.center.dx, view.top - 12));
      await tester.pumpAndSettle();
      expect(_retries, 4, reason: 'past the 44 ring');
      semantics.dispose();
    }, variant: _iOS);

    testWidgets('off glass it is the drawn ghost', (tester) async {
      GlassNative(tester)
        ..support = {'available': false, 'reduceTransparency': false}
        ..install();
      await tester.pumpWidget(_app(_strip()));
      await tester.pumpAndSettle();
      expect(_view, findsNothing);
      final box = find.descendant(
        of: find.byKey(const ValueKey('retry')),
        matching: find.byKey(const ValueKey('cloudyButtonBody')),
      );
      expect(tester.getSize(box).height, 30);
    }, variant: _iOS);
  });

  testWidgets('#20 under debugOverride the plain action lays out at its '
      'measured size, not 0x0', (tester) async {
    CloudyGlassSupport.debugOverride(available: true);
    await tester.pumpWidget(_app(_strip()));
    await tester.pumpAndSettle();
    _expectMeasured(tester);
  }, variant: _iOS);

  group('#18 #25 the leave', () {
    testWidgets('from its first frame the view takes no new touch, a ring '
        "tap, a key and a screen reader's tap run nothing", (tester) async {
      final semantics = tester.ensureSemantics();
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(_app(_strip()));
      await tester.pumpAndSettle();
      final view = tester.getRect(_view);
      final node = _node(tester, 'Retry')!.id;
      // The button's own stop, outside the view's excluded one.
      final focus =
          tester
                .widget<Focus>(
                  find
                      .descendant(
                        of: find.byKey(const ValueKey('retry')),
                        matching: find.byType(Focus),
                      )
                      .first,
                )
                .focusNode!
            ..requestFocus();
      await tester.pump();
      expect(focus.hasFocus, isTrue);
      await tester.pumpWidget(_app(_strip(shown: false)));
      await tester.pump();
      expect(focus.hasFocus, isFalse);
      await tester.tapAt(view.center);
      await tester.tapAt(Offset(view.center.dx, view.top - 6));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(_node(tester, 'Retry'), isNull);
      tester.binding.platformDispatcher.onSemanticsActionEvent!(
        SemanticsActionEvent(
          type: SemanticsAction.tap,
          viewId: tester.view.viewId,
          nodeId: node,
        ),
      );
      await tester.pump(const Duration(milliseconds: 20));
      expect(_gestureCalls(native), ['rejectGesture']);
      expect(_retries, 0);
      semantics.dispose();
    }, variant: _iOS);

    testWidgets('a pressed native sends 40ms into the leave runs once; one '
        'after the fold runs nothing', (tester) async {
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(_app(_strip()));
      await tester.pumpAndSettle();
      await tester.pumpWidget(_app(_strip(shown: false)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      await native.barEvent(_control, 'pressed');
      expect(_retries, 1);
      await tester.pumpAndSettle();
      expect(_view, findsNothing);
      await native.barEvent(_control, 'pressed');
      expect(_retries, 1);
    }, variant: _iOS);

    testWidgets('a ring press held across the flip runs once', (tester) async {
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(_app(_strip()));
      await tester.pumpAndSettle();
      final view = tester.getRect(_view);
      final press = await tester.startGesture(
        Offset(view.center.dx, view.bottom + 6),
      );
      await tester.pump();
      await tester.pumpWidget(_app(_strip(shown: false)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      await press.up();
      await tester.pumpAndSettle();
      expect(_retries, 1);
      expect(_gestureCalls(native), isEmpty);
    }, variant: _iOS);
  });
}
