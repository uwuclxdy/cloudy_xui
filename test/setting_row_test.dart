// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A setting row: a switch row is one target and one thing to a screen reader,
// drawn or Apple's; a control stands beside its label or goes under it and
// keeps what is being typed all the while.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

/// The probe's reply on an iOS 26+ that measured the switch and the slider at
/// launch: the iOS 27.0 simulator's sizes.
const Map<String, Object?> _measured = {
  'available': true,
  'reduceTransparency': false,
  'controls': {
    'switch': {'width': 63.0, 'height': 28.0},
    'slider': {'width': null, 'height': 34.0},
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
    // The next test may be an Apple one, which asks anew.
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

void main() {
  testWidgets('a tap anywhere on a switch row flips it once, a row with '
      'nothing to hear it flips nothing, and a screen reader meets one switch '
      'that says both lines', (tester) async {
    final handle = tester.ensureSemantics();
    final heard = <bool>[];
    await _pump(
      tester,
      CloudyGroup(
        'Alerts',
        children: [
          CloudySettingRow(
            label: 'A backup fails',
            description: 'Also when the app is closed',
            value: true,
            onChanged: heard.add,
          ),
          const CloudySettingRow(label: 'A disk is full', value: false),
        ],
      ),
    );
    final row = tester.getRect(find.byType(CloudySettingRow).first);
    for (final at in [
      tester.getCenter(find.text('A backup fails')),
      row.centerRight - const Offset(30, 0),
      row.center,
    ]) {
      heard.clear();
      await tester.tapAt(at);
      await tester.pumpAndSettle();
      expect(heard, [false], reason: '$at');
    }
    heard.clear();
    await tester.tap(find.text('A disk is full'));
    expect(heard, isEmpty);
    expect(_spoken(tester).skip(1).toList(), [
      isSemantics(
        label: 'A backup fails\nAlso when the app is closed',
        isToggled: true,
        isEnabled: true,
        hasTapAction: true,
        isButton: false,
      ),
      isSemantics(label: 'A disk is full', isToggled: false, isEnabled: false),
    ]);
    handle.dispose();
  }, variant: _both);

  testWidgets('a slider row is one thing to a screen reader: both lines, the '
      'value and its steps', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      CloudyBlock(
        children: [
          CloudySettingRow(
            label: 'Keep for',
            description: 'Older ones are deleted',
            slider: CloudySlider(
              value: 30,
              format: (days) => '${days.round()} days',
              onChanged: (_) {},
            ),
          ),
        ],
      ),
    );
    expect(find.text('30 days'), findsOneWidget);
    expect(_spoken(tester), [
      isSemantics(
        label: 'Keep for\nOlder ones are deleted',
        value: '30 days',
        hasIncreaseAction: true,
        hasDecreaseAction: true,
      ),
    ]);
    handle.dispose();
  }, variant: _both);

  testWidgets('a slider handed over as a control, wrapped or not, is refused '
      'with where it goes', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: CloudySettingRow(
          label: 'Volume',
          control: SizedBox(
            width: 100,
            child: CloudySlider(value: 1, onChanged: (_) {}),
          ),
        ),
      ),
    );
    expect(
      tester.takeException(),
      isA<FlutterError>().having(
        (e) => e.message,
        'message',
        contains('a slider goes in its slider slot'),
      ),
    );
  });

  testWidgets('a field stands beside its label or, where that leaves the '
      'label too little, under it, and keeps its words and its focus on the '
      'way and when rows change places', (tester) async {
    Widget rows({bool first = false}) => CloudyBlock(
      children: [
        if (first) const CloudySettingRow(label: 'New', value: true),
        const CloudySettingRow(
          key: Key('name'),
          label: 'Name of the server',
          control: CloudyInput(semanticLabel: 'Name'),
        ),
      ],
    );
    await _pump(tester, rows());
    await tester.enterText(find.byType(EditableText), 'att');
    Rect label() => tester.getRect(find.text('Name of the server'));
    Rect field() => tester.getRect(find.byType(CloudyInput));
    expect(field().left, greaterThan(label().right));

    for (final (width, new_) in [
      (200.0, false),
      (200.0, true),
      (377.0, true),
    ]) {
      await _pump(tester, rows(first: new_), width: width);
      final editor = tester.widget<EditableText>(find.byType(EditableText));
      expect(editor.controller.text, 'att');
      expect(editor.focusNode.hasFocus, isTrue);
      if (width == 200) {
        expect(field().top, greaterThan(label().bottom));
        // The row less its 12 before the text and its 6 after the control.
        expect(field().width, 182, reason: 'it fills the row');
      } else {
        expect(field().left, greaterThan(label().right));
      }
    }
  });

  testWidgets("one of Apple's controls wider than its place beside the label "
      'goes under it at the width UIKit gave it', (tester) async {
    CloudyButton button() =>
        CloudyButton(label: 'Export every setting', onPressed: () {});
    await _pump(tester, Align(child: button()));
    final own = tester.getRect(find.byType(UiKitView)).size;
    await _pump(
      tester,
      CloudyBlock(
        children: [CloudySettingRow(label: 'Settings', control: button())],
      ),
      width: own.width + 40,
    );
    final view = tester.getRect(find.byType(UiKitView));
    final label = tester.getRect(find.text('Settings'));
    expect(view.width, closeTo(own.width, 0.01));
    expect(view.top, greaterThanOrEqualTo(label.bottom));
    final row = tester.getRect(find.byType(CloudySettingRow));
    expect(view.right, closeTo(row.right - CloudySpace.nested, 0.01));
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('a parent that asks a row for its height gets the one it lays '
      'out at, and a row in a line with no end keeps its own width', (
    tester,
  ) async {
    const long = 'A name long enough to wrap on a phone, twice over at least';
    CloudyButton button(String label) =>
        CloudyButton(label: label, onPressed: () {});
    final rows = [
      for (final label in ['Short', long]) ...[
        CloudySettingRow(label: label, description: 'A line', value: true),
        CloudySettingRow(
          label: label,
          slider: CloudySlider(value: 3, onChanged: (_) {}),
        ),
        CloudySettingRow(label: label, control: button('Go')),
        CloudySettingRow(label: label, control: button('Everything of a year')),
        CloudySettingRow(
          label: label,
          control: CloudyInput(semanticLabel: label),
        ),
      ],
    ];
    for (final (i, row) in rows.indexed) {
      for (final width in [377.0, 240.0]) {
        await _pump(tester, row, width: width);
        final box = tester.renderObject<RenderBox>(find.byWidget(row));
        final height = box.size.height;
        final reason = 'row $i at $width';
        expect(box.getMinIntrinsicHeight(width), height, reason: reason);
        expect(box.getMaxIntrinsicHeight(width), height, reason: reason);
        expect(
          box.getDryLayout(BoxConstraints.tightFor(width: width)),
          Size(width, height),
          reason: reason,
        );
      }
      if (row.slider != null) continue;
      await _pump(
        tester,
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [row, const Text('beside')]),
        ),
      );
      expect(tester.getSize(find.byWidget(row)).width, greaterThan(60));
    }
  });
}
