// CloudyInfoTable pins: the 140px sentence-case key column (11px 500 sans
// text4) and the mono value column (12px text), the 8/12 row padding, and the
// line-soft hairline that drops on the last row.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: child),
);

Widget _appNarrow(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: SizedBox(width: 200, child: child)),
);

void main() {
  testWidgets('the key is 11px 500 sans text4 and the value 12px mono text', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const CloudyInfoTable(
          rows: [
            (key: 'Branch', value: 'main'),
            (key: 'Commit', value: '3f8a2c1'),
          ],
        ),
      ),
    );
    final key = tester.widget<Text>(find.text('Branch'));
    expect(key.style!.fontSize, CloudyType.xs.fontSize);
    expect(key.style!.fontWeight, CloudyType.w500);
    expect(key.style!.fontFamily, CloudyType.sansFamily);
    expect(key.style!.color, cloudyMocha.text4);
    final value = tester.widget<Text>(
      find.byKey(const ValueKey('cloudyInfoValue0')),
    );
    expect(value.style!.fontSize, CloudyType.data.fontSize);
    expect(value.style!.fontFamily, CloudyType.monoFamily);
    expect(value.style!.color, cloudyMocha.text);
  });

  testWidgets('rows divide with a line-soft hairline except the last', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const CloudyInfoTable(
          rows: [
            (key: 'Branch', value: 'main'),
            (key: 'Commit', value: '3f8a2c1'),
          ],
        ),
      ),
    );
    final rows = tester
        .widgetList<Container>(
          find.descendant(
            of: find.byType(CloudyInfoTable),
            matching: find.byType(Container),
          ),
        )
        .toList();
    expect(rows, hasLength(2));
    final first = rows.first.decoration! as BoxDecoration;
    expect((first.border! as Border).bottom.color, cloudyMocha.lineSoft);
    expect((first.border! as Border).bottom.width, 1);
    expect(rows.last.decoration, isNull);
    expect(
      rows.first.padding,
      const EdgeInsets.symmetric(horizontal: CloudySpace.s3, vertical: 8),
    );
  });

  testWidgets('the key column is 140px wide', (tester) async {
    await tester.pumpWidget(
      _app(const CloudyInfoTable(rows: [(key: 'Branch', value: 'main')])),
    );
    expect(
      tester
          .getSize(
            find.descendant(
              of: find.byType(CloudyInfoTable),
              matching: find.byType(SizedBox),
            ),
          )
          .width,
      140,
    );
  });

  testWidgets('a long unbroken token wraps inside the box', (tester) async {
    const hash =
        '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
    await tester.pumpWidget(
      _appNarrow(const CloudyInfoTable(rows: [(key: 'Hash', value: hash)])),
    );
    final size = tester.getSize(find.byKey(const ValueKey('cloudyInfoValue0')));
    expect(size.height, greaterThan(30));
  });
}
