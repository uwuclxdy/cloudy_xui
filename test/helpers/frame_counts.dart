// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Counts what a frame costs: how many widgets it builds and how many render
// objects it lays out.
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pumps [frames] frames of 16 ms and returns the most any of them built and
/// laid out.
Future<({int builds, int layouts})> costOf(
  WidgetTester tester, {
  int frames = 8,
}) async {
  var builds = 0;
  var layouts = 0;
  var mostBuilds = 0;
  var mostLayouts = 0;
  final print = debugPrint;
  debugOnRebuildDirtyWidget = (_, _) => builds++;
  debugPrintLayouts = true;
  debugPrint = (message, {wrapWidth}) {
    if (message != null && message.startsWith('Laying out')) layouts++;
  };
  try {
    for (var i = 0; i < frames; i++) {
      builds = layouts = 0;
      await tester.pump(const Duration(milliseconds: 16));
      if (builds > mostBuilds) mostBuilds = builds;
      if (layouts > mostLayouts) mostLayouts = layouts;
    }
  } finally {
    debugPrint = print;
    debugPrintLayouts = false;
    debugOnRebuildDirtyWidget = null;
  }
  return (builds: mostBuilds, layouts: mostLayouts);
}
