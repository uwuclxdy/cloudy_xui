// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A row that ends in a switch, a CloudyRow or a CloudySettingRow, is one
// settings row: one target, one switch a screen reader hears under the row's
// words, and off or busy when either says so, drawn and over Apple's own
// switch. A row with an onPressed and a button at its end keeps both presses
// and both readings, and one that puts onPressed, menu or panel beside a
// switch names the mistake.
import 'dart:ui' show SemanticsAction, SemanticsActionEvent;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/press.dart' show CloudyPress;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

const Map<String, Object?> _measured = {
  'available': true,
  'reduceTransparency': false,
  'controls': {
    'switch': {'width': 63.0, 'height': 28.0},
  },
};

const _both = TargetPlatformVariant({
  TargetPlatform.android,
  TargetPlatform.iOS,
});

Future<void> _pump(
  WidgetTester tester,
  Widget rows, {
  double width = 377,
}) async {
  if (ThemeData().platform == TargetPlatform.iOS) {
    GlassNative(tester)
      ..support = _measured
      ..install();
  } else {
    addTearDown(CloudyGlassSupport.debugReset);
  }
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme(),
      home: Material(
        child: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(width: width, child: rows),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

List<SemanticsNode> _spoken(WidgetTester tester) => [
  for (final node in tester.semantics.simulatedAccessibilityTraversal())
    if (node.label.isNotEmpty) node,
];

void _readerTap(WidgetTester tester, Finder finder) =>
    tester.binding.platformDispatcher.onSemanticsActionEvent!(
      SemanticsActionEvent(
        type: SemanticsAction.tap,
        viewId: tester.view.viewId,
        nodeId: tester.getSemantics(finder).id,
      ),
    );

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  for (final settingRow in [false, true]) {
    final kind = settingRow ? 'CloudySettingRow' : 'CloudyRow';
    testWidgets('$kind with a CloudyToggle is one switch: a tap on its words '
        'or on the switch flips it once, and a screen reader meets one switch '
        'under the row words', (tester) async {
      final handle = tester.ensureSemantics();
      final heard = <bool>[];
      var value = true;
      await _pump(
        tester,
        StatefulBuilder(
          builder: (context, setState) {
            CloudyToggle toggle() => CloudyToggle(
              value: value,
              semanticLabel: 'Ignored by the row',
              onChanged: (on) {
                heard.add(on);
                setState(() => value = on);
              },
            );
            return CloudyGroup(
              'Alerts',
              children: [
                if (settingRow)
                  CloudySettingRow(
                    label: 'A backup fails',
                    description: 'Also when the app is closed',
                    control: toggle(),
                  )
                else
                  CloudyRow(
                    'A backup fails',
                    note: 'Also when the app is closed',
                    trailing: toggle(),
                  ),
              ],
            );
          },
        ),
      );
      final row = find.byType(settingRow ? CloudySettingRow : CloudyRow);
      if (ThemeData().platform == TargetPlatform.iOS) {
        expect(find.byType(UiKitView), findsOneWidget);
        expect(
          tester.semantics.simulatedAccessibilityTraversal().where(
            (node) => node.platformViewId != null,
          ),
          isEmpty,
          reason: "Apple's switch takes no reading of its own",
        );
      }
      expect(
        find.descendant(of: row, matching: find.byType(CloudyPress)),
        findsOneWidget,
        reason: 'the row is the one target, the switch has no press of its own',
      );
      final rect = tester.getRect(row);
      var current = true;
      for (final at in [
        tester.getCenter(find.text('A backup fails')),
        rect.center,
        rect.centerRight - const Offset(30, 0),
      ]) {
        heard.clear();
        await tester.tapAt(at);
        await tester.pumpAndSettle();
        current = !current;
        expect(heard, [current], reason: '$at');
      }
      expect(_spoken(tester).skip(1).toList(), [
        isSemantics(
          label: settingRow
              ? 'A backup fails\nAlso when the app is closed'
              : 'A backup fails, Also when the app is closed',
          isToggled: current,
          isEnabled: true,
          hasTapAction: true,
          isButton: false,
        ),
      ]);
      heard.clear();
      _readerTap(tester, row);
      await tester.pumpAndSettle();
      expect(heard, [!current], reason: 'a reader tap flips it once');
      handle.dispose();
    }, variant: _both);

    testWidgets('$kind with a CloudyToggle is off when the row or the switch '
        'says off, and busy when the switch says busy', (tester) async {
      final handle = tester.ensureSemantics();
      final heard = <bool>[];
      await _pump(
        tester,
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (settingRow)
              CloudySettingRow(
                label: 'Row off',
                enabled: false,
                control: CloudyToggle(
                  value: true,
                  semanticLabel: 'Row off',
                  onChanged: heard.add,
                ),
              )
            else
              CloudyRow(
                'Row off',
                enabled: false,
                trailing: CloudyToggle(
                  value: true,
                  semanticLabel: 'Row off',
                  onChanged: heard.add,
                ),
              ),
            if (settingRow)
              const CloudySettingRow(
                label: 'Switch off',
                control: CloudyToggle(
                  value: false,
                  semanticLabel: 'Switch off',
                  onChanged: null,
                ),
              )
            else
              const CloudyRow(
                'Switch off',
                trailing: CloudyToggle(
                  value: false,
                  semanticLabel: 'Switch off',
                  onChanged: null,
                ),
              ),
            if (settingRow)
              CloudySettingRow(
                label: 'Busy',
                control: CloudyToggle(
                  value: false,
                  busy: true,
                  semanticLabel: 'Busy',
                  onChanged: heard.add,
                ),
              )
            else
              CloudyRow(
                'Busy',
                trailing: CloudyToggle(
                  value: false,
                  busy: true,
                  semanticLabel: 'Busy',
                  onChanged: heard.add,
                ),
              ),
            if (settingRow)
              CloudySettingRow(
                label: 'Row busy',
                busy: true,
                control: CloudyToggle(
                  value: false,
                  semanticLabel: 'Row busy',
                  onChanged: heard.add,
                ),
              ),
          ],
        ),
      );
      for (final label in [
        'Row off',
        'Switch off',
        'Busy',
        if (settingRow) 'Row busy',
      ]) {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        final row = find.ancestor(
          of: find.text(label),
          matching: find.byWidgetPredicate(
            (w) => w is CloudyRow || w is CloudySettingRow,
          ),
        );
        final rect = tester.getRect(row);
        await tester.tapAt(rect.centerRight - const Offset(30, 0));
        await tester.pumpAndSettle();
      }
      expect(heard, isEmpty);
      expect(_spoken(tester), [
        isSemantics(label: 'Row off', isToggled: true, isEnabled: false),
        isSemantics(label: 'Switch off', isToggled: false, isEnabled: false),
        isSemantics(
          label: 'Busy',
          isToggled: false,
          isEnabled: true,
          hasTapAction: false,
        ),
        if (settingRow)
          isSemantics(
            label: 'Row busy',
            isToggled: false,
            isEnabled: true,
            hasTapAction: false,
          ),
      ]);
      handle.dispose();
    }, variant: _both);
  }

  testWidgets('a disabled row takes no drag of its switch knob', (
    tester,
  ) async {
    final heard = <bool>[];
    await _pump(
      tester,
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CloudySettingRow(
            label: 'Row off',
            enabled: false,
            control: CloudyToggle(
              value: false,
              semanticLabel: 'Row off',
              onChanged: heard.add,
            ),
          ),
          CloudyRow(
            'Row off too',
            enabled: false,
            trailing: CloudyToggle(
              value: false,
              semanticLabel: 'Row off too',
              onChanged: heard.add,
            ),
          ),
        ],
      ),
    );
    for (final label in ['Row off', 'Row off too']) {
      final row = find.ancestor(
        of: find.text(label),
        matching: find.byWidgetPredicate(
          (w) => w is CloudyRow || w is CloudySettingRow,
        ),
      );
      final rect = tester.getRect(row);
      await tester.dragFrom(
        rect.centerRight - const Offset(30, 0),
        const Offset(40, 0),
      );
      await tester.pumpAndSettle();
    }
    expect(heard, isEmpty);
  });

  testWidgets('a CloudyRow with onPressed, menu or panel beside its '
      'CloudyToggle names the mistake and the way out', (tester) async {
    CloudyToggle toggle() =>
        CloudyToggle(value: false, semanticLabel: 'Sync', onChanged: (_) {});
    for (final bad in [
      () => CloudyRow('Sync', trailing: toggle(), onPressed: () {}),
      () => CloudyRow(
        'Sync',
        trailing: toggle(),
        menu: const [CloudyMenuItem(label: 'Now')],
      ),
      () =>
          CloudyRow('Sync', trailing: toggle(), panel: (_) => const Text('x')),
    ]) {
      expect(
        bad,
        throwsA(
          isA<AssertionError>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('CloudyToggle'),
              contains('drop onPressed, menu and panel'),
            ),
          ),
        ),
      );
    }
    // The nearest inputs it lets through.
    expect(() => CloudyRow('Sync', trailing: toggle()), returnsNormally);
    expect(
      () => CloudyRow(
        'Sync',
        trailing: CloudyButton(label: 'Run', onPressed: () {}),
        onPressed: () {},
      ),
      returnsNormally,
    );
  });

  testWidgets('a row with an onPressed and a button at its end keeps both '
      'presses, and a screen reader finds both by their own names', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final log = <String>[];
    await _pump(
      tester,
      CloudyBlock(
        children: [
          CloudyRow(
            'Sync now',
            note: 'Last at 3:00',
            onPressed: () => log.add('row'),
            trailing: CloudyButton(
              label: 'Run',
              onPressed: () => log.add('button'),
            ),
          ),
        ],
      ),
    );
    final nodes = _spoken(tester);
    expect(nodes.map((node) => node.label), ['Sync now, Last at 3:00', 'Run']);
    expect(
      [
        for (final node in nodes)
          node.getSemanticsData().flagsCollection.isButton,
      ],
      [true, true],
    );
    for (final node in nodes) {
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    }
    await tester.tap(find.text('Sync now'));
    await tester.pumpAndSettle();
    expect(log, ['row']);
    log.clear();
    await tester.tap(find.byType(CloudyButton));
    await tester.pumpAndSettle();
    expect(log, ['button']);
    log.clear();
    _readerTap(tester, find.byType(CloudyRow));
    await tester.pumpAndSettle();
    expect(log, ['row']);
    log.clear();
    _readerTap(tester, find.byType(CloudyButton));
    await tester.pumpAndSettle();
    expect(log, ['button']);
    handle.dispose();
  });

  testWidgets('a row with a semanticLabel and a button at its end keeps that '
      'label and the button as two nodes', (tester) async {
    final handle = tester.ensureSemantics();
    final log = <String>[];
    await _pump(
      tester,
      CloudyBlock(
        children: [
          CloudyRow(
            'Sync now',
            note: 'Last at 3:00',
            semanticLabel: 'Sync now, synced',
            onPressed: () => log.add('row'),
            trailing: CloudyButton(
              label: 'Run',
              onPressed: () => log.add('button'),
            ),
          ),
        ],
      ),
    );
    final nodes = _spoken(tester);
    expect(nodes.map((node) => node.label), ['Sync now, synced', 'Run']);
    await tester.tap(find.text('Run'));
    await tester.pumpAndSettle();
    expect(log, ['button']);
    handle.dispose();
  });
}
