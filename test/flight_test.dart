// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A message on its way from the typing box into the chat and back: it starts
// where its words stood, sideways leads, and it lands in its place, whoever
// changes their mind meanwhile.
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/composer_page.dart';
import 'helpers/glide_oracle.dart';

const Spring _follows = (stiffness: 170, damping: 26);

/// The colour of a message's ground on the test page.
const Color _ground = Color(0xFF334455);

/// Where a message's ground is drawn now, read off the picture of the screen:
/// a flying message is painted where it is not laid out.
Future<Rect?> _drawn(WidgetTester tester) async {
  final view = tester.binding.renderViews.single;
  final layer = view.debugLayer! as OffsetLayer;
  final size = tester.view.physicalSize;
  late Rect? found;
  await tester.runAsync(() async {
    final image = await layer.toImage(Offset.zero & size);
    final bytes = (await image.toByteData())!;
    final wide = image.width;
    double? left;
    double? top;
    var right = 0.0;
    var bottom = 0.0;
    for (var y = 0; y < image.height; y++) {
      for (var x = 0; x < wide; x++) {
        final at = (y * wide + x) * 4;
        final same =
            (bytes.getUint8(at) - 0x33).abs() < 3 &&
            (bytes.getUint8(at + 1) - 0x44).abs() < 3 &&
            (bytes.getUint8(at + 2) - 0x55).abs() < 3;
        if (!same) continue;
        left = left == null || x < left ? x.toDouble() : left;
        top ??= y.toDouble();
        right = x + 1 > right ? x + 1 : right;
        bottom = y + 1;
      }
    }
    image.dispose();
    found = left == null ? null : Rect.fromLTRB(left, top!, right, bottom);
  });
  return found;
}

/// The picture of [area] on the screen now.
Future<List<int>> _seen(WidgetTester tester, Rect area) async {
  final layer = tester.binding.renderViews.single.debugLayer! as OffsetLayer;
  late List<int> bytes;
  await tester.runAsync(() async {
    final image = await layer.toImage(area);
    bytes = (await image.toByteData())!.buffer.asUint8List().toList();
    image.dispose();
  });
  return bytes;
}

CloudyComposerController _box([String text = '']) {
  final box = CloudyComposerController(text: text);
  addTearDown(box.dispose);
  return box;
}

