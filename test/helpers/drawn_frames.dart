// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The frames a screen draws because something asked for them. A look at
// `hasScheduledFrame` between two pumps misses those a timer asks for.
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';

final List<Duration> _drawn = [];
bool _listens = false;

/// Shows [milliseconds] of a screen that refreshes [hz] times a second, and
/// gives the time of each frame that was asked for.
Future<List<Duration>> drawnIn(
  WidgetTester tester,
  int milliseconds, {
  int hz = 90,
}) async {
  if (!_listens) {
    _listens = true;
    tester.binding.addPersistentFrameCallback(
      (_) => _drawn.add(SchedulerBinding.instance.currentFrameTimeStamp),
    );
  }
  _drawn.clear();
  int at(int refresh) => refresh * Duration.microsecondsPerSecond ~/ hz;
  for (var i = 0; i < milliseconds * hz ~/ 1000; i++) {
    await tester.pump(Duration(microseconds: at(i + 1) - at(i)));
  }
  return [..._drawn];
}
