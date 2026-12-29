// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Every way in to a non-selectable row and an unavailable select-all: Shift+Tab
// skips the row, the Android hit ring around its box and around a dead
// select-all takes no tap, the pointer shows no click hand over either, a dead
// select-all offers a screen reader no focus action, and select-all keeps
// another page's keys beside a non-selectable row's.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _columns = [CloudyTableColumn(label: 'Service')];

/// a and c can be selected unless [allLocked]; b never.
List<CloudyTableRow> _rows({bool allLocked = false}) => [
  for (final (key, text) in [('a', 'alpha'), ('b', 'beta'), ('c', 'gamma')])
    CloudyTableRow(
      key: key,
      selectLabel: 'Select $key',
      selectable: key != 'b' && !allLocked,
      cells: [Text(text)],
    ),
];

Widget _app(
  List<CloudyTableRow> rows, {
  Set<Object> selected = const {},
  ValueChanged<Set<Object>>? onSelectionChanged,
  TargetPlatform platform = TargetPlatform.macOS,
}) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: platform),
  builder: (context, child) => CloudyHitAreaRouter(child: child!),
  home: Center(
    child: SizedBox(
      width: 600,
      child: CloudyDataTable(
        columns: _columns,
        rows: rows,
        selected: selected,
        onSelectionChanged: onSelectionChanged ?? (_) {},
      ),
    ),
  ),
);

Finder _selectCell(Object? row) => row == null
    ? find.byKey(const ValueKey(('cloudyTableHead', -1)))
    : find.byKey(ValueKey<(String, Object, int)>(('cloudyTableCell', row, -1)));

Finder _boxOf(Object? row) => find.descendant(
  of: _selectCell(row),
  matching: find.byKey(const ValueKey('cloudyCheckboxBox')),
);

FocusNode _boxFocus(WidgetTester tester, Object? row) =>
    Focus.of(tester.element(_boxOf(row)));

void main() {
  testWidgets('Shift+Tab goes from c past b to a, then to select-all', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_rows()));
    _boxFocus(tester, 'c').requestFocus();
    await tester.pump();
    for (final want in ['a', null]) {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
      await tester.pump();
      expect(
        FocusManager.instance.primaryFocus,
        same(_boxFocus(tester, want)),
        reason: 'box ${want ?? 'select-all'}',
      );
    }
  });

  testWidgets('the Android ring around a locked box and a dead select-all '
      'takes no tap, nor plays a haptic', (tester) async {
    final haptics = <Object?>[];
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments);
        }
        return null;
      });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final changes = <Set<Object>>[];
    Future<void> tapRingOf(Object? row) async {
      final box = tester.getRect(_boxOf(row));
      // inside the 48px ring, outside the box
      await tester.tapAt(box.bottomCenter + const Offset(0, 3));
      await tester.pump();
    }

    await tester.pumpWidget(
      _app(
        _rows(),
        onSelectionChanged: changes.add,
        platform: TargetPlatform.android,
      ),
    );
    await tapRingOf('b');
    expect(changes, isEmpty, reason: 'locked row b');
    // the control: the same spot on a's ring toggles a
    await tapRingOf('a');
    expect(changes, [
      {'a'},
    ]);

    changes.clear();
    haptics.clear();
    await tester.pumpWidget(
      _app(
        _rows(allLocked: true),
        onSelectionChanged: changes.add,
        platform: TargetPlatform.android,
      ),
    );
    await tapRingOf(null);
    await tester.tap(_boxOf(null), warnIfMissed: false);
    await tester.pump();
    expect(changes, isEmpty, reason: 'dead select-all');
    expect(haptics, isEmpty, reason: 'dead select-all');
  });

  testWidgets('the pointer shows the click hand only over what takes a tap', (
    tester,
  ) async {
    final mouse = await tester.createGesture(
      kind: PointerDeviceKind.mouse,
      pointer: 1,
    );
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    Future<MouseCursor?> over(Finder target) async {
      await mouse.moveTo(tester.getCenter(target));
      await tester.pump();
      return RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1);
    }

    await tester.pumpWidget(_app(_rows()));
    expect(await over(find.text('alpha')), SystemMouseCursors.click);
    expect(await over(_boxOf('a')), SystemMouseCursors.click);
    expect(await over(find.text('beta')), SystemMouseCursors.basic);
    expect(await over(_boxOf('b')), SystemMouseCursors.basic);

    await tester.pumpWidget(_app(_rows(allLocked: true)));
    await mouse.moveTo(Offset.zero);
    await tester.pump();
    expect(await over(_boxOf(null)), SystemMouseCursors.basic);
  });

  for (final (name, rows) in [
    ('every row locked', _rows(allLocked: true)),
    ('an empty page', const <CloudyTableRow>[]),
  ]) {
    testWidgets('$name: select-all offers no focus action', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_app(rows));
      final data = tester
          .getSemantics(find.bySemanticsLabel('Select all rows on this page'))
          .getSemanticsData();
      expect(data.hasAction(SemanticsAction.focus), isFalse);
      expect(data.hasAction(SemanticsAction.tap), isFalse);
      handle.dispose();
    });
  }

  testWidgets('select-all keeps another page key beside a locked row', (
    tester,
  ) async {
    Future<(bool?, Set<Object>?)> tapFrom(Set<Object> selected) async {
      Set<Object>? next;
      await tester.pumpWidget(
        _app(_rows(), selected: selected, onSelectionChanged: (s) => next = s),
      );
      final value = tester
          .widget<CloudyCheckbox>(
            find.descendant(
              of: _selectCell(null),
              matching: find.byType(CloudyCheckbox),
            ),
          )
          .value;
      await tester.tap(_selectCell(null));
      return (value, next);
    }

    final (offValue, ticked) = await tapFrom({'b', 'z'});
    expect(offValue, isFalse);
    expect(ticked, {'b', 'z', 'a', 'c'});
    final (onValue, cleared) = await tapFrom({'a', 'b', 'c', 'z'});
    expect(onValue, isTrue);
    expect(cleared, {'b', 'z'});
  });
}
