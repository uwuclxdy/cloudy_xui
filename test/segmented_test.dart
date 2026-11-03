// CloudySegmented behaviour pins: semantics, the coarse tap floor, the ink
// pill's first-frame placement and its slide, keyboard activation, reduced
// motion, and the label family.
import 'dart:ui' show Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/focus_probe.dart';
import 'helpers/hit_ring.dart';
import 'helpers/spring_oracle.dart';

Widget _app(Widget child) {
  return MaterialApp(
    theme: buildCloudyTheme(),
    home: Center(child: child),
  );
}

Widget _appPlatform(TargetPlatform platform, Widget child) {
  return MaterialApp(
    theme: buildCloudyTheme().copyWith(platform: platform),
    home: Center(child: child),
  );
}

CloudySegmented _sample({
  int selectedIndex = 0,
  ValueChanged<int>? onSelected,
  bool autofocus = false,
}) {
  return CloudySegmented(
    segments: const ['7d', '30d', '90d'],
    selectedIndex: selectedIndex,
    onSelected: onSelected ?? (_) {},
    autofocus: autofocus,
  );
}

void main() {
  testWidgets('each segment announces selected, its label and not a button', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(_sample(selectedIndex: 1)));
    final selected = tester.getSemantics(find.byType(CloudyPress).at(1));
    expect(selected.flagsCollection.isSelected, Tristate.isTrue);
    expect(selected.flagsCollection.isButton, isFalse);
    expect(selected.label, '30d');
    final rest = tester.getSemantics(find.byType(CloudyPress).at(0));
    expect(rest.flagsCollection.isSelected, Tristate.isFalse);
    expect(rest.label, '7d');
    handle.dispose();
  });

  testWidgets('segments floor at 44 on coarse and 26.4 on fine', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    // Wide labels so every segment clears the 44 width too; the web's short
    // labels (7d) stay under 44 wide by design, which the web accepts.
    Widget wideSample() => CloudySegmented(
      segments: const ['Daily', 'Weekly', 'Monthly'],
      selectedIndex: 0,
      onSelected: (_) {},
    );
    final body = find.byType(CloudyPress).first;
    for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
      await tester.pumpWidget(_appPlatform(platform, wideSample()));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(body).height,
        CloudyControls.minTarget,
        reason: platform.name,
      );
      await expectLater(
        tester,
        meetsGuideline(iOSTapTargetGuideline),
        reason: platform.name,
      );
    }
    await tester.pumpWidget(_appPlatform(TargetPlatform.macOS, wideSample()));
    await tester.pumpAndSettle();
    expect(tester.getSize(body).height, closeTo(26.4, 0.01));
    handle.dispose();
  });

  testWidgets('the segment grows with the text scale and never clips', (
    tester,
  ) async {
    final body = find.byType(CloudyPress).first;
    double expected(double scale, {required bool coarse}) {
      final natural = 12 * scale * 1.2 + 12;
      return coarse && natural < CloudyControls.minTarget
          ? CloudyControls.minTarget
          : natural;
    }

    Future<void> pump(TargetPlatform platform, TextScaler scaler) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme().copyWith(platform: platform),
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: scaler),
              child: Center(child: _sample()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    for (final scale in [1.0, 1.3]) {
      await pump(TargetPlatform.macOS, TextScaler.linear(scale));
      expect(
        tester.getSize(body).height,
        closeTo(expected(scale, coarse: false), 0.01),
        reason: 'macOS ${scale}x',
      );
    }
    for (final scale in [1.0, 1.3]) {
      await pump(TargetPlatform.iOS, TextScaler.linear(scale));
      expect(
        tester.getSize(body).height,
        closeTo(expected(scale, coarse: true), 0.01),
        reason: 'iOS ${scale}x',
      );
    }
    // No clip at 2.5x: the box grows to the label line box plus 12.
    for (final platform in [TargetPlatform.macOS, TargetPlatform.iOS]) {
      final coarse = platform != TargetPlatform.macOS;
      await pump(platform, const TextScaler.linear(2.5));
      final box = tester.getSize(body).height;
      expect(box, closeTo(expected(2.5, coarse: coarse), 0.01));
      expect(
        tester.getSize(find.text('7d')).height,
        lessThanOrEqualTo(box),
        reason: '${platform.name} 2.5x label fits',
      );
    }
  });

  testWidgets(
    'the ink rests on the selected segment with no first-frame slide',
    (tester) async {
      await tester.pumpWidget(_app(_sample()));
      await tester.pump(); // second frame: the ink is placed, no slide
      final ink = find.byKey(const ValueKey('cloudySegmentedInk'));
      expect(ink, findsOneWidget);
      final inkRect = tester.getRect(ink);
      final seg0 = tester.getRect(find.byType(CloudyPress).at(0));
      expect(inkRect.left, closeTo(seg0.left, 0.01));
      expect(inkRect.top, closeTo(seg0.top, 0.01));
      expect(inkRect.width, closeTo(seg0.width, 0.01));
      expect(inkRect.height, closeTo(seg0.height, 0.01));
    },
  );

  testWidgets('selecting a new segment slides the ink onto it', (tester) async {
    var selected = 0;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => _sample(
            selectedIndex: selected,
            onSelected: (i) => setState(() => selected = i),
          ),
        ),
      ),
    );
    await tester.pump();
    final ink = find.byKey(const ValueKey('cloudySegmentedInk'));
    final seg0 = tester.getRect(find.byType(CloudyPress).at(0));
    expect(tester.getRect(ink).left, closeTo(seg0.left, 0.01));

    await tester.tap(find.byType(CloudyPress).at(2));
    await tester.pumpAndSettle();

    final seg2 = tester.getRect(find.byType(CloudyPress).at(2));
    expect(tester.getRect(ink).left, closeTo(seg2.left, 0.01));
    expect(tester.getRect(ink).width, closeTo(seg2.width, 0.01));
  });

  testWidgets('a selection change slides the pill between the two rects', (
    tester,
  ) async {
    var selected = 0;
    await tester.pumpWidget(
      _appPlatform(
        TargetPlatform.macOS,
        StatefulBuilder(
          builder: (context, setState) => _sample(
            selectedIndex: selected,
            onSelected: (i) => setState(() => selected = i),
          ),
        ),
      ),
    );
    await tester.pump();
    final ink = find.byKey(const ValueKey('cloudySegmentedInk'));
    final seg0 = tester.getRect(find.byType(CloudyPress).at(0));
    final seg2 = tester.getRect(find.byType(CloudyPress).at(2));

    await tester.tap(find.byType(CloudyPress).at(2));
    await tester.pump();
    await tester.pump(CloudyMotion.slide ~/ 2);
    final midLeft = tester.getRect(ink).left;
    expect(midLeft, greaterThan(seg0.left));
    expect(midLeft, lessThan(seg2.left));

    await tester.pumpAndSettle();
    expect(tester.getRect(ink).left, closeTo(seg2.left, 0.01));
  });

  testWidgets('a selection moved mid-slide starts from where the pill is', (
    tester,
  ) async {
    var selected = 0;
    await tester.pumpWidget(
      _appPlatform(
        TargetPlatform.macOS,
        StatefulBuilder(
          builder: (context, setState) => _sample(
            selectedIndex: selected,
            onSelected: (i) => setState(() => selected = i),
          ),
        ),
      ),
    );
    await tester.pump();
    final ink = find.byKey(const ValueKey('cloudySegmentedInk'));
    final seg0 = tester.getRect(find.byType(CloudyPress).at(0));
    final seg2 = tester.getRect(find.byType(CloudyPress).at(2));

    await tester.tap(find.byType(CloudyPress).at(2));
    await tester.pump();
    await tester.pump(CloudyMotion.slide ~/ 4);
    final midway = tester.getRect(ink);
    expect(midway.left, greaterThan(seg0.left));
    expect(midway.left, lessThan(seg2.left));

    // Back to the first segment before the slide lands: the new slide starts
    // at the pill's current place, never at the abandoned target.
    await tester.tap(find.byType(CloudyPress).at(0));
    await tester.pump();
    expect(tester.getRect(ink).left, closeTo(midway.left, 0.5));
    await tester.pumpAndSettle();
    expect(tester.getRect(ink).left, closeTo(seg0.left, 0.01));
  });

  testWidgets('android: the pill slides on the default spring', (tester) async {
    var selected = 0;
    await tester.pumpWidget(
      _appPlatform(
        TargetPlatform.android,
        StatefulBuilder(
          builder: (context, setState) => _sample(
            selectedIndex: selected,
            onSelected: (i) => setState(() => selected = i),
          ),
        ),
      ),
    );
    await tester.pump();
    final ink = find.byKey(const ValueKey('cloudySegmentedInk'));
    final from = tester.getRect(find.byType(CloudyPress).at(0));
    final to = tester.getRect(find.byType(CloudyPress).at(2));

    await tester.tap(find.byType(CloudyPress).at(2));
    await tester.pump();
    var elapsed = Duration.zero;
    for (final step in const [40, 40, 80, 80, 120]) {
      final d = Duration(milliseconds: step);
      await tester.pump(d);
      elapsed += d;
      final rect = tester.getRect(ink);
      final reason = 'at ${elapsed.inMilliseconds}ms';
      expect(
        rect.left,
        closeTo(springLerp(m3Default, from.left, to.left, elapsed), 0.01),
        reason: reason,
      );
      expect(
        rect.width,
        closeTo(springLerp(m3Default, from.width, to.width, elapsed), 0.01),
        reason: reason,
      );
    }
    await tester.pumpAndSettle();
    expect(tester.getRect(ink).left, closeTo(to.left, 0.01));
  });

  testWidgets('reduced motion lands the pill at once', (tester) async {
    var selected = 0;
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: StatefulBuilder(
              builder: (context, setState) => _sample(
                selectedIndex: selected,
                onSelected: (i) => setState(() => selected = i),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byType(CloudyPress).at(2));
    await tester.pump();
    final ink = tester.getRect(
      find.byKey(const ValueKey('cloudySegmentedInk')),
    );
    final seg2 = tester.getRect(find.byType(CloudyPress).at(2));
    expect(ink.left, closeTo(seg2.left, 0.01));
    expect(ink.width, closeTo(seg2.width, 0.01));
  });

  testWidgets('the ink tracks live geometry with no slide', (tester) async {
    var scale = 1.0;
    var firstLabel = '7d';
    var width = 400.0;
    final ink = find.byKey(const ValueKey('cloudySegmentedInk'));
    final seg0 = find.byType(CloudyPress).at(0);

    Future<void> pump() async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Center(
            child: SizedBox(
              width: width,
              child: CloudySegmented(
                segments: [firstLabel, '30d', '90d'],
                selectedIndex: 0,
                onSelected: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    void expectPillMatches() {
      expect(
        tester.getRect(ink).left,
        closeTo(tester.getRect(seg0).left, 0.01),
      );
      expect(tester.getRect(ink).top, closeTo(tester.getRect(seg0).top, 0.01));
      expect(
        tester.getRect(ink).width,
        closeTo(tester.getRect(seg0).width, 0.01),
      );
      expect(
        tester.getRect(ink).height,
        closeTo(tester.getRect(seg0).height, 0.01),
      );
    }

    await pump();
    expectPillMatches();

    scale = 1.3;
    await pump();
    expectPillMatches();

    firstLabel = '180d';
    await pump();
    expectPillMatches();

    width = 300.0;
    await pump();
    expectPillMatches();
  });

  testWidgets('tapping a segment reports its index', (tester) async {
    var tapped = -1;
    await tester.pumpWidget(_app(_sample(onSelected: (i) => tapped = i)));
    await tester.tap(find.byType(CloudyPress).at(2));
    expect(tapped, 2);
  });

  testWidgets('Enter and Space activate the focused segment', (tester) async {
    var selected = -1;
    await tester.pumpWidget(
      _app(_sample(autofocus: true, onSelected: (i) => selected = i)),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(selected, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(selected, 0);
  });

  testWidgets('no segment squash under disableAnimations', (tester) async {
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: _sample(),
          ),
        ),
      ),
    );
    await tester.pump();
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(CloudyPress).at(0)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final transform = tester
        .widget<Transform>(
          find.descendant(
            of: find.byType(CloudyPress).at(0),
            matching: find.byType(Transform),
          ),
        )
        .transform;
    expect(transform.storage[0], closeTo(1.0, 0.001));
    expect(transform.storage[5], closeTo(1.0, 0.001));
    await gesture.up();
  });

  testWidgets('the label never renders in a mono family', (tester) async {
    await tester.pumpWidget(_app(_sample()));
    final paragraph = tester.renderObject<RenderParagraph>(find.text('7d'));
    expect(paragraph.text.style!.fontFamily, CloudyType.sansFamily);
    expect(paragraph.text.style!.fontFamily, isNot(CloudyType.monoFamily));
  });

  testWidgets('the focus ring is 2px at a 3px offset', (tester) async {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    await tester.pumpWidget(_app(_sample(autofocus: true)));
    await tester.pumpAndSettle();
    final body = find
        .ancestor(
          of: find.text('7d'),
          matching: find.byType(AnimatedContainerPreserved),
        )
        .first;
    final box = tester.getSize(body);
    final ring = find.ancestor(of: body, matching: find.byType(CustomPaint));
    // The segment's corners are the track's 14px less its 3px padding: 11,
    // and the outline's edges round at 11 + 3 and 11 + 5.
    expect(
      tester.renderObject(ring.first),
      paints..drrect(
        outer: RRect.fromRectAndRadius(
          (Offset.zero & box).inflate(5),
          const Radius.circular(16),
        ),
        inner: RRect.fromRectAndRadius(
          (Offset.zero & box).inflate(3),
          const Radius.circular(14),
        ),
        color: cloudyMocha.accent,
      ),
    );
  });

  testWidgets('the ink pill paints the web selection look', (tester) async {
    await tester.pumpWidget(_app(_sample()));
    await tester.pump();
    final pill = tester.widget<Container>(
      find.byKey(const ValueKey('cloudySegmentedInk')),
    );
    final decoration = pill.decoration! as BoxDecoration;
    expect(decoration.color, cloudyMocha.surface1);
    expect(decoration.border, cloudyMocha.litEdge);
    expect(decoration.boxShadow, hasLength(1));
  });

  test('a selectedIndex outside the segments throws', () {
    expect(
      () => CloudySegmented(
        segments: const ['a'],
        selectedIndex: 1,
        onSelected: (_) {},
      ),
      throwsAssertionError,
    );
  });

  testWidgets('android: a segment takes a tap in its 48 ring under the '
      'router; iOS keeps the box', (tester) async {
    final picked = <int>[];
    await expectAndroidRing(
      tester,
      build: () => CloudySegmented(
        segments: const ['Daily', 'Weekly', 'Monthly'],
        selectedIndex: 1,
        onSelected: picked.add,
      ),
      box: find.byType(CloudyPress).first,
      height: CloudyControls.minTarget,
      count: () => picked.length,
    );
    expect(picked, everyElement(0));
  });

  testWidgets("android: a short segment's ring never takes its neighbour's "
      'box', (tester) async {
    int? picked;
    await tester.pumpWidget(
      routedApp(
        TargetPlatform.android,
        CloudySegmented(
          segments: const ['1d', '7d', '30d'],
          selectedIndex: 2,
          onSelected: (i) => picked = i,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final first = tester.getRect(find.byType(CloudyPress).at(0));
    final second = tester.getRect(find.byType(CloudyPress).at(1));
    // Both are under 48 wide, 2px apart: each ring reaches into the other.
    expect(first.width, lessThan(androidTarget));
    expect(second.width, lessThan(androidTarget));
    expect(second.left - first.right, closeTo(2, 0.01));
    for (final (point, owner) in [
      (Offset(first.right - 1, first.center.dy), 0),
      (Offset(second.left + 1, second.center.dy), 1),
      (Offset(first.center.dx, first.top - 1), 0),
    ]) {
      picked = null;
      await tester.tapAt(point);
      await tester.pumpAndSettle();
      expect(picked, owner, reason: '$point');
    }
  });

  group('the focus keyline on a card', () {
    Rect segment(WidgetTester tester, String label) => tester.getRect(
      find
          .ancestor(
            of: find.text(label),
            matching: find.byType(AnimatedContainerPreserved),
          )
          .first,
    );

    // `.tabs-boxed-wrap.has-ink .tab-box.active { box-shadow: none }`
    // outranks the base `:focus-visible` keyline: the focused selection
    // keeps the ink pill's own edge and shadow, the ring alone around it.
    testWidgets('the focused selection shows the ink pill, no keyline', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(cloudyProbeGround(ground: cloudyMocha.surface1, child: _sample())),
      );
      await tester.pumpAndSettle();
      final box = segment(tester, '7d');
      // Inside the pill, before the label's 12px padding; then 1px out.
      final inside = Offset(box.left + 4.5, box.center.dy);
      final out = Offset(box.left - 0.5, box.center.dy);
      final [rest] = await cloudyProbePixels(tester, [out]);
      cloudyProbeFocus(tester, find.text('7d'));
      await tester.pumpAndSettle();
      final [fill, rim] = await cloudyProbePixels(tester, [inside, out]);
      expect(fill, cloudyArgb(cloudyMocha.surface1));
      expect(rim, cloudyArgb(rest));
    });

    testWidgets('a focused segment off the pill shows the track, bg only on '
        'the 1px rim', (tester) async {
      await tester.pumpWidget(
        _app(cloudyProbeGround(ground: cloudyMocha.surface1, child: _sample())),
      );
      cloudyProbeFocus(tester, find.text('30d'));
      await tester.pumpAndSettle();
      final box = segment(tester, '30d');
      final [fill, rim] = await cloudyProbePixels(tester, [
        Offset(box.left + 4.5, box.center.dy),
        Offset(box.left - 0.5, box.center.dy),
      ]);
      expect(fill, cloudyArgb(cloudyMocha.well));
      expect(rim, cloudyArgb(cloudyMocha.bg));
    });
  });
}
