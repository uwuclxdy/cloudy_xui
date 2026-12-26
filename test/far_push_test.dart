// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/haptics.dart';

void main() {
  for (final start in [true, false]) {
    testWidgets(
      'only the outer action runs, past half on release (start: $start)',
      (tester) async {
        final played = recordHaptics(tester);
        final calls = <String>[];
        final sign = start ? 1.0 : -1.0;
        final actions = [
          CloudySwipeAction(
            icon: CloudyIcons.folder,
            label: 'Keep',
            onPressed: () => calls.add('keep'),
          ),
          CloudySwipeAction(
            icon: CloudyIcons.home,
            label: 'Send',
            farPush: true,
            onPressed: () => calls.add('send'),
          ),
        ];
        await tester.pumpWidget(
          MaterialApp(
            theme: buildCloudyTheme(),
            home: Material(
              child: Center(
                child: SizedBox(
                  width: 360,
                  height: 70,
                  child: CloudySwipeActions(
                    start: start ? actions.reversed.toList() : const [],
                    end: start ? const [] : actions,
                    child: const ColoredBox(
                      key: ValueKey('row'),
                      color: Colors.blue,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        final row = find.byKey(const ValueKey('row'));
        final origin = tester.getCenter(row);
        for (final cancel in [true, false]) {
          final finger = await tester.startGesture(
            origin - Offset(sign * 120, 0),
          );
          for (final dx in [40, 120, 20, 5, -12, 45]) {
            await finger.moveBy(Offset(sign * dx, 0));
            await tester.pump();
          }
          expect(tester.getCenter(row), origin + Offset(sign * 218, 0));
          expect(played, [tick, tick]);
          played.clear();
          expect(calls, isEmpty);
          if (cancel) {
            await finger.cancel();
          } else {
            await finger.up();
          }
          await tester.pumpAndSettle();
          expect(calls, cancel ? <String>[] : ['send']);
          expect(tester.getCenter(row), origin);
        }
        await tester.flingFrom(origin, Offset(sign * 110, 0), 1100);
        await tester.pumpAndSettle();
        expect(calls, ['send']);
      },
    );
  }

  testWidgets('undo while the row still leaves brings the whole row back', (
    tester,
  ) async {
    final mail = Object();
    final items = [mail];
    late StateSetter change;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Material(
          child: StatefulBuilder(
            builder: (context, set) {
              change = set;
              return CloudyGlideList<Object>(
                items: items,
                idOf: (item) => item,
                same: identical,
                builder: (context, item) => CloudySwipeActions(
                  end: [
                    CloudySwipeAction(
                      icon: CloudyIcons.folder,
                      label: 'Archive',
                      farPush: true,
                      onPressed: () => set(items.clear),
                    ),
                  ],
                  child: const SizedBox(height: 60, child: Text('Mail')),
                ),
              );
            },
          ),
        ),
      ),
    );
    final row = find.text('Mail');
    final start = tester.getTopLeft(row);
    await tester.dragFrom(const Offset(650, 30), const Offset(-540, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(items, isEmpty);
    change(() => items.add(mail));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(row), start);
  });

  testWidgets('a push binds to the moving row under the finger at touchdown', (
    tester,
  ) async {
    final rows = List.generate(10, (i) => i);
    final calls = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Material(
          child: Center(
            child: SizedBox(
              width: 360,
              child: StatefulBuilder(
                builder: (context, set) => CloudyGlideList<int>(
                  items: rows,
                  idOf: (i) => i,
                  builder: (context, i) => CloudySwipeActions(
                    end: [
                      CloudySwipeAction(
                        icon: CloudyIcons.folder,
                        label: 'Archive',
                        farPush: true,
                        onPressed: () => set(() {
                          calls.add(i);
                          rows.remove(i);
                        }),
                      ),
                    ],
                    child: SizedBox(height: 52, child: Text('Item $i')),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 10; i++) {
      final y = tester.getCenter(find.text('Item $i')).dy;
      final finger = await tester.startGesture(Offset(550, y));
      await finger.moveBy(const Offset(-40, 0));
      await tester.pump(const Duration(milliseconds: 16));
      await finger.moveBy(const Offset(-190, 0));
      await tester.pump(const Duration(milliseconds: 16));
      await finger.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      expect(calls, List.generate(i + 1, (i) => i));
    }
    await tester.pumpAndSettle();
    expect(find.byType(CloudySwipeActions), findsNothing);
  });
}