void main() {
  testWidgets('a sent message leaves from its words, sideways first, and lands '
      'in its place', (tester) async {
    final box = _box('hello there');
    final page = await pumpComposer(tester, box);
    box.expand();
    await tester.pumpAndSettle();
    final words = wordsAt(tester);
    page.send('a');
    await tester.pump();
    // The ground of a message begins 8 before its words, and comes up round
    // them on the first of the way.
    final start = words - const Offset(8, 8);
    expect(await _drawn(tester), isNull);

    final place = tester.getRect(
      find.byWidgetPredicate((w) => w is ColoredBox && w.color == _ground),
    );
    var time = Duration.zero;
    for (var i = 0; i < 4; i++) {
      final step = Duration(milliseconds: i == 0 ? 128 : 48);
      await tester.pump(step);
      time += step;
      final up = glideFrom(_follows, 0, 1, 8, time).at;
      final across = 1 - math.pow(1 - up, 1.8);
      final now = (await _drawn(tester))!;
      expect(
        now.left,
        moreOrLessEquals(
          start.dx + (place.left - start.dx) * across,
          epsilon: 1.5,
        ),
      );
      expect(
        now.top,
        moreOrLessEquals(start.dy + (place.top - start.dy) * up, epsilon: 1.5),
      );
      expect(across, greaterThan(up));
    }
    await tester.pumpAndSettle();
    expect(
      (await _drawn(tester))!.topLeft,
      within(distance: 1, from: place.topLeft),
    );
  });

  testWidgets('a message that opens a page goes to its place there, and '
      'neither down nor back sideways on its way', (tester) async {
    final box = _box();
    late BuildContext from;
    tester.view
      ..physicalSize = const Size(393, 852)
      ..viewInsets = const FakeViewPadding(bottom: 336)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        builder: (context, child) => CloudyFlight(child: child!),
        home: CloudyScreen(
          body: (context, _) => Align(
            alignment: const Alignment(-1, -0.4),
            child: Builder(
              builder: (context) {
                from = context;
                return const Text('hello there');
              },
            ),
          ),
          foot: CloudyComposer(id: 'box', controller: box, onSend: () {}),
        ),
      ),
    );
    expect(CloudyFlight.launch(from, 'a'), isTrue);
    Navigator.push(
      from,
      CloudyPageRoute<void>(
        from: 'box',
        builder: (_) => CloudyScreen(
          head: const CloudyTopBar(title: 'A new chat'),
          body: (context, padding) => Align(
            alignment: Alignment.topRight,
            child: Padding(
              padding: padding,
              child: const CloudyFlightPlace(
                id: 'a',
                child: ColoredBox(color: _ground, child: Text('hello there')),
              ),
            ),
          ),
        ),
      ),
    ).ignore();
    Rect? before;
    for (var i = 0; i < 45; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      final now = await _drawn(tester);
      if (now == null) continue;
      if (before != null) {
        expect(now.left, greaterThanOrEqualTo(before.left), reason: '$i');
        expect(now.top, lessThanOrEqualTo(before.top), reason: '$i');
      }
      before = now;
    }
    await tester.pumpAndSettle();
    expect(
      before!.topLeft,
      within(distance: 1, from: tester.getTopLeft(find.text('hello there'))),
    );
  });

  testWidgets('what is sent stays in sight until its place joins the page', (
    tester,
  ) async {
    final box = _box('hello there');
    final page = await pumpComposer(tester, box);
    box.expand();
    await tester.pumpAndSettle();
    final words = wordsAt(tester) & const Size(80, 22);
    final before = await _seen(tester, words);
    final text = box.take(id: 'a');
    for (var frame = 0; frame < 4; frame++) {
      await tester.pump();
      expect(await _seen(tester, words), before, reason: 'frame $frame');
    }
    page.change(
      () => page.messages.add((id: 'a', text: text, files: const [])),
    );
    await tester.pump();
    expect(await _seen(tester, words), before);
    await tester.pumpAndSettle();
    expect(await _drawn(tester), isNotNull);
  });

  testWidgets('a chat that moves takes what flies along', (tester) async {
    final box = _box('hello there');
    final page = await pumpComposer(tester, box);
    page.send('a');
    await frames(tester, const Duration(milliseconds: 150));
    Finder ground() =>
        find.byWidgetPredicate((w) => w is ColoredBox && w.color == _ground);
    final drawn = (await _drawn(tester))!;
    final place = tester.getRect(ground());
    expect(drawn.top, greaterThan(place.top + 20));
    page.change(
      () => page.messages.insert(0, (id: 'old', text: 'old', files: const [])),
    );
    await tester.pump();
    final moved = tester.getRect(ground().last);
    expect(moved.top, greaterThan(place.top + 20));
    final now = tester.getRect(ground().first);
    // The one in its place is seen too: the lower edge is the flying one's.
    expect(
      (await _drawn(tester))!.bottom - drawn.bottom,
      moreOrLessEquals(moved.top - place.top, epsilon: 1.5),
    );
    expect(now.top, place.top);
  });

  testWidgets('a refused one goes back into the box, from its place and from '
      'half way', (tester) async {
    for (final wait in [1500, 120]) {
      final box = _box('hello there');
      final page = await pumpComposer(tester, box);
      page.send('a');
      await frames(tester, Duration(milliseconds: wait));
      final before = (await _drawn(tester))!;
      expect(page.refuse('a'), isTrue);
      await tester.pump();
      final first = (await _drawn(tester))!;
      expect(
        (first.topLeft - before.topLeft).distance,
        lessThan(2),
        reason: '$wait',
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect((await _drawn(tester))!.top, greaterThan(before.top));
      await tester.pumpAndSettle();
      expect(await _drawn(tester), isNull);
      expect(find.text('hello there'), findsOneWidget);
      expect(box.text.text, 'hello there');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('two on their way both land, and one that never comes is '
      'forgotten', (tester) async {
    final box = _box('one');
    final page = await pumpComposer(tester, box);
    page.send('a');
    await tester.pump(const Duration(milliseconds: 60));
    box.text.text = 'two';
    page.send('b');
    await tester.pump(const Duration(milliseconds: 60));
    box.text.text = 'three';
    expect(box.take(id: 'nobody'), 'three');
    await tester.pumpAndSettle();
    expect(find.text('one'), findsOneWidget);
    expect(find.text('two'), findsOneWidget);
    final drawn = (await _drawn(tester))!;
    final placed = tester
        .getRect(find.text('one'))
        .expandToInclude(tester.getRect(find.text('two')))
        .inflate(8);
    expect(drawn.top, moreOrLessEquals(placed.top, epsilon: 1));
    expect(drawn.bottom, moreOrLessEquals(placed.bottom, epsilon: 1));
    // A place that comes much later under that id just stands there.
    page.change(
      () => page.messages.add((id: 'nobody', text: 'late', files: const [])),
    );
    await tester.pump();
    final late = (await _drawn(tester))!;
    expect(late.bottom, moreOrLessEquals(placed.bottom + 38, epsilon: 2));
  });

  testWidgets('under reduced motion a message just comes', (tester) async {
    final box = _box('hello there');
    final page = await pumpComposer(tester, box, reduce: true);
    page.send('a');
    await tester.pump();
    final place = tester.getRect(
      find.byWidgetPredicate((w) => w is ColoredBox && w.color == _ground),
    );
    expect(
      (await _drawn(tester))!.topLeft,
      within(distance: 1, from: place.topLeft),
    );
  });
}
