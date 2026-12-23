// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyLogView behaviour pins, every expected value from components.css:
// the `pre` surface (well, 1px line-soft border, r1, 12/16 padding, mono
// 12/1.5 in text-2), `.log-view`'s 30rem cap (480px, border-box) with the
// scroll inside and the wrap that never widens the page, and the scroll-edge
// fade: off at rest, the platform's window on each edge that has more behind
// it (32 on a phone, 24 on desktop), and the `.no-scroll-fade` opt-out. The
// fade is read off painted pixels. With a head, `.code-head + pre`: flush,
// the box squared above, r1 below.
import 'dart:typed_data';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final ThemeData _theme = buildCloudyTheme();

const ValueKey<String> _boundary = ValueKey('boundary');

final Color _ground = cloudyMocha.text;

Widget _app(Widget child, {TargetPlatform platform = TargetPlatform.android}) {
  return MaterialApp(
    theme: _theme.copyWith(platform: platform),
    home: Align(
      alignment: Alignment.topLeft,
      child: RepaintBoundary(
        key: _boundary,
        // A ground far from the well, so a faded edge reads plainly.
        child: ColoredBox(
          color: _ground,
          child: SizedBox(width: 400, child: child),
        ),
      ),
    ),
  );
}

String _lines(int n) => [
  for (var i = 0; i < n; i++) '14:02:${i.toString().padLeft(2, '0')} line $i',
].join('\n');

final Finder _box = find.byKey(const ValueKey('cloudyLogView'));
final Finder _text = find.byKey(const ValueKey('cloudyLogText'));
final Finder _scroll = find.byKey(const ValueKey('cloudyLogScroll'));
final Finder _fade = find.byKey(const ValueKey('cloudyLogFade'));

/// The painted RGBA of the boundary, read once per call.
Future<(ByteData, int)> _pixels(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_boundary),
  );
  final width = boundary.size.width.round();
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData();
    image.dispose();
    return data!;
  });
  return (bytes!, width);
}

Color _at(ByteData bytes, int width, int x, int y) {
  final i = (y * width + x) * 4;
  return Color.fromARGB(
    bytes.getUint8(i + 3),
    bytes.getUint8(i),
    bytes.getUint8(i + 1),
    bytes.getUint8(i + 2),
  );
}

/// The sRGB channel distance between two colours, 0..255.
int _distance(Color a, Color b) {
  int ch(double v) => (v * 255).round();
  return [
    (ch(a.r) - ch(b.r)).abs(),
    (ch(a.g) - ch(b.g)).abs(),
    (ch(a.b) - ch(b.b)).abs(),
  ].reduce((m, v) => v > m ? v : m);
}

