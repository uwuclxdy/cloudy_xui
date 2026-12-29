// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyDataTable announces its own load states to a screen reader: a status
// while `loading` stands, named by `loadingLabel` ('Loading' by default and
// never drawn), and the `failure` seat as an alert. The web's table has no
// rule for either; the shape follows the page-level notice
// (components.md "The page-level notice": `role="status"`, `role="alert"` on
// danger), built as CloudyCallout's `pageNotice` is: a role node wrapping a
// live region node, since the framework forbids both on one node.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart' show SemanticsNode, SemanticsRole;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _columns = [
  CloudyTableColumn(label: 'Service', sortKey: 'name'),
  CloudyTableColumn(label: 'Region'),
];

List<CloudyTableRow> _rows() => [
  for (var i = 0; i < 3; i++)
    CloudyTableRow(
      key: 'row-$i',
      cells: [Text('name-$i'), const Text('us-east-1')],
    ),
];

const String _failureText = "Couldn't load services";

const Widget _failure = CloudyCallout(
  variant: CloudyCalloutVariant.danger,
  body: _failureText,
);

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
  home: Center(
    child: SizedBox(width: 760, child: SingleChildScrollView(child: child)),
  ),
);

SemanticsNode _root(WidgetTester tester) {
  var n = tester.getSemantics(find.byType(CloudyDataTable));
  while (n.parent != null) {
    n = n.parent!;
  }
  return n;
}

/// Every label at or under [n], in tree order.
String _text(SemanticsNode n) {
  final parts = <String>[];
  void walk(SemanticsNode m) {
    final label = m.getSemanticsData().label;
    if (label.isNotEmpty) parts.add(label);
    m.visitChildren((c) {
      walk(c);
      return true;
    });
  }

  walk(n);
  return parts.join('\n');
}

/// Each live region in the tree: its text and its parent's role.
List<(String, SemanticsRole?)> _live(WidgetTester tester) {
  final out = <(String, SemanticsRole?)>[];
  void walk(SemanticsNode n) {
    if (n.flagsCollection.isLiveRegion) {
      out.add((_text(n), n.parent?.getSemanticsData().role));
    }
    n.visitChildren((c) {
      walk(c);
      return true;
    });
  }

  walk(_root(tester));
  return out;
}

void main() {
  testWidgets('rows on screen announce nothing', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(CloudyDataTable(columns: _columns, rows: _rows())),
    );
    expect(_live(tester), isEmpty);
    handle.dispose();
  });

  testWidgets('loading announces a status named Loading, never drawn', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(CloudyDataTable(columns: _columns, rows: _rows(), loading: true)),
    );
    expect(_live(tester), [('Loading', SemanticsRole.status)]);
    expect(find.text('Loading'), findsNothing);
    handle.dispose();
  });

  testWidgets("loadingLabel is the app's word", (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        CloudyDataTable(
          columns: _columns,
          rows: _rows(),
          loading: true,
          loadingLabel: 'Fetching services',
        ),
      ),
    );
    expect(_live(tester), [('Fetching services', SemanticsRole.status)]);
    handle.dispose();
  });

  testWidgets('a blank loadingLabel announces nothing and reports an error '
      'naming it, once until resolved; a padded one speaks trimmed', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    Widget table(String label, {bool loading = true}) => _app(
      CloudyDataTable(
        columns: _columns,
        rows: _rows(),
        loading: loading,
        loadingLabel: label,
      ),
    );
    for (final blank in ['  ', '']) {
      // Resolved between the two: loading stops.
      await tester.pumpWidget(table(blank, loading: false));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(table(blank));
      final error = '${tester.takeException()}';
      expect(
        error,
        contains('CloudyDataTable: loadingLabel is blank.'),
        reason: '"$blank"',
      );
      expect(
        error,
        contains(
          'The table announces its loading state as a status that '
          'loadingLabel names; a blank one names nothing, so the table '
          'seats no status while it loads.',
        ),
      );
      expect(
        error,
        contains(
          'Pass loadingLabel, the text the loading status speaks, or leave '
          "it out for the default 'Loading'.",
        ),
      );
      expect(_live(tester), isEmpty, reason: '"$blank"');
      await tester.pumpWidget(table(blank));
      expect(tester.takeException(), isNull, reason: 'reported once');
    }
    await tester.pumpWidget(table(' Fetching services\n'));
    expect(tester.takeException(), isNull);
    expect(_live(tester), [('Fetching services', SemanticsRole.status)]);
    // A label clears it, and a later blank one reports again.
    await tester.pumpWidget(table(''));
    expect('${tester.takeException()}', contains('loadingLabel is blank'));
    handle.dispose();
  });

  testWidgets('a failure announces as an alert and beats loading', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        CloudyDataTable(
          columns: _columns,
          rows: _rows(),
          loading: true,
          failure: _failure,
        ),
      ),
    );
    final live = _live(tester);
    expect(live, hasLength(1), reason: '$live');
    expect(live.single.$1, contains(_failureText));
    expect(live.single.$2, SemanticsRole.alert);
    handle.dispose();
  });

  testWidgets('the announcement follows the state: loading, failed, rows', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    Widget table({bool loading = false, Widget? failure}) => _app(
      CloudyDataTable(
        columns: _columns,
        rows: _rows(),
        loading: loading,
        failure: failure,
      ),
    );
    await tester.pumpWidget(table(loading: true));
    expect(_live(tester), [('Loading', SemanticsRole.status)]);
    await tester.pumpWidget(table(failure: _failure));
    await tester.pumpAndSettle();
    final failed = _live(tester);
    expect(failed, hasLength(1), reason: '$failed');
    expect(failed.single.$1, contains(_failureText));
    expect(failed.single.$2, SemanticsRole.alert);
    await tester.pumpWidget(table());
    await tester.pumpAndSettle();
    expect(_live(tester), isEmpty);
    handle.dispose();
  });
}
