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
  bool open = false;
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
      CloudyMenu(
        open: open,
        onOpenChanged: (value) => setState(() => open = value),
        anchor: CloudyButton(
          label: 'Actions',
          onPressed: widget.live ? () => setState(() => open = !open) : null,
        ),
        items: [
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
