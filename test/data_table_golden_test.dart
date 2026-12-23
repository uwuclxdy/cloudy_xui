// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The data table: the full pattern (select column, a sorted numeric column,
// a sortable name column at rest, a selected row, status tags, numeric cells),
// the plain table, the empty state seated under the header, a 300px wrap that
// scrolls its table, and the coarse form on iOS; then a body row hovered, a
// sortable header hovered (both held past the tint clock) and a sortable
// header keyboard-focused, one golden per corner; and the load states, the
// skeleton rows under the select column, the failure seated under the header,
// and that seat holding the wrap with the table scrolled to its end, in both
// directions. Fine pointer (macOS) unless named; both brightnesses, both text
// scales, on the page and card grounds. The window is pinned at 1024 so the
// header keeps the web's nowrap form.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

void _noSort(CloudyTableSort _) {}
void _noSelect(Set<Object> _) {}

const _columns = [
  CloudyTableColumn(label: 'Service', sortKey: 'name'),
  CloudyTableColumn(label: 'Status'),
  CloudyTableColumn(label: 'Region'),
  CloudyTableColumn(label: 'P50', numeric: true),
  CloudyTableColumn(label: 'P99', numeric: true, sortKey: 'p99'),
];

const _rows = [
  CloudyTableRow(
    key: 'api-gateway',
    selectLabel: 'Select api-gateway',
    cells: [
      Text('api-gateway'),
      CloudyTag('live', variant: CloudyTagVariant.success, dot: true),
      Text('us-east-1'),
      Text('12ms'),
      Text('84ms'),
    ],
  ),
  CloudyTableRow(
    key: 'billing-sync',
    selectLabel: 'Select billing-sync',
    cells: [
      Text('billing-sync'),
      CloudyTag('pending', variant: CloudyTagVariant.warning, dot: true),
      Text('us-east-1'),
      Text('44ms'),
      Text('180ms'),
    ],
  ),
  CloudyTableRow(
    key: 'indexer',
    selectLabel: 'Select indexer',
    cells: [
      Text('indexer'),
      CloudyTag('failed', variant: CloudyTagVariant.danger, dot: true),
      Text('us-west-1'),
      Text('301ms'),
      Text('1.2s'),
    ],
  ),
];

Widget _wide(Widget child, {double width = 560}) => Builder(
  builder: (context) => MediaQuery(
    data: MediaQuery.of(context).copyWith(size: const Size(1024, 800)),
    child: SizedBox(width: width, child: child),
  ),
);

Widget _full({double width = 560}) => _wide(
  const CloudyDataTable(
    columns: _columns,
    rows: _rows,
    sort: CloudyTableSort(
      key: 'p99',
      direction: CloudySortDirection.descending,
    ),
    onSortChanged: _noSort,
    selected: {'billing-sync'},
    onSelectionChanged: _noSelect,
  ),
  width: width,
);

/// Sortable with no select column: the header row sizes to the sort glyph.
Widget _sortable() => _wide(
  const CloudyDataTable(
    columns: _columns,
    rows: _rows,
    sort: CloudyTableSort(
      key: 'p99',
      direction: CloudySortDirection.descending,
    ),
    onSortChanged: _noSort,
  ),
);

Widget _plain() => _wide(
  const CloudyDataTable(
    columns: [
      CloudyTableColumn(label: 'Service'),
      CloudyTableColumn(label: 'Region'),
      CloudyTableColumn(label: 'Restarts', numeric: true),
    ],
    rows: [
      CloudyTableRow(
        key: 'a',
        cells: [Text('api-gateway'), Text('us-east-1'), Text('0')],
      ),
      CloudyTableRow(
        key: 'b',
        cells: [Text('indexer'), Text('us-west-1'), Text('11')],
      ),
    ],
  ),
  width: 420,
);

Widget _empty() => _wide(
  CloudyDataTable(
    columns: const [
      CloudyTableColumn(label: 'Service'),
      CloudyTableColumn(label: 'Status'),
      CloudyTableColumn(label: 'Restarts', numeric: true),
    ],
    rows: const [],
    empty: CloudyEmptyState(
      icon: CloudyIcons.search,
      title: 'No services match "cache"',
      lede: 'Try the service name, not the image.',
      action: CloudyButton(
        label: 'Clear the filter',
        variant: CloudyButtonVariant.secondary,
        size: CloudyButtonSize.sm,
        onPressed: () {},
      ),
    ),
  ),
  width: 420,
);

Widget _loading() => _wide(
  const CloudyDataTable(
    columns: _columns,
    rows: _rows,
    onSortChanged: _noSort,
    selected: {'billing-sync'},
    onSelectionChanged: _noSelect,
    loading: true,
    loadingRows: 3,
  ),
);

Widget _failed() => _wide(
  const CloudyDataTable(
    columns: _columns,
    rows: _rows,
    onSortChanged: _noSort,
    selected: {'billing-sync'},
    onSelectionChanged: _noSelect,
    failure: CloudyCallout(
      variant: CloudyCalloutVariant.danger,
      body: "Couldn't load services",
    ),
  ),
);

