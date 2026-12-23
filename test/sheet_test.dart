// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// showCloudySheet: the half and full stops in Apple's measured geometry on a
// 402 x 874 phone (safe area 62 top, 34 bottom), the grabber, the drag and
// the inner list's handoff, the dismissal rule, the settle on the cubic, the
// entrance and the exit, reduced motion, the route's value, scrim tap and
// Escape, the iOS 26+ glass shape and its swap to opaque, and the tonal shape
// everywhere else, macOS included.
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/modal.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/contrast.dart';
import 'helpers/focus_probe.dart';
import 'helpers/glass_native.dart';
import 'helpers/haptics.dart';
import 'helpers/os_flags.dart';
import 'helpers/spring_oracle.dart';

const ValueKey<String> _pane = ValueKey('cloudySheetPane');
const ValueKey<String> _grabber = ValueKey('cloudySheetGrabber');
const ValueKey<String> _pill = ValueKey('cloudySheetGrabberPill');
const ValueKey<String> _list = ValueKey('sheet-list');

/// The phone Apple's sheet was measured on: 402 x 874pt, 62 safe top.
void _phone(WidgetTester tester) {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = const Size(402, 874)
    ..padding = const FakeViewPadding(top: 62, bottom: 34)
    ..viewPadding = const FakeViewPadding(top: 62, bottom: 34);
  addTearDown(tester.view.reset);
}

class _Result {
  bool done = false;
  Object? value;
}

Widget _rows(BuildContext context, ScrollController controller) => ListView(
  key: _list,
  controller: controller,
  children: [
    for (var i = 0; i < 60; i++)
      SizedBox(
        height: 44,
        child: GestureDetector(
          onTap: i == 0 ? () => Navigator.pop(context, 'row 0') : null,
          child: Text('Row $i'),
        ),
      ),
  ],
);

Widget _app({
  required _Result result,
  Widget Function(BuildContext, ScrollController) builder = _rows,
  bool barrierDismissible = true,
  bool reduceMotion = false,
  Brightness brightness = Brightness.dark,
  TargetPlatform? platform,
  List<NavigatorObserver> observers = const [],
}) {
  final theme = buildCloudyTheme(brightness: brightness);
  return MaterialApp(
    navigatorObservers: observers,
    theme: platform == null ? theme : theme.copyWith(platform: platform),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
      child: child!,
    ),
    home: Builder(
      builder: (context) => Align(
        alignment: Alignment.topLeft,
        child: SafeArea(
          child: CloudyButton(
            label: 'Open',
            onPressed: () async {
              final value = await showCloudySheet<Object>(
                context: context,
                barrierDismissible: barrierDismissible,
                builder: builder,
              );
              result
                ..done = true
                ..value = value;
            },
          ),
        ),
      ),
    ),
  );
}

/// Puts a local history entry on the sheet's route once mounted, as a
/// drawer or an inline search inside the content would.
class _LocalEntry extends StatefulWidget {
  const new({required this.log, required this.child});

  final List<String> log;
  final Widget child;

  @override
  State<_LocalEntry> createState() => _LocalEntryState();
}

class _LocalEntryState extends State<_LocalEntry> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route == null || route.willHandlePopInternally) return;
    route.addLocalHistoryEntry(
      LocalHistoryEntry(onRemove: () => widget.log.add('entry removed')),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Counts the routes the navigator pops.
class _Pops extends NavigatorObserver {
  int count = 0;

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => count++;
}

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

/// Opens through the opener as [platform] draws it: on iOS 26+ Apple's
/// button, pressed from native; elsewhere the package's, tapped.
Future<void> _openOn(
  WidgetTester tester,
  GlassNative? native,
  TargetPlatform platform,
) async {
  if (platform != TargetPlatform.iOS) {
    await _open(tester);
    return;
  }
  await tester.pumpAndSettle();
  await native!.barEvent('cloudy_xui/control', 'pressed');
  await tester.pumpAndSettle();
}

Rect _rect(WidgetTester tester) => tester.getRect(find.byKey(_pane));

/// A slow drag on the grabber: no fling, the sheet follows the finger past
/// the touch slop.
Future<void> _slowDrag(WidgetTester tester, double dy) async {
  await tester.timedDrag(
    find.byKey(_grabber),
    Offset(0, dy),
    const Duration(seconds: 2),
  );
  await tester.pumpAndSettle();
}

/// The half stop on the 402 x 874 phone: top 874 - 8 - 0.5556 x 812.
const Rect _half = Rect.fromLTRB(8, 414.8528, 394, 866);

enum _Ends { dismissed, half, full }

/// Drags the grabber (or [on]) until the sheet's top sits at [to], then lets
/// go: at
/// [speed] px/s with no pause when it is a fling, else slowly and after
/// holding still. [settle] waits out the settle.
Future<void> _release(
  WidgetTester tester,
  double to, {
  double speed = 0,
  Finder? on,
  bool settle = true,
}) async {
  final from = _rect(tester).top;
  final down = to > from ? 1.0 : -1.0;
  final rate = speed > 0 ? speed : 200.0;
  final gesture = await tester.createGesture();
  var at = Duration.zero;
  await gesture.down(
    tester.getCenter(on ?? find.byKey(_grabber)),
    timeStamp: at,
  );
  // Past the 18px slop: the drag starts where it is accepted.
  at += const Duration(milliseconds: 20);
  await gesture.moveBy(Offset(0, 20 * down), timeStamp: at);
  var left = (to - from).abs();
  while (left > 0) {
    final step = math.min(rate * 0.008, left);
    at += Duration(microseconds: (step / rate * 1e6).round());
    await gesture.moveBy(Offset(0, step * down), timeStamp: at);
    left -= step;
  }
  await tester.pump();
  expect(_rect(tester).top, closeTo(to, 0.01));
  // A pointer still for 40ms has stopped, to the velocity tracker.
  if (speed == 0) await tester.pump(const Duration(milliseconds: 100));
  await gesture.up(timeStamp: at);
  if (settle) await tester.pumpAndSettle();
}

/// A model of UIKit's concentric rule on the 18 Pro (a 62pt screen corner):
/// a concentric corner `inset` in resolves to 62 - inset, never under its
/// minimum, times its scale; without an inset it resolves where the pane
/// stands (its left edge). A fixed corner keeps its radius.
double _uiKitRadius(Map<Object?, Object?> pane, Map<Object?, Object?> corner) {
  if (corner['concentric'] != true) return corner['radius']! as double;
  final inset = (corner['inset'] ?? pane['x'])! as double;
  final minimum = (corner['minimum'] ?? 0.0) as double;
  return math.max(62 - inset, minimum) * ((corner['scale'] ?? 1.0) as double);
}

Decoration _paneDecoration(WidgetTester tester) => tester
    .widget<DecoratedBox>(
      find
          .descendant(
            of: find.byType(CloudyGlassPane),
            matching: find.byType(DecoratedBox),
          )
          .first,
    )
    .decoration;

/// Drives the OS back gesture through Flutter's own channel: a swipe from
/// the left edge at [progress], or the back button when [button].
Future<void> _back(
  WidgetTester tester,
  String method, {
  double progress = 0,
  bool button = false,
}) async {
  final arguments =
      method == 'startBackGesture' || method == 'updateBackGestureProgress'
      ? <String, Object?>{
          'touchOffset': button ? null : <double>[4, 500],
          'progress': progress,
          'swipeEdge': 0,
        }
      : null;
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/backgesture',
    const StandardMethodCodec().encodeMethodCall(MethodCall(method, arguments)),
    (_) {},
  );
  await tester.pump();
}

/// M3's sheet under a back gesture at [progress] (Compose M3
/// ModalBottomSheet.android.kt at 28a145f0: X shrinks by up to 48dp, Y by up
/// to 24dp, the progress eased by `PredictiveBack.transform`, Compose's
/// `EaseOut`, cubic(0, 0, 0.58, 1); the sheet scales about its bottom centre,
/// its content keeps its aspect from its top), applied to the half stop.
Rect _m3Back(double progress) {
  final e = const Cubic(0, 0, 0.58, 1).transform(progress);
  final sx = 1 - math.min(48, _half.width) * e / _half.width;
  final sy = 1 - math.min(24, _half.height) * e / _half.height;
  return Rect.fromCenter(
    center: Offset(_half.center.dx, _half.bottom - _half.height * sy / 2),
    width: _half.width * sx,
    height: _half.height * sy,
  );
}

