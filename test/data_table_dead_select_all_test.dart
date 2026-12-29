// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// An unavailable select-all (no selectable row on show) refuses Enter and
// Space as the web refuses the click on its `aria-disabled` box: no selection
// haptic, no reported change, its box the disabled one, and keyboard focus
// kept on it. Android, where the selection haptic plays.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _columns = [CloudyTableColumn(label: 'Service')];

List<CloudyTableRow> _rows({required bool selectable}) => [
  for (final key in ['a', 'b'])
    CloudyTableRow(
      key: key,
      selectLabel: 'Select $key',
      selectable: selectable,
      cells: [Text(key)],
    ),
];

Widget _app(
  List<CloudyTableRow> rows, {
  required ValueChanged<Set<Object>> onSelectionChanged,
  bool loading = false,
  Widget? failure,
  Widget? empty,
  VoidCallback? onAncestorSpace,
  VoidCallback? onAncestorEnter,
}) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
  home: CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.space): ?onAncestorSpace,
      const SingleActivator(LogicalKeyboardKey.enter): ?onAncestorEnter,
    },
    child: Center(
      child: SizedBox(
        width: 600,
        child: CloudyDataTable(
          columns: _columns,
          rows: rows,
          loading: loading,
          failure: failure,
          empty: empty,
          onSelectionChanged: onSelectionChanged,
        ),
      ),
    ),
  ),
);

Finder get _head => find.byKey(const ValueKey(('cloudyTableHead', -1)));

CloudyCheckbox _box(WidgetTester tester) => tester.widget(
  find.descendant(of: _head, matching: find.byType(CloudyCheckbox)),
);

FocusNode _boxFocus(WidgetTester tester) => Focus.of(
  tester.element(
    find.descendant(
      of: _head,
      matching: find.byKey(const ValueKey('cloudyCheckboxBox')),
    ),
  ),
);

/// Records every `HapticFeedback` call the app makes.
List<Object?> _recordHaptics(WidgetTester tester) {
  final haptics = <Object?>[];
  final messenger = tester.binding.defaultBinaryMessenger
    ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') haptics.add(call.arguments);
      return null;
    });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return haptics;
}

const _failure = CloudyCallout(
  variant: CloudyCalloutVariant.danger,
  body: "Couldn't load services",
);

void main() {
  for (final (name, rows, loading, failure) in [
    ('an empty page', const <CloudyTableRow>[], false, null),
    ('every row locked', _rows(selectable: false), false, null),
    ('loading', _rows(selectable: true), true, null),
    ('failed', _rows(selectable: true), false, _failure),
  ]) {
    testWidgets('$name: Enter and Space play no haptic, change nothing and '
        'keep focus on the disabled box', (tester) async {
      final haptics = _recordHaptics(tester);
      final changes = <Set<Object>>[];
      await tester.pumpWidget(
        _app(
          rows,
          loading: loading,
          failure: failure,
          onSelectionChanged: changes.add,
        ),
      );
      final node = _boxFocus(tester)..requestFocus();
      await tester.pump();
      expect(node.hasPrimaryFocus, isTrue, reason: 'precondition');
      for (final key in [LogicalKeyboardKey.space, LogicalKeyboardKey.enter]) {
        await tester.sendKeyEvent(key);
        await tester.pump();
      }
      expect(haptics, isEmpty);
      expect(changes, isEmpty);
      expect(node.hasPrimaryFocus, isTrue);
      expect(_box(tester).onChanged, isNull, reason: 'the disabled box');
    });
  }

  testWidgets('the control: a live select-all plays the haptic on Space', (
    tester,
  ) async {
    final haptics = _recordHaptics(tester);
    final changes = <Set<Object>>[];
    await tester.pumpWidget(
      _app(_rows(selectable: true), onSelectionChanged: changes.add),
    );
    _boxFocus(tester).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(haptics, ['HapticFeedbackType.selectionClick']);
    expect(changes, [
      {'a', 'b'},
    ]);
  });

  testWidgets('Space on a dead select-all never reaches an ancestor shortcut', (
    tester,
  ) async {
    var ancestor = 0;
    await tester.pumpWidget(
      _app(
        const [],
        onSelectionChanged: (_) {},
        onAncestorSpace: () => ancestor++,
      ),
    );
    _boxFocus(tester).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(ancestor, 0);
  });

  for (final (name, rows) in [
    ('dead', const <CloudyTableRow>[]),
    ('live', _rows(selectable: true)),
  ]) {
    testWidgets('a held Space on a $name select-all never reaches an ancestor '
        'shortcut, its repeats included', (tester) async {
      var ancestor = 0;
      await tester.pumpWidget(
        _app(
          rows,
          onSelectionChanged: (_) {},
          onAncestorSpace: () => ancestor++,
        ),
      );
      _boxFocus(tester).requestFocus();
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.space);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.space);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(ancestor, 0);
    });
  }

  testWidgets('a held Enter on a dead select-all never reaches an ancestor '
      'shortcut, its repeats included', (tester) async {
    var ancestor = 0;
    await tester.pumpWidget(
      _app(
        const [],
        onSelectionChanged: (_) {},
        onAncestorEnter: () => ancestor++,
      ),
    );
    _boxFocus(tester).requestFocus();
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(ancestor, 0);
  });

  testWidgets('a focused select-all keeps focus through loading and an empty '
      'seat, live again after', (tester) async {
    const empty = CloudyEmptyState(title: 'None');
    await tester.pumpWidget(
      _app(_rows(selectable: true), empty: empty, onSelectionChanged: (_) {}),
    );
    final node = _boxFocus(tester)..requestFocus();
    await tester.pump();
    for (final (rows, loading) in [
      (_rows(selectable: true), true),
      (const <CloudyTableRow>[], false),
    ]) {
      await tester.pumpWidget(
        _app(rows, loading: loading, empty: empty, onSelectionChanged: (_) {}),
      );
      await tester.pump();
      expect(
        FocusManager.instance.primaryFocus,
        same(node),
        reason: 'loading $loading, ${rows.length} rows',
      );
    }
    await tester.pumpWidget(
      _app(_rows(selectable: true), empty: empty, onSelectionChanged: (_) {}),
    );
    await tester.pump();
    expect(node.hasPrimaryFocus, isTrue);
    expect(_box(tester).onChanged, isNotNull);
  });
}
