// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyDataTable announces each load state once, frame by frame, and the
// status it posts sits where a reader can always reach it. Each count follows
// what the engine's bridges speak on (test/helpers/table_announce.dart).
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/data_table.dart' show CloudyTableCellFade;
import 'package:flutter/rendering.dart'
    show
        DebugSemanticsDumpOrder,
        MatrixUtils,
        SemanticsAction,
        SemanticsNode,
        SemanticsRole;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/hit_ring.dart';
import 'helpers/table_announce.dart';

const _columns = [
  CloudyTableColumn(label: 'Service', sortKey: 'name'),
  CloudyTableColumn(label: 'Region'),
];

/// Wider than a 320px wrap, so the table scrolls inside it.
const _wideColumns = [
  CloudyTableColumn(label: 'Service', sortKey: 'name'),
  CloudyTableColumn(label: 'Region'),
  CloudyTableColumn(label: 'Owner'),
  CloudyTableColumn(label: 'P50', numeric: true),
  CloudyTableColumn(label: 'P99', numeric: true),
  CloudyTableColumn(label: 'Notes'),
];

List<CloudyTableRow> _rows(int columns) => [
  for (var i = 0; i < 8; i++)
    CloudyTableRow(
      key: 'row-$i',
      cells: [
        Text('name-$i'),
        for (var c = 1; c < columns; c++) Text('cell $c of a wide table'),
      ],
    ),
];

const String _failureText = "Couldn't load services";

const Widget _inline = CloudyCallout(
  variant: CloudyCalloutVariant.danger,
  body: _failureText,
);

const Widget _pageNotice = CloudyCallout(
  variant: CloudyCalloutVariant.danger,
  body: _failureText,
  pageNotice: true,
);

Widget _app({
  bool loading = false,
  Widget? failure,
  Object? rowsIn,
  List<CloudyTableColumn> columns = _columns,
  double width = 760,
  int loadingRows = 5,
  TargetPlatform platform = TargetPlatform.macOS,
}) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: platform),
  home: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(
      width: width,
      child: SingleChildScrollView(
        child: CloudyDataTable(
          columns: columns,
          rows: _rows(columns.length),
          loading: loading,
          loadingRows: loadingRows,
          failure: failure,
          rowsIn: rowsIn,
          onSortChanged: (_) {},
        ),
      ),
    ),
  ),
);

/// The node Android's bridge picks for a touch at [point] (logical px), its
/// `SemanticsNode.hitTest` walk: out of the node's rect is a miss, children
/// go topmost first and hidden ones are skipped, and a node answers itself
/// only when no child takes the point and it is focusable.
SemanticsNode? _androidHit(WidgetTester tester, Offset point) {
  final ratio = tester.view.devicePixelRatio;
  SemanticsNode? walk(SemanticsNode n, Offset p) {
    var local = p;
    final t = n.transform;
    if (t != null) {
      final inverse = Matrix4.tryInvert(t);
      if (inverse == null) return null;
      local = MatrixUtils.transformPoint(inverse, p);
    }
    if (!n.rect.contains(local)) return null;
    final children = n.debugListChildrenInOrder(
      DebugSemanticsDumpOrder.inverseHitTest,
    );
    for (final child in children.reversed) {
      if (child.flagsCollection.isHidden) continue;
      final hit = walk(child, local);
      if (hit != null) return hit;
    }
    final d = n.getSemanticsData();
    final scrolls = {
      SemanticsAction.scrollLeft,
      SemanticsAction.scrollRight,
      SemanticsAction.scrollUp,
      SemanticsAction.scrollDown,
    };
    final acts = SemanticsAction.values.any(
      (a) => !scrolls.contains(a) && d.hasAction(a),
    );
    final focusable =
        !d.flagsCollection.scopesRoute &&
        (acts || d.label.isNotEmpty || d.value.isNotEmpty || d.hint.isNotEmpty);
    return focusable ? n : null;
  }

  return walk(tableRoot(tester), point * ratio);
}

SemanticsNode? _status(WidgetTester tester) {
  for (final n in liveRegions(tester)) {
    if (n.parent?.getSemanticsData().role == SemanticsRole.status) return n;
  }
  return null;
}

