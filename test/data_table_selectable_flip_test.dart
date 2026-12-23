// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Flipping a row's `selectable` in place keeps the row's cells mounted: an
// app's stateful cell keeps its state, a focused control in the row keeps
// focus, and the box fades to the quiet colours as the web's checkbox
// transition does.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _columns = [
  CloudyTableColumn(label: 'Service'),
  CloudyTableColumn(label: 'Action'),
];

/// Counts its own `initState` runs.
class _Counted extends StatefulWidget {
  const new(this.inits);

  final List<int> inits;

  @override
  State<_Counted> createState() => _CountedState();
}

class _CountedState extends State<_Counted> {
  @override
  void initState() {
    super.initState();
    widget.inits.add(1);
  }

  @override
  Widget build(BuildContext context) => const Text('alpha');
}

Widget _app({
  required bool aLocked,
  List<int>? inits,
  Set<Object> selected = const {},
}) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
  home: Center(
    child: SizedBox(
      width: 600,
      child: CloudyDataTable(
        columns: _columns,
        rows: [
          CloudyTableRow(
            key: 'a',
            selectLabel: 'Select a',
            selectable: !aLocked,
            cells: [
              if (inits == null) const Text('alpha') else _Counted(inits),
              CloudyButton(label: 'Lock', onPressed: () {}),
            ],
          ),
          const CloudyTableRow(
            key: 'c',
            selectLabel: 'Select c',
            cells: [Text('gamma'), Text('-')],
          ),
        ],
        selected: selected,
        onSelectionChanged: (_) {},
      ),
    ),
  ),
);

Color? _fill(WidgetTester tester) =>
    (tester
                .widget<DecoratedBox>(
                  find
                      .descendant(
                        of: find.descendant(
                          of: find.byKey(
                            const ValueKey<(String, Object, int)>((
                              'cloudyTableCell',
                              'a',
                              -1,
                            )),
                          ),
                          matching: find.byKey(
                            const ValueKey('cloudyCheckboxBox'),
                          ),
                        ),
                        matching: find.byType(DecoratedBox),
                      )
                      .first,
                )
                .decoration
            as BoxDecoration)
        .color;

String? _focusedButton() => FocusManager.instance.primaryFocus?.context
    ?.findAncestorWidgetOfExactType<CloudyButton>()
    ?.label;

void main() {
  testWidgets('an app cell keeps its state through a lock and an unlock', (
    tester,
  ) async {
    final inits = <int>[];
    await tester.pumpWidget(_app(aLocked: false, inits: inits));
    await tester.pumpWidget(_app(aLocked: true, inits: inits));
    await tester.pumpWidget(_app(aLocked: false, inits: inits));
    expect(inits, hasLength(1));
  });

  testWidgets('a focused control in the row keeps focus as the row locks', (
    tester,
  ) async {
    await tester.pumpWidget(_app(aLocked: false));
    // select-all, a's box, then a's button
    for (var i = 0; i < 3; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    }
    await tester.pump();
    expect(_focusedButton(), 'Lock', reason: 'precondition');
    await tester.pumpWidget(_app(aLocked: true));
    await tester.pump();
    expect(_focusedButton(), 'Lock');
  });

  testWidgets('a ticked box fades to the quiet colours as its row locks', (
    tester,
  ) async {
    await tester.pumpWidget(_app(aLocked: false, selected: const {'a'}));
    await tester.pumpAndSettle();
    final p = CloudyTokens.of(tester.element(find.byType(CloudyDataTable)))
        .palette;
    expect(_fill(tester), p.accent, reason: 'precondition');
    await tester.pumpWidget(_app(aLocked: true, selected: const {'a'}));
    await tester.pump(const Duration(milliseconds: 16));
    final mid = _fill(tester);
    expect(mid, isNot(p.accent), reason: 'the fade has started');
    expect(mid, isNot(p.accentQuiet), reason: 'the fade has not ended');
    await tester.pumpAndSettle();
    expect(_fill(tester), p.accentQuiet);
  });
}