Widget _failedNarrow(TextDirection direction) => Directionality(
  textDirection: direction,
  child: _wide(
    const CloudyDataTable(
      columns: _columns,
      rows: [],
      failure: CloudyCallout(
        variant: CloudyCalloutVariant.danger,
        body: "Couldn't load services",
      ),
    ),
    width: 300,
  ),
);

/// Every table in the golden at its far end, so the seat shows it holds.
Future<Future<void> Function()?> _scrollToEnd(WidgetTester tester) async {
  for (final scroll in tester.stateList<ScrollableState>(
    find.byType(Scrollable),
  )) {
    scroll.position.jumpTo(scroll.position.maxScrollExtent);
  }
  await tester.pump();
  return null;
}

Future<Future<void> Function()?> _hoverAt(
  WidgetTester tester,
  Finder target,
) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: Offset.zero);
  await mouse.moveTo(tester.getCenter(target));
  await tester.pump();
  // Past the tint clock, so the golden holds the hover, not its first frame.
  await tester.pump(CloudyMotion.tint + const Duration(milliseconds: 20));
  return mouse.removePointer;
}

Future<Future<void> Function()?> _hoverRow(WidgetTester tester) =>
    _hoverAt(tester, find.text('us-west-1'));

Future<Future<void> Function()?> _hoverHead(WidgetTester tester) =>
    _hoverAt(tester, find.text('SERVICE'));

Future<Future<void> Function()?> _focusHead(WidgetTester tester) async {
  FocusManager.instance.highlightStrategy =
      FocusHighlightStrategy.alwaysTraditional;
  // The harness's route scope takes the first Tab, so focus the header's own
  // node directly; the strategy above makes it keyboard focus.
  Focus.of(tester.element(find.text('SERVICE'))).requestFocus();
  await tester.pump();
  return null;
}

void main() {
  goldenTest(
    'data table',
    fileName: 'data_table',
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        ...cloudyCorners(
          namePrefix: 'full',
          platform: TargetPlatform.macOS,
          childBuilder: _full,
        ),
        ...cloudyCorners(
          namePrefix: 'sortable',
          platform: TargetPlatform.macOS,
          childBuilder: _sortable,
        ),
        ...cloudyCorners(
          namePrefix: 'plain',
          platform: TargetPlatform.macOS,
          childBuilder: _plain,
        ),
        ...cloudyCorners(
          namePrefix: 'empty',
          platform: TargetPlatform.macOS,
          childBuilder: _empty,
        ),
      ],
    ),
  );

  goldenTest(
    'data table load states',
    fileName: 'data_table_load_states',
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        ...cloudyCorners(
          namePrefix: 'loading',
          platform: TargetPlatform.macOS,
          childBuilder: _loading,
        ),
        ...cloudyCorners(
          namePrefix: 'failed',
          platform: TargetPlatform.macOS,
          childBuilder: _failed,
        ),
      ],
    ),
  );

  goldenTest(
    'data table failed scrolled',
    fileName: 'data_table_failed_scrolled',
    whilePerforming: _scrollToEnd,
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        for (final brightness in Brightness.values)
          for (final direction in TextDirection.values)
            cloudyScenario(
              name: 'failed scrolled ${brightness.name} ${direction.name}',
              brightness: brightness,
              textScaler: TextScaler.noScaling,
              platform: TargetPlatform.macOS,
              singleGround: true,
              childBuilder: () => _failedNarrow(direction),
            ),
      ],
    ),
  );

  goldenTest(
    'data table narrow and coarse',
    fileName: 'data_table_narrow_coarse',
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        for (final brightness in Brightness.values) ...[
          cloudyScenario(
            name: 'narrow 300 ${brightness.name} 1.0x',
            brightness: brightness,
            textScaler: TextScaler.noScaling,
            platform: TargetPlatform.macOS,
            childBuilder: () => _full(width: 300),
          ),
          cloudyScenario(
            name: 'coarse ${brightness.name} 1.0x',
            brightness: brightness,
            textScaler: TextScaler.noScaling,
            platform: TargetPlatform.iOS,
            childBuilder: _full,
          ),
        ],
      ],
    ),
  );

  for (final brightness in Brightness.values) {
    for (final (scaleLabel, scaler) in cloudyGoldenScales) {
      for (final (state, interaction) in [
        ('row_hover', _hoverRow),
        ('head_hover', _hoverHead),
        ('head_focused', _focusHead),
      ]) {
        goldenTest(
          'data table $state ${brightness.name} $scaleLabel',
          fileName: 'data_table_${state}_${brightness.name}_$scaleLabel',
          whilePerforming: interaction,
          builder: () => GoldenTestGroup(
            children: [
              cloudyScenario(
                name: state,
                brightness: brightness,
                textScaler: scaler,
                platform: TargetPlatform.macOS,
                singleGround: true,
                childBuilder: _full,
              ),
            ],
          ),
        );
      }
    }
  }
}
