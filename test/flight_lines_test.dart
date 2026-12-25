// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Words that break their lines anew on their way from the typing box into the
// chat: they set out as they stood in the box and land as the message shows
// them, or they would jump at one of the two ends.
import 'dart:ui' as ui;

import 'package:cloudy_xui/src/flight_lines.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

const Color _ground = Color(0xFF202020);
const TextStyle _style = TextStyle(
  fontFamily: 'packages/cloudy_xui/Onest',
  fontSize: 16,
  height: 1.4,
  color: Color(0xFFFFFFFF),
);
const Size _room = Size(320, 400);

Future<List<int>> _picture(
  WidgetTester tester,
  void Function(Canvas canvas) draw,
) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawRect(Offset.zero & _room, Paint()..color = _ground);
  draw(canvas);
  final picture = recorder.endRecording();
  late final List<int> bytes;
  await tester.runAsync(() async {
    final image = await picture.toImage(
      _room.width.toInt(),
      _room.height.toInt(),
    );
    bytes = (await image.toByteData())!.buffer.asUint8List().toList();
    image.dispose();
  });
  picture.dispose();
  return bytes;
}

/// How many pixels differ by more than a letter's edge does when it stands a
/// fraction of a pixel aside.
int _unlike(List<int> a, List<int> b) {
  var count = 0;
  for (var i = 0; i < a.length; i += 4) {
    if ((a[i] - b[i]).abs() > 90) count++;
  }
  return count;
}

void main() {
  const long =
      'Please make the front page load faster for people on a slow connection. '
      'The pictures at the top are the worst part of it, they are far too '
      'large for a phone and none of them is loaded late';
  for (final (name, text) in [
    ('a sentence', long),
    ('paragraphs with an empty line', '$long\n\nThen tell me.\n$long'),
    ('a word longer than a line', 'See ${'abcdefghij' * 5} and tell me more'),
  ]) {
    for (final direction in TextDirection.values) {
      for (final (from, to) in [(300.0, 262.0), (262.0, 300.0)]) {
        testWidgets('$name stands at both ends as a text of that width does, '
            '${direction.name}, $from to $to', (tester) async {
          // Where the words begin stays: at the left, or at the right.
          const right = 310.0;
          Future<List<int>> plain(double wide) => _picture(tester, (canvas) {
            final painter = TextPainter(
              text: TextSpan(text: text, style: _style),
              textDirection: direction,
            )..layout(maxWidth: wide);
            final left = direction == TextDirection.ltr
                ? 10.0
                : right - painter.width;
            painter
              ..paint(canvas, Offset(left, 10))
              ..dispose();
          });
          final lines = CloudyLinesAnew.between(
            TextSpan(text: text, style: _style),
            from: from,
            to: to,
            direction: direction,
            scaler: TextScaler.noScaling,
          )!;
          addTearDown(lines.dispose);
          final left = direction == TextDirection.ltr ? 10.0 : right - to;
          Future<List<int>> at(double share) => _picture(
            tester,
            (canvas) => lines.paint(canvas, Offset(left, 10), share, _ground),
          );
          expect(_unlike(await at(0), await plain(from)), 0);
          expect(_unlike(await at(1), await plain(to)), 0);
          // The comparison sees a text that breaks elsewhere.
          expect(_unlike(await plain(from), await plain(to)), greaterThan(50));
        });
      }
    }
  }
}
