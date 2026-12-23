// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The controls' screen's spinners and progress bars: they close the list, so
// every other control keeps its place, and CONTROL_PROGRESS steps both bars
// on by a fifth at its interval, from full back to a fifth.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/controls.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

List<double> _values(WidgetTester tester) => [
  for (final bar in tester.widgetList<CloudyProgress>(
    find.byType(CloudyProgress),
  ))
    bar.value,
];

final Finder _list = find.descendant(
  of: find.byType(ListView),
  matching: find.byType(Scrollable),
);

/// Scrolls the list to its end, where the bars sit.
Future<void> _reveal(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    // The card's bar, the list's last control.
    find.byWidgetPredicate(
      (w) => w is CloudyProgress && w.semanticLabel == 'Uploading card',
    ),
    400,
    scrollable: _list.first,
  );
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  test('the bars step on by a fifth and wrap from full to a fifth', () {
    expect(nextProgress(0.4), 0.6);
    expect(nextProgress(0.8), 1.0);
    expect(nextProgress(1), 0.2);
  });

  // CONTROL_BUSY=top leads with the busy row, before the selects when
  // CONTROL_SELECTS=top is set too; unset, the row closes the list, after the
  // trailing selects, so every other control keeps its place. A negative
  // index counts from the list's end.
  for (final (busyFirst, selectsFirst, busyAt, selectsAt) in [
    (false, false, -1, -2),
    (false, true, -1, 0),
    (true, false, 0, -1),
    (true, true, 0, 1),
  ]) {
    testWidgets('busy first: $busyFirst, selects first: $selectsFirst puts '
        'the busy row at $busyAt and the selects at $selectsAt', (
      tester,
    ) async {
      // Tall enough that the lazy list builds every child.
      tester.view
        ..physicalSize = const Size(800, 40000)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ControlsApp(busyFirst: busyFirst, selectsFirst: selectsFirst),
      );
      await tester.pump(const Duration(seconds: 1));
      final children =
          (tester.widget<ListView>(find.byType(ListView)).childrenDelegate
                  as SliverChildListDelegate)
              .children;
      int holding(Finder finder) => children.indexWhere(
        (child) => find
            .descendant(of: find.byWidget(child), matching: finder)
            .evaluate()
            .isNotEmpty,
      );
      int at(int index) => index < 0 ? children.length + index : index;
      expect(holding(find.byType(CloudyProgress)), at(busyAt));
      expect(holding(find.byType(CloudySelect<String>)), at(selectsAt));
    });
  }

  testWidgets('a spinner and a bar sit on the page and on a card', (
    tester,
  ) async {
    await tester.pumpWidget(const ControlsApp());
    await tester.pump(const Duration(seconds: 1));
    await _reveal(tester);
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is CloudySpinner && w.variant == CloudySpinnerVariant.standalone,
      ),
      findsNWidgets(2),
    );
    expect(_values(tester), [firstProgress, firstProgress]);
    expect(
      find.ancestor(
        of: find.byType(CloudyProgress),
        matching: find.byType(CloudyCard),
      ),
      findsOneWidget,
    );
  });

  testWidgets('CONTROL_PROGRESS steps both bars at its interval', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ControlsApp(progressEvery: Duration(seconds: 20)),
    );
    await tester.pump(const Duration(seconds: 1));
    await _reveal(tester);
    expect(_values(tester), [firstProgress, firstProgress]);
    await tester.pump(const Duration(seconds: 20));
    expect(_values(tester), [0.6, 0.6]);
    await tester.pump(const Duration(seconds: 20));
    expect(_values(tester), [0.8, 0.8]);
  });
}
