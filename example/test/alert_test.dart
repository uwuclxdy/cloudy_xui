// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The alert's screen off glass (the test platform): each button opens the
// package's drawn alert, a pick shows as the receipt, and ALERT_OPEN opens
// the first one at launch; cancel lands where Apple puts it whatever order
// ALERT_REVERSE passes.
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/alert.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a pick in the alert shows as the receipt', (tester) async {
    await tester.pumpWidget(const AlertApp());
    await tester.pumpAndSettle();
    expect(find.text('Last: none'), findsOneWidget);

    await tester.tap(find.text('Open alert'));
    await tester.pumpAndSettle();
    expect(find.text('Export'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Last: delete'), findsOneWidget);

    await tester.tap(find.text('Open alert, no cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep'));
    await tester.pumpAndSettle();
    expect(find.text('Last: keep'), findsOneWidget);
  });

  testWidgets('cancel leads the pair and ends the stack, whatever the order', (
    tester,
  ) async {
    for (final reverse in [false, true]) {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(AlertApp(reverse: reverse));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open pair'));
      await tester.pumpAndSettle();
      final cancel = tester.getCenter(find.text('Cancel'));
      final delete = tester.getCenter(find.text('Delete'));
      expect(cancel.dy, delete.dy, reason: 'reverse: $reverse');
      expect(cancel.dx, lessThan(delete.dx), reason: 'reverse: $reverse');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open alert'));
      await tester.pumpAndSettle();
      final ys = [
        for (final label in ['Archive', 'Export', 'Delete', 'Cancel'])
          tester.getCenter(find.text(label)).dy,
      ];
      expect(ys.last, greaterThan(ys.take(3).reduce(math.max)));
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Last: cancel'), findsOneWidget);
    }
  });

  testWidgets('ALERT_OPEN opens the first alert at launch', (tester) async {
    await tester.pumpWidget(const AlertApp(openAtLaunch: true));
    await tester.pumpAndSettle();
    expect(find.byType(CloudyModal), findsOneWidget);
    expect(find.text('Archive'), findsOneWidget);
  });
}
