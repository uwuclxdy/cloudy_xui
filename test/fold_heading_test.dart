// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('keys and a reader toggle the list without moving focus', (
    tester,
  ) async {
    final heading = FocusNode();
    addTearDown(heading.dispose);
    final heard = <bool>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Material(
          child: StatefulBuilder(
            builder: (context, change) => CloudyFoldHeading(
              title: 'Jobs',
              value: '20',
              focusNode: heading,
              autofocus: true,
              open: heard.lastOrNull ?? false,
              onChanged: (value) => change(() => heard.add(value)),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final node = find.bySemanticsLabel('Jobs, 20');
    for (final key in [
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.space,
      null,
    ]) {
      for (final open in [true, false]) {
        if (key == null) {
          tester.semantics.tap(find.semantics.byLabel('Jobs, 20'));
        } else {
          await tester.sendKeyEvent(key);
        }
        await tester.pumpAndSettle();
        expect(heading.hasPrimaryFocus, isTrue);
        expect(
          tester.getSemantics(node),
          isSemantics(isButton: true, isExpanded: open, hasTapAction: true),
        );
      }
    }
    expect(heard, [true, false, true, false, true, false]);
  });

  testWidgets('opening thousands builds only the nearby rows', (tester) async {
    final built = <int>{};
    final rows = List.generate(5000, (i) => i);
    var open = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Material(
          child: StatefulBuilder(
            builder: (context, change) => CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: CloudyFoldHeading(
                    title: 'Jobs',
                    open: open,
                    onChanged: (next) => change(() => open = next),
                  ),
                ),
                CloudyGlideList<int>.sliver(
                  items: open ? rows : const [],
                  idOf: (i) => i,
                  builder: (context, i) {
                    built.add(i);
                    return SizedBox(height: 60, child: Text('Job $i'));
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final heading = find.byType(CloudyFoldHeading);
    final place = tester.getRect(heading);
    for (final shown in [true, false]) {
      await tester.tap(heading);
      await tester.pump();
      await tester.pumpAndSettle();
      expect(tester.getRect(heading), place);
      expect(find.text('Job 0'), shown ? findsOneWidget : findsNothing);
      expect(built, containsAll([0, 1, 2, 3, 4, 5, 6, 7, 8]));
      expect(built, everyElement(lessThan(20)));
    }
  });
}
