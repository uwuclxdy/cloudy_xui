// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/haptics.dart';

void main() {
  for (final start in [true, false]) {
    testWidgets(
      'only the outer action runs beyond the tiles on release (start: $start)',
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
          expect(
            tester.getCenter(row).dx,
            closeTo(origin.dx + sign * 301.33, 0.01),
          );
          expect(played, [tick]);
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

  testWidgets('a first flick waits for the width of its actions', (
    tester,
  ) async {
    final calls = <double>[];
    for (final distance in [90.0, 96.0, 120.0]) {
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: buildCloudyTheme(),
          home: Material(
            child: Center(
              child: SizedBox(
                width: 377,
                height: 58,
                child: CloudySwipeActions(
                  end: [
                    CloudySwipeAction(
                      icon: CloudyIcons.folder,
                      label: distance == 120
                          ? 'Archive conversation'
                          : 'Archive',
                      farPush: true,
                      onPressed: () => calls.add(distance),
                    ),
                  ],
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        ),
      );
      final finger = await tester.startGesture(const Offset(500, 300));
      await finger.moveBy(Offset(-distance, 0));
      await finger.up();
      await tester.pumpAndSettle();
    }
    expect(calls, [96.0]);
  });

  testWidgets('a repeat before rebuild needs the first row to leave', (
    tester,
  ) async {
    for (final remove in [true, false]) {
      final rows = [0, 1, 2];
      final calls = <int>[];
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: buildCloudyTheme(),
          home: Material(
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
                        if (remove) rows.remove(i);
                      }),
                    ),
                  ],
                  child: SizedBox(height: 58, child: Text('Item $i')),
                ),
              ),
            ),
          ),
        ),
      );
      for (var i = 0; i < 2; i++) {
        final finger = await tester.startGesture(const Offset(600, 29));
        await finger.moveBy(const Offset(-40, 0));
        await tester.pump();
        await finger.moveBy(const Offset(-130, 0));
        await tester.pump();
        await finger.up();
      }
      await tester.pumpAndSettle();
      expect(calls, remove ? [0, 1] : [0]);
    }
  });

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

  testWidgets('a tap runs the action that is seen there, and it alone', (
    tester,
  ) async {
    final calls = <String>[];
    Future<TestGesture> push(double by, {bool start = false}) async {
      calls.clear();
      final actions = [
        CloudySwipeAction(
          icon: CloudyIcons.home,
          label: 'Keep',
          onPressed: () => calls.add('keep'),
        ),
        CloudySwipeAction(
          icon: CloudyIcons.trash,
          label: 'Delete',
          farPush: true,
          onPressed: () => calls.add('delete'),
        ),
      ];
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: buildCloudyTheme(),
          home: Material(
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 377,
                height: 58,
                child: CloudySwipeActions(
                  start: start ? actions.reversed.toList() : const [],
                  end: start ? const [] : actions,
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        ),
      );
      final sign = start ? 1.0 : -1.0;
      final finger = await tester.startGesture(Offset(188 - sign * 160, 29));
      await finger.moveBy(Offset(sign * 20, 0));
      await tester.pump();
      await finger.moveBy(Offset(sign * (by - 20), 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      return finger;
    }

    // Pushed past the mark and pulled back, the outer action still lies over
    // a part of the inner one.
    for (final start in [false, true]) {
      for (final (fromEdge, seen) in [(142.0, 'keep'), (85.0, 'delete')]) {
        final finger = await push(220, start: start);
        await finger.moveBy(Offset(start ? -60 : 60, 0));
        await tester.pump(const Duration(milliseconds: 16));
        await finger.up();
        await tester.pump(const Duration(milliseconds: 16));
        await tester.tapAt(Offset(start ? fromEdge : 377 - fromEdge, 29));
        expect(calls, [seen], reason: '$fromEdge from the edge');
        await tester.pumpAndSettle();
      }
    }

    // A second finger taps while the first holds the row, which then goes on
    // past the mark and lets go.
    for (final label in ['Keep', 'Delete']) {
      final finger = await push(160);
      await tester.tap(find.text(label));
      await tester.pump();
      await finger.moveBy(const Offset(-80, 0));
      await tester.pump(const Duration(milliseconds: 100));
      await finger.up();
      await tester.pumpAndSettle();
      expect(calls, [label.toLowerCase()]);
    }

    // On the row that stands open now, a touch that slips is no push yet.
    for (final (slip, ran) in [
      (40.0, <String>[]),
      (50.0, ['delete']),
    ]) {
      await (await push(160)).up();
      await tester.pumpAndSettle();
      final finger = await tester.startGesture(
        tester.getCenter(find.text('Keep')),
      );
      await finger.moveBy(Offset(-slip, 0));
      await tester.pump();
      await finger.up();
      await tester.pumpAndSettle();
      expect(calls, ran, reason: 'slipped $slip');
    }
  });
}
