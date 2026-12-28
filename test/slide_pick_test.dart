// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// One finger opens a menu or a select, goes to a row and picks it by letting
// go. What it must not do: pick a row it never went to, open what is off, or
// take the finger from a list that scrolls.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const Key _menu = ValueKey('cloudyMenuPanel');
const Key _options = ValueKey('cloudySelectMenu');

class _Page extends StatefulWidget {
  const new({this.live = true, this.scrolls = false});

  final bool live;
  final bool scrolls;

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  final List<String> log = [];
  final ScrollController list = ScrollController();
  String? tone;

  @override
  void dispose() {
    list.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controls = [
      if (widget.scrolls) const SizedBox(height: 280),
      CloudyButton(
        label: 'Actions',
        loading: !widget.live,
        menu: [
          CloudyMenuItem(label: 'Rename', onPressed: () => log.add('rename')),
          const CloudyMenuItem(label: 'Share'),
          CloudyMenuItem(label: 'Delete', onPressed: () => log.add('delete')),
        ],
      ),
      const SizedBox(height: 40),
      CloudySelect<String>(
        value: tone,
        placeholder: 'Pick a tone',
        options: const [
          CloudySelectOption(value: 'low', label: 'Low'),
          CloudySelectOption(value: 'mid', label: 'Middle'),
          CloudySelectOption(value: 'high', label: 'High'),
        ],
        onChanged: widget.live ? (value) => setState(() => tone = value) : null,
      ),
      if (widget.scrolls) const SizedBox(height: 2000),
    ];
    return Scaffold(
      body: widget.scrolls
          ? ListView(controller: list, children: controls)
          : Column(children: controls),
    );
  }
}

Future<_PageState> _mount(WidgetTester tester, _Page page) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
      home: page,
    ),
  );
  return tester.state(find.byType(_Page));
}

final Finder _anchor = find.widgetWithText(CloudyButton, 'Actions');
Finder _row(String label) => find.byKey(ValueKey('cloudyMenuRow:$label'));

