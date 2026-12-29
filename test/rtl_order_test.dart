// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Under right-to-left text the in-page tabs and the segmented control run
// from the right, as Chrome lays out the web's `.tabs` and segmented rows
// under `dir="rtl"`: tab 1 and segment 1 sit at the right. Apple's
// UISegmentedControl follows the direction Dart sends it, and its per-segment
// key overlay flips with it. A numeric table cell and its header stay on the
// cell's right in both directions: the web's `.num-col { text-align: right }`
// is physical.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

const _control = 'cloudy_xui/control';
const _segments = ['Day', 'Week', 'Month'];

Widget _app(
  Widget child, {
  TextDirection direction = TextDirection.rtl,
  TargetPlatform? platform = TargetPlatform.macOS,
}) => MaterialApp(
  theme: platform == null
      ? buildCloudyTheme()
      : buildCloudyTheme().copyWith(platform: platform),
  home: Directionality(
    textDirection: direction,
    child: Center(child: child),
  ),
);

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  for (final direction in TextDirection.values) {
    final rtl = direction == TextDirection.rtl;

    testWidgets('tabs run from the ${rtl ? 'right' : 'left'} under '
        '${direction.name}', (tester) async {
      await tester.pumpWidget(
        _app(
          CloudyTabs(
            tabs: const [
              CloudyTab('Overview'),
              CloudyTab('Activity'),
              CloudyTab('Settings'),
            ],
            selectedIndex: 0,
            onSelected: (_) {},
          ),
          direction: direction,
        ),
      );
      final first = tester.getCenter(find.text('Overview')).dx;
      final second = tester.getCenter(find.text('Activity')).dx;
      final third = tester.getCenter(find.text('Settings')).dx;
      if (rtl) {
        expect(first, greaterThan(second));
        expect(second, greaterThan(third));
      } else {
        expect(first, lessThan(second));
        expect(second, lessThan(third));
      }
    });

    testWidgets('the drawn segmented control runs from the '
        "${rtl ? 'right' : 'left'} under ${direction.name}", (tester) async {
      await tester.pumpWidget(
        _app(
          CloudySegmented(
            segments: _segments,
            selectedIndex: 0,
            onSelected: (_) {},
          ),
          direction: direction,
        ),
      );
      final day = tester.getCenter(find.text('Day')).dx;
      final week = tester.getCenter(find.text('Week')).dx;
      final month = tester.getCenter(find.text('Month')).dx;
      if (rtl) {
        expect(day, greaterThan(week));
        expect(week, greaterThan(month));
      } else {
        expect(day, lessThan(week));
        expect(week, lessThan(month));
      }
    });

    testWidgets("Apple's segmented control is told ${direction.name} and its "
        'segment nodes run the same way', (tester) async {
      final handle = tester.ensureSemantics();
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(
        _app(
          CloudySegmented(
            segments: _segments,
            selectedIndex: 0,
            onSelected: (_) {},
          ),
          direction: direction,
          platform: null,
        ),
      );
      await tester.pumpAndSettle();
      expect(native.bar(_control), containsPair('rtl', rtl));
      final day = tester.getRect(find.bySemanticsLabel('Day')).center.dx;
      final week = tester.getRect(find.bySemanticsLabel('Week')).center.dx;
      expect(rtl ? day > week : day < week, isTrue, reason: '$day vs $week');
      handle.dispose();
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }

  testWidgets("a direction flip updates Apple's segmented control", (
    tester,
  ) async {
    final native = GlassNative(tester)..install();
    Widget at(TextDirection direction) => _app(
      CloudySegmented(
        segments: _segments,
        selectedIndex: 0,
        onSelected: (_) {},
      ),
      direction: direction,
      platform: null,
    );
    await tester.pumpWidget(at(TextDirection.ltr));
    await tester.pumpAndSettle();
    expect(native.bar(_control), containsPair('rtl', false));
    await tester.pumpWidget(at(TextDirection.rtl));
    await tester.pumpAndSettle();
    expect(native.barUpdates[_control]?.last, containsPair('rtl', true));
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  for (final direction in TextDirection.values) {
    testWidgets('a numeric cell and its header sit on the right under '
        '${direction.name}', (tester) async {
      await tester.pumpWidget(
        _app(
          const SizedBox(
            width: 600,
            child: CloudyDataTable(
              columns: [
                CloudyTableColumn(label: 'Service'),
                CloudyTableColumn(label: 'P50', numeric: true),
              ],
              rows: [
                CloudyTableRow(
                  key: 'a',
                  cells: [Text('api-gateway'), Text('12ms')],
                ),
              ],
            ),
          ),
          direction: direction,
        ),
      );
      final cell = tester.getRect(
        find.byKey(
          const ValueKey<(String, Object, int)>(('cloudyTableCell', 'a', 1)),
        ),
      );
      final head = tester.getRect(
        find.byKey(const ValueKey(('cloudyTableHead', 1))),
      );
      // The text ends one inset in from the cell's right edge.
      expect(
        cell.right - tester.getRect(find.text('12ms')).right,
        closeTo(12, 0.5),
      );
      expect(
        head.right - tester.getRect(find.text('P50')).right,
        closeTo(12, 0.5),
      );
    });
  }
}
