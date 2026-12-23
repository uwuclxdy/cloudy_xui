// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyTabBar pins: one floating capsule centred over the home indicator, a
// float gap above it; each item a `.tab-box` (6px 12px padding, the coarse
// 44px floor) holding its icon over its 12/1.2 label; the selection reported
// by index; one semantics node per item, selected, named by its label with
// the badge; the items spread evenly across the capsule (the reference
// shots), the selection on one shared `--well` pill that slides from the old
// item to the new one (the web's boxed-tabs ink) and fades between the two
// rects under reduced motion; the capsule on the panel material; the glass /
// tonal swap in place; the page-colour fade under
// the bar, pointer-transparent. The expected numbers are worked by hand from
// the web's rules.
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/bar_item.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart'
    show RenderParagraph, RenderRepaintBoundary, RenderTransform;
import 'package:flutter/services.dart'
    show PlatformException, StandardMethodCodec;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/bar_samples.dart';
import 'helpers/focus_probe.dart';
import 'helpers/glass_native.dart';
import 'helpers/haptics.dart';
import 'helpers/oklab.dart';
import 'helpers/os_flags.dart';
import 'helpers/pose.dart';
import 'helpers/spring_oracle.dart';

// The web's slide curve, written from `.tabs-boxed-ink`'s transform
// transition.
const Cubic _webSlide = Cubic(0, 0.85, 0.35, 1);

final Finder _bar = find.byType(CloudyTabBar);
Finder _item(int i) => find.byKey(ValueKey('cloudyTabBarItem$i'));
final Finder _pill = find.byKey(const ValueKey('cloudyTabBarPill'));
final Finder _capsule = find.descendant(
  of: _bar,
  matching: find.byType(CloudyGlassPane),
);
final Finder _body = find.byKey(const ValueKey('probeBody'));

BoxDecoration? _fill(WidgetTester tester, int i) =>
    tester
            .widget<AnimatedContainer>(
              find.byKey(ValueKey('cloudyTabBarHoverFill$i')),
            )
            .decoration
        as BoxDecoration?;

/// A hover fill that paints nothing: the clear box an unhovered or selected
/// item keeps, so a hover change fades its colour instead of adding a box.
final Matcher _clearFill = isA<BoxDecoration>()
    .having((d) => d.color, 'color', isNull)
    .having((d) => d.border, 'border', isNull)
    .having((d) => d.boxShadow, 'boxShadow', isNull)
    .having((d) => d.gradient, 'gradient', isNull)
    .having((d) => d.image, 'image', isNull);

Color? _pillColor(WidgetTester tester) =>
    (tester.widget<DecoratedBox>(_pill).decoration as BoxDecoration).color;

/// [home] with reduced motion forced on through `MediaQuery`, the way an app
/// swaps the slide for the fade.
Widget _reduceApp(Widget home) => MaterialApp(
  theme: buildCloudyTheme(),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: true),
    child: child!,
  ),
  home: home,
);

/// [home] with motion forced on: the OS remove-animations flag stays set
/// ([osRemoveAnimations] before pumping) while `MediaQuery` reads it off, as
/// an app overriding Android's setting does.
Widget _forcedApp(Widget home) => MaterialApp(
  theme: buildCloudyTheme(),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: false),
    child: child!,
  ),
  home: home,
);

// The web's `--ease`, written from tokens.css: the curve a fade keeps.
const Cubic _tintEase = Cubic(0.2, 0, 0, 1);

/// A repaint boundary the pixel tests snapshot by key.
const Key _probe = ValueKey('pixelProbe');

/// The window's pixels through [probe]'s repaint boundary, at the 1x ratio
/// [sizeWindow] sets.
Future<Color Function(int x, int y)> _pixels(
  WidgetTester tester,
  Key probe,
) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(probe),
  );
  late final ByteData data;
  late final int width;
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    data = (await image.toByteData())!;
    width = image.width;
    image.dispose();
  });
  Color pixel(int x, int y) {
    final i = (y * width + x) * 4;
    return Color.fromARGB(
      data.getUint8(i + 3),
      data.getUint8(i),
      data.getUint8(i + 1),
      data.getUint8(i + 2),
    );
  }

  return pixel;
}

/// [actual] against [expected], within [tolerance] per 8-bit channel.
void _expectNear(
  Color actual,
  Color expected, {
  String? reason,
  int tolerance = 2,
}) {
  int ch(Color c, int shift) => (c.toARGB32() >> shift) & 0xFF;
  for (final shift in [16, 8, 0]) {
    expect(
      (ch(actual, shift) - ch(expected, shift)).abs(),
      lessThanOrEqualTo(tolerance),
      reason:
          '$reason: ${actual.toARGB32().toRadixString(16)} vs '
          '${expected.toARGB32().toRadixString(16)}',
    );
  }
}

/// How much of [pixel] a fill of [fill] covers over [ground], 0 to 1, read
/// over all three channels.
double _coverage(Color pixel, Color fill, Color ground) {
  int ch(Color c, int shift) => (c.toARGB32() >> shift) & 0xFF;
  var over = 0;
  var full = 0;
  for (final shift in [16, 8, 0]) {
    over += ch(pixel, shift) - ch(ground, shift);
    full += ch(fill, shift) - ch(ground, shift);
  }
  return over / full;
}

/// [pixel]'s three 8-bit channels summed: a darker pixel reads lower.
int _level(Color pixel) {
  final argb = pixel.toARGB32();
  return ((argb >> 16) & 0xFF) + ((argb >> 8) & 0xFF) + (argb & 0xFF);
}

/// Where a fill's painted edge falls on a line of pixels, from [inside], a
/// pixel the fill covers whole, toward [outside], one it leaves bare: the
/// [cover]ed share of the pixels between places the edge to a fraction of a
/// pixel.
double _paintedEdge(double Function(int) cover, int inside, int outside) {
  final step = outside > inside ? 1 : -1;
  var covered = 0.0;
  for (var i = inside; i != outside; i += step) {
    covered += cover(i);
  }
  return step > 0 ? inside + covered : inside + 1 - covered;
}

/// The hover fill's colour [eased] of the way through a fade from [from] to
/// [to] alpha, surface-2 throughout, painted over the capsule's ground.
Color _fillOverGround(double from, double to, double eased) => Color.alphaBlend(
  oklabLerp(
    cloudyMocha.surface2.withValues(alpha: from),
    cloudyMocha.surface2.withValues(alpha: to),
    eased,
  ),
  cloudyMocha.surface1,
);

/// Counts every frame it paints.
class _PaintCounter extends CustomPainter {
  /// The paints so far.
  int paints = 0;

  @override
  void paint(Canvas canvas, Size size) {
    paints++;
  }

