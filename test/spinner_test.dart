// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySpinner pins: the two web rings (`.spinner` 14px on accent, the
// busy button's 12px on accent-text or the host's colour), the 2px ring with
// its top quarter open, one turn per 0.6s, the reduced-motion rest at the
// unturned frame (the web's `animation: none`), the status announcement, and
// the button drawing its busy cue through this family.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/spinner.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(
  Widget child, {
  Brightness brightness = Brightness.dark,
  bool reduce = false,
}) => MaterialApp(
  theme: buildCloudyTheme(brightness: brightness),
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
      child: Center(child: child),
    ),
  ),
);

CustomPaint _ring(WidgetTester tester, [Finder? of]) =>
    tester.widget<CustomPaint>(
      find.descendant(
        of: of ?? find.byType(CloudySpinner),
        matching: find.byType(CustomPaint),
      ),
    );

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

double _angle(WidgetTester tester) {
  final transform = tester.widget<Transform>(
    find.descendant(
      of: find.byType(CloudySpinner),
      matching: find.byType(Transform),
    ),
  );
  final m = transform.transform;
  return math.atan2(m.entry(1, 0), m.entry(0, 0));
}

void main() {
  for (final (brightness, p) in [
    (Brightness.dark, cloudyMocha),
    (Brightness.light, cloudyLatte),
  ]) {
    testWidgets('${brightness.name} standalone is 14px on accent', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(const CloudySpinner(), brightness: brightness, reduce: true),
      );
      final ring = _ring(tester);
      expect(ring.size, const Size.square(14));
      expect((ring.painter! as CloudyRingPainter).color, p.accent);
    });

    testWidgets(
      '${brightness.name} standalone ring clears the 3:1 graphics floor',
      (tester) async {
        await tester.pumpWidget(
          _app(const CloudySpinner(), brightness: brightness, reduce: true),
        );
        final painted = (_ring(tester).painter! as CloudyRingPainter).color;
        for (final (groundName, ground) in [
          ('page', p.bg),
          ('card', p.surface1),
        ]) {
          expect(
            _contrast(Color.alphaBlend(painted, ground), ground),
            greaterThanOrEqualTo(3),
            reason: 'ring on $groundName',
          );
        }
      },
    );

    testWidgets('${brightness.name} button ring is 12px on accent-text', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const CloudySpinner(variant: CloudySpinnerVariant.button),
          brightness: brightness,
          reduce: true,
        ),
      );
      final ring = _ring(tester);
      expect(ring.size, const Size.square(12));
      expect((ring.painter! as CloudyRingPainter).color, p.accentText);
    });
  }

  testWidgets('a host colour replaces the variant colour', (tester) async {
    await tester.pumpWidget(
      _app(
        CloudySpinner(
          variant: CloudySpinnerVariant.button,
          color: cloudyMocha.onAccent,
        ),
        reduce: true,
      ),
    );
    expect(
      (_ring(tester).painter! as CloudyRingPainter).color,
      cloudyMocha.onAccent,
    );
  });

  test('the ring is a 2px stroke with the top quarter open', () async {
    const side = 14;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const CloudyRingPainter(Color(0xFFFFFFFF))
        .paint(canvas, const Size.square(14));
    final image = await recorder.endRecording().toImage(side, side);
    final data = (await image.toByteData())!;
    int alpha(int x, int y) => data.getUint8((y * side + x) * 4 + 3);

    // The border box is 14px with a 2px border: the bottom side covers rows
    // 12 and 13; row 11 sits inside the ring and keeps only the curve's
    // anti-aliased sliver (a 3px stroke would cover it whole).
    expect(alpha(7, 13), greaterThan(200));
    expect(alpha(7, 12), greaterThan(200));
    expect(alpha(7, 11), lessThan(64));
    // The left side: columns 0 and 1 on the middle row, column 2 clear.
    expect(alpha(0, 7), greaterThan(200));
    expect(alpha(1, 7), greaterThan(200));
    expect(alpha(2, 7), lessThan(64));
    // The transparent top side: nothing at 12 o'clock.
    expect(alpha(7, 0), 0);
    expect(alpha(7, 1), 0);
  });

  testWidgets('one turn every 0.6s, linear', (tester) async {
    await tester.pumpWidget(_app(const CloudySpinner()));
    expect(_angle(tester), closeTo(0, 1e-9));
    // 150 of 600ms is a quarter turn; 300 is a half.
    await tester.pump(const Duration(milliseconds: 150));
    expect(_angle(tester), closeTo(math.pi / 2, 1e-6));
    await tester.pump(const Duration(milliseconds: 150));
    expect(_angle(tester).abs(), closeTo(math.pi, 1e-6));
    // It loops rather than stopping at one turn.
    // 750ms is one full turn plus a quarter.
    await tester.pump(const Duration(milliseconds: 450));
    expect(_angle(tester), closeTo(math.pi / 2, 1e-6));
  });

  testWidgets('reduced motion rests the ring at the unturned frame', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const CloudySpinner(), reduce: true));
    await tester.pump(const Duration(milliseconds: 150));
    expect(_angle(tester), closeTo(0, 1e-9));
    // The ring still paints: the busy cue is replaced, never removed.
    expect(_ring(tester).size, const Size.square(14));
  });

  testWidgets('switching to reduced motion mid-turn drops the turn', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const CloudySpinner()));
    await tester.pump(const Duration(milliseconds: 150));
    expect(_angle(tester), closeTo(math.pi / 2, 1e-6));
    await tester.pumpWidget(_app(const CloudySpinner(), reduce: true));
    await tester.pump(const Duration(milliseconds: 150));
    expect(_angle(tester), closeTo(0, 1e-9));
  });

  testWidgets('a labelled spinner announces politely, as role=status', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(const CloudySpinner(semanticLabel: 'Loading results'), reduce: true),
    );
    expect(
      tester.getSemantics(find.byType(CloudySpinner)),
      matchesSemantics(label: 'Loading results', isLiveRegion: true),
    );
    handle.dispose();
  });

  for (final (name, host) in <(String, Widget Function(Widget))>[
    ('a tappable card', (c) => CloudyCard(onTap: () {}, child: c)),
    ('a Semantics container', (c) => Semantics(container: true, child: c)),
  ]) {
    testWidgets('a labelled spinner in $name is a live region of its own, '
        'never the host merged into one', (tester) async {
      // A flag merged up turns the host's whole node into the live region,
      // which then speaks the host's text with the spinner's.
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          host(
            const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Results'),
                CloudySpinner(semanticLabel: 'Retrying'),
              ],
            ),
          ),
          reduce: true,
        ),
      );
      final live = find.semantics
          .byFlag(ui.SemanticsFlag.isLiveRegion)
          .evaluate()
          .map((n) => n.label);
      expect(live, ['Retrying']);
      final hostNode = find.semantics.byLabel('Results').evaluate().single;
      expect(hostNode.flagsCollection.isLiveRegion, isFalse);
      handle.dispose();
    });
  }

  testWidgets('a blank label is no label, and a padded one speaks trimmed', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    for (final blank in ['  ', '']) {
      await tester.pumpWidget(
        _app(CloudySpinner(semanticLabel: blank), reduce: true),
      );
      expect(
        find.semantics.byFlag(ui.SemanticsFlag.isLiveRegion).evaluate(),
        isEmpty,
        reason: '"$blank"',
      );
    }
    await tester.pumpWidget(
      _app(const CloudySpinner(semanticLabel: ' Retrying\n'), reduce: true),
    );
    expect(
      find.semantics
          .byFlag(ui.SemanticsFlag.isLiveRegion)
          .evaluate()
          .map((n) => n.label),
      ['Retrying'],
    );
    handle.dispose();
  });

  testWidgets('an unlabelled spinner adds no semantics node', (tester) async {
    await tester.pumpWidget(_app(const CloudySpinner(), reduce: true));
    expect(
      find.descendant(
        of: find.byType(CloudySpinner),
        matching: find.byType(Semantics),
      ),
      findsNothing,
    );
  });

  for (final (variant, color) in [
    (CloudyButtonVariant.primary, cloudyMocha.accentText),
    (CloudyButtonVariant.fill, cloudyMocha.onAccent),
  ]) {
    testWidgets('a busy ${variant.name} button draws the button ring', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          CloudyButton(
            label: 'Deploy',
            onPressed: () {},
            variant: variant,
            loading: true,
          ),
          reduce: true,
        ),
      );
      final spinner = tester.widget<CloudySpinner>(find.byType(CloudySpinner));
      expect(spinner.variant, CloudySpinnerVariant.button);
      final ring = _ring(tester);
      expect(ring.size, const Size.square(12));
      expect((ring.painter! as CloudyRingPainter).color, color);
    });
  }
}
