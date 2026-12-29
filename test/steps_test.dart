// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySteps: the line between two steps stands on their drawings in every
// frame of a move, and a finger, a reader and a sheet reach every step.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/step_marks.dart' show CloudyStepDrawings;
import 'package:cloudy_xui/src/steps.dart' show CloudyStepRow;
import 'package:cloudy_xui/src/steps_rail.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

CloudyStep _step(
  int id, {
  CloudyStepState state = CloudyStepState.done,
  int lines = 2,
}) => CloudyStep(
  id: id,
  kind: CloudyStepKind.values[id % CloudyStepKind.values.length],
  words: 'Step $id',
  state: state,
  details: (context) =>
      Text([for (var i = 0; i < lines; i++) 'line $i of $id'].join('\n')),
);

void main() {
  late List<CloudyStep> steps;
  late StateSetter change;

  Future<void> show(
    WidgetTester tester,
    List<CloudyStep> first, {
    bool reduce = false,
    CloudyStepsOpen opens = CloudyStepsOpen.both,
  }) async {
    steps = first;
    tester.view
      ..physicalSize = const Size(393, 852)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      CloudyThemeBuilder(
        brightness: Brightness.dark,
        builder: (context, theme) => MaterialApp(
          theme: theme,
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
              child: Material(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: StatefulBuilder(
                    builder: (context, setState) {
                      change = setState;
                      return CloudySteps(steps: steps, opens: opens);
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  RenderCloudyRail rail(WidgetTester tester) =>
      tester.allRenderObjects.whereType<RenderCloudyRail>().first;

  /// Checks one frame: each line runs from drawing to drawing, 12 px off both
  /// middles, and every step's words stand beside its drawing. The drawings'
  /// places are read off the screen.
  void expectJoined(WidgetTester tester, String when) {
    final box = rail(tester);
    final origin = box.localToGlobal(Offset.zero);
    final head = find.descendant(
      of: find.byType(CloudyStepDrawings),
      matching: find.byType(CloudyIcon),
    );
    final heads = {...head.evaluate()};
    final middles = [
      for (final e in find.byType(CloudyIcon).evaluate())
        if (e.size == const Size.square(16) && !heads.contains(e))
          (e.renderObject! as RenderBox).localToGlobal(const Offset(8, 8)) -
              origin,
    ];
    expect(middles.length, box.debugIcons.length, reason: when);
    for (final e in find.textContaining('Step ').evaluate()) {
      final words = e.renderObject! as RenderBox;
      final row = e.findAncestorWidgetOfExactType<CloudyStepRow>();
      if (row == null) continue;
      final middle =
          words.localToGlobal(words.size.center(Offset.zero)).dy - origin.dy;
      expect(
        middles.any((icon) => (icon.dy - middle).abs() < 0.01),
        isTrue,
        reason: '$when: no drawing beside "${row.step.words}"',
      );
    }
    const clear = Offset(0, 12);
    for (final line in box.debugLines) {
      final from = middles.indexWhere(
        (middle) => (middle + clear - line.from).distance < 0.01,
      );
      expect(from, isNonNegative, reason: '$when: no drawing over a line');
      final to = middles[from + 1] - clear;
      expect((to - line.to).distance, lessThan(0.01), reason: when);
    }
  }

  Future<void> run(
    WidgetTester tester,
    String move,
    int frames, {
    bool open = false,
  }) async {
    for (var frame = 0; frame < frames; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      expectJoined(tester, '$move, frame $frame');
      if (!open) continue;
      // The line that leads past a step which comes or goes never fades with
      // it: it would come back in one frame as the line between the two that
      // stay.
      expect(rail(tester).debugLines.first.seen, 1, reason: '$move $frame');
    }
  }

  testWidgets('the lines go with the drawings when steps unfold, fold, turn '
      'round, join and leave', (tester) async {
    await show(tester, [for (var i = 0; i < 3; i++) _step(i)]);
    expect(rail(tester).debugLines, isEmpty);
    final head = tester.getCenter(find.byType(CloudySteps));

    await tester.tapAt(head);
    await run(tester, 'unfolding', 9);
    final half = rail(tester).debugLines;
    expect(half, isNotEmpty);
    // Turned round half way, and again.
    await tester.tapAt(head);
    await run(tester, 'folding again', 4);
    await tester.tapAt(head);
    await run(tester, 'unfolding again', 40);
    final whole = rail(tester).debugLines;
    expect(whole, hasLength(2));

    // A fold inside a row pushes the next drawing and the line after it.
    await tester.tap(find.text('Step 0'));
    await run(tester, 'a row opens', 40);
    final long = rail(tester).debugLines.first;
    expect(
      (long.to - long.from).distance,
      greaterThan((whole.first.to - whole.first.from).distance + 20),
    );

    change(() => steps = [...steps, _step(3)]);
    await tester.pump();
    expect(rail(tester).debugLines, hasLength(2));
    await run(tester, 'a step joins', 40, open: true);
    expect(rail(tester).debugLines, hasLength(3));
    change(() => steps = [steps[0], ...steps.skip(2)]);
    await tester.pump();
    await run(tester, 'a step leaves', 6, open: true);
    change(() => steps = [for (var i = 0; i < 4; i++) _step(i)]);
    await tester.pump();
    await run(tester, 'it comes back half way', 40, open: true);
    expect(rail(tester).debugLines, hasLength(3));

    await tester.tapAt(head);
    await run(tester, 'folding', 60);
    expect(rail(tester).debugLines, isEmpty);
  });

  testWidgets('what an open step holds lives on when a second step joins', (
    tester,
  ) async {
    CloudyStep field(int id) => CloudyStep(
      id: id,
      kind: CloudyStepKind.values[id % CloudyStepKind.values.length],
      words: 'Step $id',
      details: (context) => const TextField(),
    );
    await show(tester, [field(0)]);
    await tester.tapAt(tester.getCenter(find.byType(CloudySteps)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'half a sentence');
    change(() => steps = [field(0), field(1)]);
    for (var frame = 0; frame < 30; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.text('half a sentence'), findsOneWidget);
    }
    await tester.pumpAndSettle();
  });

  testWidgets('a change ends on a whole wrapped row in both layouts', (
    tester,
  ) async {
    final diff = CloudyDiff.between('before ' * 60, 'after ' * 90);
    var beside = false;
    await show(tester, [
      CloudyStep(
        id: 1,
        kind: CloudyStepKind.change,
        words: 'Change',
        details: (_) => StatefulBuilder(
          builder: (context, set) => CloudyDiffView(
            diff,
            fileName: 'file.ts',
            sideBySide: beside,
            onSideBySide: (value) => set(() => beside = value),
          ),
        ),
      ),
    ]);
    await tester.tap(find.text('Change'));
    await tester.pumpAndSettle();
    final view = find.byType(CloudyDiffView);
    final strip = find.byKey(const ValueKey('cloudyCodeHead'));
    for (final layout in [false, true, false]) {
      if (beside != layout) {
        await tester.tapAt(tester.getTopRight(strip) - const Offset(24, -24));
        await tester.pumpAndSettle();
      }
      expect(beside, layout);
      final start = tester.getBottomLeft(strip).dy;
      final end = tester.getBottomLeft(view).dy - CloudySpace.inset;
      // Eight 19 px rows fit under the switch, including a partial line of
      // source. The next row would run past the preview.
      expect(end - start, 8 * 19);
      expect(find.text('Show all').hitTestable(), findsOneWidget);
    }
  });

  testWidgets('a failed command shows the end of a long log immediately', (
    tester,
  ) async {
    final log = List.generate(500, (i) => 'line $i').join('\n');
    await show(tester, [
      CloudyStep(
        id: 1,
        kind: CloudyStepKind.command,
        words: 'Run',
        state: CloudyStepState.failed,
        details: (_) => CloudyLogView(text: log),
      ),
    ], reduce: true);
    await tester.tap(find.text('Run'));
    await tester.pump();
    final last = find.textContaining('line 499', findRichText: true);
    expect(last, findsWidgets);
    final box = tester.getRect(find.byType(CloudyLogView));
    expect(tester.getBottomLeft(last).dy, box.bottom - CloudySpace.inset);
    expect(box.height, 10 * 19 + 2 * CloudySpace.inset);
    await tester.pumpAndSettle();
  });

  testWidgets('a long log shows its first lines in place and opens whole in '
      'the sheet', (tester) async {
    await show(tester, [_step(0, lines: 200)]);
    await tester.tapAt(tester.getCenter(find.byType(CloudySteps)));
    await tester.pumpAndSettle();
    final box = tester.getSize(find.byType(CloudySteps));
    expect(box.height, lessThan(340));
    await tester.tap(find.text('Show all'));
    await tester.pumpAndSettle();
    expect(find.byType(CloudyStepsPage), findsOneWidget);
    // One route, one back.
    final navigator = tester.state<NavigatorState>(
      find.byType(Navigator).first,
    );
    await navigator.maybePop();
    await tester.pumpAndSettle();
    expect(find.byType(CloudyStepsPage), findsNothing);
  });

  testWidgets('whoever opens one step whole gets from there to all of them, '
      'and back from any', (tester) async {
    await show(tester, [_step(0), _step(1, lines: 200), _step(2)]);
    await tester.tapAt(tester.getCenter(find.byType(CloudySteps)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Step 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show all'));
    await tester.pumpAndSettle();
    Finder inSheet(String text) => find
        .descendant(of: find.byType(CloudyStepsPage), matching: find.text(text))
        .hitTestable();
    expect(inSheet('Step 0'), findsNothing);
    await tester.tap(inSheet('2 of 3'));
    await tester.pumpAndSettle();
    expect(inSheet('2 of 3'), findsNothing);
    await tester.tap(inSheet('Step 2'));
    await tester.pumpAndSettle();
    expect(inSheet('line 0 of 2\nline 1 of 2'), findsOneWidget);
    final navigator = tester.state<NavigatorState>(
      find.byType(Navigator).first,
    );
    await navigator.maybePop();
    await tester.pumpAndSettle();
    expect(inSheet('Step 0'), findsOneWidget);
    await navigator.maybePop();
    await tester.pumpAndSettle();
    expect(find.byType(CloudyStepsPage), findsNothing);
  });

  testWidgets('an open sheet hears of a step that joins, and a back goes from '
      'a step to the list first', (tester) async {
    await show(tester, [
      _step(0),
      _step(1, state: CloudyStepState.running),
    ], opens: CloudyStepsOpen.inSheet);
    await tester.tap(find.text('Step 0'));
    await tester.pump(const Duration(milliseconds: 600));
    change(() => steps = [...steps, _step(2)]);
    await tester.pump();
    // The sheet hears of it with the next frame, and its row comes from then.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    final sheet = find.byType(CloudyStepsPage);
    Finder inSheet(String text) =>
        find.descendant(of: sheet, matching: find.text(text));
    expect(inSheet('Step 2'), findsWidgets);
    await tester.tap(inSheet('Step 0'));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.textContaining('line 0 of 0'), findsOneWidget);
    final navigator = tester.state<NavigatorState>(
      find.byType(Navigator).first,
    );
    await navigator.maybePop();
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 800));
    expect(sheet, findsOneWidget);
    expect(inSheet('Step 0'), findsWidgets);
    await navigator.maybePop();
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 800));
    expect(sheet, findsNothing);
  });

  testWidgets('a sheet that is pulled down, or tapped beside, closes from the '
      'page of a step', (tester) async {
    for (final (name, close) in <(String, Future<void> Function())>[
      (
        'pulled',
        () => tester.fling(
          find.byKey(const ValueKey('cloudySheetPane')),
          const Offset(0, 500),
          2000,
        ),
      ),
      ('beside', () => tester.tapAt(const Offset(200, 20))),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await show(tester, [
        _step(0),
        _step(1),
        _step(2),
      ], opens: CloudyStepsOpen.inSheet);
      await tester.tapAt(tester.getCenter(find.byType(CloudySteps)));
      await tester.pumpAndSettle();
      final sheet = find.byType(CloudyStepsPage);
      await tester.tap(
        find.descendant(of: sheet, matching: find.text('Step 0')).first,
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('line 0 of 0'), findsOneWidget);
      await close();
      await tester.pumpAndSettle();
      expect(sheet, findsNothing, reason: name);
    }
  });

  testWidgets('the sheet is as high as the page in front of it, up to its half '
      'stop, however the pages follow each other', (tester) async {
    final sheet = find.byKey(const ValueKey('cloudySheetPane'));
    double high() => tester.getSize(sheet).height;
    Future<void> tap(String words) async {
      await tester.tap(
        find.descendant(
          of: find.byType(CloudyStepsPage),
          matching: find.text(words),
        ),
      );
    }

    Future<void> back() =>
        tester.state<NavigatorState>(find.byType(Navigator).first).maybePop();

    Future<void> open(List<CloudyStep> steps) async {
      await show(tester, steps, opens: CloudyStepsOpen.inSheet);
      await tester.tapAt(tester.getCenter(find.byType(CloudySteps)));
      await tester.pumpAndSettle();
    }

    // 0.5556 of 852.
    const half = 473.37;
    await open([_step(0), _step(1, lines: 200), _step(2)]);
    final list = high();
    // The handle's room, the head, three rows and the room under them.
    expect(list, 14 + 40 + 3 * 48 + 8);
    await tap('Step 1');
    await tester.pumpAndSettle();
    expect(high(), closeTo(half, 0.1));
    await back();
    await tester.pumpAndSettle();
    expect(high(), list);
    // A back in the middle of the way.
    await tap('Step 0');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    await back();
    await tester.pumpAndSettle();
    expect(high(), list);
    // A row that joins.
    change(() => steps = [...steps, _step(3)]);
    await tester.pumpAndSettle();
    expect(high(), list + 48);
    await back();
    await tester.pumpAndSettle();

    await open([for (var i = 0; i < 40; i++) _step(i)]);
    expect(high(), closeTo(half, 0.1));
    // From the whole screen into a short step, and back to the whole screen.
    await tester.tap(find.byKey(const ValueKey('cloudySheetGrabber')));
    await tester.pumpAndSettle();
    final whole = high();
    expect(whole, greaterThan(800));
    await tap('Step 4');
    await tester.pumpAndSettle();
    expect(high(), lessThan(200));
    expect(tester.getRect(sheet).bottom, 844);
    await back();
    await tester.pumpAndSettle();
    expect(high(), whole);
    // Pulled down to half meanwhile, it stays there.
    await tester.tap(find.byKey(const ValueKey('cloudySheetGrabber')));
    await tester.pumpAndSettle();
    await tap('Step 4');
    await tester.pumpAndSettle();
    await back();
    await tester.pumpAndSettle();
    expect(high(), closeTo(half, 0.1));
  });

  testWidgets('the sheet of 400 steps opens at the one at work and builds '
      'only those near it', (tester) async {
    await show(tester, [
      for (var i = 0; i < 399; i++) _step(i),
      _step(399, state: CloudyStepState.running),
    ], opens: CloudyStepsOpen.inSheet);
    await tester.tapAt(tester.getCenter(find.byType(CloudySteps)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
    final rows = find.descendant(
      of: find.byType(CloudyStepsPage),
      matching: find.byType(CloudyStepRow, skipOffstage: false),
    );
    expect(rows.evaluate().length, lessThan(100));
    expect(
      find.descendant(of: rows, matching: find.text('Step 399…')).hitTestable(),
      findsOneWidget,
    );
  });

  testWidgets('opening builds the rows once and lays no word of the head out '
      'again', (tester) async {
    await show(tester, [for (var i = 0; i < 4; i++) _step(i)]);
    final words = tester.renderObject<RenderParagraph>(
      find
          .descendant(
            of: find.byType(CloudySteps),
            matching: find.byType(RichText),
          )
          .first,
    );
    final before = words.size;
    await tester.tapAt(tester.getCenter(find.byType(CloudySteps)));
    await tester.pump();
    var builds = 0;
    debugOnRebuildDirtyWidget = (element, builtOnce) => builds++;
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    await tester.pump(const Duration(milliseconds: 16));
    builds = 0;
    await tester.pump(const Duration(milliseconds: 16));
    // The arrow that turns over is the one thing built in the move.
    expect(builds, lessThanOrEqualTo(2));
    expect(words.size, before);
    debugOnRebuildDirtyWidget = null;
    await tester.pumpAndSettle();
  });
}