void main() {
  testWidgets('a failure live region speaks its own text', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(failure: _inline));
    final live = [for (final n in liveRegions(tester)) n.label];
    expect(live, hasLength(1), reason: '$live');
    expect(live.single, contains(_failureText));
    handle.dispose();
  });

  testWidgets("a page-notice failure announces once, as the table's alert", (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app());
    final heard = Announcements(tester);
    await heard.show(_app(failure: _pageNotice));
    heard.expectHeard([_failureText]);
    final regions = liveRegions(tester);
    expect(regions, hasLength(1));
    expect(regions.single.parent?.getSemanticsData().role, SemanticsRole.alert);
    handle.dispose();
  });

  testWidgets('a warning page-notice failure still announces as an alert', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app());
    final heard = Announcements(tester);
    await heard.show(
      _app(
        failure: const CloudyCallout(
          variant: CloudyCalloutVariant.warning,
          body: _failureText,
          pageNotice: true,
        ),
      ),
    );
    heard.expectHeard([_failureText]);
    final regions = liveRegions(tester);
    expect(regions, hasLength(1));
    expect(regions.single.parent?.getSemanticsData().role, SemanticsRole.alert);
    handle.dispose();
  });

  testWidgets('a load, then the rows staggering in, announce Loading once', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(rowsIn: 0));
    final heard = Announcements(tester);
    await heard.show(_app(loading: true, rowsIn: 1));
    await tester.pumpWidget(_app(rowsIn: 1));
    heard.frame();
    var faded = false;
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      heard.frame();
      faded =
          faded ||
          tester
              .widgetList<CloudyTableCellFade>(find.byType(CloudyTableCellFade))
              .any((f) => f.opacity < 1);
    }
    expect(faded, isTrue, reason: 'the stagger never ran');
    heard.expectHeard(['Loading']);
    handle.dispose();
  });

  testWidgets('a failure, then the rows staggering in, announce the failure '
      'once', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(rowsIn: 0));
    final heard = Announcements(tester);
    await heard.show(_app(failure: _inline, rowsIn: 1));
    await heard.show(_app(rowsIn: 1));
    heard.expectHeard([_failureText]);
    handle.dispose();
  });

  for (final platform in [TargetPlatform.macOS, TargetPlatform.android]) {
    testWidgets('a table scrolled sideways to its end announces Loading, '
        '${platform.name}', (tester) async {
      final handle = tester.ensureSemantics();
      Widget app({bool loading = false}) => _app(
        loading: loading,
        columns: _wideColumns,
        width: 320,
        platform: platform,
      );
      await tester.pumpWidget(app());
      final scroll = tester.state<ScrollableState>(
        find.descendant(
          of: find.byType(CloudyDataTable),
          matching: find.byType(Scrollable),
        ),
      );
      expect(scroll.position.maxScrollExtent, greaterThan(0));
      scroll.position.jumpTo(scroll.position.maxScrollExtent);
      await tester.pump();
      final heard = Announcements(tester);
      await heard.show(app(loading: true));
      heard.expectHeard(['Loading']);
      handle.dispose();
    });
  }

  testWidgets('loadingRows 0 still announces Loading', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app());
    final heard = Announcements(tester);
    await heard.show(_app(loading: true, loadingRows: 0));
    heard.expectHeard(['Loading']);
    handle.dispose();
  });

  testWidgets('the status spans the wrap and stays put when it scrolls', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(loading: true, columns: _wideColumns, width: 320),
    );
    final wrap = tester.getRect(find.byKey(const ValueKey('cloudyTableWrap')));
    expect(semanticsRectInView(tester, _status(tester)!), wrap);
    final scroll = tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(CloudyDataTable),
        matching: find.byType(Scrollable),
      ),
    );
    scroll.position.jumpTo(scroll.position.maxScrollExtent);
    await tester.pump();
    expect(semanticsRectInView(tester, _status(tester)!), wrap);
    handle.dispose();
  });

  testWidgets('Loading reads ahead of the header', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(loading: true));
    final labels = [
      for (final n in tester.semantics.simulatedAccessibilityTraversal())
        if (n.getSemanticsData().label.isNotEmpty) n.getSemanticsData().label,
    ];
    expect(labels.take(3), ['Loading', 'Service', 'Region'], reason: '$labels');
    handle.dispose();
  });

  testWidgets('android: a touch on the header reaches its control, one on the '
      'skeleton rows the status', (tester) async {
    final handle = tester.ensureSemantics();
    // The control: rows on screen, a touch on a cell reads that cell.
    await tester.pumpWidget(_app(platform: TargetPlatform.android));
    final cell = find.byKey(
      const ValueKey<(String, Object, int)>(('cloudyTableCell', 'row-3', 0)),
    );
    expect(
      _androidHit(tester, tester.getCenter(cell))?.getSemanticsData().label,
      'name-3',
    );
    await tester.pumpWidget(
      _app(loading: true, platform: TargetPlatform.android),
    );
    final headText = find.descendant(
      of: find.byKey(const ValueKey(('cloudyTableHead', 0))),
      matching: find.byType(Text),
    );
    final onHead = _androidHit(tester, tester.getCenter(headText.first));
    expect(onHead?.getSemanticsData().label, contains('Service'));
    expect(onHead?.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    // Space in a sortable header's cell past its control reads the status:
    // it names the whole table. A plain header's cell reads its own label.
    final headCell = tester.getRect(
      find.byKey(const ValueKey(('cloudyTableHead', 0))),
    );
    expect(
      _androidHit(
        tester,
        tester
                .getRect(find.byKey(const ValueKey(('cloudyTableHead', 1))))
                .centerRight -
            const Offset(4, 0),
      )?.getSemanticsData().label,
      'Region',
    );
    expect(
      _androidHit(
        tester,
        headCell.centerRight - const Offset(4, 0),
      )?.getSemanticsData().label,
      'Loading',
    );
    final skeleton = find.byKey(
      const ValueKey<(String, (String, int), int)>((
        'cloudyTableCell',
        ('cloudyTableLoading', 3),
        1,
      )),
    );
    expect(
      _androidHit(tester, tester.getCenter(skeleton))?.getSemanticsData().label,
      'Loading',
    );
    handle.dispose();
  });
}
