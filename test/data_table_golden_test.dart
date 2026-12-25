// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The data table on a phone's width: with its selection column, a sorted
// number column and a picked row; plain, with a long text in a column that can
// be read; and while its rows are not there.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

void _noSort(CloudyTableSort _) {}
void _noSelect(Set<Object> _) {}

const _columns = [
  CloudyTableColumn(label: 'Service', sortKey: 'name'),
  CloudyTableColumn(label: 'P99', numeric: true, sortKey: 'p99'),
  CloudyTableColumn(label: 'Region'),
];

const _rows = [
  CloudyTableRow(
    key: 'api-gateway',
    cells: [Text('api-gateway'), Text('84ms'), Text('us-east-1')],
  ),
  CloudyTableRow(
    key: 'billing-sync',
    cells: [Text('billing-sync'), Text('180ms'), Text('us-east-1')],
  ),
  CloudyTableRow(
    key: 'indexer',
    cells: [Text('indexer'), Text('1.2s'), Text('us-west-1')],
  ),
];

CloudyDataTable _full({bool loading = false, Widget? failure}) =>
    CloudyDataTable(
      columns: _columns,
      rows: _rows,
      sort: const CloudyTableSort(
        key: 'p99',
        direction: CloudySortDirection.descending,
      ),
      onSortChanged: _noSort,
      selected: const {'billing-sync'},
      onSelectionChanged: _noSelect,
      loading: loading,
      loadingRows: 3,
      failure: failure,
    );

const _plain = CloudyDataTable(
  columns: [
    CloudyTableColumn(label: 'Who'),
    CloudyTableColumn(label: 'Before'),
    CloudyTableColumn(label: 'Now'),
  ],
  rows: [
    CloudyTableRow(
      key: 'a',
      cells: [
        Text('Logs in new'),
        Text('Sent back to the login'),
        Text('Stays logged in'),
      ],
    ),
    CloudyTableRow(
      key: 'b',
      cells: [
        Text('Is logged in now'),
        Text('Keeps the old cookie for 30 days'),
        Text('Loses it at the next visit, then signs in once'),
      ],
    ),
  ],
);

List<Widget> _phone(String name, Widget table) => cloudyCorners(
  namePrefix: name,
  childBuilder: () => SizedBox(width: 353, child: table),
);

void main() {
  goldenTest(
    'data table',
    fileName: 'data_table',
    builder: () => GoldenTestGroup(
      columns: 4,
      children: [..._phone('picked', _full()), ..._phone('plain', _plain)],
    ),
  );

  goldenTest(
    'data table without its rows',
    fileName: 'data_table_load_states',
    builder: () => GoldenTestGroup(
      columns: 4,
      children: [
        ..._phone('waiting', _full(loading: true)),
        ..._phone(
          'failed',
          _full(
            failure: const CloudyCallout(
              variant: CloudyCalloutVariant.danger,
              body: "Couldn't load services",
            ),
          ),
        ),
      ],
    ),
  );
}
