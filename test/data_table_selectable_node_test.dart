// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A non-selectable row's select cell node is no keyboard stop, as the web's
// disabled row box is out of the tab order.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(List<CloudyTableRow> rows) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
  home: Center(
    child: SizedBox(
      width: 600,
      child: CloudyDataTable(
        columns: const [CloudyTableColumn(label: 'Service')],
        rows: rows,
        onSelectionChanged: (_) {},
      ),
    ),
  ),
);

void main() {
  testWidgets('a non-selectable row reads not focusable, a selectable one '
      'focusable', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(const [
        CloudyTableRow(
          key: 'a',
          selectLabel: 'Select a',
          cells: [Text('alpha')],
        ),
        CloudyTableRow(
          key: 'b',
          selectLabel: 'Select b',
          selectable: false,
          cells: [Text('beta')],
        ),
      ]),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Select b')),
      isSemantics(isFocusable: false, hasEnabledState: true, isEnabled: false),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Select a')),
      isSemantics(isFocusable: true, hasEnabledState: true, isEnabled: true),
    );
    handle.dispose();
  });
}
