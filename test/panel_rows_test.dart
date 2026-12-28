// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The rows an app lists by hand in a CloudyPanelRoute take one sliding finger.
// What must not happen: an action that runs twice, or not at all; one of a row
// that is off, that the finger never went to, or that has come under it since;
// a press of something in the panel that is no such row.
import 'package:cloudy_xui/cloudy_xui.dart'
    hide CloudyBlockRow, CloudyPressable;
import 'package:cloudy_xui/src/app_rows.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/haptics.dart';

// The panel lies over a page that a pop too many would take.
Future<void> _open(WidgetTester tester, WidgetBuilder panel) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
      home: const Text('home'),
    ),
  );
  tester
      .state<NavigatorState>(find.byType(Navigator))
      .push(
        CloudyPageRoute<void>(
          builder: (context) => Scaffold(
            body: Center(
              child: CloudyButton(
                id: 'open',
                label: 'open',
                onPressed: () => Navigator.push(
                  context,
                  CloudyPanelRoute<void>(
                    from: 'open',
                    semanticLabel: 'panel',
                    builder: panel,
                  ),
                ),
              ),
            ),
          ),
        ),
      )
      .ignore();
  await tester.pumpAndSettle();
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Future<TestGesture> _slide(
  WidgetTester tester,
  List<String> words, {
  Duration rest = const Duration(milliseconds: 40),
}) async {
  final finger = await tester.startGesture(
    tester.getCenter(find.text(words.first)),
  );
  await tester.pump(rest);
  for (final word in words.skip(1)) {
    await finger.moveTo(tester.getCenter(find.text(word)));
    await tester.pump(const Duration(milliseconds: 40));
  }
  return finger;
}

Widget _column(List<Widget> children) =>
    Column(mainAxisSize: MainAxisSize.min, children: children);