  @override
  bool shouldRepaint(covariant _PaintCounter oldDelegate) => false;
}

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets('the capsule floats 8px over the home indicator, the body '
      'padded by inset + capsule + gap', (tester) async {
    sizeWindow(tester);
    final probe = BodyProbe();
    await tester.pumpWidget(
      barApp(
        CloudyScaffold(
          tabBar: CloudyTabBar(
            items: tabItems,
            selectedIndex: 0,
            onSelected: (_) {},
          ),
          body: probeBody(probe),
        ),
      ),
    );
    // Item: 6 + 20 icon + 4 + 12 x 1.2 label + 6 = 50.4; capsule 3 + 50.4 + 3.
    final capsule = tester.getRect(_capsule);
    expect(capsule.height, closeTo(56.4, 1e-9));
    expect(capsule.bottom, 844 - 34 - 8);
    expect(capsule.center.dx, 195);
    expect(probe.data!.padding.bottom, closeTo(34 + 56.4 + 8, 1e-9));
    expect(probe.data!.padding.top, 47);
    expect(probe.data!.viewPadding, const EdgeInsets.only(top: 47, bottom: 34));
    expect(tester.getRect(_body), const Rect.fromLTWH(0, 0, 390, 844));
    // The capsule spans the window less 16px each side (4 x 96 + 6 = 390 is
    // wider than the 358 room): the items spread evenly, (358 - 6 - 3 x 2) / 4
    // = 86.5 each, 2px apart, 3px in from the capsule.
    expect(capsule.width, 358);
    for (var i = 0; i < 4; i++) {
      expect(tester.getSize(_item(i)).width, 86.5);
    }
    expect(tester.getRect(_item(0)).left, capsule.left + 3);
    expect(tester.getRect(_item(1)).left, tester.getRect(_item(0)).right + 2);
    expect(tester.getRect(_item(3)).right, capsule.right - 3);
  });

  testWidgets('focus rings an item over the bg keyline; the selected one '
      'drops it', (tester) async {
    sizeWindow(tester);
    await tester.pumpWidget(
      barApp(
        CloudyScaffold(
          tabBar: CloudyTabBar(
            items: tabItems,
            selectedIndex: 0,
            onSelected: (_) {},
          ),
          body: const SizedBox.expand(),
        ),
      ),
    );
    Finder body(int i) => find.descendant(
      of: _item(i),
      matching: find.byKey(const ValueKey('cloudyTabBarItemBody')),
    );
    // `.tab-box.active`'s own box-shadow (none under `.has-ink`) outranks
    // the base keyline on the selection alone; the ring is the shared 2px at
    // a 3px offset.
    for (final (i, keyline) in [(0, false), (1, true)]) {
      cloudyProbeFocus(tester, body(i));
      await tester.pumpAndSettle();
      final p = CloudyTokens.of(tester.element(body(i))).palette;
      final box = tester.getSize(body(i));
      final ring = find
          .ancestor(of: body(i), matching: find.byType(CustomPaint))
          .first;
      final accent = RRect.fromRectAndRadius(
        (Offset.zero & box).inflate(5),
        const Radius.circular(CloudyRadii.pill + 5),
      );
      final pattern = keyline
          ? (paints
              ..drrect(
                outer: RRect.fromRectAndRadius(
                  (Offset.zero & box).inflate(1),
                  const Radius.circular(CloudyRadii.pill + 1),
                ),
                inner: RRect.fromRectAndRadius(
                  Offset.zero & box,
                  const Radius.circular(CloudyRadii.pill),
                ),
                color: p.bg,
              )
              ..drrect(outer: accent, color: p.accent))
          : (paints..drrect(outer: accent, color: p.accent));
      expect(tester.renderObject(ring), pattern, reason: 'item $i');
    }
  });

  testWidgets('a top bar and a tab bar: both paddings, the body still full', (
    tester,
  ) async {
    sizeWindow(tester);
    final probe = BodyProbe();
    await tester.pumpWidget(
      barApp(
        CloudyScaffold(
          topBar: fullTopBar(),
          tabBar: CloudyTabBar(
            items: tabItems,
            selectedIndex: 0,
            onSelected: (_) {},
          ),
          body: probeBody(probe),
        ),
      ),
    );
    expect(probe.data!.padding.top, 47 + 52);
    expect(probe.data!.padding.bottom, closeTo(34 + 56.4 + 8, 1e-9));
    expect(tester.getRect(_body), const Rect.fromLTWH(0, 0, 390, 844));
  });

  testWidgets('the label grows with the text scale: 12 x 1.3 x 1.2', (
    tester,
  ) async {
    sizeWindow(tester);
    final probe = BodyProbe();
    await tester.pumpWidget(
      barApp(livePage(probe: probe), scaler: const TextScaler.linear(1.3)),
    );
    // 6 + 20 + 4 + 18.72 + 6 = 54.72; the capsule 60.72.
    expect(tester.getSize(_item(0)).height, closeTo(54.72, 1e-9));
    expect(probe.data!.padding.bottom, closeTo(34 + 60.72 + 8, 1e-9));
  });

  testWidgets('a tap reports its index; the app moves the selection', (
    tester,
  ) async {
    sizeWindow(tester);
    final picked = <int>[];
    await tester.pumpWidget(barApp(livePage(picked: picked)));
    await tester.tap(_item(2));
    await tester.pumpAndSettle();
    await tester.tap(_item(1));
    await tester.pumpAndSettle();
    expect(picked, [2, 1]);
  });

  testWidgets('one node per item: selected, named by label and badge', (
    tester,
  ) async {
    sizeWindow(tester);
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(barApp(livePage(initial: 1)));
    final presses = find.descendant(
      of: _bar,
      matching: find.byType(CloudyPress),
    );
    expect(presses, findsNWidgets(4));
    final labels = <String>[];
    for (var i = 0; i < 4; i++) {
      final node = tester.getSemantics(presses.at(i));
      labels.add(node.label);
      expect(
        node.flagsCollection.isSelected,
        i == 1 ? Tristate.isTrue : Tristate.isFalse,
      );
      expect(node.flagsCollection.isButton, isFalse);
    }
    expect(labels, ['Home', 'Inbox 3', 'Files', 'You']);
    handle.dispose();
  });

  testWidgets('the 44px floor at a small text scale, both tap guidelines', (
    tester,
  ) async {
    sizeWindow(tester);
    final handle = tester.ensureSemantics();
    const tiny = [
      CloudyTabBarItem(icon: CloudyIcons.grid, label: 'A'),
      CloudyTabBarItem(icon: CloudyIcons.bell, label: 'B'),
    ];
    // At 0.5x the 6px label leaves 6 + 20 + 4 + 7.2 + 6 = 43.2, floored to
    // 44 on a coarse pointer; two items at most 96 wide spread to
    // (2 x 96 + 6 - 6 - 2) / 2 = 95.
    for (final platform in [TargetPlatform.android, TargetPlatform.linux]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme().copyWith(platform: platform),
          builder: (context, child) => CloudyHitAreaRouter(
            child: MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(0.5)),
              child: child!,
            ),
          ),
          home: livePage(items: tiny),
        ),
      );
      await tester.pumpAndSettle();
      final expected = platform == TargetPlatform.android
          ? const Size(95, 44)
          : const Size(95, 43.2);
      expect(tester.getSize(_item(0)).width, expected.width);
      expect(
        tester.getSize(_item(0)).height,
        closeTo(expected.height, 1e-9),
        reason: platform.name,
      );
      if (platform == TargetPlatform.android) {
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      }
    }
    handle.dispose();
  });

  testWidgets('tonal: the panel capsule on surface-1, the selected item on '
      'the --well pill', (tester) async {
    sizeWindow(tester);
    await tester.pumpWidget(barApp(livePage()));
    final pane = tester.widget<CloudyGlassPane>(_capsule);
    expect(pane.material, CloudyGlassMaterial.panel);
    expect(pane.tonal, cloudyMocha.surface1);
    expect(pane.tonalBorder, isNull);
    expect(pane.tonalRadius, CloudyRadii.pillAll);
    // The pill paints the selection (`.tabs-boxed-wrap.has-ink` drops the
    // segment's own fill); the items keep only the hover tint.
    expect(_fill(tester, 0), _clearFill);
    expect(_pillColor(tester), cloudyMocha.well);
    expect(_fill(tester, 1)?.color, isNull);
    expect(find.byType(UiKitView), findsNothing);
    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('the count chip: surface-2 / text-3 at rest; on the selected '
      "item its label on the item's own pill", (tester) async {
    sizeWindow(tester);
    Finder chip() => find.byKey(const ValueKey('cloudyTabBarBadge1'));
    Color label() => tester
        .widget<Text>(find.descendant(of: chip(), matching: find.text('3')))
        .style!
        .color!;
    await tester.pumpWidget(barApp(livePage()));
    var box = tester.widget<Container>(chip()).decoration! as BoxDecoration;
    expect(box.color, cloudyMocha.surface2);
    expect(label(), cloudyMocha.text3);
    await tester.tap(_item(1));
    await tester.pumpAndSettle();
    box = tester.widget<Container>(chip()).decoration! as BoxDecoration;
    expect(box.color, isNull);
    expect(label(), CloudyMix.accentLabel(cloudyMocha));
  });

  group('the sliding pill', () {
    testWidgets(
      'a selection slides one pill from the old item to the new one on the '
      'slide clock',
      (tester) async {
        sizeWindow(tester);
        await tester.pumpWidget(
          barApp(livePage(), platform: TargetPlatform.macOS),
        );
        final from = tester.getRect(_item(0));
        final to = tester.getRect(_item(2));
        await tester.tap(_item(2));
        await tester.pump();
        for (final ms in [110, 220, 330]) {
          await tester.pump(const Duration(milliseconds: 110));
          final pill = tester.getRect(_pill);
          expect(
            pill,
            rectMoreOrLessEquals(
              Rect.lerp(from, to, _webSlide.transform(ms / 440))!,
              epsilon: 0.05,
            ),
            reason: 'at ${ms}ms',
          );
        }
        await tester.pumpAndSettle();
        expect(tester.getRect(_pill), rectMoreOrLessEquals(to));
      },
    );

    testWidgets('android slides the pill on the default spring', (
      tester,
    ) async {
      sizeWindow(tester);
      await tester.pumpWidget(barApp(livePage()));
      final from = tester.getRect(_item(0));
      final to = tester.getRect(_item(2));
      await tester.tap(_item(2));
      await tester.pump();
      var elapsed = Duration.zero;
      for (final step in const [40, 40, 80, 80, 120]) {
        final d = Duration(milliseconds: step);
        await tester.pump(d);
        elapsed += d;
        final pill = tester.getRect(_pill);
        expect(
          pill,
          rectMoreOrLessEquals(
            Rect.fromLTRB(
              springLerp(m3Default, from.left, to.left, elapsed),
              from.top,
              springLerp(m3Default, from.right, to.right, elapsed),
              from.bottom,
            ),
            epsilon: 0.05,
          ),
          reason: 'at ${elapsed.inMilliseconds}ms',
        );
      }
      await tester.pumpAndSettle();
      expect(tester.getRect(_pill), rectMoreOrLessEquals(to));
    });

    testWidgets('the pill places with no motion on the first frame', (
      tester,
    ) async {
      sizeWindow(tester);
      await tester.pumpWidget(barApp(livePage(initial: 1)));
      final to = tester.getRect(_item(1));
      expect(tester.getRect(_pill), rectMoreOrLessEquals(to));
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.getRect(_pill), rectMoreOrLessEquals(to));
    });

    testWidgets('a width change lands the pill with no slide from a stale '
        'rect', (tester) async {
      sizeWindow(tester);
      await tester.pumpWidget(barApp(livePage()));
      await tester.tap(_item(3));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 110)); // mid-slide
      sizeWindow(tester, width: 320);
      await tester.pump();
      final to = tester.getRect(_item(3));
      expect(tester.getRect(_pill), rectMoreOrLessEquals(to));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.getRect(_pill), rectMoreOrLessEquals(to));
    });

    testWidgets('an item-count change lands the pill with no slide from a '
        'stale rect', (tester) async {
      sizeWindow(tester);
      await tester.pumpWidget(barApp(livePage()));
      await tester.tap(_item(3));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 110)); // mid-slide
      await tester.pumpWidget(
        barApp(livePage(items: tabItems.sublist(0, 3), initial: 2)),
      );
      await tester.pump();
      final to = tester.getRect(_item(2));
      expect(tester.getRect(_pill), rectMoreOrLessEquals(to));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.getRect(_pill), rectMoreOrLessEquals(to));
    });

    testWidgets("a change mid-slide carries on from the pill's pose on "
        'screen', (tester) async {
      sizeWindow(tester);
      await tester.pumpWidget(barApp(livePage()));
      final first = tester.getRect(_item(0));
      await tester.tap(_item(2));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 110));
      final midway = tester.getRect(_pill);
      expect(midway.left, greaterThan(first.left));

      await tester.tap(_item(0));
      await tester.pump();
      // The swap frame holds the pose on screen.
      expect(tester.getRect(_pill).left, closeTo(midway.left, 0.5));
      expect(tester.getRect(_pill).width, closeTo(midway.width, 0.5));
      // Every frame after the swap follows the spring from that pose: a jump
      // one frame later, a wrong curve or a shorter clock reds.
      await expectPoseRun(
        tester,
        () => {
          'left': tester.getRect(_pill).left,
          'right': tester.getRect(_pill).right,
        },
        from: {'left': midway.left, 'right': midway.right},
        to: {'left': first.left, 'right': first.right},
        share: (key, elapsed) => springAt(m3Default, elapsed),
        phase: 'slide back',
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(_pill).left, closeTo(first.left, 0.01));
    });

    testWidgets('hover still tints a non-selected item; the selection rides '
        'the pill alone', (tester) async {
      sizeWindow(tester);
      await tester.pumpWidget(barApp(livePage()));
      // At rest the item's own fill is dropped once the ink exists.
      expect(_fill(tester, 0), _clearFill);
      expect(_pillColor(tester), cloudyMocha.well);
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await gesture.moveTo(tester.getCenter(_item(2)));
      await tester.pump();
      await tester.pump(CloudyMotion.tint);
      expect(_fill(tester, 2)?.color, cloudyMocha.surface2);
      expect(
        tester
            .renderObject<RenderParagraph>(find.text('Files'))
            .text
            .style!
            .color,
        cloudyMocha.text2,
      );
      // Hovering the selected item keeps the pill and drops its own fill.
      await gesture.moveTo(tester.getCenter(_item(0)));
      await tester.pump();
      await tester.pump(CloudyMotion.tint);
      expect(_fill(tester, 0), _clearFill);
      expect(_pillColor(tester), cloudyMocha.well);
    });

    testWidgets('a hovered item keeps its surface-2 fill under the pill, so '
        'the sliding pill shows across it', (tester) async {
      sizeWindow(tester);
      await tester.pumpWidget(
        RepaintBoundary(
          key: _probe,
          child: barApp(livePage(), platform: TargetPlatform.macOS),
        ),
      );
      // The pointer rests on the middle item while the pill crosses it.
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await gesture.moveTo(tester.getCenter(_item(1)));
      await tester.pump();
      await tester.pump(CloudyMotion.tint);
      await tester.pump(CloudyMotion.press);
      final from = tester.getRect(_item(0));
      final to = tester.getRect(_item(2));
      final crossed = tester.getRect(_item(1));
      final y = crossed.center.dy.floor();
      await tester.tap(_item(2));
      await tester.pump();
      var elapsed = 0;
      for (final step in const [55, 55, 110]) {
        await tester.pump(Duration(milliseconds: step));
        elapsed += step;
        final pill = Rect.lerp(
          from,
          to,
          _webSlide.transform(elapsed / CloudyMotion.slide.inMilliseconds),
        )!;
        // The pill's centre row over the crossed item: the hover fill spans
        // the item's whole width there, so a fill painted over the pill hides
        // every one of its pixels on that row.
        final left = math.max(pill.left, crossed.left).ceil();
        final right = math.min(pill.right, crossed.right).floor();
        expect(
          right,
          greaterThan(left),
          reason: 'the pill crosses the hovered item at ${elapsed}ms',
        );
        final window = await _pixels(tester, _probe);
        final well = cloudyMocha.well.toARGB32();
        var shown = false;
        for (var x = left; x <= right; x++) {
          if (window(x, y).toARGB32() == well) {
            shown = true;
            break;
          }
        }
        expect(shown, isTrue, reason: 'the pill shows at ${elapsed}ms');
        // Beside the pill on that row the hover fill's surface-2 shows: a
        // fill painted over the pill, or none at all, reds.
        final surface2 = cloudyMocha.surface2.toARGB32();
        var beside = 0;
        for (var x = crossed.left.ceil(); x <= crossed.right.floor(); x++) {
          if (x >= pill.left && x <= pill.right) continue;
          if (window(x, y).toARGB32() == surface2) beside++;
        }
        expect(
          beside,
          const {55: 27, 110: 55, 220: 78}[elapsed],
          reason: 'the hover fill shows beside the pill at ${elapsed}ms',
        );
      }
    });

    // The fade's own pixels: mid-fade the old item's rect carries the pill at
    // `1 - ease`, the new one at `ease`, and the gap between them carries
    // none, so a travelling pill reds.
    Future<void> expectFade(WidgetTester tester) async {
      await tester.pumpWidget(
        RepaintBoundary(key: _probe, child: _reduceApp(livePage())),
      );
      final from = tester.getRect(_item(0));
      final to = tester.getRect(_item(2));
      await tester.tap(_item(2));
      await tester.pump();
      // Mid-fade: 30ms of the 120ms tint clock.
      await tester.pump(const Duration(milliseconds: 30));
      final eased = _tintEase.transform(30 / CloudyMotion.tint.inMilliseconds);
      final window = await _pixels(tester, _probe);
      final ground = cloudyMocha.surface1;
      // The pill's samples sit on its centre row; the gap one above the
      // items' content, which is centred vertically.
      final yPill = from.center.dy.floor();
      final yGap = from.top.round() + 2;
      Color at(Rect rect) => window((rect.left + 4).round(), yPill);
      _expectNear(
        at(from),
        Color.alphaBlend(cloudyMocha.well.withValues(alpha: 1 - eased), ground),
        reason: 'the old rect holds the fading-out pill',
      );
      _expectNear(
        at(to),
        Color.alphaBlend(cloudyMocha.well.withValues(alpha: eased), ground),
        reason: 'the new rect holds the fading-in pill',
      );
      // No travel: the pose sits on one of the two rects, never between
      // them, and the gap between them shows the track's own ground.
      expect(
        tester.getRect(_pill).left,
        anyOf(closeTo(from.left, 0.01), closeTo(to.left, 0.01)),
      );
      _expectNear(
        window(((from.right + to.left) / 2).round(), yGap),
        ground,
        reason: 'nothing travels between',
      );
    }

    testWidgets('reduced motion fades the pill out at the old item and in at '
        'the new one', (tester) async {
      sizeWindow(tester);
      await expectFade(tester);
    });

    testWidgets('the fade runs whole under the OS remove-animations flag', (
      tester,
    ) async {
      osRemoveAnimations(tester);
      sizeWindow(tester);
      await expectFade(tester);
    });

    testWidgets('the OS remove-animations flag never shortens the slide', (
      tester,
    ) async {
      osRemoveAnimations(tester);
      sizeWindow(tester);
      await tester.pumpWidget(_forcedApp(livePage()));
      final from = tester.getRect(_item(0));
      final to = tester.getRect(_item(2));
      await tester.tap(_item(2));
      await tester.pump();
      var elapsed = Duration.zero;
      for (final step in const [40, 80]) {
        final d = Duration(milliseconds: step);
        await tester.pump(d);
        elapsed += d;
        expect(
          tester.getRect(_pill).left,
          closeTo(springLerp(m3Default, from.left, to.left, elapsed), 0.05),
          reason: 'at ${elapsed.inMilliseconds}ms',
        );
      }
      await tester.pumpAndSettle();
      expect(tester.getRect(_pill), rectMoreOrLessEquals(to));
    });

    testWidgets('the track sizes by intrinsics through its items, never the '
        'pill', (tester) async {
      sizeWindow(tester);
      await tester.pumpWidget(barApp(livePage()));
      final track = tester.renderObject<RenderBox>(
        find.byKey(const ValueKey('cloudyTabBarPillTrack')),
      );
      final row = tester.renderObject<RenderBox>(
        find.descendant(
          of: find.byKey(const ValueKey('cloudyTabBarPillTrack')),
          matching: find.byType(Row),
        ),
      );
      // The pill is out of flow: the track answers what its items answer.
      // Item: 6 + 20 icon + 4 + 12 x 1.2 label + 6 = 50.4.
      expect(
        track.getMinIntrinsicWidth(double.infinity),
        row.getMinIntrinsicWidth(double.infinity),
      );
      expect(
        track.getMaxIntrinsicWidth(double.infinity),
        row.getMaxIntrinsicWidth(double.infinity),
      );
      expect(track.getMinIntrinsicHeight(400), closeTo(50.4, 1e-9));
      expect(track.getMaxIntrinsicHeight(400), closeTo(50.4, 1e-9));
    });

    testWidgets('RTL mirrors the pill with the items and samples the slide '
        'mid-flight; a flip mid-slide lands it, never travelling the row', (
      tester,
    ) async {
      sizeWindow(tester);
      var rtl = true;
      // One page for the whole test: its selection survives the re-pumps.
      final page = livePage();
      Widget app() => barApp(
        Directionality(
          textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
          child: page,
        ),
        platform: TargetPlatform.macOS,
      );
      await tester.pumpWidget(app());
      await tester.pump();
      final first = tester.getRect(_item(0));
      final third = tester.getRect(_item(2));
      expect(first.left, greaterThan(third.left)); // mirrored
      expect(tester.getRect(_pill), rectMoreOrLessEquals(first));

      // Mid-flight the pill follows the mirrored lerp.
      await tester.tap(_item(2));
      await tester.pump();
      for (final ms in [110, 220]) {
        await tester.pump(const Duration(milliseconds: 110));
        expect(
          tester.getRect(_pill),
          rectMoreOrLessEquals(
            Rect.lerp(first, third, _webSlide.transform(ms / 440))!,
            epsilon: 0.05,
          ),
          reason: 'at ${ms}ms',
        );
      }
      // A flip mid-slide re-places the pill under the selected item; it
      // never slides across the mirrored row.
      rtl = false;
      await tester.pumpWidget(app());
      await tester.pump();
      expect(
        tester.getRect(_pill),
        rectMoreOrLessEquals(tester.getRect(_item(2))),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        tester.getRect(_pill),
        rectMoreOrLessEquals(tester.getRect(_item(2))),
      );
    });

    testWidgets('the slide paints the pill where the curve puts it', (
      tester,
    ) async {
      sizeWindow(tester);
      await tester.pumpWidget(
        RepaintBoundary(
          key: _probe,
          child: barApp(livePage(), platform: TargetPlatform.macOS),
        ),
      );
      final from = tester.getRect(_item(0));
      final to = tester.getRect(_item(2));
      await tester.tap(_item(2));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      final expected = Rect.lerp(from, to, _webSlide.transform(0.5))!;
      // The painted well span on the pill's centre row, against the curve: a
      // pill painted at its laid-out rect reds, though `getRect` would green.
      final window = await _pixels(tester, _probe);
      final y = expected.center.dy.floor();
      final well = cloudyMocha.well.toARGB32();
      int? left;
      int? right;
      for (
        var x = expected.left.floor() - 4;
        x <= expected.right.ceil() + 4;
        x++
      ) {
        if (window(x, y).toARGB32() == well) {
          left ??= x;
          right = x;
        }
      }
      expect(left, isNotNull, reason: 'the pill painted');
      expect(right, isNotNull, reason: 'the pill painted');
      expect(left, closeTo(expected.left, 2));
      expect(right, closeTo(expected.right, 2));
    });

    testWidgets('a slide repaints the track alone, never the page under it', (
      tester,
    ) async {
      sizeWindow(tester);
      final counter = _PaintCounter();
      var selected = 0;
      await tester.pumpWidget(
        barApp(
          StatefulBuilder(
            builder: (context, setState) => CloudyScaffold(
              tabBar: CloudyTabBar(
                items: tabItems,
                selectedIndex: selected,
                onSelected: (i) => setState(() => selected = i),
              ),
              body: CustomPaint(
                painter: counter,
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(_item(2));
      await tester.pump();
      final painted = counter.paints;
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 110));
      }
      expect(counter.paints, painted, reason: 'the page kept its layer');
      // The track itself did move: the control on the same frames.
      expect(
        tester.getRect(_pill).left,
        greaterThan(tester.getRect(_item(0)).left),
      );
    });

    testWidgets('an android spring never paints the pill outside the capsule', (
      tester,
    ) async {
      sizeWindow(tester);
      await tester.pumpWidget(
        RepaintBoundary(key: _probe, child: barApp(livePage())),
      );
      final capsule = tester.getRect(_capsule);
      await tester.tap(_item(3));
      await tester.pump();
      // The default spring passes its target: at its peak it stands 1.0152 of
      // the travel in, past the last item by the track's own pad.
      await tester.pump(const Duration(milliseconds: 269));
      expect(tester.getRect(_pill).right, greaterThan(capsule.right));
      final window = await _pixels(tester, _probe);
      final y = capsule.center.dy.floor();
      // The clip cuts the pill at the capsule's edge: the edge-containing
      // column carries the edge's fraction of the pill, so a fractional edge
      // reads its blend instead of a pass or fail on the pixel grid.
      final edge = capsule.right.floor();
      _expectNear(
        window(edge, y),
        Color.alphaBlend(
          cloudyMocha.well.withValues(alpha: capsule.right - edge),
          cloudyMocha.bg,
        ),
        reason: "the pill stops at the capsule's edge",
      );
      // One whole pixel clear of that edge: a fractional edge (a font or
      // spacing token moving its position) can never land the sample inside
      // the capsule.
      _expectNear(
        window(capsule.right.ceil() + 1, y),
        cloudyMocha.bg,
        reason: 'the pill stays inside the capsule',
      );
    });

    testWidgets('a held press on a hovered item moves the fill with the item '
        'body through the squash, the release spring and the drag-off', (
      tester,
    ) async {
      sizeWindow(tester);
      await tester.pumpWidget(
        RepaintBoundary(
          key: _probe,
          child: barApp(livePage(), platform: TargetPlatform.macOS),
        ),
      );
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      Finder body() => find.descendant(
        of: _item(1),
        matching: find.byKey(const ValueKey('cloudyTabBarItemBody')),
      );
      final fill = find.byKey(const ValueKey('cloudyTabBarHoverFill1'));
      // The fill's own pixels against the body's painted rect: its right
      // edge on the centre row, its top and bottom on a column beside the
      // glyph's middle, where the glyph, the label and the chip leave the
      // fill bare. Its left edge meets the pill under the item beside it.
      Future<void> expectPainted(String reason) async {
        final item = tester.getRect(body());
        final window = await _pixels(tester, _probe);
        double cover(int x, int y) =>
            _coverage(window(x, y), cloudyMocha.surface2, cloudyMocha.surface1);
        final row = item.center.dy.floor();
        final column = (item.center.dx - 4).floor();
        final edges = {
          'right': (
            _paintedEdge(
              (x) => cover(x, row),
              (item.right - 2).floor(),
              (item.right + 2).ceil(),
            ),
            item.right,
          ),
          'top': (
            _paintedEdge(
              (y) => cover(column, y),
              (item.top + 2).ceil(),
              (item.top - 2).floor(),
            ),
            item.top,
          ),
          'bottom': (
            _paintedEdge(
              (y) => cover(column, y),
              (item.bottom - 2).floor(),
              (item.bottom + 2).ceil(),
            ),
            item.bottom,
          ),
        };
        for (final MapEntry(key: side, value: (painted, expected))
            in edges.entries) {
          expect(
            painted,
            closeTo(expected, 0.5),
            reason:
                '$reason: the fill paints its $side edge at $painted, '
                'the body at $expected',
          );
        }
      }

      void expectTogether(String reason) {
        final item = tester.getRect(body());
        final box = tester.getRect(fill);
        expect(
          (box.topLeft - item.topLeft).distance,
          lessThanOrEqualTo(0.5),
          reason: '$reason: fill topLeft ${box.topLeft}, body ${item.topLeft}',
        );
        expect(
          (box.bottomRight - item.bottomRight).distance,
          lessThanOrEqualTo(0.5),
          reason:
              '$reason: fill bottomRight ${box.bottomRight}, body '
              '${item.bottomRight}',
        );
      }

      await gesture.moveTo(tester.getCenter(_item(1)));
      await tester.pump();
      await tester.pump(CloudyMotion.tint);
      await tester.pump(CloudyMotion.press);
      expectTogether('at rest the fill wears the hover grow');
      await expectPainted('at rest the fill wears the hover grow');
      await gesture.down(tester.getCenter(_item(1)));
      await tester.pump();
      expectTogether('at 0ms of the held press');
      await expectPainted('at 0ms of the held press');
      await tester.pump(const Duration(milliseconds: 60));
      expectTogether('at 60ms of the held press');
      await expectPainted('at 60ms of the held press');
      await tester.pump(const Duration(milliseconds: 540));
      expectTogether('at 600ms of the held press');
      await expectPainted('at 600ms of the held press');
      expect(_fill(tester, 1)?.color, cloudyMocha.surface2);
      await gesture.up();
      await tester.pump();
      // The release frame: the click selects the item, whose box starts its
      // fade from the surface-2 it held; past it the fade leaves too little
      // colour to place an edge by.
      await expectPainted('on the release frame');
      await tester.pump(const Duration(milliseconds: 60));
      expectTogether('60ms into the release spring');
      await tester.pumpAndSettle();
      expectTogether('settled back on the hover grow');
      // A press dragged past the slop and off the item releases the squash
      // and the hover; the fill follows both back to the resting box.
      await gesture.down(tester.getCenter(_item(1)));
      await tester.pump();
      await gesture.moveBy(const Offset(60, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expectTogether('60ms after the drag-off');
      await tester.pumpAndSettle();
      expectTogether('settled after the drag-off');
    });

    testWidgets('the hover fill wears the item transform on the SDK '
        'Transform, uncomposited', (tester) async {
      sizeWindow(tester);
      await tester.pumpWidget(
        barApp(livePage(), platform: TargetPlatform.macOS),
      );
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await gesture.moveTo(tester.getCenter(_item(1)));
      await tester.pump();
      await tester.pump(CloudyMotion.press);
      await gesture.down(tester.getCenter(_item(1)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final box = tester.renderObject<RenderBox>(
        find.byKey(const ValueKey('cloudyTabBarHoverFill1')),
      );
      expect(box.parent, isA<RenderTransform>());
      final wearer = box.parent! as RenderTransform;
      expect(wearer.needsCompositing, isFalse);
      // The same matrix the item body wears this frame, mid-squash: the
      // press's own Transform is the outermost one in the item.
      final bodyWearer = tester
          .renderObjectList<RenderTransform>(
            find.descendant(of: _item(1), matching: find.byType(Transform)),
          )
          .first;
      final worn = Matrix4.identity();
      wearer.applyPaintTransform(box, worn);
      final bodyWorn = Matrix4.identity();
      bodyWearer.applyPaintTransform(bodyWearer.child!, bodyWorn);
      expect(worn.isIdentity(), isFalse, reason: 'mid-squash');
      for (var i = 0; i < 16; i++) {
        expect(worn.storage[i], closeTo(bodyWorn.storage[i], 1e-9));
      }
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('a click on a hovered item fades its hover box out on the '
        'tint clock while the pill arrives; the pixel the pill reaches first '
        'never stands bare', (tester) async {
      sizeWindow(tester);
      await tester.pumpWidget(
        RepaintBoundary(
          key: _probe,
          child: barApp(livePage(), platform: TargetPlatform.macOS),
        ),
      );
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await gesture.moveTo(tester.getCenter(_item(2)));
      await tester.pump();
      await tester.pump(CloudyMotion.tint);
      await tester.pump(CloudyMotion.press);
      final from = tester.getRect(_item(0));
      final to = tester.getRect(_item(2));
      // Inside the clicked item's box on its centre row, clear of its glyph
      // and label: the arriving pill's leading edge sweeps across it.
      final x = (to.left + 9).round();
      final y = to.center.dy.floor();
      final ground = cloudyMocha.surface1.toARGB32();
      await gesture.down(tester.getCenter(_item(2)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(
        (await _pixels(tester, _probe))(x, y).toARGB32(),
        cloudyMocha.surface2.toARGB32(),
        reason: 'the last held frame shows the hover box',
      );
      await gesture.up();
      await tester.pump();
      final tint = CloudyMotion.tint.inMilliseconds;
      var fading = 0;
      var arrived = 0;
      var last = 0x7fffffff;
      for (var ms = 0; ms <= 2 * tint; ms += 16) {
        if (ms > 0) await tester.pump(const Duration(milliseconds: 16));
        final pixel = (await _pixels(tester, _probe))(x, y);
        expect(
          pixel.toARGB32(),
          isNot(ground),
          reason: "the pill's first pixel never stands bare at ${ms}ms",
        );
        final level = _level(pixel);
        expect(
          level,
          lessThanOrEqualTo(last),
          reason: 'the clicked item darkens toward the well at ${ms}ms',
        );
        last = level;
        final pill = Rect.lerp(
          from,
          to,
          _webSlide.transform(ms / CloudyMotion.slide.inMilliseconds),
        )!;
        if (pill.right <= x) {
          fading++;
          _expectNear(
            pixel,
            _fillOverGround(1, 0, _tintEase.transform(math.min(1, ms / tint))),
            reason: 'the hover box mid-fade at ${ms}ms',
          );
        } else if (pill.right >= x + 2) {
          arrived++;
          expect(
            pixel.toARGB32(),
            cloudyMocha.well.toARGB32(),
            reason: 'the pill covers the box at ${ms}ms',
          );
        }
      }
      expect(fading, greaterThanOrEqualTo(2), reason: 'frames before the pill');
      expect(arrived, greaterThanOrEqualTo(1), reason: 'frames under the pill');
    });

    // Under reduced motion the box and the pill share the tint clock and
    // neither travels: the pill fades in over the box fading out, so the
    // clicked item darkens from surface-2 to the well on every frame. Mid-way
    // the mix of the lighter box and the darker pill can read the ground's
    // own value, so the box is pinned by the mix itself.
    Future<void> expectClickFade(WidgetTester tester) async {
      await tester.pumpWidget(
        RepaintBoundary(key: _probe, child: _reduceApp(livePage())),
      );
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await gesture.moveTo(tester.getCenter(_item(2)));
      await tester.pump();
      await tester.pump(CloudyMotion.tint);
      final to = tester.getRect(_item(2));
      final x = (to.left + 9).round();
      final y = to.center.dy.floor();
      await gesture.down(tester.getCenter(_item(2)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await gesture.up();
      await tester.pump();
      final tint = CloudyMotion.tint.inMilliseconds;
      var last = 0x7fffffff;
      for (var ms = 0; ms <= tint + 32; ms += 16) {
        if (ms > 0) await tester.pump(const Duration(milliseconds: 16));
        final pixel = (await _pixels(tester, _probe))(x, y);
        final eased = _tintEase.transform(math.min(1, ms / tint));
        _expectNear(
          pixel,
          Color.alphaBlend(
            cloudyMocha.well.withValues(alpha: eased),
            _fillOverGround(1, 0, eased),
          ),
          reason: 'the pill over the fading box at ${ms}ms',
        );
        final level = _level(pixel);
        expect(
          level,
          lessThanOrEqualTo(last),
          reason: 'the clicked item darkens toward the well at ${ms}ms',
        );
        last = level;
      }
    }

    testWidgets('reduced motion fades the clicked hover box out under the '
        'pill fading in', (tester) async {
      sizeWindow(tester);
      await expectClickFade(tester);
    });

    testWidgets('the click fade runs whole under the OS remove-animations '
        'flag', (tester) async {
      osRemoveAnimations(tester);
      sizeWindow(tester);
      await expectClickFade(tester);
    });

    testWidgets('hover enter and exit fade the hover box in and out on the '
        'tint clock', (tester) async {
      sizeWindow(tester);
      await tester.pumpWidget(
        RepaintBoundary(
          key: _probe,
          child: barApp(livePage(), platform: TargetPlatform.macOS),
        ),
      );
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      final item = tester.getRect(_item(2));
      final x = (item.left + 9).round();
      final y = item.center.dy.floor();
      final tint = CloudyMotion.tint.inMilliseconds;
      Future<void> expectRun(double from, double to, String phase) async {
        for (var ms = 0; ms <= tint + 32; ms += 16) {
          await tester.pump(Duration(milliseconds: ms == 0 ? 0 : 16));
          _expectNear(
            (await _pixels(tester, _probe))(x, y),
            _fillOverGround(
              from,
              to,
              _tintEase.transform(math.min(1, ms / tint)),
            ),
            reason: '$phase at ${ms}ms',
          );
        }
      }

      await gesture.moveTo(tester.getCenter(_item(2)));
      await expectRun(0, 1, 'the enter');
      await tester.pumpAndSettle();
      await gesture.moveTo(Offset.zero);
      await expectRun(1, 0, 'the exit');
      await tester.pumpAndSettle();
    });

    testWidgets('a tab-count change keeps a kept item fill under the pointer '
        'and drops a removed one', (tester) async {
      sizeWindow(tester);
      var items = tabItems;
      Widget app() => barApp(
        StatefulBuilder(
          builder: (context, setState) => CloudyScaffold(
            tabBar: CloudyTabBar(
              items: items,
              selectedIndex: 0,
              onSelected: (_) {},
            ),
            body: const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpWidget(app());
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await gesture.moveTo(tester.getCenter(_item(1)));
      await tester.pump();
      await tester.pump(CloudyMotion.tint);
      await tester.pump(CloudyMotion.press);
      expect(_fill(tester, 1)?.color, cloudyMocha.surface2);
      // 4 to 5 items with the pointer resting on the kept item 1: its fill
      // and its tint stay.
      items = [
        ...tabItems,
        const CloudyTabBarItem(icon: CloudyIcons.settings, label: 'Saved'),
      ];
      await tester.pumpWidget(app());
      await tester.pump();
      await tester.pump(CloudyMotion.tint);
      expect(_fill(tester, 1)?.color, cloudyMocha.surface2);
      expect(
        tester
            .renderObject<RenderParagraph>(find.text('Inbox'))
            .text
            .style!
            .color,
        cloudyMocha.text2,
      );
      // The pointer moves to the new last item, then the list drops it: the
      // fill goes with the item, and the kept item the pointer lands on
      // takes the hover.
      await gesture.moveTo(tester.getCenter(_item(4)));
      await tester.pump();
      await tester.pump(CloudyMotion.tint);
      await tester.pump(CloudyMotion.press);
      expect(_fill(tester, 4)?.color, cloudyMocha.surface2);
      items = tabItems.sublist(0, 3);
      await tester.pumpWidget(app());
      await tester.pump();
      expect(
        find.byKey(const ValueKey('cloudyTabBarHoverFill4')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('cloudyTabBarHoverFill3')),
        findsNothing,
      );
      // The pointer still rests where item 4 stood, which the 3-item
      // capsule's last item covers: its region exits to that item.
      await tester.pump(CloudyMotion.tint);
      expect(_fill(tester, 2)?.color, cloudyMocha.surface2);
    });

    testWidgets('a hover change rebuilds the hovered item alone, never the '
        'whole bar', (tester) async {
      sizeWindow(tester);
      await tester.pumpWidget(barApp(livePage()));
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      Finder press(int i) =>
          find.descendant(of: _item(i), matching: find.byType(CloudyPress));
      await gesture.moveTo(tester.getCenter(_item(2)));
      expect(
        tester.element(press(2)).dirty,
        isTrue,
        reason: 'the entered item rebuilt',
      );
      expect(
        tester.element(_bar).dirty,
        isFalse,
        reason: 'the bar did not rebuild on the enter',
      );
      await tester.pumpAndSettle();
      await gesture.moveTo(tester.getCenter(_item(0)));
      expect(
        tester.element(press(2)).dirty,
        isTrue,
        reason: 'the exited item rebuilt',
      );
      expect(
        tester.element(press(0)).dirty,
        isTrue,
        reason: 'the entered item rebuilt',
      );
      expect(
        tester.element(_bar).dirty,
        isFalse,
        reason: 'the bar did not rebuild on the exit',
      );
      await tester.pumpAndSettle();
    });
  });

  group("iOS 26+: Apple's UITabBar", () {
    const tabbar = 'cloudy_xui/tabbar';
    Future<void> glyphs(WidgetTester tester) => tester.runAsync(
      () => cloudyBarGlyphs(tabItems.map((item) => item.icon)),
    );

    testWidgets('the bar goes to native as data: items, glyphs, the badge in '
        'the chip colours, the selection, the sapphire', (tester) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      await glyphs(tester);
      await tester.pumpWidget(barApp(livePage(initial: 2)));
      await tester.pumpAndSettle();
      expect(find.byType(CloudyGlassHost), findsNothing);
      expect(_item(0), findsNothing);
      final bar = native.bar(tabbar);
      final items = (bar['items']! as List<Object?>)
          .cast<Map<Object?, Object?>>();
      expect(items.map((i) => i['label']), ['Home', 'Inbox', 'Files', 'You']);
      expect(items.map((i) => i['badge']), [null, '3', null, null]);
      for (final item in items) {
        expect((item['icon']! as Uint8List).length, greaterThan(0));
      }
      expect(bar['selected'], 2);
      expect(bar['accent'], 0xFF68BBEF);
      expect(bar['dark'], isTrue);
      expect(bar['chip'], cloudyMocha.surface2.toARGB32());
      expect(bar['chipText'], cloudyMocha.text3.toARGB32());
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets("a native selection reaches the app, the app's goes back", (
      tester,
    ) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      final picked = <int>[];
      await glyphs(tester);
      await tester.pumpWidget(barApp(livePage(picked: picked)));
      await tester.pumpAndSettle();
      await native.barEvent(tabbar, 'selected', {'index': 3});
      await tester.pumpAndSettle();
      expect(picked, [3]);
      expect(native.barUpdates[tabbar], hasLength(1));
      expect(native.barUpdates[tabbar]!.last['selected'], 3);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('the slide clock follows the bar the build picks: a drawn '
        "iOS bar slides, Apple's schedules no frame", (tester) async {
      sizeWindow(tester);
      // The same iOS platform without Apple's glass (an older iOS) draws our
      // bar, and its selection slides.
      CloudyGlassSupport.debugOverride(available: false);
      await tester.pumpWidget(barApp(livePage(), platform: TargetPlatform.iOS));
      await tester.pump();
      expect(_pill, findsOneWidget);
      await tester.tap(_item(2));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      expect(tester.binding.transientCallbackCount, greaterThan(0));

      await tester.pumpWidget(const SizedBox());
      await CloudyGlassSupport.debugReset();
      final native = GlassNative(tester)..install();
      await glyphs(tester);
      await tester.pumpWidget(barApp(livePage()));
      await tester.pumpAndSettle();
      expect(_pill, findsNothing);
      await native.barEvent(tabbar, 'selected', {'index': 3});
      await tester.pump();
      expect(tester.binding.transientCallbackCount, 0);
      expect(await tester.pumpAndSettle(), 1);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets("a bar that swaps to Apple's mid-slide stops the slide clock "
        'at once', (tester) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      final gate = native.supportGate = Completer<void>();
      await glyphs(tester);
      // The probe is out, so the drawn bar mounts and slides until the
      // answer lands.
      await tester.pumpWidget(barApp(livePage(), platform: TargetPlatform.iOS));
      await tester.pump();
      expect(_pill, findsOneWidget);
      await tester.tap(_item(2));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 110));
      expect(tester.binding.transientCallbackCount, greaterThan(0));
      // The answer lands mid-slide: the bar becomes Apple's, and a slide with
      // no pill to paint stops now instead of scheduling frames.
      gate.complete();
      await tester.pump();
      expect(_pill, findsNothing);
      expect(tester.binding.transientCallbackCount, 0);
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.binding.transientCallbackCount, 0);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets("a drawn bar back from Apple's starts every hover fill clear "
        'under a resting pointer, with no report from the build', (
      tester,
    ) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      final gate = native.supportGate = Completer<void>();
      await glyphs(tester);
      late StateSetter rebuild;
      await tester.pumpWidget(
        barApp(
          StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return CloudyScaffold(
                tabBar: CloudyTabBar(
                  items: tabItems,
                  selectedIndex: 0,
                  onSelected: (_) {},
                ),
                body: const SizedBox.expand(),
              );
            },
          ),
          platform: TargetPlatform.iOS,
        ),
      );
      await tester.pump();
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await gesture.moveTo(tester.getCenter(_item(1)));
      await tester.pump();
      await tester.pump(CloudyMotion.tint);
      expect(_fill(tester, 1)?.color, cloudyMocha.surface2);
      // The probe answers: Apple's bar replaces the drawn one, its presses
      // leaving under the resting pointer.
      gate.complete();
      await tester.pump();
      await tester.pump();
      expect(_item(1), findsNothing);
      // The drawn bar comes back: each item's new press has not been
      // entered yet, so no fill shows a hover its press does not hold.
      CloudyGlassSupport.debugOverride(available: false);
      rebuild(() {});
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(_fill(tester, 1), _clearFill);
      // The pointer still rests on the item: its press takes the enter, and
      // the fill follows it.
      await tester.pump();
      await tester.pump(CloudyMotion.tint);
      expect(_fill(tester, 1)?.color, cloudyMocha.surface2);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('a native selection of a new tab ticks once; the selected '
        'one is silent', (tester) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      final played = recordHaptics(tester);
      await glyphs(tester);
      await tester.pumpWidget(barApp(livePage()));
      await tester.pumpAndSettle();
      await native.barEvent(tabbar, 'selected', {'index': 0});
      await tester.pumpAndSettle();
      expect(played, isEmpty);
      await native.barEvent(tabbar, 'selected', {'index': 3});
      await tester.pumpAndSettle();
      expect(played, [tick]);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('an app that keeps its selection pushes it back to native', (
      tester,
    ) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      final picked = <int>[];
      await glyphs(tester);
      await tester.pumpWidget(
        barApp(
          CloudyScaffold(
            tabBar: CloudyTabBar(
              items: tabItems,
              selectedIndex: 0,
              onSelected: picked.add,
            ),
            body: probeBody(BodyProbe()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await native.barEvent(tabbar, 'selected', {'index': 1});
      await tester.pumpAndSettle();
      expect(picked, [1]);
      expect(native.barUpdates[tabbar], hasLength(1));
      expect(native.barUpdates[tabbar]!.last['selected'], 0);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets("the page's bottom padding is the bar's reported extent", (
      tester,
    ) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      final probe = BodyProbe();
      await glyphs(tester);
      await tester.pumpWidget(barApp(livePage(probe: probe)));
      await tester.pumpAndSettle();
      // Before a report: the 34pt inset and Apple's 49pt bar.
      expect(probe.data!.padding.bottom, 34 + 49);
      await native.barEvent(tabbar, 'extent', {'extent': 90.5});
      await tester.pump();
      expect(probe.data!.padding.bottom, 90.5);
      expect(probe.data!.viewPadding.bottom, 34);
      expect(tester.getRect(find.byType(CloudyTabBar)).top, 844 - 90.5);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    // Native sends its reports without a reply handler, so an error reply
    // alone would vanish: each malformed report is one reported error.
    for (final (method, arguments, quoted) in const [
      ('extent', {'extent': double.nan}, '{"extent": NaN}'),
      ('extent', {'extent': '90'}, '{"extent": "90"}'),
      ('selected', {'index': 9}, '{"index": 9}'),
      ('selected', {'index': -1}, '{"index": -1}'),
    ]) {
      testWidgets('a malformed $method report $quoted reports one error and '
          'moves nothing', (tester) async {
        sizeWindow(tester);
        final native = GlassNative(tester)..install();
        final probe = BodyProbe();
        final picked = <int>[];
        await glyphs(tester);
        await tester.pumpWidget(
          barApp(
            CloudyScaffold(
              tabBar: CloudyTabBar(
                items: tabItems,
                selectedIndex: 0,
                onSelected: picked.add,
              ),
              body: probeBody(probe),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await native.barEvent(tabbar, 'extent', {'extent': 90.5});
        await tester.pump();
        final reported = <FlutterErrorDetails>[];
        final previous = FlutterError.onError;
        FlutterError.onError = reported.add;
        await native.barEvent(tabbar, method, arguments);
        await tester.pump();
        FlutterError.onError = previous;
        expect(picked, isEmpty);
        expect(reported, hasLength(1));
        expect(reported.single.library, 'cloudy_xui');
        expect(
          reported.single.context.toString(),
          "while reading the native tab bar's $method report $quoted",
        );
        expect(
          reported.single.exception,
          isA<ArgumentError>()
              .having((e) => e.name, 'name', method)
              .having(
                (e) => e.message,
                'message',
                method == 'extent'
                    ? 'expected {extent: finite double > 0}'
                    : 'not a tab bar event',
              ),
        );
        expect(probe.data!.padding.bottom, 90.5);
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
    }

    // The index guard's boundary: one past the last item.
    testWidgets('a malformed selected report {"index": ${tabItems.length}} '
        'reports one error and moves nothing', (tester) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      final probe = BodyProbe();
      final picked = <int>[];
      await glyphs(tester);
      await tester.pumpWidget(
        barApp(
          CloudyScaffold(
            tabBar: CloudyTabBar(
              items: tabItems,
              selectedIndex: 0,
              onSelected: picked.add,
            ),
            body: probeBody(probe),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final reported = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = reported.add;
      await native.barEvent(tabbar, 'selected', {'index': tabItems.length});
      await tester.pump();
      FlutterError.onError = previous;
      expect(picked, isEmpty);
      expect(reported, hasLength(1));
      expect(reported.single.library, 'cloudy_xui');
      expect(
        reported.single.context.toString(),
        "while reading the native tab bar's selected report "
        '{"index": ${tabItems.length}}',
      );
      expect(
        reported.single.exception,
        isA<ArgumentError>()
            .having((e) => e.name, 'name', 'selected')
            .having((e) => e.message, 'message', 'not a tab bar event'),
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    // An app's onSelected that throws is the app's error, never a malformed
    // report: native reads no reply, so it is reported once, as a gesture
    // recognizer reports a throwing onTap, and native gets a success reply.
    // The ArgumentError family is the malformed reports' own error type.
    for (final (error, message) in [
      (
        (int i) => StateError('selected $i failed'),
        'Bad state: selected 2 failed',
      ),
      (
        (int i) => ArgumentError('selected $i failed'),
        'Invalid argument(s): selected 2 failed',
      ),
      (
        (int i) => RangeError.index(i, const <Object>[]),
        'RangeError: Index out of range: no indices are valid: 2',
      ),
    ]) {
      testWidgets('a selected event whose onSelected throws "$message" '
          'reports it once, naming the event, and replies success', (
        tester,
      ) async {
        sizeWindow(tester);
        final native = GlassNative(tester)..install();
        await glyphs(tester);
        Object? thrown;
        await tester.pumpWidget(
          barApp(
            CloudyScaffold(
              tabBar: CloudyTabBar(
                items: tabItems,
                selectedIndex: 0,
                onSelected: (i) => throw thrown = error(i),
              ),
              body: probeBody(BodyProbe()),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final reported = <FlutterErrorDetails>[];
        final previous = FlutterError.onError;
        FlutterError.onError = reported.add;
        final reply = await native.barEvent(tabbar, 'selected', {'index': 2});
        await tester.pump();
        FlutterError.onError = previous;
        expect(reported, hasLength(1));
        expect(thrown, isNotNull);
        expect(reported.single.exception, same(thrown));
        expect(reported.single.exception.toString(), message);
        expect(reported.single.library, 'cloudy_xui');
        expect(
          reported.single.context.toString(),
          "while handling the native tab bar's selected event",
        );
        expect(const StandardMethodCodec().decodeEnvelope(reply!), isNull);
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
    }

    testWidgets('an update native refuses is reported once, naming the bar', (
      tester,
    ) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      await glyphs(tester);
      Widget bar(int selected) => barApp(
        CloudyScaffold(
          tabBar: CloudyTabBar(
            items: tabItems,
            selectedIndex: selected,
            onSelected: (_) {},
          ),
          body: probeBody(BodyProbe()),
        ),
      );
      await tester.pumpWidget(bar(0));
      await tester.pumpAndSettle();
      expect(native.barUpdates[tabbar], isNull);
      final refusal = PlatformException(
        code: 'refused',
        message: 'no such view',
      );
      native.updateError = refusal;
      final reported = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = reported.add;
      await tester.pumpWidget(bar(1));
      await tester.pumpAndSettle();
      FlutterError.onError = previous;
      expect(native.barUpdates[tabbar], hasLength(1));
      expect(reported, hasLength(1));
      // The refusal crosses the codec, so Dart reads an equal copy.
      expect(
        reported.single.exception,
        isA<PlatformException>()
            .having((e) => e.code, 'code', refusal.code)
            .having((e) => e.message, 'message', refusal.message),
      );
      expect(reported.single.library, 'cloudy_xui');
      expect(
        reported.single.context.toString(),
        'while updating the native tab bar',
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('a selected event whose onSelected throws still pushes the '
        "app's selection back to native", (tester) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      await glyphs(tester);
      final error = StateError('selected failed');
      await tester.pumpWidget(
        barApp(
          CloudyScaffold(
            tabBar: CloudyTabBar(
              items: tabItems,
              selectedIndex: 0,
              onSelected: (_) => throw error,
            ),
            body: probeBody(BodyProbe()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final reported = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = reported.add;
      await native.barEvent(tabbar, 'selected', {'index': 1});
      await tester.pumpAndSettle();
      FlutterError.onError = previous;
      expect(reported, hasLength(1));
      expect(reported.single.exception, same(error));
      expect(native.barUpdates[tabbar], hasLength(1));
      expect(native.barUpdates[tabbar]!.last['selected'], 0);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });

  group("the page-colour fade under the bar (the top bar's, mirrored)", () {
    const tabbar = 'cloudy_xui/tabbar';
    const white = Color(0xFFFFFFFF);
    final fade = find.byKey(const ValueKey('cloudyTabBarFade'));

    // Solid page colour from the bottom edge through the home indicator,
    // clear at the bar's far edge, under everything the bar draws.
    void expectFade(WidgetTester tester, Rect rect, {required Type over}) {
      expect(fade, findsOneWidget);
      expect(tester.getRect(fade), rectMoreOrLessEquals(rect));
      final decoration =
          tester
                  .widget<DecoratedBox>(
                    find.descendant(
                      of: fade,
                      matching: find.byType(DecoratedBox),
                    ),
                  )
                  .decoration
              as BoxDecoration;
      final gradient = decoration.gradient! as LinearGradient;
      expect(gradient.begin, Alignment.bottomCenter);
      expect(gradient.end, Alignment.topCenter);
      expect(gradient.colors, [
        cloudyMocha.bg,
        cloudyMocha.bg,
        cloudyMocha.bg.withValues(alpha: 0),
      ]);
      expect(gradient.stops, hasLength(3));
      expect(gradient.stops![0], 0);
      expect(gradient.stops![1], closeTo(34 / rect.height, 1e-9));
      expect(gradient.stops![2], 1);
      // Depth-first order is paint order among the bar's layers.
      final layers = find
          .byWidgetPredicate(
            (w) => w == tester.widget(fade) || w.runtimeType == over,
          )
          .evaluate()
          .map((e) => e.widget)
          .toList();
      expect(layers.first, tester.widget(fade));
      expect(layers.last.runtimeType, over);
    }

    testWidgets('package-drawn: the page colour along the bottom edge, clear '
        "at the capsule's top", (tester) async {
      sizeWindow(tester);
      const probe = ValueKey('fadeProbe');
      await tester.pumpWidget(
        RepaintBoundary(
          key: probe,
          child: barApp(
            CloudyScaffold(
              tabBar: CloudyTabBar(
                items: tabItems,
                selectedIndex: 0,
                onSelected: (_) {},
              ),
              body: const ColoredBox(color: white, child: SizedBox.expand()),
            ),
          ),
        ),
      );
      // The capsule's top: 844 - 34 inset - 8 gap - 56.4 capsule = 745.6.
      expectFade(
        tester,
        const Rect.fromLTRB(0, 745.6, 390, 844),
        over: CloudyGlassPane,
      );
      expect(tester.getRect(fade).top, tester.getRect(_capsule).top);
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(probe),
      );
      final (bytes, width) = (await tester.runAsync(() async {
        final image = await boundary.toImage();
        final bytes = await image.toByteData();
        final width = image.width;
        image.dispose();
        return (bytes!, width);
      }))!;
      List<int> rgb(int x, int y) {
        final i = (y * width + x) * 4;
        return [
          bytes.getUint8(i),
          bytes.getUint8(i + 1),
          bytes.getUint8(i + 2),
        ];
      }

      final bg = cloudyMocha.bg;
      final page = [
        (bg.r * 255).round(),
        (bg.g * 255).round(),
        (bg.b * 255).round(),
      ];
      // Beside the capsule (it starts 16px in): the bottom row and the top
      // of the home indicator's band are the page colour, the dither aside;
      // the row above the capsule is the body untouched.
      for (final y in [843, 811]) {
        final px = rgb(4, y);
        for (var c = 0; c < 3; c++) {
          expect(px[c], closeTo(page[c], 1), reason: 'channel $c at y $y');
        }
      }
      expect(rgb(4, 744), [255, 255, 255]);
    });

    testWidgets("Apple's bar: the same fade under the platform view, to the "
        "bar's reported extent", (tester) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      await tester.runAsync(
        () => cloudyBarGlyphs(tabItems.map((item) => item.icon)),
      );
      await tester.pumpWidget(barApp(livePage()));
      await tester.pumpAndSettle();
      // Before a report: the 34pt inset and Apple's 49pt bar.
      expectFade(
        tester,
        const Rect.fromLTRB(0, 761, 390, 844),
        over: UiKitView,
      );
      await native.barEvent(tabbar, 'extent', {'extent': 90.5});
      await tester.pump();
      expectFade(
        tester,
        const Rect.fromLTRB(0, 753.5, 390, 844),
        over: UiKitView,
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('it takes no pointer: a press on it reaches the page', (
      tester,
    ) async {
      sizeWindow(tester);
      final downs = <Offset>[];
      await tester.pumpWidget(
        barApp(
          CloudyScaffold(
            tabBar: CloudyTabBar(
              items: tabItems,
              selectedIndex: 0,
              onSelected: (_) {},
            ),
            body: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (event) => downs.add(event.position),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );
      expect(fade, findsOneWidget);
      // In the home indicator's band, beside the capsule, under it.
      const points = [Offset(4, 840), Offset(4, 760), Offset(195, 815)];
      for (final point in points) {
        expect(tester.getRect(fade).contains(point), isTrue);
        await tester.tapAt(point);
      }
      expect(downs, points);
    });

    testWidgets('present whenever a tab bar is, absent without one', (
      tester,
    ) async {
      sizeWindow(tester);
      await tester.pumpWidget(barApp(livePage()));
      expect(fade, findsOneWidget);
      await tester.pumpWidget(
        barApp(
          CloudyScaffold(topBar: fullTopBar(), body: probeBody(BodyProbe())),
        ),
      );
      expect(find.byType(CloudyTopBar), findsOneWidget);
      expect(fade, findsNothing);
    });
  });
}