Map<Object?, Object?> _sentPane(GlassNative native) =>
    (native.setPanes.last['panes']! as List).single as Map<Object?, Object?>;

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  group('stops', () {
    // By hand, the half stop's panel is 0.5556 of the full stop's height and
    // floats 8 off the floor: on the 402 x 874 phone the full stop is
    // 874 - 62 = 812 tall, the half panel 451.1472, its top at
    // 874 - 8 - 451.1472 = 414.8528.
    testWidgets('it opens at the half stop, 8 off the sides and bottom', (
      tester,
    ) async {
      _phone(tester);
      await tester.pumpWidget(_app(result: _Result()));
      await _open(tester);
      expect(_rect(tester), rectMoreOrLessEquals(_half, epsilon: 1e-6));
    });

    testWidgets('on a 440 x 956 phone the half stop is 0.5556 of its full '
        'stop too', (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(440, 956)
        ..padding = const FakeViewPadding(top: 62, bottom: 34)
        ..viewPadding = const FakeViewPadding(top: 62, bottom: 34);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(result: _Result()));
      await _open(tester);
      // Full 956 - 62 = 894; half 0.5556 x 894 = 496.7064; top
      // 956 - 8 - 496.7064 = 451.2936.
      expect(
        _rect(tester),
        rectMoreOrLessEquals(
          const Rect.fromLTRB(8, 451.2936, 432, 948),
          epsilon: 1e-6,
        ),
      );
    });

    testWidgets('the grabber moves it to the full stop, flush, its top at the '
        'safe area, and back', (tester) async {
      _phone(tester);
      await tester.pumpWidget(_app(result: _Result()));
      await _open(tester);
      await tester.tap(find.byKey(_grabber));
      await tester.pumpAndSettle();
      expect(_rect(tester), const Rect.fromLTRB(0, 62, 402, 874));
      await tester.tap(find.byKey(_grabber));
      await tester.pumpAndSettle();
      expect(_rect(tester), rectMoreOrLessEquals(_half, epsilon: 1e-6));
    });

    testWidgets('the focused grabber rings its pill over the bg keyline', (
      tester,
    ) async {
      _phone(tester);
      await tester.pumpWidget(_app(result: _Result()));
      await _open(tester);
      cloudyProbeFocus(tester, find.byKey(_pill));
      await tester.pumpAndSettle();
      final box = tester.getSize(find.byKey(_pill));
      final r = box.height / 2;
      final ring = find
          .ancestor(of: find.byKey(_pill), matching: find.byType(CustomPaint))
          .first;
      // The web has no grabber, so the base `:focus-visible` holds whole:
      // the 1px bg keyline under the 2px ring at a 3px offset.
      expect(
        tester.renderObject(ring),
        paints
          ..drrect(
            outer: RRect.fromRectAndRadius(
              (Offset.zero & box).inflate(1),
              Radius.circular(r + 1),
            ),
            inner: RRect.fromRectAndRadius(
              Offset.zero & box,
              Radius.circular(r),
            ),
            color: cloudyMocha.bg,
          )
          ..drrect(
            outer: RRect.fromRectAndRadius(
              (Offset.zero & box).inflate(5),
              Radius.circular(r + 5),
            ),
            inner: RRect.fromRectAndRadius(
              (Offset.zero & box).inflate(3),
              Radius.circular(r + 3),
            ),
            color: cloudyMocha.accent,
          ),
      );
    });

    testWidgets('a keyboard lifts the floor the sheet stands on', (
      tester,
    ) async {
      _phone(tester);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpWidget(_app(result: _Result()));
      await _open(tester);
      // By hand: floor 874 - 300 = 574, full 574 - 62 = 512, half panel
      // 0.5556 x 512 = 284.4672, top 574 - 8 - 284.4672 = 281.5328.
      expect(
        _rect(tester),
        rectMoreOrLessEquals(
          const Rect.fromLTRB(8, 281.5328, 394, 566),
          epsilon: 1e-6,
        ),
      );
    });
  });

  // Apple's own sheet, released by XCUITest on the iOS 27 simulator's 18 Pro
  // (402 x 874), each case's release y and outcome copied as literals; a
  // fling is 3000 px/s. Apple's one fast fling down from medium ending 20%
  // below its top stayed at medium; it contradicts every other fling and is
  // not modelled.
  group('the release, case by case from Apple', () {
    for (final (name, startFull, to, speed, ends)
        in <(String, bool, double, double, _Ends)>[
          (
            'from half, slow down to 505 (20% of the half below its top)',
            false,
            505,
            0,
            _Ends.half,
          ),
          (
            'from half, slow down to 686 (60% below its top)',
            false,
            686,
            0,
            _Ends.dismissed,
          ),
          (
            'from half, a fling up released at 325 (20% above its top)',
            false,
            325,
            3000,
            _Ends.full,
          ),
          (
            'from half, slow up to 325 (20% above its top)',
            false,
            325,
            0,
            _Ends.half,
          ),
          (
            'from half, slow up to 203 (60% of the way to full)',
            false,
            203,
            0,
            _Ends.full,
          ),
          (
            'from full, a fling down released at 237 (20% of the screen '
                'below its top)',
            true,
            237,
            3000,
            _Ends.half,
          ),
          (
            'from full, slow down to 407 (just above the half top)',
            true,
            407,
            0,
            _Ends.half,
          ),
          (
            'from full, a fling down released at 430 (just below the half top)',
            true,
            430,
            3000,
            _Ends.dismissed,
          ),
          (
            'from half, up to 325 at 650 px/s, under the fling speed',
            false,
            325,
            650,
            _Ends.half,
          ),
        ]) {
      testWidgets(name, (tester) async {
        _phone(tester);
        final result = _Result();
        await tester.pumpWidget(_app(result: result));
        await _open(tester);
        if (startFull) {
          await tester.tap(find.byKey(_grabber));
          await tester.pumpAndSettle();
        }
        await _release(tester, to, speed: speed);
        switch (ends) {
          case _Ends.dismissed:
            expect(result.done, isTrue);
            expect(find.byKey(_pane), findsNothing);
          case _Ends.half:
            expect(result.done, isFalse);
            expect(_rect(tester), rectMoreOrLessEquals(_half, epsilon: 1e-6));
          case _Ends.full:
            expect(result.done, isFalse);
            expect(_rect(tester), const Rect.fromLTRB(0, 62, 402, 874));
        }
      });
    }
  });

  group('the drag', () {
    testWidgets('the settle decelerates on the cubic over --dur-far', (
      tester,
    ) async {
      _phone(tester);
      await tester.pumpWidget(
        _app(result: _Result(), platform: TargetPlatform.linux),
      );
      await _open(tester);
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(_grabber)),
      );
      // Past the slop, then up to 132.75 slowly; hold still so the release
      // carries no speed.
      for (var i = 0; i < 33; i++) {
        await gesture.moveBy(const Offset(0, -9.1));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump(const Duration(milliseconds: 200));
      await gesture.up();
      await tester.pump();
      final from = _rect(tester).top;
      expect(from, lessThan(150));
      expect(from, greaterThan(62));
      await tester.pump(const Duration(milliseconds: 65));
      // A quarter of the time in, a linear settle covers a quarter of the
      // way; the ease-out cubic covers well over half.
      final covered = (from - _rect(tester).top) / (from - 62);
      expect(covered, greaterThan(0.5));
      expect(covered, lessThan(1));
      await tester.pump(const Duration(milliseconds: 180));
      expect(_rect(tester).top, greaterThan(62));
      await tester.pump(const Duration(milliseconds: 20));
      expect(_rect(tester).top, 62);
    });

    // At 5% of --dur-far the settle is over before the first sample.
    testWidgets('an app that forces motion on under the OS flag gets the '
        'whole settle', (tester) async {
      _phone(tester);
      osRemoveAnimations(tester);
      await tester.pumpWidget(
        _app(result: _Result(), platform: TargetPlatform.linux),
      );
      await _open(tester);
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(_grabber)),
      );
      for (var i = 0; i < 33; i++) {
        await gesture.moveBy(const Offset(0, -9.1));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump(const Duration(milliseconds: 200));
      await gesture.up();
      await tester.pump();
      final from = _rect(tester).top;
      expect(from, lessThan(150));
      expect(from, greaterThan(62));
      await tester.pump(const Duration(milliseconds: 65));
      final covered = (from - _rect(tester).top) / (from - 62);
      expect(covered, greaterThan(0.5));
      expect(covered, lessThan(1));
      await tester.pump(const Duration(milliseconds: 180));
      expect(_rect(tester).top, greaterThan(62));
      await tester.pump(const Duration(milliseconds: 20));
      expect(_rect(tester).top, 62);
    });
  });

  // The release rule through the inner list: a drag that starts on a row at
  // the list's top moves the sheet, and the list's own release hands the
  // sheet Apple's rule (the same literals as the grabber's cases).
  group('the release, from the list', () {
    for (final (name, to, speed, ends) in <(String, double, double, _Ends)>[
      ('slow down to 505 settles half', 505, 0, _Ends.half),
      ('slow down to 686 dismisses', 686, 0, _Ends.dismissed),
      ('a fling up released at 325 goes full', 325, 3000, _Ends.full),
      ('a fling down released at 505 dismisses', 505, 3000, _Ends.dismissed),
    ]) {
      testWidgets('from half on a list row: $name', (tester) async {
        _phone(tester);
        final result = _Result();
        await tester.pumpWidget(_app(result: result));
        await _open(tester);
        await _release(tester, to, speed: speed, on: find.text('Row 2'));
        switch (ends) {
          case _Ends.dismissed:
            expect(result.done, isTrue);
            expect(find.byKey(_pane), findsNothing);
          case _Ends.half:
            expect(result.done, isFalse);
            expect(_rect(tester), rectMoreOrLessEquals(_half, epsilon: 1e-6));
          case _Ends.full:
            expect(result.done, isFalse);
            expect(_rect(tester), const Rect.fromLTRB(0, 62, 402, 874));
        }
      });
    }

    testWidgets('a list drag that carries the sheet to full and on into '
        'scrolling leaves it at the full stop: expanded, and one grabber '
        'activation takes it to half', (tester) async {
      _phone(tester);
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(_app(result: _Result()));
      await _open(tester);
      await tester.timedDrag(
        find.text('Row 2'),
        const Offset(0, -600),
        const Duration(seconds: 2),
      );
      await tester.pumpAndSettle();
      final list = tester.state<ScrollableState>(
        find.descendant(
          of: find.byKey(_list),
          matching: find.byType(Scrollable),
        ),
      );
      expect(_rect(tester).top, 62);
      expect(list.position.pixels, greaterThan(0));
      expect(
        tester.getSemantics(find.byKey(_grabber)).flagsCollection.isExpanded,
        Tristate.isTrue,
      );
      await tester.tap(find.byKey(_grabber));
      await tester.pumpAndSettle();
      expect(_rect(tester), rectMoreOrLessEquals(_half, epsilon: 1e-6));
      semantics.dispose();
    });

    testWidgets('a slow grabber drag past the full stop reads expanded there', (
      tester,
    ) async {
      _phone(tester);
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(_app(result: _Result()));
      await _open(tester);
      await tester.timedDrag(
        find.byKey(_grabber),
        const Offset(0, -500),
        const Duration(seconds: 3),
      );
      await tester.pumpAndSettle();
      expect(_rect(tester).top, 62);
      expect(
        tester.getSemantics(find.byKey(_grabber)).flagsCollection.isExpanded,
        Tristate.isTrue,
      );
      semantics.dispose();
    });
  });

  group('the list handoff', () {
    testWidgets('at the half stop a drag up on the list grows the sheet, the '
        'list unscrolled', (tester) async {
      _phone(tester);
      await tester.pumpWidget(_app(result: _Result()));
      await _open(tester);
      final list = tester.state<ScrollableState>(
        find.descendant(
          of: find.byKey(_list),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.timedDrag(
        find.text('Row 2'),
        const Offset(0, -200),
        const Duration(seconds: 1),
      );
      await tester.pump();
      expect(_rect(tester).top, lessThan(414.8528 - 150));
      expect(list.position.pixels, 0);
    });

    testWidgets('at the full stop the list scrolls; scrolled, a drag down '
        'scrolls it back before the sheet moves', (tester) async {
      _phone(tester);
      await tester.pumpWidget(_app(result: _Result()));
      await _open(tester);
      await tester.tap(find.byKey(_grabber));
      await tester.pumpAndSettle();
      final list = tester.state<ScrollableState>(
        find.descendant(
          of: find.byKey(_list),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.timedDrag(
        find.text('Row 4'),
        const Offset(0, -300),
        const Duration(seconds: 1),
      );
      await tester.pumpAndSettle();
      expect(_rect(tester).top, 62);
      final scrolled = list.position.pixels;
      expect(scrolled, greaterThan(200));

      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(_list)),
      );
      // Down by less than the scroll: the list takes all of it.
      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(const Offset(0, 10));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(_rect(tester).top, 62);
      expect(list.position.pixels, lessThan(scrolled));
      // Past the list's top: the rest moves the sheet.
      for (var i = 0; i < 40; i++) {
        await gesture.moveBy(const Offset(0, 10));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(list.position.pixels, 0);
      expect(_rect(tester).top, greaterThan(62));
      await gesture.up();
      await tester.pumpAndSettle();
    });
  });

  group('the grabber', () {
    testWidgets("Apple's capsule, 6pt down, in a 44px target", (tester) async {
      _phone(tester);
      await tester.pumpWidget(_app(result: _Result()));
      await _open(tester);
      final pill = tester.getRect(find.byKey(_pill));
      // Measured at 3x: 172 x 11 px, 17 px below the sheet's top.
      expect(pill.width, closeTo(172 / 3, 1e-9));
      expect(pill.height, closeTo(11 / 3, 1e-9));
      expect(pill.top - _rect(tester).top, closeTo(17 / 3, 1e-9));
      expect(pill.center.dx, _rect(tester).center.dx);
      expect(tester.getSize(find.byKey(_grabber)).height, 44);
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    });

    testWidgets("Apple's large-stop capsule at the full stop", (tester) async {
      _phone(tester);
      await tester.pumpWidget(_app(result: _Result()));
      await _open(tester);
      await tester.tap(find.byKey(_grabber));
      await tester.pumpAndSettle();
      final pill = tester.getRect(find.byKey(_pill));
      // Measured at 3x: 180 x 11 px, 18 px below the sheet's top.
      expect(pill.width, closeTo(60, 1e-9));
      expect(pill.height, closeTo(11 / 3, 1e-9));
      expect(pill.top - _rect(tester).top, closeTo(6, 1e-9));
      expect(pill.center.dx, _rect(tester).center.dx);
    });

    testWidgets('one node, named, expanded at the full stop only, and '
        'activating it moves the sheet', (tester) async {
      _phone(tester);
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(_app(result: _Result()));
      await _open(tester);
      final node = find.semantics.byLabel('Sheet grabber');
      expect(node, findsOne);
      expect(
        tester.getSemantics(find.byKey(_grabber)),
        matchesSemantics(
          label: 'Sheet grabber',
          isButton: true,
          hasExpandedState: true,
          isFocusable: true,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );
      tester.semantics.tap(node);
      await tester.pumpAndSettle();
      expect(_rect(tester).top, 62);
      expect(
        tester.getSemantics(find.byKey(_grabber)).flagsCollection.isExpanded,
        Tristate.isTrue,
      );
      semantics.dispose();
    });

    for (final brightness in Brightness.values) {
      testWidgets('its colour clears 3:1 on the tonal sheet '
          '(${brightness.name})', (tester) async {
        _phone(tester);
        await tester.pumpWidget(
          _app(result: _Result(), brightness: brightness),
        );
        await _open(tester);
        final p = brightness == Brightness.dark ? cloudyMocha : cloudyLatte;
        final pill =
            tester.widget<DecoratedBox>(find.byKey(_pill)).decoration
                as BoxDecoration;
        expect(contrastRatio(pill.color!, p.surface1), greaterThanOrEqualTo(3));
      });

      testWidgets(
        'its colour clears 3:1 on the glass sheet over white and black, '
        'and on its opaque full stop (${brightness.name})',
        (tester) async {
          _phone(tester);
          GlassNative(tester).install();
          await tester.pumpWidget(
            _app(result: _Result(), brightness: brightness),
          );
          await _open(tester);
          final p = brightness == Brightness.dark ? cloudyMocha : cloudyLatte;
          Color pillColor() =>
              (tester.widget<DecoratedBox>(find.byKey(_pill)).decoration
                      as BoxDecoration)
                  .color!;
          Color sheetColor() =>
              (_paneDecoration(tester) as ShapeDecoration).color!;
          for (final plate in const [Color(0xFFFFFFFF), Color(0xFF000000)]) {
            final ground = Color.alphaBlend(sheetColor(), plate);
            expect(
              contrastRatio(pillColor(), ground),
              greaterThanOrEqualTo(3),
              reason: 'over $plate',
            );
          }
          await tester.tap(find.byKey(_grabber));
          await tester.pumpAndSettle();
          expect(sheetColor(), p.surface1);
          expect(
            contrastRatio(pillColor(), p.surface1),
            greaterThanOrEqualTo(3),
          );
        },
        variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      );
    }
  });

  group('haptics', () {
    for (final platform in [
      TargetPlatform.android,
      TargetPlatform.iOS,
      TargetPlatform.linux,
    ]) {
      final plays = platform != TargetPlatform.linux;
      testWidgets('${platform.name}: settling on a new stop '
          '${plays ? 'snaps once' : 'is silent'}; a release back to its stop '
          'and a dismissal are silent', (tester) async {
        _phone(tester);
        final played = recordHaptics(tester);
        await tester.pumpWidget(_app(result: _Result(), platform: platform));
        await _open(tester);
        await _release(tester, 400);
        expect(_rect(tester).top, closeTo(_half.top, 1e-6));
        expect(played, isEmpty, reason: 'back to the half stop');
        await tester.tap(find.byKey(_grabber));
        await tester.pumpAndSettle();
        expect(_rect(tester).top, 62);
        expect(played, plays ? [snap] : isEmpty);
        played.clear();
        await _release(tester, 800);
        expect(find.byKey(_pane), findsNothing);
        expect(played, isEmpty, reason: 'a dismissal');
      });
    }

    testWidgets('a list drag that carries the sheet to full and on into '
        'scrolling snaps once there; the grabber back to half snaps again', (
      tester,
    ) async {
      _phone(tester);
      final played = recordHaptics(tester);
      await tester.pumpWidget(_app(result: _Result()));
      await _open(tester);
      await tester.timedDrag(
        find.text('Row 2'),
        const Offset(0, -600),
        const Duration(seconds: 2),
      );
      await tester.pumpAndSettle();
      expect(_rect(tester).top, 62);
      expect(played, [snap], reason: 'carried to the full stop');
      played.clear();
      await tester.tap(find.byKey(_grabber));
      await tester.pumpAndSettle();
      expect(_rect(tester), rectMoreOrLessEquals(_half, epsilon: 1e-6));
      expect(played, [snap], reason: 'back to the half stop');
    });
  });

  group('predictive back', () {
    Future<_Result> open(
      WidgetTester tester, {
      TargetPlatform platform = TargetPlatform.android,
      bool dismissible = true,
      bool reduce = false,
    }) async {
      _phone(tester);
      final result = _Result();
      await tester.pumpWidget(
        _app(
          result: result,
          platform: platform,
          barrierDismissible: dismissible,
          reduceMotion: reduce,
        ),
      );
      await _open(tester);
      expect(_rect(tester), rectMoreOrLessEquals(_half, epsilon: 1e-6));
      return result;
    }

    testWidgets('android: the sheet follows the gesture on M3 numbers, its '
        'content keeping its aspect', (tester) async {
      await open(tester);
      final row = tester.getRect(find.text('Row 0')).size;
      await _back(tester, 'startBackGesture');
      for (final p in [0.1, 0.5, 1.0]) {
        await _back(tester, 'updateBackGestureProgress', progress: p);
        final want = _m3Back(p);
        expect(
          _rect(tester),
          rectMoreOrLessEquals(want, epsilon: 1e-6),
          reason: 'at $p',
        );
        // The content scales by the sheet's X on both axes.
        final sx = want.width / _half.width;
        final text = tester.getRect(find.text('Row 0')).size;
        expect(text.width, closeTo(row.width * sx, 1e-6), reason: 'at $p');
        expect(text.height, closeTo(row.height * sx, 1e-6), reason: 'at $p');
      }
    });

    testWidgets('android: after a list drag carries the sheet to full and on '
        'into scrolling, the next gesture follows', (tester) async {
      await open(tester);
      await tester.timedDrag(
        find.text('Row 2'),
        const Offset(0, -600),
        const Duration(seconds: 2),
      );
      await tester.pumpAndSettle();
      final full = _rect(tester);
      expect(full.top, 62);
      await _back(tester, 'startBackGesture');
      await _back(tester, 'updateBackGestureProgress', progress: 0.5);
      // Narrower: the drag that carried it is over, so the gesture is
      // followed rather than swallowed as a mid-drag one.
      expect(_rect(tester).width, lessThan(full.width));
    });

    // A route that would not pop on a back (a PopScope veto, a local history
    // entry) is left to the back the binding runs unclaimed, as the page
    // routes' own predictive back leaves it.
    for (final dismissible in [true, false]) {
      testWidgets('android: a ${dismissible ? '' : 'non-'}dismissible sheet '
          'whose content vetoes the pop neither follows nor closes, and its '
          'PopScope hears the back', (tester) async {
        _phone(tester);
        final log = <String>[];
        await tester.pumpWidget(
          _app(
            result: _Result(),
            platform: TargetPlatform.android,
            barrierDismissible: dismissible,
            builder: (context, controller) => PopScope<Object?>(
              canPop: false,
              onPopInvokedWithResult: (didPop, _) => log.add('didPop=$didPop'),
              child: _rows(context, controller),
            ),
          ),
        );
        await _open(tester);
        final rest = _rect(tester);
        await _back(tester, 'startBackGesture', progress: 0.1);
        await _back(tester, 'updateBackGestureProgress', progress: 0.6);
        expect(_rect(tester), rest);
        await _back(tester, 'commitBackGesture');
        await tester.pumpAndSettle();
        expect(find.byKey(_pane), findsOneWidget);
        expect(_rect(tester), rest);
        expect(log, ['didPop=false']);
      });
    }

    testWidgets('android: a veto that arrives mid-gesture keeps the sheet '
        'open at full size on the commit', (tester) async {
      _phone(tester);
      final log = <String>[];
      final canPop = ValueNotifier<bool>(true);
      addTearDown(canPop.dispose);
      await tester.pumpWidget(
        _app(
          result: _Result(),
          platform: TargetPlatform.android,
          builder: (context, controller) => ValueListenableBuilder<bool>(
            valueListenable: canPop,
            builder: (context, value, child) => PopScope<Object?>(
              canPop: value,
              onPopInvokedWithResult: (didPop, _) => log.add('didPop=$didPop'),
              child: child!,
            ),
            child: _rows(context, controller),
          ),
        ),
      );
      await _open(tester);
      final rest = _rect(tester);
      await _back(tester, 'startBackGesture', progress: 0.1);
      await _back(tester, 'updateBackGestureProgress', progress: 0.6);
      expect(_rect(tester).width, lessThan(rest.width), reason: 'followed');
      canPop.value = false;
      await tester.pump();
      await _back(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(find.byKey(_pane), findsOneWidget);
      expect(_rect(tester), rest);
      expect(log, ['didPop=false']);
    });

    testWidgets('android: a page pushed over the sheet mid-gesture takes the '
        'back on the commit; the sheet returns to full size', (tester) async {
      _phone(tester);
      await tester.pumpWidget(
        _app(result: _Result(), platform: TargetPlatform.android),
      );
      await _open(tester);
      final rest = _rect(tester);
      await _back(tester, 'startBackGesture', progress: 0.1);
      await _back(tester, 'updateBackGestureProgress', progress: 0.6);
      expect(_rect(tester).width, lessThan(rest.width), reason: 'followed');
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .push(MaterialPageRoute<void>(builder: (_) => const Text('Pushed')));
      await tester.pumpAndSettle();
      await _back(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(find.text('Pushed'), findsNothing);
      expect(find.byKey(_pane), findsOneWidget);
      expect(_rect(tester), rest);
    });

    testWidgets('android: a page pushed over the sheet before the gesture '
        'neither follows nor closes it; the commit pops the page', (
      tester,
    ) async {
      _phone(tester);
      await tester.pumpWidget(
        _app(result: _Result(), platform: TargetPlatform.android),
      );
      await _open(tester);
      final rest = _rect(tester);
      // A transparent route keeps the sheet laid out but not current: the
      // start guard must refuse the gesture, leaving the back to the page.
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .push(
            PageRouteBuilder<void>(
              opaque: false,
              pageBuilder: (_, _, _) => const Text('Pushed'),
            ),
          );
      await tester.pumpAndSettle();
      await _back(tester, 'startBackGesture');
      await _back(tester, 'updateBackGestureProgress', progress: 0.5);
      expect(_rect(tester), rectMoreOrLessEquals(rest, epsilon: 1e-6));
      await _back(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(find.text('Pushed'), findsNothing);
      expect(find.byKey(_pane), findsOneWidget);
      expect(_rect(tester), rectMoreOrLessEquals(rest, epsilon: 1e-6));
    });

    testWidgets('android: a sheet holding a local history entry neither '
        'follows nor stays shrunk; the back removes the entry', (tester) async {
      _phone(tester);
      final log = <String>[];
      await tester.pumpWidget(
        _app(
          result: _Result(),
          platform: TargetPlatform.android,
          builder: (context, controller) =>
              _LocalEntry(log: log, child: _rows(context, controller)),
        ),
      );
      await _open(tester);
      final rest = _rect(tester);
      await _back(tester, 'startBackGesture', progress: 0.1);
      await _back(tester, 'updateBackGestureProgress', progress: 0.6);
      expect(_rect(tester), rest);
      await _back(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(log, ['entry removed']);
      expect(find.byKey(_pane), findsOneWidget);
      expect(_rect(tester), rest);
    });

    testWidgets('android: a sheet popped while the gesture is held is not '
        'popped again by the commit', (tester) async {
      _phone(tester);
      final pops = _Pops();
      await tester.pumpWidget(
        _app(
          result: _Result(),
          platform: TargetPlatform.android,
          observers: [pops],
        ),
      );
      await _open(tester);
      await _back(tester, 'startBackGesture');
      await _back(tester, 'updateBackGestureProgress', progress: 0.5);
      // Another path closes the sheet mid-gesture (an app's own pop).
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pump();
      await _back(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(pops.count, 1);
      expect(find.text('Open'), findsOneWidget);
    });

    testWidgets('android: a commit closes it from the scaled pose', (
      tester,
    ) async {
      final result = await open(tester);
      await _back(tester, 'startBackGesture');
      await _back(tester, 'updateBackGestureProgress', progress: 0.5);
      final pose = _m3Back(0.5);
      await _back(tester, 'commitBackGesture');
      await tester.pump(const Duration(milliseconds: 40));
      // Leaving: still the scaled width, never back to full size first.
      expect(_rect(tester).width, closeTo(pose.width, 1e-6));
      expect(_rect(tester).top, greaterThan(pose.top));
      await tester.pumpAndSettle();
      expect(find.byKey(_pane), findsNothing);
      expect(result.done, isTrue);
    });

    testWidgets('android: a cancel springs back to full size on the fast '
        'spring', (tester) async {
      final result = await open(tester);
      await _back(tester, 'startBackGesture');
      await _back(tester, 'updateBackGestureProgress', progress: 0.5);
      final e = const Cubic(0, 0, 0.58, 1).transform(0.5);
      await _back(tester, 'cancelBackGesture');
      var elapsed = Duration.zero;
      for (final step in const [20, 20, 40, 60]) {
        final d = Duration(milliseconds: step);
        await tester.pump(d);
        elapsed += d;
        // The progress runs e -> 0 on the fast spring, held at 0 (full size).
        final progress = math.max(0, e * (1 - springAt(m3Fast, elapsed)));
        final sx = 1 - 48 * progress / _half.width;
        expect(
          _rect(tester).width,
          closeTo(_half.width * sx, 1e-6),
          reason: 'at ${elapsed.inMilliseconds}ms',
        );
      }
      await tester.pumpAndSettle();
      expect(_rect(tester), rectMoreOrLessEquals(_half, epsilon: 1e-6));
      expect(result.done, isFalse);
    });

    testWidgets('android: the back button pops it with no scale', (
      tester,
    ) async {
      final result = await open(tester);
      await _back(tester, 'startBackGesture', button: true);
      await _back(
        tester,
        'updateBackGestureProgress',
        progress: 0.5,
        button: true,
      );
      expect(_rect(tester), rectMoreOrLessEquals(_half, epsilon: 1e-6));
      await _back(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(result.done, isTrue);
    });

    testWidgets('android: a non-dismissible sheet neither follows nor closes', (
      tester,
    ) async {
      final result = await open(tester, dismissible: false);
      await _back(tester, 'startBackGesture');
      await _back(tester, 'updateBackGestureProgress', progress: 0.5);
      expect(_rect(tester), rectMoreOrLessEquals(_half, epsilon: 1e-6));
      await _back(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(result.done, isFalse);
      expect(_rect(tester), rectMoreOrLessEquals(_half, epsilon: 1e-6));
    });

    testWidgets('android: a gesture starting mid-drag is ignored', (
      tester,
    ) async {
      final result = await open(tester);
      final drag = await tester.startGesture(
        tester.getCenter(find.byKey(_grabber)),
      );
      for (var i = 0; i < 6; i++) {
        await drag.moveBy(const Offset(0, -10));
        await tester.pump(const Duration(milliseconds: 16));
      }
      final held = _rect(tester);
      await _back(tester, 'startBackGesture');
      await _back(tester, 'updateBackGestureProgress', progress: 0.5);
      expect(_rect(tester), rectMoreOrLessEquals(held, epsilon: 1e-6));
      await _back(tester, 'commitBackGesture');
      await tester.pump();
      expect(result.done, isFalse);
      await drag.up();
      await tester.pumpAndSettle();
      expect(find.byKey(_pane), findsOneWidget);
    });

    testWidgets('android: a scroll view swapped mid-drag does not swallow the '
        'next back gesture', (tester) async {
      _phone(tester);
      final swap = ValueNotifier<bool>(false);
      addTearDown(swap.dispose);
      final result = _Result();
      await tester.pumpWidget(
        _app(
          result: result,
          platform: TargetPlatform.android,
          builder: (context, controller) => ValueListenableBuilder<bool>(
            valueListenable: swap,
            builder: (context, value, child) => ListView(
              key: ValueKey('sheet-list-${value ? 'b' : 'a'}'),
              controller: controller,
              children: [
                for (var i = 0; i < 40; i++)
                  SizedBox(height: 44, child: Text('Row $i')),
              ],
            ),
          ),
        ),
      );
      await _open(tester);
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Row 2')),
      );
      for (var i = 0; i < 6; i++) {
        await gesture.moveBy(const Offset(0, 12));
        await tester.pump(const Duration(milliseconds: 16));
      }
      // The builder swaps its scroll view mid-drag, disposing the position.
      swap.value = true;
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      // A later back gesture follows (shrinks), not swallowed.
      final rest = _rect(tester);
      await _back(tester, 'startBackGesture');
      await _back(tester, 'updateBackGestureProgress', progress: 0.5);
      expect(_rect(tester).width, lessThan(rest.width));
      await _back(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(find.byKey(_pane), findsNothing);
      expect(result.done, isTrue);
    });

    for (final (name, platform, reduce) in [
      ('reduced motion', TargetPlatform.android, true),
      ('iOS', TargetPlatform.iOS, false),
      ('linux', TargetPlatform.linux, false),
    ]) {
      testWidgets('$name: no scale, a committed back pops it', (tester) async {
        final result = await open(tester, platform: platform, reduce: reduce);
        await _back(tester, 'startBackGesture');
        await _back(tester, 'updateBackGestureProgress', progress: 0.5);
        expect(_rect(tester), rectMoreOrLessEquals(_half, epsilon: 1e-6));
        await _back(tester, 'commitBackGesture');
        await tester.pumpAndSettle();
        expect(result.done, isTrue);
      });
    }
  });

  group('android springs', () {
    testWidgets('it slides up from below the screen on the default spring', (
      tester,
    ) async {
      _phone(tester);
      await tester.pumpWidget(
        _app(result: _Result(), platform: TargetPlatform.android),
      );
      await tester.tap(find.text('Open'));
      await tester.pump();
      expect(_rect(tester).top, 874);
      var elapsed = Duration.zero;
      for (final step in const [45, 45, 90, 90, 90]) {
        final d = Duration(milliseconds: step);
        await tester.pump(d);
        elapsed += d;
        expect(
          _rect(tester).top,
          closeTo(springLerp(m3Default, 874, _half.top, elapsed), 1e-6),
          reason: 'top at ${elapsed.inMilliseconds}ms',
        );
      }
      await tester.pumpAndSettle();
      expect(_rect(tester).top, closeTo(_half.top, 1e-6));
    });

    testWidgets('a still release settles on the default spring from rest', (
      tester,
    ) async {
      _phone(tester);
      await tester.pumpWidget(
        _app(result: _Result(), platform: TargetPlatform.android),
      );
      await _open(tester);
      // Held still near the full stop, released with no speed: up to 62.
      await _release(tester, 132.75, settle: false);
      await tester.pump();
      const from = 132.75;
      var elapsed = Duration.zero;
      for (final step in const [30, 30, 60, 60, 120]) {
        final d = Duration(milliseconds: step);
        await tester.pump(d);
        elapsed += d;
        // The full stop bounds the extent: an overshoot holds at its top.
        expect(
          _rect(tester).top,
          closeTo(math.max(62, springLerp(m3Default, from, 62, elapsed)), 1e-3),
          reason: 'top at ${elapsed.inMilliseconds}ms',
        );
      }
      await tester.pumpAndSettle();
      expect(_rect(tester).top, 62);
    });

    testWidgets("a fling's speed carries into the spring", (tester) async {
      _phone(tester);
      await tester.pumpWidget(
        _app(
          result: _Result(),
          barrierDismissible: false,
          platform: TargetPlatform.android,
        ),
      );
      await _open(tester);
      await tester.tap(find.byKey(_grabber));
      await tester.pumpAndSettle();
      expect(_rect(tester).top, 62);
      // Down from the full stop to 300 at a steady 1500 px/s, longer than
      // the velocity tracker's 100ms window: nearest the half stop, the fling
      // moves one stop on, to dismissed, which a non-dismissible sheet
      // settles at the half stop instead. The top leaves at 1500 px/s.
      await _release(tester, 300, speed: 1500, settle: false);
      await tester.pump();
      var elapsed = Duration.zero;
      for (final step in const [8, 8, 16]) {
        final d = Duration(milliseconds: step);
        await tester.pump(d);
        elapsed += d;
        expect(
          _rect(tester).top,
          closeTo(springFrom(m3Default, 300, _half.top, 1500, elapsed), 0.5),
          reason: 'top at ${elapsed.inMilliseconds}ms',
        );
      }
      await tester.pumpAndSettle();
      expect(_rect(tester).top, closeTo(_half.top, 1e-6));
    });

    testWidgets('the exit keeps the web cubic over --dur-out-far', (
      tester,
    ) async {
      _phone(tester);
      await tester.pumpWidget(
        _app(result: _Result(), platform: TargetPlatform.android),
      );
      await _open(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 78));
      // Half the 156ms exit on the standard ease: the whole sheet's travel
      // below the window, 874 - 414.8528, times the eased share.
      expect(
        _rect(tester).top,
        closeTo(
          _half.top + (874 - _half.top) * webStandard.transform(0.5),
          1e-3,
        ),
      );
    });
  });

  group('motion', () {
    testWidgets('it slides up from below the screen', (tester) async {
      _phone(tester);
      await tester.pumpWidget(
        _app(result: _Result(), platform: TargetPlatform.linux),
      );
      await tester.tap(find.text('Open'));
      await tester.pump();
      // The whole sheet starts below the window: 874 - 414.8528 down.
      expect(_rect(tester).top, 874);
      await tester.pump(const Duration(milliseconds: 130));
      expect(_rect(tester).top, lessThan(874));
      expect(_rect(tester).top, greaterThan(414.8528));
      await tester.pumpAndSettle();
      expect(_rect(tester).top, closeTo(414.8528, 1e-6));
    });

    testWidgets('it leaves downward and is gone after --dur-out-far', (
      tester,
    ) async {
      _phone(tester);
      await tester.pumpWidget(_app(result: _Result()));
      await _open(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 78));
      expect(_rect(tester).top, greaterThan(414.8528));
      await tester.pump(const Duration(milliseconds: 70));
      expect(find.byKey(_pane), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 10));
      expect(find.byKey(_pane), findsNothing);
    });

    for (final os in [false, true]) {
      testWidgets('reduced motion fades it in place over --dur-near and '
          'settles without moving${os ? ' (the OS flag)' : ''}', (
        tester,
      ) async {
        if (os) osRemoveAnimations(tester);
        _phone(tester);
        await tester.pumpWidget(_app(result: _Result(), reduceMotion: true));
        await tester.tap(find.text('Open'));
        await tester.pump();
        expect(_rect(tester).top, closeTo(414.8528, 1e-6));
        await tester.pump(const Duration(milliseconds: 90));
        final opacity = tester.widget<Opacity>(
          find.byKey(const ValueKey('cloudySheetOpacity')),
        );
        expect(opacity.opacity, greaterThan(0));
        expect(opacity.opacity, lessThan(1));
        await tester.pump(const Duration(milliseconds: 90));
        expect(
          tester
              .widget<Opacity>(find.byKey(const ValueKey('cloudySheetOpacity')))
              .opacity,
          1,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(_grabber));
        await tester.pump();
        expect(_rect(tester).top, 62);
      });
    }

    for (final (name, platform, reduce) in const [
      ('linux', TargetPlatform.linux, false),
      ('android', TargetPlatform.android, false),
      ('reduced motion', TargetPlatform.linux, true),
    ]) {
      testWidgets('$name: popped 100ms into its entrance it leaves from the '
          'pose on screen, with no jump', (tester) async {
        _phone(tester);
        final result = _Result();
        await tester.pumpWidget(
          _app(result: result, platform: platform, reduceMotion: reduce),
        );
        double opacity() => tester
            .widget<Opacity>(find.byKey(const ValueKey('cloudySheetOpacity')))
            .opacity;
        double scrim() => tester
            .widget<ColoredBox>(find.byKey(const ValueKey('cloudyScrim')))
            .color
            .a;
        await tester.tap(find.text('Open'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        final top = _rect(tester).top;
        final fade = opacity();
        final ground = scrim();
        if (reduce) {
          expect(fade, inExclusiveRange(0, 1));
        } else {
          expect(top, inExclusiveRange(414.8528, 874));
        }
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await tester.pump();
        expect(_rect(tester).top, closeTo(top, 0.5));
        expect(opacity(), closeTo(fade, 0.01));
        expect(scrim(), closeTo(ground, 0.01));
        // Then it keeps leaving: lower (or fainter, under reduced motion)
        // every frame, and gone in the end.
        var lastTop = top;
        var lastFade = fade;
        for (var i = 0; i < 3; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          if (reduce) {
            expect(opacity(), lessThan(lastFade));
          } else {
            expect(_rect(tester).top, greaterThan(lastTop));
          }
          lastTop = _rect(tester).top;
          lastFade = opacity();
        }
        await tester.pumpAndSettle();
        expect(find.byKey(_pane), findsNothing);
        expect(result.done, isTrue);
      });
    }

    for (final platform in const [
      TargetPlatform.linux,
      TargetPlatform.android,
    ]) {
      testWidgets('${platform.name}: an ordinary pop fades the scrim out '
          'across the whole exit, from its first frame', (tester) async {
        _phone(tester);
        await tester.pumpWidget(_app(result: _Result(), platform: platform));
        await _open(tester);
        double scrim() => tester
            .widget<ColoredBox>(find.byKey(const ValueKey('cloudyScrim')))
            .color
            .a;
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await tester.pump();
        var last = scrim();
        var frames = 0;
        while (find.byKey(_pane).evaluate().isNotEmpty) {
          await tester.pump(const Duration(milliseconds: 16));
          if (find.byKey(_pane).evaluate().isEmpty) break;
          final now = scrim();
          expect(now, lessThan(last), reason: 'scrim at frame $frames');
          last = now;
          frames++;
        }
        expect(frames, greaterThan(3));
      });
    }

    // An opaque route pushed over a leaving sheet unmounts its barrier, whose
    // overlay entry keeps no state; the remounted scrim carries on with the
    // exit the pop started: the pop's scrim faded on the standard curve over
    // the full --dur-out-far.
    for (final (name, entrance) in const [
      ('at rest', null),
      ('100ms into its entrance', Duration(milliseconds: 100)),
    ]) {
      testWidgets('popped $name, an opaque route pushed and removed 20ms into '
          'the pop leaves the scrim on the exit', (tester) async {
        _phone(tester);
        await tester.pumpWidget(
          _app(result: _Result(), platform: TargetPlatform.linux),
        );
        double scrim() => tester
            .widget<ColoredBox>(find.byKey(const ValueKey('cloudyScrim')))
            .color
            .a;
        if (entrance == null) {
          await _open(tester);
        } else {
          await tester.tap(find.text('Open'));
          await tester.pump();
          await tester.pump(entrance);
        }
        final ground = scrim();
        final navigator = tester.state<NavigatorState>(find.byType(Navigator))
          ..pop();
        await tester.pump();
        expect(scrim(), closeTo(ground, 1e-6), reason: 'on the pop frame');
        await tester.pump(const Duration(milliseconds: 20));
        final cover = PageRouteBuilder<void>(
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
          pageBuilder: (_, _, _) => const ColoredBox(color: Color(0xFF000000)),
        );
        navigator.push(cover);
        await tester.pump();
        expect(
          find.byKey(const ValueKey('cloudyScrim'), skipOffstage: false),
          findsNothing,
          reason: 'the barrier unmounts under an opaque route',
        );
        navigator.removeRoute(cover);
        var elapsed = const Duration(milliseconds: 20);
        for (final step in const [0, 16, 32, 50]) {
          final d = Duration(milliseconds: step);
          await tester.pump(d);
          elapsed += d;
          final t = elapsed.inMicroseconds / CloudyMotion.outFar.inMicroseconds;
          expect(
            scrim(),
            closeTo(ground * (1 - webStandard.transform(math.min(1, t))), 1e-6),
            reason: 'scrim ${elapsed.inMilliseconds}ms into the exit',
          );
        }
        await tester.pumpAndSettle();
        expect(find.byKey(_pane), findsNothing);
      });
    }

    for (final os in [false, true]) {
      testWidgets('reduced motion: the exit fades over its whole length, as '
          'the entrance does${os ? ' (the OS flag)' : ''}', (tester) async {
        _phone(tester);
        if (os) osRemoveAnimations(tester);
        await tester.pumpWidget(_app(result: _Result(), reduceMotion: true));
        await _open(tester);
        final exit = ModalRoute.of(tester.element(find.byKey(_pane)))!
            .reverseTransitionDuration;
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await tester.pump();
        await tester.pump(exit ~/ 2);
        // `fade-out` across the whole exit, on ease.
        expect(
          tester
              .widget<Opacity>(find.byKey(const ValueKey('cloudySheetOpacity')))
              .opacity,
          closeTo(1 - CloudyMotion.standard.transform(0.5), 1e-6),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(_pane), findsNothing);
      });
    }

    testWidgets('an app that forces motion on under the OS flag gets the '
        'whole exit move', (tester) async {
      _phone(tester);
      osRemoveAnimations(tester);
      await tester.pumpWidget(_app(result: _Result()));
      await _open(tester);
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pump();
      await tester.pump(CloudyMotion.outFar ~/ 2);
      // Mid-exit the sheet slides down unfaded: the move, not the reduced
      // fade.
      expect(
        tester
            .widget<Transform>(
              find.byKey(const ValueKey('cloudySheetTranslate')),
            )
            .transform
            .getTranslation()
            .y,
        greaterThan(0),
      );
      expect(
        tester
            .widget<Opacity>(find.byKey(const ValueKey('cloudySheetOpacity')))
            .opacity,
        1,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(_pane), findsNothing);
    });
  });

  group('the route', () {
    testWidgets('resolves to the value the content pops', (tester) async {
      _phone(tester);
      final result = _Result();
      await tester.pumpWidget(_app(result: result));
      await _open(tester);
      await tester.tap(find.text('Row 0'));
      await tester.pumpAndSettle();
      expect(result.value, 'row 0');
      expect(find.byKey(_pane), findsNothing);
    });

    for (final (name, close) in <(String, Future<void> Function(WidgetTester))>[
      ('a scrim tap', (t) => t.tapAt(const Offset(200, 300))),
      ('Escape', (t) => t.sendKeyEvent(LogicalKeyboardKey.escape)),
    ]) {
      testWidgets('$name closes it', (tester) async {
        _phone(tester);
        final result = _Result();
        await tester.pumpWidget(_app(result: result));
        await _open(tester);
        await close(tester);
        await tester.pumpAndSettle();
        expect(result.done, isTrue);
      });
    }

    testWidgets('a non-dismissible sheet stays for a scrim tap, Escape and a '
        'drag down, which snaps back to half', (tester) async {
      _phone(tester);
      final result = _Result();
      await tester.pumpWidget(_app(result: result, barrierDismissible: false));
      await _open(tester);
      await tester.tapAt(const Offset(200, 300));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await _slowDrag(tester, 302);
      expect(result.done, isFalse);
      expect(_rect(tester), rectMoreOrLessEquals(_half, epsilon: 1e-6));
    });

    for (final platform in const [
      TargetPlatform.android,
      TargetPlatform.iOS,
      TargetPlatform.linux,
    ]) {
      testWidgets('${platform.name}: system back leaves a non-dismissible '
          'sheet open', (tester) async {
        _phone(tester);
        final result = _Result();
        await tester.pumpWidget(
          _app(result: result, barrierDismissible: false, platform: platform),
        );
        await _open(tester);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(result.done, isFalse);
        expect(_rect(tester), rectMoreOrLessEquals(_half, epsilon: 1e-6));
      });

      final button = platform == TargetPlatform.android;
      testWidgets('${platform.name}: a committed back '
          '${button ? 'button' : 'gesture'} leaves a non-dismissible sheet '
          'open', (tester) async {
        _phone(tester);
        final result = _Result();
        await tester.pumpWidget(
          _app(result: result, barrierDismissible: false, platform: platform),
        );
        await _open(tester);
        await _back(tester, 'startBackGesture', button: button);
        await _back(
          tester,
          'updateBackGestureProgress',
          progress: 0.5,
          button: button,
        );
        await _back(tester, 'commitBackGesture');
        await tester.pumpAndSettle();
        expect(result.done, isFalse);
        expect(_rect(tester), rectMoreOrLessEquals(_half, epsilon: 1e-6));
      });
    }

    testWidgets("a drag down to dismiss honours the content's PopScope veto: "
        'the veto hears the attempt and the sheet snaps back to half', (
      tester,
    ) async {
      _phone(tester);
      final result = _Result();
      final invoked = <bool>[];
      await tester.pumpWidget(
        _app(
          result: result,
          builder: (context, controller) => PopScope<Object?>(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) => invoked.add(didPop),
            child: _rows(context, controller),
          ),
        ),
      );
      await _open(tester);
      await _slowDrag(tester, 302);
      expect(result.done, isFalse);
      expect(invoked, [false]);
      expect(_rect(tester), rectMoreOrLessEquals(_half, epsilon: 1e-6));
    });

    testWidgets('a drag held past the bottom of the screen lays the sheet out '
        'with no overflow', (tester) async {
      _phone(tester);
      await tester.pumpWidget(
        _app(result: _Result(), barrierDismissible: false),
      );
      await _open(tester);
      final drag = await tester.startGesture(
        tester.getCenter(find.byKey(_grabber)),
      );
      for (var i = 0; i < 30; i++) {
        await drag.moveBy(const Offset(0, 20));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(tester.takeException(), isNull);
      await drag.up();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_rect(tester), rectMoreOrLessEquals(_half, epsilon: 1e-6));
    });

    testWidgets('system back still removes a local history entry inside a '
        'non-dismissible sheet, leaving the sheet open', (tester) async {
      _phone(tester);
      final result = _Result();
      final log = <String>[];
      await tester.pumpWidget(
        _app(
          result: result,
          barrierDismissible: false,
          builder: (context, controller) =>
              _LocalEntry(log: log, child: _rows(context, controller)),
        ),
      );
      await _open(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(log, ['entry removed']);
      expect(result.done, isFalse);
      expect(_rect(tester), rectMoreOrLessEquals(_half, epsilon: 1e-6));
    });

    testWidgets('a scroll view swapped mid-drag leaves the sheet resting on a '
        'stop', (tester) async {
      _phone(tester);
      final swap = ValueNotifier<bool>(false);
      addTearDown(swap.dispose);
      await tester.pumpWidget(
        _app(
          result: _Result(),
          platform: TargetPlatform.android,
          builder: (context, controller) => ValueListenableBuilder<bool>(
            valueListenable: swap,
            builder: (context, value, _) => ListView(
              key: ValueKey('swap-$value'),
              controller: controller,
              children: [
                for (var i = 0; i < 40; i++)
                  SizedBox(height: 44, child: Text('Row $i')),
              ],
            ),
          ),
        ),
      );
      await _open(tester);
      final drag = await tester.startGesture(
        tester.getCenter(find.text('Row 2')),
      );
      for (var i = 0; i < 6; i++) {
        await drag.moveBy(const Offset(0, 12));
        await tester.pump(const Duration(milliseconds: 16));
      }
      swap.value = true;
      await tester.pump();
      await drag.up();
      await tester.pumpAndSettle();
      expect(_rect(tester), rectMoreOrLessEquals(_half, epsilon: 1e-6));
    });

    testWidgets('a drag dismissal while a route covers the sheet settles at '
        'half, leaving the cover', (tester) async {
      _phone(tester);
      final result = _Result();
      await tester.pumpWidget(_app(result: result));
      await _open(tester);
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(_grabber)),
      );
      for (var i = 0; i < 30; i++) {
        await gesture.moveBy(const Offset(0, 20));
        await tester.pump(const Duration(milliseconds: 16));
      }
      // A transparent route pushed over the sheet mid-drag: the drag must not
      // pop it.
      navigator.push(
        PageRouteBuilder<void>(
          opaque: false,
          pageBuilder: (_, _, _) => const Text('Pushed'),
        ),
      );
      await tester.pumpAndSettle();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.text('Pushed'), findsOneWidget);
      expect(result.done, isFalse);
      expect(_rect(tester), rectMoreOrLessEquals(_half, epsilon: 1e-6));
    });

    testWidgets('an error from a drag dismissal is reported, not dropped', (
      tester,
    ) async {
      _phone(tester);
      final result = _Result();
      await tester.pumpWidget(
        _app(
          result: result,
          builder: (context, controller) =>
              // The deprecated async veto is the only pop path that awaits.
              // ignore: deprecated_member_use
              WillPopScope(
                onWillPop: () async => throw StateError('veto failed'),
                child: _rows(context, controller),
              ),
        ),
      );
      await _open(tester);
      await _slowDrag(tester, 302);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isA<StateError>());
      expect(result.done, isFalse);
    });

    testWidgets('after a drag dismissal whose veto throws, the sheet rests on '
        'the half stop', (tester) async {
      _phone(tester);
      await tester.pumpWidget(
        _app(
          result: _Result(),
          builder: (context, controller) =>
              // The deprecated async veto is the only pop path that awaits.
              // ignore: deprecated_member_use
              WillPopScope(
                onWillPop: () async => throw StateError('veto failed'),
                child: _rows(context, controller),
              ),
        ),
      );
      await _open(tester);
      await _slowDrag(tester, 302);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isA<StateError>());
      expect(_rect(tester), rectMoreOrLessEquals(_half, epsilon: 1e-6));
    });

    testWidgets('a second drag-release while a pop veto is pending does not '
        'pop twice', (tester) async {
      _phone(tester);
      final result = _Result();
      var pops = 0;
      final confirm = Completer<bool>();
      addTearDown(() {
        if (!confirm.isCompleted) confirm.complete(true);
      });
      await tester.pumpWidget(
        _app(
          result: result,
          builder: (context, controller) =>
              // The deprecated async veto is the only pop path that awaits.
              // ignore: deprecated_member_use
              WillPopScope(
                onWillPop: () {
                  pops++;
                  return confirm.future;
                },
                child: _rows(context, controller),
              ),
        ),
      );
      await _open(tester);
      // A slow drag past the dismiss threshold, released with the veto pending.
      final drag = await tester.startGesture(
        tester.getCenter(find.byKey(_grabber)),
      );
      for (var i = 0; i < 40; i++) {
        await drag.moveBy(const Offset(0, 8));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await drag.up();
      await tester.pump();
      expect(pops, 1);
      // A second drag-release while the first pop awaits its veto.
      final again = await tester.startGesture(
        tester.getCenter(find.byKey(_grabber)),
      );
      for (var i = 0; i < 6; i++) {
        await again.moveBy(const Offset(0, 8));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await again.up();
      await tester.pumpAndSettle();
      expect(pops, 1);
      expect(result.done, isFalse);
      // The first veto resolves: it still never asked twice.
      confirm.complete(false);
      await tester.pumpAndSettle();
      expect(pops, 1);
      expect(result.done, isFalse);
    });
  });

  group('surface', () {
    testWidgets(
      "iOS glass: one static pane in Apple's own corner configuration, glass "
      'at the half stop; at the full stop 38 on top, square below, opaque '
      'surface-1',
      (tester) async {
        _phone(tester);
        final native = GlassNative(tester)..install();
        await tester.pumpWidget(_app(result: _Result()));
        await _open(tester);
        expect(glassViews, findsOneWidget);
        expect(find.byType(BackdropFilter), findsNothing);
        var pane = _sentPane(native);
        expect(pane['interactive'], isFalse);
        expect(pane['shape'], 'corners');
        // Apple's own: top `.fixed(38)`; bottom concentric with a 20 floor,
        // 26 standing in until native resolves it, off the tonal ladder.
        expect(pane['corners'], [
          {'radius': 38.0, 'concentric': false},
          {'radius': 38.0, 'concentric': false},
          {
            'radius': 26.0,
            'concentric': true,
            'minimum': 20.0,
            'inset': 8.0,
            'scale': 1.0,
          },
          {
            'radius': 26.0,
            'concentric': true,
            'minimum': 20.0,
            'inset': 8.0,
            'scale': 1.0,
          },
        ]);
        expect(pane['x'], 8.0);
        expect(pane['y']! as double, closeTo(414.8528, 1e-6));
        expect(pane['w'], 386.0);
        expect(pane['h']! as double, closeTo(451.1472, 1e-6));
        const p = cloudyMocha;
        expect((_paneDecoration(tester) as ShapeDecoration).color, p.glassTint);

        await tester.tap(find.byKey(_grabber));
        await tester.pumpAndSettle();
        pane = _sentPane(native);
        expect(pane['corners'], [
          {'radius': 38.0, 'concentric': false},
          {'radius': 38.0, 'concentric': false},
          {'radius': 0.0, 'concentric': false},
          {'radius': 0.0, 'concentric': false},
        ]);
        expect(
          [pane['x'], pane['y'], pane['w'], pane['h']],
          [0.0, 62.0, 402.0, 812.0],
        );
        expect((_paneDecoration(tester) as ShapeDecoration).color, p.surface1);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      'iOS glass: between the stops the opaque layer follows the extent',
      (tester) async {
        _phone(tester);
        GlassNative(tester).install();
        await tester.pumpWidget(_app(result: _Result()));
        await _open(tester);
        final gesture = await tester.startGesture(
          tester.getCenter(find.byKey(_grabber)),
        );
        // Past the 18px slop (the drag starts there), then up to the extent
        // 0.7778, halfway from half (0.5556) to full: its panel
        // 0.7778 x 812 = 631.5736 tall over a 4px float, its top at
        // 874 - 4 - 631.5736 = 238.4264, 176.4264 above the half top.
        await gesture.moveBy(const Offset(0, -20));
        await tester.pump();
        await gesture.moveBy(const Offset(0, -176.4264));
        await tester.pump();
        expect(_rect(tester).top, closeTo(238.4264, 1e-6));
        // Surface-1 at 0.5 over the 0xC7 tint: alpha 0.5 + 0.5 x 199/255.
        final color = (_paneDecoration(tester) as ShapeDecoration).color!;
        expect(color.a, closeTo(0.5 + 0.5 * 199 / 255, 0.003));
        await gesture.up();
        await tester.pumpAndSettle();
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      'iOS glass: the tint and the clip take the bottom corners native '
      'resolved',
      (tester) async {
        _phone(tester);
        GlassNative(tester)
          ..setPanesReply = ((panes) => {
            'radii': {
              for (final pane in panes['panes']! as List)
                (pane as Map)['id']: [38.0, 38.0, 54.0, 54.0],
            },
          })
          ..install();
        await tester.pumpWidget(_app(result: _Result()));
        await _open(tester);
        final shape =
            (_paneDecoration(tester) as ShapeDecoration).shape
                as RoundedRectangleBorder;
        expect(
          shape.borderRadius,
          const BorderRadius.only(
            topLeft: Radius.circular(38),
            topRight: Radius.circular(38),
            bottomLeft: Radius.circular(54),
            bottomRight: Radius.circular(54),
          ),
        );
        final clip = tester.widget<ClipRRect>(
          find
              .ancestor(
                of: find.text('Row 0'),
                matching: find.byType(ClipRRect),
              )
              .first,
        );
        expect(clip.borderRadius, shape.borderRadius);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets('iOS glass: between the stops the bottom radius falls from its '
        'half-stop value to square, never above it', (tester) async {
      _phone(tester);
      GlassNative(tester)
        ..setPanesReply = ((panes) => {
          'radii': {
            for (final pane
                in (panes['panes']! as List).cast<Map<Object?, Object?>>())
              pane['id']: [
                for (final corner
                    in (pane['corners']! as List).cast<Map<Object?, Object?>>())
                  _uiKitRadius(pane, corner),
              ],
          },
        })
        ..install();
      await tester.pumpWidget(_app(result: _Result()));
      await _open(tester);
      double bottom() =>
          ((_paneDecoration(tester) as ShapeDecoration).shape
                  as RoundedRectangleBorder)
              .borderRadius
              .resolve(TextDirection.ltr)
              .bottomLeft
              .x;
      // Apple's 54 (62 - 8) at the half stop.
      expect(bottom(), 54);
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(_grabber)),
      );
      // Halfway from half to full (the veil test's extent 0.7778): the
      // float is 4.
      await gesture.moveBy(const Offset(0, -20));
      await tester.pump();
      await gesture.moveBy(const Offset(0, -176.4264));
      await tester.pump();
      await tester.pump();
      expect(_rect(tester).left, closeTo(4, 1e-6));
      expect(bottom(), greaterThan(0));
      expect(bottom(), lessThan(54));
      await gesture.moveBy(const Offset(0, -200));
      await tester.pump();
      await tester.pump();
      expect(_rect(tester).top, 62);
      expect(bottom(), 0);
      await gesture.up();
      await tester.pumpAndSettle();
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets(
      'iOS glass: a malformed resolved reply is reported, never painted',
      (tester) async {
        _phone(tester);
        var replies = 0;
        GlassNative(tester)
          ..setPanesReply = ((panes) => replies++ > 0
              ? null
              : {
                  'radii': {
                    0: [33.0, 47.0],
                  },
                })
          ..install();
        await tester.pumpWidget(_app(result: _Result()));
        await _open(tester);
        expect(
          tester.takeException().toString(),
          'FormatException: setPanes resolved pane 0 to [33.0, 47.0]',
        );
        final shape =
            (_paneDecoration(tester) as ShapeDecoration).shape
                as RoundedRectangleBorder;
        expect(
          shape.borderRadius,
          const BorderRadius.only(
            topLeft: Radius.circular(38),
            topRight: Radius.circular(38),
            bottomLeft: Radius.circular(26),
            bottomRight: Radius.circular(26),
          ),
        );
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    for (final brightness in Brightness.values) {
      testWidgets(
        'tonal ${brightness.name}: surface-1 with --elev-float, --r-2 on top '
        'and --r-2 + 8 below at half, square below at full',
        (tester) async {
          _phone(tester);
          GlassNative(tester).install();
          await tester.pumpWidget(
            _app(result: _Result(), brightness: brightness),
          );
          await _open(tester);
          final p = brightness == Brightness.dark ? cloudyMocha : cloudyLatte;
          expect(find.byType(UiKitView), findsNothing);
          var box = _paneDecoration(tester) as BoxDecoration;
          expect(box.color, p.surface1);
          expect(box.boxShadow, p.elevFloat);
          expect(box.border, p.litEdge2);
          expect(
            box.borderRadius,
            // `--r-2` 20 on top, 20 + the 8 float below.
            const BorderRadius.vertical(
              top: Radius.circular(20),
              bottom: Radius.circular(28),
            ),
          );
          await tester.tap(find.byKey(_grabber));
          await tester.pumpAndSettle();
          box = _paneDecoration(tester) as BoxDecoration;
          expect(
            box.borderRadius,
            const BorderRadius.vertical(top: Radius.circular(20)),
          );
        },
        variant: TargetPlatformVariant.only(TargetPlatform.android),
      );
    }

    testWidgets(
      'macOS: the tonal sheet on its stops with its grabber, as on every '
      'desktop',
      (tester) async {
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = const Size(1280, 800);
        addTearDown(tester.view.reset);
        final native = GlassNative(tester)..install();
        await tester.pumpWidget(_app(result: _Result()));
        await _open(tester);
        expect(find.byKey(_grabber), findsOneWidget);
        expect(find.byKey(_pane), findsOneWidget);
        expect(find.byType(CloudyModalPanel), findsNothing);
        expect(native.viewCalls, isEmpty);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    );
  });

  // The SDK's split (`ModalBottomSheetRoute._getRouteLabel`): the dialog
  // label off Apple's platforms, an empty one on iOS and macOS.
  for (final (platform, label) in [
    (TargetPlatform.android, 'Dialog'),
    (TargetPlatform.iOS, ''),
    (TargetPlatform.macOS, ''),
  ]) {
    testWidgets('the route is named as Material names a sheet '
        '(${platform.name})', (tester) async {
      _phone(tester);
      final native = platform == TargetPlatform.android
          ? null
          : (GlassNative(tester)..install());
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(_app(result: _Result()));
      await _openOn(tester, native, platform);
      expect(
        tester.getSemantics(find.byKey(const ValueKey('cloudySheetRoute'))),
        isSemantics(label: label, scopesRoute: true, namesRoute: true),
      );
      semantics.dispose();
    }, variant: TargetPlatformVariant.only(platform));
  }
}
