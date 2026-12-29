// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Pull to refresh: the finger holds the list, letting go past the mark starts
// one refresh and nothing else does, and the room closes however it ends.
//
// ignore_for_file: unnecessary_type_name_in_constructor
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/mark_drawing.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/haptics.dart';

const Duration _frame = Duration(milliseconds: 16);

class _Pulls {
  _Pulls(this.tester) {
    addTearDown(scroll.dispose);
  }

  final WidgetTester tester;
  final List<Completer<bool>> runs = [];
  final ScrollController scroll = ScrollController();

  Future<void> pump({
    int rows = 40,
    int list = 1,
    TargetPlatform platform = TargetPlatform.android,
    Widget Function(Widget child)? around,
  }) {
    final pull = CloudyPullToRefresh(
      onRefresh: () {
        runs.add(Completer());
        return runs.last.future;
      },
      child: ListView(
        key: ValueKey(list),
        controller: scroll,
        children: [
          for (var i = 0; i < rows; i++)
            SizedBox(
              height: 60,
              child: i == 3
                  ? ListView(
                      scrollDirection: Axis.horizontal,
                      children: const [SizedBox(width: 3000)],
                    )
                  : Text('Row $i'),
            ),
        ],
      ),
    );
    return tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme().copyWith(platform: platform),
        home: Material(child: around?.call(pull) ?? pull),
      ),
    );
  }

  /// Where the list stood once the finger held it.
  double held = 0;

  double get top => tester.getTopLeft(find.text('Row 1')).dy - 60;

  Future<void> run([int frames = 60]) async {
    for (var i = 0; i < frames; i++) {
      await tester.pump(_frame);
    }
  }

  /// Puts a finger down, lets the list take it, and moves it by [steps]. The
  /// first way is not the same everywhere: Apple's scroll view keeps a part.
  Future<TestGesture> finger(List<double> steps) async {
    final finger = await tester.startGesture(const Offset(200, 100));
    await finger.moveBy(const Offset(0, kTouchSlop + 0.1));
    await tester.pump(_frame);
    held = top;
    for (final step in steps) {
      await finger.moveBy(Offset(0, step));
      await tester.pump(_frame);
    }
    return finger;
  }
}

