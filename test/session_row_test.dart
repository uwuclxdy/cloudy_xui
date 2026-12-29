// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _row({CloudyRowAsk? ask, String? label, String? note}) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Scaffold(
    body: Center(
      child: SizedBox(
        width: 360,
        child: CloudyListRow(
          title: 'Build',
          note: note,
          figure: ask == null ? '28 tok/s' : null,
          ask: ask,
          meta: const [Text('work')],
          semanticLabel: label,
          time: 'now',
          onPressed: () {},
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('the first note leaves the speed and last line in place', (
    tester,
  ) async {
    final row = find.byType(CloudyListRow);
    final speed = find.text('28 tok/s');
    final last = find.text('work');
    (Rect, Rect, Rect) places() =>
        (tester.getRect(row), tester.getRect(speed), tester.getRect(last));
    await tester.pumpWidget(_row(note: 'Reading'));
    final withNote = places();
    for (final note in [null, 'Writing', null]) {
      await tester.pumpWidget(_row(note: note));
      expect(places(), withNote);
      await tester.pumpAndSettle();
      expect(places(), withNote);
    }
  });

  testWidgets('the count takes no height and is spoken once in either label', (
    tester,
  ) async {
    final row = find.byType(CloudyListRow);
    for (final label in [null, 'Build ls']) {
      Widget sample(int count) => _row(
        label: label,
        ask: CloudyRowAsk(
          id: 1,
          what: 'ls',
          others: count,
          words: CloudyAskWords(others: (n) => 'waiting $n'),
          onAnswer: null,
        ),
      );
      await tester.pumpWidget(sample(0));
      await tester.pumpAndSettle();
      final size = tester.getSize(row);
      await tester.pumpWidget(sample(2));
      await tester.pumpAndSettle();
      expect(tester.getSize(row), size);
      expect(find.byType(CloudyTag), findsOneWidget);
      expect(
        tester.semantics
            .simulatedAccessibilityTraversal()
            .map((n) => n.label)
            .where((s) => s.contains('waiting')),
        [
          if (label == null)
            'Build, ls, waiting 2, now'
          else
            '$label, waiting 2',
        ],
      );
    }
  });

  testWidgets('the next identical request takes no second tap on Allow', (
    tester,
  ) async {
    final answers = <(int, bool)>[];
    Widget request(int id) => _row(
      ask: CloudyRowAsk(
        id: id,
        what: 'ls',
        others: 3 - id,
        onAnswer: ({required allowed}) => answers.add((id, allowed)),
      ),
    );
    await tester.pumpWidget(request(1));
    await tester.pump(const Duration(seconds: 1));
    final allow = tester.getCenter(find.byType(CloudyButton).last);
    await tester.tapAt(allow);
    await tester.pumpWidget(request(2));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tapAt(allow);
    expect(answers, [(1, true)]);
    await tester.pump(const Duration(seconds: 1));
    await tester.tapAt(allow);
    expect(answers, [(1, true), (2, true)]);
  });

  testWidgets('a double tap answers once, however soon the app refuses', (
    tester,
  ) async {
    for (final allowed in [true, false]) {
      final answers = <bool>[];
      Widget request(CloudyAskState state) => _row(
        ask: CloudyRowAsk(
          id: allowed,
          what: 'ls',
          state: state,
          onAnswer: ({required allowed}) => answers.add(allowed),
        ),
      );
      await tester.pumpWidget(request(CloudyAskState.open));
      await tester.pump(const Duration(seconds: 1));
      final buttons = find.byType(CloudyButton);
      final button = tester.getCenter(allowed ? buttons.last : buttons.first);
      await tester.tapAt(button);
      await tester.pumpWidget(request(CloudyAskState.refused));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(button);
      expect(answers, [allowed]);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tapAt(button);
      expect(answers, [allowed, allowed]);
    }
  });
}
