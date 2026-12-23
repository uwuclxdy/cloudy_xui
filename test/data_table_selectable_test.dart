// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A row that cannot be selected, and select-all over the rows that can, as
// the web kit's rule (ui.js `initTables`: `live()` filters the row
// boxes on `:disabled`; with no row box that can act select-all is
// `aria-disabled`, kept in the tab order, its click refused):
//  - `CloudyTableRow.selectable: false` paints the disabled box (the quiet
//    costume when its key is selected), takes no tap, no key and no Tab stop
//  - select-all reads, ticks and clears only the selectable rows of the page,
//    leaving a non-selectable row's selection as the app set it
//  - with no selectable row (an empty page included) select-all is
//    unavailable: no tap, no toggle, still a keyboard stop, focus kept
// The expected colours are the palette's fields, never the code under test.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _columns = [
  CloudyTableColumn(label: 'Service'),
  CloudyTableColumn(label: 'Region'),
];

/// Rows a and c can be selected, b cannot.
List<CloudyTableRow> _rows({bool allLocked = false}) => [
  CloudyTableRow(
    key: 'a',
    selectLabel: 'Select a',
    selectable: !allLocked,
    cells: const [Text('alpha'), Text('us')],
  ),
  const CloudyTableRow(
    key: 'b',
    selectLabel: 'Select b',
    selectable: false,
    cells: [Text('beta'), Text('eu')],
  ),
  CloudyTableRow(
    key: 'c',
    selectLabel: 'Select c',
    selectable: !allLocked,
    cells: const [Text('gamma'), Text('ap')],
  ),
];