void main() {
  for (final platform in touchPlatforms) {
    testWidgets(
      'the list stands at the finger, both ways, on ${platform.name}',
      (tester) async {
        final pulls = _Pulls(tester);
        await pulls.pump(platform: platform);
        final finger = await pulls.finger([10, 15]);
        expect(pulls.top, moreOrLessEquals(pulls.held + 25, epsilon: 0.01));
        await finger.moveBy(const Offset(0, -20));
        await tester.pump();
        expect(pulls.top, moreOrLessEquals(pulls.held + 5, epsilon: 0.01));
        expect(pulls.scroll.offset, 0);
        // Past its place the list scrolls on with what is left of the step.
        await finger.moveBy(const Offset(0, -40));
        await tester.pump();
        expect(pulls.top, moreOrLessEquals(pulls.held - 35, epsilon: 0.01));
        expect(
          pulls.scroll.offset,
          moreOrLessEquals(-pulls.top, epsilon: 0.01),
        );
        await finger.up();
        await pulls.run();
        expect(pulls.runs, isEmpty);
      },
    );
  }

  testWidgets('the mark jumps up while letting go would start one, falls back '
      'when it no longer would, and never hangs out of its room', (
    tester,
  ) async {
    final pulls = _Pulls(tester);
    await pulls.pump();
    // The mark as it is painted, its size on the way in it.
    Rect mark() {
      final drawing = find.byWidgetPredicate((w) => w is CloudyDrawingCross);
      return Rect.fromPoints(
        tester.getTopLeft(drawing),
        tester.getBottomRight(drawing),
      );
    }

    final finger = await pulls.finger([12]);
    expect(mark().height, lessThanOrEqualTo(pulls.top));
    // Just short of the 48 px that arm it, and just past them.
    await finger.moveBy(Offset(0, 45 - pulls.top));
    await pulls.run();
    final before = mark().height;
    await finger.moveBy(const Offset(0, 5));
    await pulls.run();
    expect(mark().height, greaterThan(before * 1.4));
    await finger.moveBy(const Offset(0, -5));
    await pulls.run();
    expect(mark().height, moreOrLessEquals(before, epsilon: 0.01));
    await finger.up();
    await pulls.run();
    expect(pulls.runs, isEmpty);
  });

  testWidgets('letting go past the mark starts one, and a pull while it runs '
      'starts none', (tester) async {
    final played = recordHaptics(tester);
    final pulls = _Pulls(tester);
    await pulls.pump(rows: 5);
    var finger = await pulls.finger([20, 30, -40]);
    expect(played, [tick, tick]);
    await finger.up();
    await pulls.run();
    expect(pulls.runs, isEmpty);
    expect(pulls.top, 0);

    finger = await pulls.finger([30, 30]);
    await finger.up();
    expect(played, [tick, tick, tick, snap]);
    await pulls.run();
    expect(pulls.runs, hasLength(1));
    expect(pulls.top, 48);

    finger = await pulls.finger([40, 40]);
    await finger.up();
    await pulls.run();
    expect(pulls.runs, hasLength(1));
    expect(pulls.top, 48);

    pulls.runs.single.complete(true);
    await pulls.run(100);
    expect(pulls.top, 0);
    expect(played, [tick, tick, tick, snap]);
  });

  testWidgets('one that fails says so for a while and closes, and its error '
      'reaches the app', (tester) async {
    final phases = <CloudyPullPhase>[];
    Widget draws(BuildContext _, ValueListenable<CloudyPull> pull, double _) =>
        ValueListenableBuilder(
          valueListenable: pull,
          builder: (_, now, _) {
            if (phases.isEmpty || phases.last != now.phase) {
              phases.add(now.phase);
            }
            return const SizedBox();
          },
        );
    final errors = <Object>[];
    await runZonedGuarded(() async {
      final pulls = _Pulls(tester);
      await pulls.pump(
        around: (child) => CloudyMarkDrawing(pull: draws, child: child),
      );
      final finger = await pulls.finger([30, 30]);
      await finger.up();
      await pulls.run();
      pulls.runs.single.completeError('no connection');
      await pulls.run(70);
      expect(pulls.top, 48);
      await pulls.run(80);
      expect(pulls.top, 0);
    }, (error, _) => errors.add(error));
    expect(errors, ['no connection']);
    expect(phases, [
      CloudyPullPhase.pulling,
      CloudyPullPhase.armed,
      CloudyPullPhase.running,
      CloudyPullPhase.failed,
      CloudyPullPhase.closing,
    ]);
  });

  testWidgets('a list taken away under the finger starts nothing', (
    tester,
  ) async {
    final pulls = _Pulls(tester);
    await pulls.pump();
    final finger = await pulls.finger([30, 30]);
    // Another scroll view takes its place, as when a list turns out empty.
    await pulls.pump(rows: 8, list: 2);
    await finger.up();
    await pulls.run();
    // Its content changes, which makes a scroll view look at itself again.
    await pulls.pump(rows: 30, list: 2);
    await pulls.run();
    expect(pulls.runs, isEmpty);
    expect(pulls.top, 0);
  });

  testWidgets('what lies sideways in the list keeps its own finger, and a '
      'screen reader has a button', (tester) async {
    final semantics = tester.ensureSemantics();
    final pulls = _Pulls(tester);
    await pulls.pump();
    final before = pulls.top;
    await tester.dragFrom(const Offset(300, 200), const Offset(-100, 0));
    await tester.pump();
    expect(pulls.top, before);
    final button = tester.getSemantics(find.bySemanticsLabel('Refresh').first);
    tester.binding.platformDispatcher.onSemanticsActionEvent!(
      SemanticsActionEvent(
        type: SemanticsAction.tap,
        viewId: tester.view.viewId,
        nodeId: button.id,
      ),
    );
    await pulls.run();
    expect(pulls.runs, hasLength(1));
    pulls.runs.single.complete(true);
    await pulls.run();
    semantics.dispose();
  });
}