void main() {
  testWidgets('the surface: well, a 1px line-soft border, r1', (tester) async {
    await tester.pumpWidget(_app(CloudyLogView(text: _lines(3))));
    final deco = tester.widget<Container>(_box).decoration! as BoxDecoration;
    expect(deco.color, cloudyMocha.well);
    expect(deco.border, Border.all(color: cloudyMocha.lineSoft));
    expect(deco.borderRadius, const BorderRadius.all(Radius.circular(12)));
  });

  testWidgets('the text: mono 12 / 1.5 in text-2, 1px + 16px in and '
      '1px + 12px down', (tester) async {
    await tester.pumpWidget(_app(CloudyLogView(text: _lines(3))));
    final style = tester.widget<Text>(_text).style!;
    expect(style.fontFamily, 'packages/cloudy_xui/JetBrainsMono');
    expect(style.fontSize, 12);
    expect(style.fontWeight, FontWeight.w400);
    expect(style.height, 1.5);
    expect(style.color, cloudyMocha.text2);
    final offset = tester.getTopLeft(_text) - tester.getTopLeft(_box);
    expect(offset, const Offset(17, 13));
    // three 18px lines, the padding, the border: the box hugs short output
    expect(tester.getSize(_box).height, 3 * 18 + 2 * 12 + 2);
  });

  testWidgets('the box caps at 480px and scrolls inside', (tester) async {
    await tester.pumpWidget(_app(CloudyLogView(text: _lines(60))));
    expect(tester.getSize(_box).height, 480);
    final before = tester.getTopLeft(_text).dy;
    await tester.drag(_scroll, const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(_text).dy, lessThan(before));
    expect(tester.getSize(_box).height, 480);
  });

  testWidgets('a long line wraps instead of widening the box', (tester) async {
    await tester.pumpWidget(_app(CloudyLogView(text: 'x' * 400 + '\nshort')));
    expect(tester.takeException(), isNull);
    expect(tester.getSize(_box).width, 400);
    expect(tester.getSize(_text).width, 400 - 2 * 17);
    expect(
      tester.widget<SingleChildScrollView>(_scroll).scrollDirection,
      Axis.vertical,
    );
  });

  testWidgets('the fade is off at rest when nothing scrolls', (tester) async {
    await tester.pumpWidget(_app(CloudyLogView(text: _lines(3))));
    await tester.pump();
    final (px, w) = await _pixels(tester);
    final h = tester.getSize(_box).height.round();
    const x = 400 - 8; // the right padding: no glyph reaches it
    expect(_at(px, w, x, 3), cloudyMocha.well);
    expect(_at(px, w, x, h - 3), cloudyMocha.well);
  });

  testWidgets('more below fades the bottom edge; scrolled, both; at the end, '
      'only the top', (tester) async {
    await tester.pumpWidget(_app(CloudyLogView(text: _lines(60))));
    await tester.pump();
    const x = 400 - 8;
    const h = 480;
    const fade = CloudySpace.s8;
    var (px, w) = await _pixels(tester);
    expect(_at(px, w, x, 3), cloudyMocha.well, reason: 'rest: top opaque');
    expect(
      _distance(_at(px, w, x, h - 3), _ground),
      lessThan(_distance(cloudyMocha.well, _ground) ~/ 4),
      reason: 'rest: the bottom edge fades to what is behind',
    );
    expect(
      _distance(_at(px, w, x, h - 30), cloudyMocha.well),
      greaterThan(3),
      reason: 'rest: 29.5px in is inside the 32px phone window',
    );
    // Past the window, the well is whole again.
    expect(_at(px, w, x, h - (fade.toInt() + 2)), cloudyMocha.well);

    await tester.drag(_scroll, const Offset(0, -200));
    await tester.pumpAndSettle();
    (px, w) = await _pixels(tester);
    expect(
      _distance(_at(px, w, x, 2), _ground),
      lessThan(_distance(cloudyMocha.well, _ground) ~/ 4),
      reason: 'scrolled: the top edge fades',
    );
    expect(
      _distance(_at(px, w, x, 30), cloudyMocha.well),
      greaterThan(3),
      reason: 'scrolled: 30.5px in is inside the 32px phone window',
    );
    expect(_at(px, w, x, fade.toInt() + 2), cloudyMocha.well);
    expect(
      _distance(_at(px, w, x, h - 3), _ground),
      lessThan(_distance(cloudyMocha.well, _ground) ~/ 4),
      reason: 'scrolled: the bottom edge still fades',
    );

    await tester.drag(_scroll, const Offset(0, -5000));
    await tester.pumpAndSettle();
    (px, w) = await _pixels(tester);
    expect(_at(px, w, x, h - 3), cloudyMocha.well, reason: 'end: bottom');
    expect(
      _distance(_at(px, w, x, 2), _ground),
      lessThan(_distance(cloudyMocha.well, _ground) ~/ 4),
      reason: 'end: the top still fades',
    );
  });

  testWidgets('on a desktop platform the window is 24', (tester) async {
    await tester.pumpWidget(
      _app(CloudyLogView(text: _lines(60)), platform: TargetPlatform.macOS),
    );
    await tester.pump();
    const x = 400 - 8;
    const h = 480;
    final (px, w) = await _pixels(tester);
    final far = _distance(cloudyMocha.well, _ground);
    // 26.5px from the bottom is past a 24px window and inside a 32px one.
    expect(
      _at(px, w, x, h - 27),
      cloudyMocha.well,
      reason: 'desktop: past the 24px window',
    );
    // 13.5px from the bottom is halfway into the 24px ramp.
    expect(
      _distance(_at(px, w, x, h - 14), cloudyMocha.well),
      greaterThan(far ~/ 4),
      reason: 'desktop: inside the 24px window',
    );
  });

  testWidgets('no-scroll-fade: the box scrolls with no mask', (tester) async {
    await tester.pumpWidget(
      _app(CloudyLogView(text: _lines(60), scrollFade: false)),
    );
    await tester.pump();
    expect(_fade, findsNothing);
    final (px, w) = await _pixels(tester);
    expect(_at(px, w, 400 - 8, 480 - 3), cloudyMocha.well);
  });

  // `.code-head + pre`: the pre keeps its whole 1px line-soft border (its top
  // edge is the line under the head), drops its top radius to 0 and keeps r1
  // (10px) below; no margin sits between the two. The head is 28px: 8px
  // padding either side of an 11px line at line-height 1, its 1px top border.
  testWidgets('a head joins on top: flush, the log squared above and r1 '
      'below', (tester) async {
    await tester.pumpWidget(
      _app(
        CloudyLogView(
          head: const CloudyCodeHead(fileName: 'edge-1.log', language: 'tail'),
          text: _lines(3),
        ),
      ),
    );
    final deco = tester.widget<Container>(_box).decoration! as BoxDecoration;
    expect(deco.border, Border.all(color: cloudyMocha.lineSoft));
    expect(
      deco.borderRadius,
      const BorderRadius.vertical(bottom: Radius.circular(12)),
    );
    final head = tester.getRect(find.byKey(const ValueKey('cloudyCodeHead')));
    final box = tester.getRect(_box);
    expect(head.top, 0);
    expect(head.height, 28);
    expect(box.top, 28);
    expect(box.width, head.width);

    final (px, w) = await _pixels(tester);
    final bottom = box.bottom.round() - 1;
    expect(_at(px, w, 0, 28), cloudyMocha.lineSoft, reason: 'top left square');
    expect(_at(px, w, 399, 28), cloudyMocha.lineSoft, reason: 'top right');
    expect(_at(px, w, 0, bottom), _ground, reason: 'bottom left r1');
    expect(_at(px, w, 399, bottom), _ground, reason: 'bottom right r1');
  });

  testWidgets('with a head the 480px cap holds the log alone', (tester) async {
    await tester.pumpWidget(
      _app(
        CloudyLogView(
          head: const CloudyCodeHead(fileName: 'edge-1.log', language: 'tail'),
          text: _lines(60),
        ),
      ),
    );
    expect(tester.getSize(find.byType(CloudyLogView)).height, 28 + 480);
    expect(tester.getSize(_box).height, 480);
  });

  testWidgets('without a head a tight height still sizes the box', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(SizedBox(height: 300, child: CloudyLogView(text: _lines(3)))),
    );
    expect(tester.getSize(_box).height, 300);
  });

  testWidgets('adding a head keeps the scroll position', (tester) async {
    await tester.pumpWidget(_app(CloudyLogView(text: _lines(60))));
    await tester.drag(_scroll, const Offset(0, -200));
    await tester.pumpAndSettle();
    double offset() => tester
        .state<ScrollableState>(
          find.descendant(of: _scroll, matching: find.byType(Scrollable)),
        )
        .position
        .pixels;
    final before = offset();
    expect(before, greaterThan(0));
    await tester.pumpWidget(
      _app(
        CloudyLogView(
          head: const CloudyCodeHead(fileName: 'edge-1.log', language: 'tail'),
          text: _lines(60),
        ),
      ),
    );
    expect(offset(), before);
  });

  testWidgets('a growing log turns the bottom window on without a scroll', (
    tester,
  ) async {
    await tester.pumpWidget(_app(CloudyLogView(text: _lines(3))));
    await tester.pump();
    await tester.pumpWidget(_app(CloudyLogView(text: _lines(60))));
    await tester.pump();
    final (px, w) = await _pixels(tester);
    expect(
      _distance(_at(px, w, 400 - 8, 480 - 3), _ground),
      lessThan(_distance(cloudyMocha.well, _ground) ~/ 4),
    );
  });
}