void main() {
  for (final plain in [true, false]) {
    final kind = plain ? 'CloudyRow' : 'CloudyBlockRow.pressable';
    testWidgets('$kind: a finger goes from the first to the third and lets go: '
        'that one runs, once, felt twice on the way', (tester) async {
      final log = <String>[];
      final felt = recordHaptics(tester);
      await _open(tester, (context) {
        Widget row(String word) {
          void run() {
            Navigator.pop(context);
            log.add(word);
          }

          return plain
              ? CloudyRow(word, onPressed: run)
              : CloudyBlockRow.pressable(
                  semanticLabel: word,
                  onPressed: run,
                  child: Text(word),
                );
        }

        return _column([row('one'), row('two'), row('three')]);
      });
      final finger = await _slide(tester, ['one', 'two', 'three']);
      await finger.up();
      await tester.pumpAndSettle();
      expect(log, ['three']);
      expect(felt, [tick, tick]);
      expect(find.text('one'), findsNothing);
      expect(find.text('open'), findsOneWidget);
    });
  }

  for (final kind in ['CloudyRow', 'CloudyBlockRow', 'CloudyPressable']) {
    testWidgets('$kind with a menu: a finger that rests on it goes on into the '
        'menu and picks once, one that slides onto it opens it, and a back '
        'shuts the menu before the panel', (tester) async {
      final log = <String>[];
      final menu = [
        for (final word in ['A', 'B', 'C'])
          CloudyMenuItem(label: word, onPressed: () => log.add(word)),
      ];
      await _open(
        tester,
        (context) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CloudyRow('first', onPressed: () => log.add('first')),
            switch (kind) {
              'CloudyRow' => CloudyRow('more', menu: menu),
              'CloudyBlockRow' => CloudyBlockRow.pressable(
                semanticLabel: 'more',
                menu: menu,
                child: const Text('more'),
              ),
              _ => CloudyPressable(
                semanticLabel: 'more',
                menu: menu,
                child: const SizedBox(height: 48, child: Text('more')),
              ),
            },
          ],
        ),
      );
      var finger = await _slide(tester, [
        'more',
      ], rest: const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      await finger.moveTo(tester.getCenter(find.text('B')));
      await tester.pump();
      await finger.up();
      await tester.pumpAndSettle();
      expect(log, ['B']);
      expect(find.text('B'), findsNothing);

      finger = await _slide(tester, ['first', 'more']);
      await finger.up();
      await tester.pumpAndSettle();
      expect(log, ['B']);
      expect(find.text('B'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('B'), findsNothing);
      expect(find.text('first'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('first'), findsNothing);
      expect(find.text('open'), findsOneWidget);
    });
  }

  testWidgets('a switch row flips once, felt once, and the panel stays; a row '
      'that is off or busy is neither felt nor pressed', (tester) async {
    final log = <String>[];
    final felt = recordHaptics(tester);
    await _open(
      tester,
      (context) => _column([
        CloudyRow('first', onPressed: () => log.add('first')),
        CloudySettingRow(
          label: 'switch',
          value: false,
          onChanged: (on) => log.add('$on'),
        ),
        CloudyRow('off', enabled: false, onPressed: () => log.add('off')),
        CloudyBlockRow.pressable(
          semanticLabel: 'busy',
          busy: true,
          onPressed: () => log.add('busy'),
          child: const Text('busy'),
        ),
      ]),
    );
    for (final to in ['switch', 'off', 'busy']) {
      final finger = await _slide(tester, ['first', to]);
      await finger.up();
      await tester.pumpAndSettle();
    }
    expect(log, ['true']);
    expect(felt, [tick]);
    expect(find.text('switch'), findsOneWidget);
  });

  testWidgets('what else a panel holds is not pressed by a finger that comes '
      'from a row', (tester) async {
    final log = <String>[];
    await _open(
      tester,
      (context) => _column([
        CloudyRow('row', onPressed: () => log.add('row')),
        CloudyCopyRow('copy', value: 'x', onCopy: () => log.add('copy')),
        CloudyBlock(
          children: [
            CloudyRow('in a block', onPressed: () => log.add('in a block')),
          ],
        ),
        CloudyPressable(
          semanticLabel: 'small',
          onPressed: () => log.add('small'),
          child: const Text('small'),
        ),
      ]),
    );
    for (final to in ['copy', 'in a block', 'small']) {
      final finger = await _slide(tester, ['row', to]);
      await finger.up();
      await tester.pumpAndSettle();
      expect(log, isEmpty, reason: to);
    }
  });

  testWidgets("a button that lies in a row keeps its press, the package's or "
      "the app's own", (tester) async {
    final log = <String>[];
    await _open(
      tester,
      (context) => CloudyBlockRow.pressable(
        semanticLabel: null,
        onPressed: () => log.add('row'),
        child: Row(
          children: [
            const Text('row'),
            CloudyButton(label: 'button', onPressed: () => log.add('button')),
            GestureDetector(
              onTap: () => log.add('own'),
              child: const Text('own'),
            ),
            SizedBox(
              width: 80,
              child: Slider(value: 0, onChanged: (_) => log.add('slider')),
            ),
          ],
        ),
      ),
    );
    for (final part in [
      find.text('button'),
      find.text('own'),
      find.byType(Slider),
      find.text('row'),
    ]) {
      await tester.tap(part);
      await tester.pumpAndSettle();
    }
    expect(log, ['button', 'own', 'slider', 'row']);
  });

  for (final list in [false, true]) {
    testWidgets('${list ? 'a list in a panel' : 'a tall panel'} scrolls on a '
        'swipe and picks under a finger that rests', (tester) async {
      final log = <int>[];
      Widget row(int i) => CloudyRow('Row $i', onPressed: () => log.add(i));
      await _open(
        tester,
        (context) => list
            ? SizedBox(
                width: 240,
                height: 400,
                child: ListView.builder(itemBuilder: (_, i) => row(i)),
              )
            : _column([for (var i = 0; i < 30; i++) row(i)]),
      );
      final row5 = find.text('Row 5');
      final before = tester.getCenter(row5).dy;
      await tester.drag(row5, const Offset(0, -130));
      await tester.pumpAndSettle();
      expect(log, isEmpty);
      expect(tester.getCenter(row5).dy, lessThan(before - 50));
      final finger = await _slide(tester, [
        'Row 5',
        'Row 6',
      ], rest: const Duration(milliseconds: 150));
      await finger.up();
      await tester.pumpAndSettle();
      expect(log, [6]);
    });
  }

  testWidgets('rows that change under a finger run nothing', (tester) async {
    final log = <String>[];
    var rows = ['one', 'two', 'three'];
    late StateSetter set;
    await _open(
      tester,
      (context) => StatefulBuilder(
        builder: (context, setState) {
          set = setState;
          return _column([
            for (final row in rows)
              CloudyRow(row, onPressed: () => log.add(row)),
          ]);
        },
      ),
    );
    for (final now in [
      ['none', 'one', 'two', 'three'],
      ['two', 'three'],
      ['three', 'two', 'one'],
    ]) {
      set(() => rows = ['one', 'two', 'three']);
      await tester.pumpAndSettle();
      final finger = await _slide(tester, ['three', 'one']);
      set(() => rows = now);
      await tester.pump();
      await finger.up();
      await tester.pumpAndSettle();
      expect(log, isEmpty, reason: '$now');
    }
  });
}