Widget _app(
  List<CloudyTableRow> rows, {
  Set<Object> selected = const {},
  ValueChanged<Set<Object>>? onSelectionChanged,
  Brightness brightness = Brightness.dark,
}) => MaterialApp(
  theme: buildCloudyTheme(brightness: brightness)
      .copyWith(platform: TargetPlatform.macOS),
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

Finder _head(int column) => find.byKey(ValueKey(('cloudyTableHead', column)));
Finder _cell(Object row, int column) => find.byKey(
  ValueKey<(String, Object, int)>(('cloudyTableCell', row, column)),
);

/// The select-all cell (`row` null) or a row's select cell.
Finder _selectCell(Object? row) => row == null ? _head(-1) : _cell(row, -1);

CloudyCheckbox _box(WidgetTester tester, Object? row) => tester.widget(
  find.descendant(of: _selectCell(row), matching: find.byType(CloudyCheckbox)),
);

FocusNode _boxFocus(WidgetTester tester, Object? row) => Focus.of(
  tester.element(
    find.descendant(
      of: _selectCell(row),
      matching: find.byKey(const ValueKey('cloudyCheckboxBox')),
    ),
  ),
);

BoxDecoration _boxDecoration(WidgetTester tester, Object row) =>
    tester
            .widget<DecoratedBox>(
              find
                  .descendant(
                    of: find.descendant(
                      of: _selectCell(row),
                      matching: find.byKey(const ValueKey('cloudyCheckboxBox')),
                    ),
                    matching: find.byType(DecoratedBox),
                  )
                  .first,
            )
            .decoration
        as BoxDecoration;

Color _mark(WidgetTester tester, Object row) => tester
    .widget<ColoredBox>(
      find
          .descendant(
            of: find.descendant(
              of: _selectCell(row),
              matching: find.byKey(const ValueKey('cloudyCheckboxBox')),
            ),
            matching: find.byType(ColoredBox),
          )
          .last,
    )
    .color;

CloudyPalette _palette(WidgetTester tester) =>
    CloudyTokens.of(tester.element(find.byType(CloudyDataTable))).palette;

void main() {
  test('a row is selectable by default', () {
    const row = CloudyTableRow(key: 'k', cells: []);
    expect(row.selectable, isTrue);
  });

  group('a row that cannot be selected', () {
    for (final brightness in Brightness.values) {
      testWidgets('paints the disabled box, quiet when its key is selected, '
          '${brightness.name}', (tester) async {
        await tester.pumpWidget(_app(_rows(), brightness: brightness));
        await tester.pumpAndSettle();
        final p = _palette(tester);
        expect(_box(tester, 'b').onChanged, isNull);
        var d = _boxDecoration(tester, 'b');
        expect(d.color, p.well, reason: 'unticked fill');
        expect(
          (d.border! as Border).top.color,
          p.line,
          reason: 'unticked line',
        );

        await tester.pumpWidget(
          _app(_rows(), selected: const {'b'}, brightness: brightness),
        );
        await tester.pumpAndSettle();
        d = _boxDecoration(tester, 'b');
        expect(d.color, p.accentQuiet, reason: 'ticked fill');
        expect(_mark(tester, 'b'), p.text4, reason: 'ticked mark');
        // the selectable rows keep the live box
        expect(_box(tester, 'a').onChanged, isNotNull);
      });
    }

    testWidgets('takes no tap on its box or its text', (tester) async {
      final changes = <Set<Object>>[];
      await tester.pumpWidget(_app(_rows(), onSelectionChanged: changes.add));
      await tester.tap(_selectCell('b'));
      await tester.tap(find.text('beta'));
      await tester.pump();
      expect(changes, isEmpty);
      // the control: a selectable row's text still toggles it
      await tester.tap(find.text('alpha'));
      expect(changes, [
        {'a'},
      ]);
    });

    testWidgets('is no Tab stop: Tab goes from a to c', (tester) async {
      await tester.pumpWidget(_app(_rows()));
      _boxFocus(tester, 'a').requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(FocusManager.instance.primaryFocus, same(_boxFocus(tester, 'c')));
    });

    testWidgets('reads disabled, its selection state, and offers no tap', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_app(_rows(), selected: const {'b'}));
      expect(
        tester.getSemantics(find.bySemanticsLabel('Select b')),
        isSemantics(
          hasEnabledState: true,
          isEnabled: false,
          hasCheckedState: true,
          isChecked: true,
          hasTapAction: false,
        ),
      );
      handle.dispose();
    });

    testWidgets('selected and hovered keeps the selection tint and the text4 '
        'mark: a ticked box never sits on the hover ground', (tester) async {
      await tester.pumpWidget(_app(_rows(), selected: const {'b'}));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(find.text('eu')));
      await tester.pump();
      await tester.pumpAndSettle();
      final p = _palette(tester);
      final rowGround =
          tester.widget<Table>(find.byType(Table)).children[2].decoration!
              as BoxDecoration;
      expect(rowGround.color, CloudyMix.rowSelected(p));
      expect(_mark(tester, 'b'), p.text4);
      await mouse.removePointer();
    });
  });

  group('select-all over the selectable rows', () {
    testWidgets('reads off, mixed, on from the selectable rows alone', (
      tester,
    ) async {
      for (final (selected, want) in <(Set<Object>, bool?)>[
        ({}, false),
        ({'b'}, false),
        ({'a', 'b'}, null),
        ({'a', 'c'}, true),
        ({'a', 'b', 'c'}, true),
      ]) {
        await tester.pumpWidget(_app(_rows(), selected: selected));
        expect(_box(tester, null).value, want, reason: '$selected');
      }
    });

    testWidgets('ticks and clears only the selectable rows, keeping b as the '
        'app set it', (tester) async {
      Future<Set<Object>?> tapFrom(Set<Object> selected) async {
        Set<Object>? next;
        await tester.pumpWidget(
          _app(
            _rows(),
            selected: selected,
            onSelectionChanged: (s) => next = s,
          ),
        );
        await tester.tap(_selectCell(null));
        return next;
      }

      expect(await tapFrom({}), {'a', 'c'});
      expect(await tapFrom({'b'}), {'b', 'a', 'c'});
      expect(await tapFrom({'a', 'c'}), <Object>{});
      expect(await tapFrom({'a', 'b', 'c'}), {'b'});
    });
  });

  group('select-all with no selectable row', () {
    for (final (name, rows) in <(String, List<CloudyTableRow>)>[
      ('every row locked', _rows(allLocked: true)),
      ('an empty page', const <CloudyTableRow>[]),
    ]) {
      testWidgets('$name: unavailable, a tap changes nothing', (tester) async {
        final handle = tester.ensureSemantics();
        final changes = <Set<Object>>[];
        await tester.pumpWidget(_app(rows, onSelectionChanged: changes.add));
        await tester.tap(_selectCell(null), warnIfMissed: false);
        await tester.pump();
        expect(changes, isEmpty);
        expect(_box(tester, null).value, isFalse);
        expect(
          tester.getSemantics(
            find.bySemanticsLabel('Select all rows on this page'),
          ),
          isSemantics(
            hasEnabledState: true,
            isEnabled: false,
            isFocusable: true,
            hasTapAction: false,
          ),
        );
        handle.dispose();
      });

      testWidgets('$name: Space on the focused box changes nothing', (
        tester,
      ) async {
        final changes = <Set<Object>>[];
        await tester.pumpWidget(_app(rows, onSelectionChanged: changes.add));
        _boxFocus(tester, null).requestFocus();
        await tester.pump();
        expect(_boxFocus(tester, null).hasPrimaryFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(changes, isEmpty);
      });
    }

    testWidgets('a focused select-all keeps focus as its last selectable row '
        'goes', (tester) async {
      await tester.pumpWidget(_app(_rows()));
      final before = _boxFocus(tester, null)..requestFocus();
      await tester.pump();
      expect(before.hasPrimaryFocus, isTrue);
      await tester.pumpWidget(_app(_rows(allLocked: true)));
      await tester.pump();
      expect(FocusManager.instance.primaryFocus, same(_boxFocus(tester, null)));
      // and it comes back to life when a row can act again
      await tester.pumpWidget(_app(_rows()));
      await tester.pump();
      expect(_boxFocus(tester, null).hasPrimaryFocus, isTrue);
    });
  });
}