void main() {
  testWidgets('a slide in an open menu acts only on the release row', (
    tester,
  ) async {
    final page = await _mount(tester, const _Page());
    await tester.tap(_anchor);
    await tester.pumpAndSettle();
    final start = tester.getCenter(_row('Rename'));
    final end = tester.getCenter(_row('Delete'));
    for (final to in [tester.getCenter(_row('Share')), Offset.zero, end]) {
      final finger = await tester.startGesture(start);
      await finger.moveTo(end);
      await finger.moveTo(to);
      if (to == end) {
        await finger.cancel();
      } else {
        await finger.up();
      }
      await tester.pumpAndSettle();
      expect(page.log, isEmpty);
      expect(find.byKey(_menu), findsOneWidget);
    }
    final finger = await tester.startGesture(start);
    await tester.pump(const Duration(milliseconds: 300));
    await finger.moveTo(end);
    expect(page.log, isEmpty);
    await finger.up();
    await tester.pumpAndSettle();
    expect(page.log, ['delete']);
    expect(find.byKey(_menu), findsNothing);
  });

  testWidgets('a tap that slips over the edge of its row runs that row, once', (
    tester,
  ) async {
    final log = <int>[];
    for (final (rows, slip) in [
      (3, -17.0),
      (3, 17.0),
      (40, -17.0),
      (40, 17.0),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: buildCloudyTheme(),
          home: Center(
            child: CloudyButton(
              label: 'Actions',
              menu: [
                for (var i = 0; i < rows; i++)
                  CloudyMenuItem(label: 'Row $i', onPressed: () => log.add(i)),
              ],
            ),
          ),
        ),
      );
      await tester.tap(_anchor);
      await tester.pumpAndSettle();
      final row = tester.getRect(_row('Row 1'));
      final finger = await tester.startGesture(
        slip < 0
            ? row.topCenter + const Offset(0, 1)
            : row.bottomCenter - const Offset(0, 1),
      );
      await finger.moveBy(Offset(0, slip));
      await finger.up();
      await tester.pumpAndSettle();
      expect(log, [1], reason: '$rows rows, $slip px');
      log.clear();
    }
  });

  testWidgets('a new action sliding under a resting finger cannot fire', (
    tester,
  ) async {
    final changed = ValueNotifier(false);
    addTearDown(changed.dispose);
    final log = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Center(
          child: ValueListenableBuilder(
            valueListenable: changed,
            builder: (context, remove, _) => CloudyButton(
              label: 'Actions',
              menu: [
                if (!remove)
                  CloudyMenuItem(
                    label: 'Rename',
                    onPressed: () => log.add('rename'),
                  ),
                CloudyMenuItem(
                  label: 'Delete',
                  onPressed: () => log.add('delete'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(_anchor);
    await tester.pumpAndSettle();
    final finger = await tester.startGesture(tester.getCenter(_row('Rename')));
    changed.value = true;
    await tester.pumpAndSettle();
    await finger.up();
    expect(log, isEmpty);
    await tester.tap(_row('Delete'));
    expect(log, ['delete']);
  });

  for (final opens in [true, false]) {
    final from = opens ? 'that opened the menu' : 'in an open menu';
    testWidgets('rows move under a finger $from: it picks the row it has lit, '
        'not the one that came under it', (tester) async {
      final note = ValueNotifier<String?>(null);
      addTearDown(note.dispose);
      final log = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          home: Center(
            child: ListenableBuilder(
              listenable: note,
              builder: (context, _) => CloudyButton(
                label: 'Actions',
                menu: [
                  CloudyMenuItem(
                    label: 'Delete',
                    note: note.value,
                    onPressed: () => log.add('delete'),
                  ),
                  CloudyMenuItem(
                    label: 'Rename',
                    onPressed: () => log.add('rename'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Offset edge() => tester.getRect(_row('Rename')).topCenter;
      final TestGesture finger;
      if (opens) {
        finger = await tester.startGesture(tester.getCenter(_anchor));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
        await finger.moveTo(edge() + const Offset(0, 2));
      } else {
        await tester.tap(_anchor);
        await tester.pumpAndSettle();
        finger = await tester.startGesture(edge() + const Offset(0, 2));
      }
      final at = edge() + const Offset(0, 2);
      await tester.pumpAndSettle();
      note.value = 'It cannot be undone';
      await tester.pumpAndSettle();
      expect(tester.getRect(_row('Delete')).contains(at), isTrue);
      await finger.up();
      await tester.pumpAndSettle();
      expect(log, ['rename']);
    });
  }

  testWidgets('a slide in an open select picks the last option touched', (
    tester,
  ) async {
    final page = await _mount(tester, const _Page());
    await tester.tap(find.byType(CloudySelect<String>));
    await tester.pumpAndSettle();
    final low = tester.getCenter(find.text('Low'));
    final finger = await tester.startGesture(low);
    await finger.moveTo(tester.getCenter(find.text('High')));
    await finger.up();
    await tester.pumpAndSettle();
    expect(page.tone, 'high');
    expect(find.byKey(_options), findsNothing);
  });

  for (final choices in [true, false]) {
    final kind = choices ? 'choices' : 'actions';
    testWidgets('a panel of $kind scrolls on a swipe and picks on a slow '
        'slide', (tester) async {
      final log = <int>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          home: Builder(
            builder: (context) => Center(
              child: CloudyPressable(
                id: 'show',
                semanticLabel: 'Show',
                menu: choices
                    ? null
                    : [
                        for (var i = 0; i < 30; i++)
                          CloudyMenuItem(
                            label: 'Row $i',
                            onPressed: () => log.add(i),
                          ),
                      ],
                onPressed: !choices
                    ? null
                    : () => Navigator.push(
                        context,
                        CloudyPanelRoute<void>(
                          from: 'show',
                          semanticLabel: 'Choices',
                          builder: (_) => CloudyChoices<int>(
                            value: 0,
                            semanticLabel: 'Choices',
                            onChanged: log.add,
                            options: [
                              for (var i = 0; i < 30; i++)
                                CloudySelectOption(value: i, label: 'Row $i'),
                            ],
                          ),
                        ),
                      ),
                child: const Text('Show'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Show'));
      await tester.pumpAndSettle();
      final row = find.text('Row 5');
      final before = tester.getCenter(row);
      await tester.drag(row, const Offset(0, -130));
      await tester.pumpAndSettle();
      expect(log, isEmpty);
      expect(tester.getCenter(row).dy, lessThan(before.dy - 50));
      final finger = await tester.startGesture(tester.getCenter(row));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 40));
        await finger.moveBy(const Offset(0, 4));
      }
      await finger.up();
      await tester.pumpAndSettle();
      expect(log, [6]);
    });
  }

  testWidgets('a finger rests on the button, goes to a row and lets go: that '
      'row runs, once', (tester) async {
    final page = await _mount(tester, const _Page(scrolls: true));
    final finger = await tester.startGesture(tester.getCenter(_anchor));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.byKey(_menu), findsOneWidget);
    await finger.moveTo(tester.getCenter(_row('Share')));
    await finger.moveTo(tester.getCenter(_row('Delete')));
    await tester.pump();
    expect(page.log, isEmpty);
    await finger.up();
    await tester.pumpAndSettle();
    expect(page.log, ['delete']);
    expect(find.byKey(_menu), findsNothing);
  });

  testWidgets('one that sets out toward the menu at once does the same', (
    tester,
  ) async {
    final page = await _mount(tester, const _Page());
    final from = tester.getCenter(_anchor);
    final finger = await tester.startGesture(from);
    for (var i = 1; i <= 20; i++) {
      await finger.moveTo(from + Offset(0, 6.0 * i));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await finger.moveTo(tester.getCenter(_row('Delete')));
    await finger.up();
    await tester.pumpAndSettle();
    expect(page.log, ['delete']);
  });

  testWidgets('one that only rests there, or lets go on a row that is off or '
      'beside them, picks nothing and leaves the menu open', (tester) async {
    final page = await _mount(tester, const _Page());
    final from = tester.getCenter(_anchor);
    for (final to in [null, 'Share', 'beside']) {
      final finger = await tester.startGesture(from);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      await finger.moveTo(switch (to) {
        // No finger rests quite still.
        null => from + const Offset(2, 3),
        'beside' => const Offset(700, 500),
        final row => tester.getCenter(_row(row)),
      });
      await finger.up();
      await tester.pumpAndSettle();
      expect(page.log, isEmpty, reason: '$to');
      expect(find.byKey(_menu), findsOneWidget, reason: '$to');
      await tester.tapAt(const Offset(700, 500));
      await tester.pumpAndSettle();
      expect(find.byKey(_menu), findsNothing, reason: '$to');
    }
  });

  testWidgets('a control that is off opens nothing under a resting finger', (
    tester,
  ) async {
    await _mount(tester, const _Page(live: false));
    for (final control in [_anchor, find.byType(CloudySelect<String>)]) {
      final finger = await tester.startGesture(tester.getCenter(control));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.byKey(_menu), findsNothing);
      expect(find.byKey(_options), findsNothing);
      await finger.up();
    }
  });

  testWidgets('a list still scrolls from a button in it', (tester) async {
    final page = await _mount(tester, const _Page(scrolls: true));
    page.list.jumpTo(250);
    await tester.pump();
    // Down, where its menu would be.
    await tester.drag(_anchor, const Offset(0, 100));
    await tester.pumpAndSettle();
    expect(page.list.offset, lessThan(200));
    expect(find.byKey(_menu), findsNothing);
  });

  testWidgets('a select does the same', (tester) async {
    final page = await _mount(tester, const _Page());
    final select = find.byType(CloudySelect<String>);
    final finger = await tester.startGesture(tester.getCenter(select));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    await finger.moveTo(
      tester.getCenter(
        find.descendant(of: find.byKey(_options), matching: find.text('High')),
      ),
    );
    await finger.up();
    await tester.pumpAndSettle();
    expect(page.tone, 'high');
    expect(find.byKey(_options), findsNothing);
  });
}
