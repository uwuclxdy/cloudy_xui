// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Counts what one frame costs: which widgets were built and which boxes were
// laid out in it.
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The widgets built and the render objects laid out in one frame.
typedef FrameWork = ({List<Widget> builds, List<RenderObject> layouts});

/// Pumps one frame, [step] later, and counts its work.
///
/// A box is laid out when it is dirty after the build or when its constraints
/// change in the layout; a parent that only asks a clean child again costs
/// nothing and is not counted.
Future<FrameWork> workOf(WidgetTester tester, [Duration? step]) async {
  final builds = <Widget>[];
  final prior = debugOnRebuildDirtyWidget;
  debugOnRebuildDirtyWidget = (element, _) => builds.add(element.widget);
  try {
    await tester.pump(step, EnginePhase.build);
    final dirty = <RenderObject>{};
    final clean = <RenderObject, Constraints>{};
    _walk(tester.binding.rootElement!.renderObject!, (object) {
      if (object.debugNeedsLayout) {
        dirty.add(object);
      } else {
        // Read, never set: whether they change is what is counted.
        // ignore: invalid_use_of_protected_member
        clean[object] = object.constraints;
      }
    });
    await tester.pump(Duration.zero);
    _walk(tester.binding.rootElement!.renderObject!, (object) {
      if (dirty.contains(object)) return;
      final before = clean[object];
      // As above.
      // ignore: invalid_use_of_protected_member
      if (before != object.constraints) dirty.add(object);
    });
    return (builds: builds, layouts: dirty.toList());
  } finally {
    debugOnRebuildDirtyWidget = prior;
  }
}

void _walk(RenderObject object, void Function(RenderObject object) visit) {
  if (object is! RenderView) visit(object);
  object.visitChildren((child) => _walk(child, visit));
}

/// How many of each type [things] holds, for a failure to show.
Map<String, int> tally(Iterable<Object> things) {
  final counts = <String, int>{};
  for (final thing in things) {
    counts.update('${thing.runtimeType}', (n) => n + 1, ifAbsent: () => 1);
  }
  return counts;
}
