// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyDataTable across its load states: what stays held while the rows are
// hidden behind `loading` or `failure`: a stagger waiting for its rows, a play
// settled by a hide, the hover, the sort and select-all focus, the columns'
// widths, a selected row's tint, and the semantics of a row waiting out its
// delay; the failure seat pinned to the wrap's viewport and the seats' height;
// and a theme flip under the tint clock.
import 'dart:ui' show SemanticsAction, Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/data_table.dart' show CloudyTableCellFade;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart'
    show ClipRectLayer, OpacityLayer, RenderProxyBox, SemanticsNode;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/oklab.dart';

const _columns = [
  CloudyTableColumn(label: 'Service', sortKey: 'name'),
  CloudyTableColumn(label: 'Region'),
  CloudyTableColumn(label: 'P99', numeric: true),
];

List<CloudyTableRow> _rows([int count = 3]) => [
  for (var i = 0; i < count; i++)
    CloudyTableRow(
      key: 'row-$i',
      selectLabel: 'Select row-$i',
      cells: [Text('name-$i'), const Text('us-east-1'), const Text('12ms')],
    ),
];

const _swapped = [
  CloudyTableColumn(label: 'A'),
  CloudyTableColumn(label: 'B'),
  CloudyTableColumn(label: 'C', numeric: true),
];

const _wideColumns = [
  CloudyTableColumn(label: 'Service identifier'),
  CloudyTableColumn(label: 'Region of deployment'),
  CloudyTableColumn(label: 'Latency percentile'),
  CloudyTableColumn(label: 'Owner of record'),
];

List<CloudyTableRow> _wideRows() => [
  for (var i = 0; i < 3; i++)
    CloudyTableRow(
      key: i,
      cells: [
        Text('name-long-identifier-$i'),
        const Text('a-very-long-region-name'),
        const Text('12ms'),
        const Text('owner'),
      ],
    ),
];

const _failureText = "Couldn't load services";

Widget _app(
  Widget child, {
  TargetPlatform platform = TargetPlatform.macOS,
  double width = 760,
}) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: platform),
  home: Center(
    child: SizedBox(
      width: width,
      child: SingleChildScrollView(child: child),
    ),
  ),
);

final Finder _wrap = find.byKey(const ValueKey('cloudyTableWrap'));

final Finder _wrapScrollable = find.descendant(
  of: _wrap,
  matching: find.byType(Scrollable),
);

double _opacity(WidgetTester tester, Finder f) {
  var o = 1.0;
  for (final e in tester.widgetList<Opacity>(
    find.ancestor(of: f, matching: find.byType(Opacity)),
  )) {
    o *= e.opacity;
  }
  for (final e in tester.widgetList<CloudyTableCellFade>(
    find.ancestor(of: f, matching: find.byType(CloudyTableCellFade)),
  )) {
    o *= e.opacity;
  }
  return o;
}

Finder _head(int column) => find.byKey(ValueKey(('cloudyTableHead', column)));

BoxDecoration _ground(WidgetTester tester, int index) =>
    tester.widget<Table>(find.byType(Table)).children[index + 1].decoration!
        as BoxDecoration;

void main() {
  testWidgets('a rowsIn change under loading plays when the rows show', (
    tester,
  ) async {
    Widget t(Object rowsIn, {bool loading = false}) => CloudyDataTable(
      columns: _columns,
      rows: _rows(),
      rowsIn: rowsIn,
      loading: loading,
    );
    await tester.pumpWidget(_app(t('a')));
    await tester.pumpWidget(_app(t('b', loading: true)));
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(_app(t('b')));
    expect(_opacity(tester, find.text('name-0')), 0);
    await tester.pumpAndSettle();
    expect(_opacity(tester, find.text('name-0')), 1);
  });

  testWidgets('loading under a play settles it, so rows return whole', (
    tester,
  ) async {
    Widget t(Object rowsIn, {bool loading = false}) => CloudyDataTable(
      columns: _columns,
      rows: _rows(),
      rowsIn: rowsIn,
      loading: loading,
    );
    await tester.pumpWidget(_app(t('a')));
    await tester.pumpWidget(_app(t('b')));
    await tester.pump(const Duration(milliseconds: 30));
    await tester.pumpWidget(_app(t('b', loading: true)));
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pumpWidget(_app(t('b')));
    expect(_opacity(tester, find.text('name-0')), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a hover standing when loading starts does not outlive it', (
    tester,
  ) async {
    Widget t({bool loading = false}) =>
        CloudyDataTable(columns: _columns, rows: _rows(), loading: loading);
    await tester.pumpWidget(_app(t()));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: tester.getCenter(find.text('name-1')));
    addTearDown(mouse.removePointer);
    await tester.pumpAndSettle();
    expect(_ground(tester, 1).color, cloudyMocha.surface2);
    await tester.pumpWidget(_app(t(loading: true)));
    await tester.pumpAndSettle();
    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    await tester.pumpWidget(_app(t()));
    await tester.pumpAndSettle();
    expect(_ground(tester, 1).color, isNot(cloudyMocha.surface2));
  });

  testWidgets('a hover leaving its row still lands over the tint clock', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(CloudyDataTable(columns: _columns, rows: _rows())),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: tester.getCenter(find.text('name-1')));
    addTearDown(mouse.removePointer);
    await tester.pumpAndSettle();
    final tint = _ground(tester, 1).color!;
    await mouse.moveTo(Offset.zero);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final mid = _ground(tester, 1).color!;
    expect(mid.a, greaterThan(0));
    expect(mid.a, lessThan(tint.a));
    await tester.pumpAndSettle();
    expect(_ground(tester, 1).color!.a, 0);
  });

  testWidgets('sort focus survives a failure flipping the seat in', (
    tester,
  ) async {
    Widget t({Widget? failure}) => CloudyDataTable(
      columns: _columns,
      rows: _rows(),
      onSortChanged: (_) {},
      failure: failure,
      failureLabel: failure == null ? null : 'nope',
    );
    await tester.pumpWidget(_app(t()));
    Focus.of(tester.element(find.text('SERVICE'))).requestFocus();
    await tester.pump();
    expect(Focus.of(tester.element(find.text('SERVICE'))).hasFocus, isTrue);
    await tester.pumpWidget(_app(t(failure: const Text('nope'))));
    await tester.pump();
    expect(Focus.of(tester.element(find.text('SERVICE'))).hasFocus, isTrue);
  });

  testWidgets('sort focus survives the empty seat arriving after a load', (
    tester,
  ) async {
    Widget t({bool loading = false, List<CloudyTableRow>? rows}) =>
        CloudyDataTable(
          columns: _columns,
          rows: rows ?? _rows(),
          onSortChanged: (_) {},
          empty: const Text('None'),
          loading: loading,
        );
    await tester.pumpWidget(_app(t()));
    Focus.of(tester.element(find.text('SERVICE'))).requestFocus();
    await tester.pump();
    await tester.pumpWidget(_app(t(loading: true)));
    await tester.pump();
    await tester.pumpWidget(_app(t(rows: const [])));
    await tester.pump();
    expect(Focus.of(tester.element(find.text('SERVICE'))).hasFocus, isTrue);
  });

  test('loadingRows refuses a negative count', () {
    expect(
      () => CloudyDataTable(columns: _columns, rows: const [], loadingRows: -1),
      throwsAssertionError,
    );
  });

  testWidgets('a row stays in the semantics tree through its delay', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    Widget t(Object rowsIn) => CloudyDataTable(
      columns: _columns,
      rows: _rows(),
      rowsIn: rowsIn,
      onSelectionChanged: (_) {},
    );
    await tester.pumpWidget(_app(t('a')));
    await tester.pumpWidget(_app(t('b')));
    await tester.pump();
    expect(_opacity(tester, find.text('name-2')), 0);
    expect(
      tester.semantics.simulatedAccessibilityTraversal().map((n) => n.label),
      contains('name-2'),
    );
    await tester.pumpAndSettle();
    handle.dispose();
  });

  testWidgets('the inert box announces no action', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        CloudyDataTable(
          columns: _columns,
          rows: _rows(),
          loading: true,
          onSelectionChanged: (_) {},
        ),
      ),
    );
    await tester.pump();
    final node = tester.getSemantics(
      find.bySemanticsLabel('Select all rows on this page'),
    );
    final data = node.getSemanticsData();
    expect(data.hasAction(SemanticsAction.tap), isFalse);
    expect(data.hasAction(SemanticsAction.focus), isFalse);
    expect(data.flagsCollection.isEnabled, Tristate.isFalse);
    handle.dispose();
  });

  testWidgets('a coarse selectable loading row holds a text row height', (
    tester,
  ) async {
    Finder cell(Object row, int c) =>
        find.byKey(ValueKey(('cloudyTableCell', row, c)));
    await tester.pumpWidget(
      _app(
        CloudyDataTable(
          columns: _columns,
          rows: _rows(2),
          onSelectionChanged: (_) {},
        ),
        platform: TargetPlatform.android,
      ),
    );
    final text = tester.getSize(cell('row-0', 0)).height;
    await tester.pumpWidget(
      _app(
        CloudyDataTable(
          columns: _columns,
          rows: const [],
          loading: true,
          onSelectionChanged: (_) {},
        ),
        platform: TargetPlatform.android,
      ),
    );
    final loading = find.byKey(
      const ValueKey(('cloudyTableCell', ('cloudyTableLoading', 0), 0)),
    );
    expect(tester.getSize(loading).height, text);
    final select = find.byKey(
      const ValueKey(('cloudyTableCell', ('cloudyTableLoading', 0), -1)),
    );
    expect(tester.getSize(select).width, tester.getSize(_head(-1)).width);
  });

  testWidgets('columns stay where the rows put them across the load states', (
    tester,
  ) async {
    Future<List<double>> lefts(Widget table) async {
      await tester.pumpWidget(_app(table));
      return [for (var c = 0; c < 3; c++) tester.getTopLeft(_head(c)).dx];
    }

    final rows = await lefts(CloudyDataTable(columns: _columns, rows: _rows()));
    final held = await lefts(
      const CloudyDataTable(columns: _columns, rows: [], loading: true),
    );
    final failed = await lefts(
      CloudyDataTable(
        columns: _columns,
        rows: _rows(),
        failure: const Text('nope'),
        failureLabel: 'nope',
      ),
    );
    final back = await lefts(CloudyDataTable(columns: _columns, rows: _rows()));
    expect(held, rows);
    expect(failed, rows);
    expect(back, rows);
  });

  testWidgets('a swapped column set under loading starts clean', (
    tester,
  ) async {
    Future<List<double>> widths(Widget table) async {
      await tester.pumpWidget(_app(table));
      return [for (var c = 0; c < 3; c++) tester.getSize(_head(c)).width];
    }

    final fresh = await widths(
      const CloudyDataTable(
        key: ValueKey('fresh'),
        columns: _swapped,
        rows: [],
        loading: true,
      ),
    );
    await widths(
      CloudyDataTable(
        key: const ValueKey('held'),
        columns: _columns,
        rows: _rows(),
      ),
    );
    final held = await widths(
      const CloudyDataTable(
        key: ValueKey('held'),
        columns: _swapped,
        rows: [],
        loading: true,
      ),
    );
    expect(held, fresh);
  });

  testWidgets('a column set swapped away and back holds nothing of its own', (
    tester,
  ) async {
    Future<List<double>> widths(Widget table) async {
      await tester.pumpWidget(_app(table));
      return [for (var c = 0; c < 3; c++) tester.getSize(_head(c)).width];
    }

    final fresh = await widths(
      const CloudyDataTable(
        key: ValueKey('fresh'),
        columns: _columns,
        rows: [],
        loading: true,
      ),
    );
    await widths(
      CloudyDataTable(
        key: const ValueKey('held'),
        columns: _columns,
        rows: _rows(),
      ),
    );
    await widths(
      const CloudyDataTable(
        key: ValueKey('held'),
        columns: _swapped,
        rows: [],
        loading: true,
      ),
    );
    final back = await widths(
      const CloudyDataTable(
        key: ValueKey('held'),
        columns: _columns,
        rows: [],
        loading: true,
      ),
    );
    expect(back, fresh);
  });

  testWidgets('a narrow wrap holds the table at the rows width under loading', (
    tester,
  ) async {
    Future<double> tableWidth(Widget table) async {
      await tester.pumpWidget(_app(table, width: 300));
      return tester.getSize(find.byType(Table)).width;
    }

    final rows = await tableWidth(
      CloudyDataTable(columns: _wideColumns, rows: _wideRows()),
    );
    expect(rows, greaterThan(300));
    final loading = await tableWidth(
      const CloudyDataTable(columns: _wideColumns, rows: [], loading: true),
    );
    expect(loading, rows);
  });

  testWidgets('a theme flip lands every later tint on the live rest', (
    tester,
  ) async {
    final dark = buildCloudyTheme().copyWith(platform: TargetPlatform.macOS);
    final light = buildCloudyTheme(brightness: Brightness.light)
        .copyWith(platform: TargetPlatform.macOS);
    Widget flip(ThemeData theme) => MaterialApp(
      theme: theme,
      builder: (context, child) => Theme(data: theme, child: child!),
      home: Center(
        child: SizedBox(
          width: 700,
          child: CloudyDataTable(columns: _columns, rows: _rows()),
        ),
      ),
    );
    await tester.pumpWidget(flip(dark));
    await tester.pumpAndSettle();
    await tester.pumpWidget(flip(light));
    await tester.pumpAndSettle();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: tester.getCenter(find.text('name-1')));
    addTearDown(mouse.removePointer);
    await tester.pumpAndSettle();
    expect(_ground(tester, 1).color, cloudyLatte.surface2);
    await mouse.moveTo(Offset.zero);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    // the row's background transition interpolates in Oklab, premultiplied
    expectWithinLevel(
      _ground(tester, 1).color!,
      oklabLerp(
        cloudyLatte.surface2,
        cloudyLatte.surface1.withValues(alpha: 0),
        CloudyMotion.standard.transform(0.5),
        palette: cloudyLatte,
      ),
    );
    await tester.pumpAndSettle();
  });

  group('a failure in a scrolled wrap', () {
    Widget wrap({Widget? failure, TextDirection? direction}) {
      final table = CloudyDataTable(
        columns: _wideColumns,
        rows: _wideRows(),
        failure: failure,
      );
      return _app(
        direction == null
            ? table
            : Directionality(textDirection: direction, child: table),
        width: 300,
      );
    }

    const callout = CloudyCallout(
      variant: CloudyCalloutVariant.danger,
      body: _failureText,
    );
    final text = find.text(_failureText);
    final seat = find.byKey(const ValueKey('cloudyTableFailure'));

    void expectOnScreen(WidgetTester tester, Finder f) {
      final inner = tester.getRect(_wrap);
      final rect = tester.getRect(f);
      expect(rect.left, greaterThanOrEqualTo(inner.left));
      expect(rect.right, lessThanOrEqualTo(inner.right));
    }

    for (final direction in [TextDirection.ltr, TextDirection.rtl]) {
      testWidgets('the message holds the viewport at any offset '
          '(${direction.name})', (tester) async {
        await tester.pumpWidget(wrap(direction: direction));
        final scroll = tester.state<ScrollableState>(_wrapScrollable);
        scroll.position.jumpTo(227);
        await tester.pump();
        await tester.pumpWidget(wrap(failure: callout, direction: direction));
        await tester.pump();
        expect(tester.getRect(seat).left, tester.getRect(_wrap).left);
        expect(tester.getRect(seat).width, tester.getRect(_wrap).width);
        expectOnScreen(tester, text);
        final pinned = tester.getRect(text);
        expect(scroll.position.pixels, 227);
        final scrolled = tester.getTopLeft(_head(0)).dx;
        scroll.position.jumpTo(0);
        await tester.pump();
        // An RTL wrap scrolls from its start (right) edge, as `dir="rtl"`
        // does: back to 0, column 1 moves left, toward that edge.
        expect(
          tester.getTopLeft(_head(0)).dx,
          direction == TextDirection.ltr ? scrolled + 227 : scrolled - 227,
        );
        expect(tester.getRect(text), pinned);
        expectOnScreen(tester, text);
      });
    }

    testWidgets('a wide action sits inside the wrap at offset 0', (
      tester,
    ) async {
      final failure = CloudyCallout(
        variant: CloudyCalloutVariant.danger,
        body: _failureText,
        actions: [
          CloudyButton(
            label: 'Retry',
            size: CloudyButtonSize.sm,
            onPressed: () {},
          ),
        ],
      );
      await tester.pumpWidget(wrap(failure: failure));
      await tester.pump();
      expectOnScreen(tester, find.byType(CloudyButton));
    });

    testWidgets('its tap lands, and focus reaching it leaves the header be', (
      tester,
    ) async {
      var retried = 0;
      final failure = CloudyCallout(
        variant: CloudyCalloutVariant.danger,
        body: _failureText,
        actions: [
          CloudyButton(
            label: 'Retry',
            size: CloudyButtonSize.sm,
            onPressed: () => retried++,
          ),
        ],
      );
      await tester.pumpWidget(wrap());
      final scroll = tester.state<ScrollableState>(_wrapScrollable);
      scroll.position.jumpTo(227);
      await tester.pump();
      await tester.pumpWidget(wrap(failure: failure));
      await tester.pump();
      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(retried, 1);
      primaryFocus!.nextFocus();
      await tester.pumpAndSettle();
      expect(Focus.of(tester.element(find.text('Retry'))).hasFocus, isTrue);
      expect(scroll.position.pixels, 227);
      scroll.position.jumpTo(100);
      await tester.pump();
      await Scrollable.ensureVisible(tester.element(find.text('Retry')));
      await tester.pumpAndSettle();
      expect(scroll.position.pixels, 100);
    });

    testWidgets('a reader finds the seat where it paints', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(wrap());
      tester.state<ScrollableState>(_wrapScrollable).position.jumpTo(227);
      await tester.pump();
      await tester.pumpWidget(wrap(failure: callout));
      await tester.pump();
      final node = tester.getSemantics(find.text(_failureText));
      var rect = node.rect;
      for (SemanticsNode? n = node; n != null; n = n.parent) {
        rect = MatrixUtils.transformRect(
          n.transform ?? Matrix4.identity(),
          rect,
        );
      }
      final ratio = tester.view.devicePixelRatio;
      final inner = tester.getRect(_wrap);
      expect(rect.left / ratio, greaterThanOrEqualTo(inner.left));
      expect(rect.right / ratio, lessThanOrEqualTo(inner.right));
      handle.dispose();
    });
  });

  group('the seat takes its own height', () {
    Widget bounded(Widget table, double height) => MaterialApp(
      theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
      home: Center(
        child: SizedBox(
          width: 760,
          height: height,
          child: Column(children: [Flexible(child: table)]),
        ),
      ),
    );

    final seats = {
      'failure': (
        const CloudyDataTable(
          columns: _columns,
          rows: [],
          failure: Text(_failureText),
          failureLabel: _failureText,
        ),
        const ValueKey('cloudyTableFailure'),
      ),
      'empty': (
        const CloudyDataTable(columns: _columns, rows: [], empty: Text('None')),
        const ValueKey('cloudyTableEmpty'),
      ),
    };

    for (final MapEntry(key: name, value: (table, seat)) in seats.entries) {
      testWidgets('$name in a 400 Flexible stays as tall as it reads', (
        tester,
      ) async {
        await tester.pumpWidget(bounded(table, 400));
        final wrap = tester.getRect(_wrap);
        expect(wrap.bottom, tester.getRect(find.byKey(seat)).bottom);
        expect(wrap.height, lessThan(400));
      });

      testWidgets('$name at height 60 clips and reports nothing', (
        tester,
      ) async {
        await tester.pumpWidget(bounded(table, 60));
        expect(tester.takeException(), isNull);
        expect(tester.getSize(_wrap).height, 60);
      });
    }
  });

  group('a selected row', () {
    Widget table({
      bool loading = false,
      Widget? failure,
      Set<Object> selected = const {'row-1'},
      List<CloudyTableRow>? rows,
    }) => CloudyDataTable(
      columns: _columns,
      rows: rows ?? _rows(),
      selected: selected,
      onSelectionChanged: (_) {},
      loading: loading,
      failure: failure,
      failureLabel: failure == null ? null : _failureText,
    );

    Future<Color> settled(WidgetTester tester) async {
      await tester.pumpWidget(_app(table()));
      await tester.pumpAndSettle();
      return _ground(tester, 1).color!;
    }

    testWidgets('back from loading lands tinted on its first frame', (
      tester,
    ) async {
      final tint = await settled(tester);
      await tester.pumpWidget(_app(table(loading: true)));
      await tester.pumpAndSettle();
      await tester.pumpWidget(_app(table()));
      expect(_ground(tester, 1).color, tint);
      await tester.pump(const Duration(milliseconds: 60));
      expect(_ground(tester, 1).color, tint);
      await tester.pumpAndSettle();
    });

    testWidgets('back from a failure lands tinted on its first frame', (
      tester,
    ) async {
      final tint = await settled(tester);
      await tester.pumpWidget(_app(table(failure: const Text(_failureText))));
      await tester.pumpAndSettle();
      await tester.pumpWidget(_app(table()));
      expect(_ground(tester, 1).color, tint);
    });

    testWidgets('a page back lands tinted on its first frame', (tester) async {
      final tint = await settled(tester);
      await tester.pumpWidget(_app(table(rows: _rows(1))));
      await tester.pumpAndSettle();
      await tester.pumpWidget(_app(table()));
      expect(_ground(tester, 1).color, tint);
    });

    testWidgets('an in-place toggle keeps the tint clock', (tester) async {
      final tint = await settled(tester);
      await tester.pumpWidget(_app(table(selected: const {})));
      await tester.pumpAndSettle();
      expect(_ground(tester, 1).color!.a, 0);
      await tester.pumpWidget(_app(table()));
      expect(_ground(tester, 1).color!.a, 0);
      await tester.pump(const Duration(milliseconds: 60));
      expect(_ground(tester, 1).color!.a, greaterThan(0));
      expect(_ground(tester, 1).color!.a, lessThan(tint.a));
      await tester.pumpAndSettle();
      expect(_ground(tester, 1).color, tint);
    });

    double edgeAlpha(WidgetTester tester) => tester
        .widget<ColoredBox>(
          find.byKey(
            const ValueKey<(String, Object)>(('cloudyTableEdge', 'row-1')),
          ),
        )
        .color
        .a;

    testWidgets('a reload clearing the selection lands its rows untinted', (
      tester,
    ) async {
      await settled(tester);
      await tester.pumpWidget(_app(table(loading: true)));
      await tester.pumpAndSettle();
      await tester.pumpWidget(_app(table(selected: const {})));
      expect(_ground(tester, 1).color!.a, 0);
      expect(edgeAlpha(tester), 0);
      await tester.pump(const Duration(milliseconds: 60));
      expect(_ground(tester, 1).color!.a, 0);
    });

    testWidgets('a page back with the selection cleared lands untinted', (
      tester,
    ) async {
      await settled(tester);
      await tester.pumpWidget(_app(table(rows: _rows(1))));
      await tester.pumpAndSettle();
      await tester.pumpWidget(_app(table(selected: const {})));
      expect(_ground(tester, 1).color!.a, 0);
      await tester.pump(const Duration(milliseconds: 60));
      expect(_ground(tester, 1).color!.a, 0);
    });

    testWidgets('a retarget mid-tween starts from the live value', (
      tester,
    ) async {
      final tint = await settled(tester);
      await tester.pumpWidget(_app(table(selected: const {})));
      await tester.pumpAndSettle();
      await tester.pumpWidget(_app(table()));
      await tester.pump(const Duration(milliseconds: 60));
      final live = _ground(tester, 1).color!;
      expect(live.a, greaterThan(0));
      expect(live.a, lessThan(tint.a));
      await tester.pumpWidget(_app(table(selected: const {})));
      expect(_ground(tester, 1).color, live);
      await tester.pump(const Duration(milliseconds: 60));
      expect(_ground(tester, 1).color!.a, greaterThan(0));
      expect(_ground(tester, 1).color!.a, lessThan(live.a));
    });

    testWidgets('a row leaving and returning inside the 120ms lands at its '
        'target, tinted', (tester) async {
      final tint = await settled(tester);
      await tester.pumpWidget(_app(table(rows: _rows(1))));
      await tester.pump(const Duration(milliseconds: 60));
      await tester.pumpWidget(_app(table()));
      expect(_ground(tester, 1).color, tint);
      await tester.pump(const Duration(milliseconds: 30));
      expect(_ground(tester, 1).color, tint);
    });

    testWidgets('a row leaving and returning inside the 120ms lands at its '
        'target, cleared', (tester) async {
      await settled(tester);
      await tester.pumpWidget(_app(table(rows: _rows(1))));
      await tester.pump(const Duration(milliseconds: 60));
      await tester.pumpWidget(_app(table(selected: const {})));
      expect(_ground(tester, 1).color!.a, 0);
      await tester.pump(const Duration(milliseconds: 30));
      expect(_ground(tester, 1).color!.a, 0);
    });

    testWidgets('a landed row holds through a rebuild, then tweens as any', (
      tester,
    ) async {
      final tint = await settled(tester);
      await tester.pumpWidget(_app(table(loading: true)));
      await tester.pumpAndSettle();
      await tester.pumpWidget(_app(table()));
      await tester.pump(const Duration(milliseconds: 30));
      await tester.pumpWidget(_app(table()));
      expect(_ground(tester, 1).color, tint);
      await tester.pumpWidget(_app(table(selected: const {})));
      expect(_ground(tester, 1).color, tint);
      await tester.pump(const Duration(milliseconds: 60));
      expect(_ground(tester, 1).color!.a, greaterThan(0));
      expect(_ground(tester, 1).color!.a, lessThan(tint.a));
    });
  });

  testWidgets('the grounds map holds the live tints, not every row tinted', (
    tester,
  ) async {
    Widget page(int i) => CloudyDataTable(
      columns: _columns,
      rows: [
        for (final key in ['picked-$i', 'other-$i'])
          CloudyTableRow(
            key: key,
            cells: [Text(key), const Text('us-east-1'), const Text('12ms')],
          ),
      ],
      selected: {'picked-$i'},
      onSelectionChanged: (_) {},
    );
    for (var i = 0; i < 30; i++) {
      await tester.pumpWidget(_app(page(i)));
      await tester.pumpAndSettle();
    }
    // The tween's own `begin` is the only reach into the map, so the test
    // walks the state's tween visitor and reads the private value's field.
    final state = tester.state<ImplicitlyAnimatedWidgetState>(
      find
          .ancestor(
            of: find.byType(Table),
            matching: find.byWidgetPredicate((w) => w is TweenAnimationBuilder),
          )
          .first,
    );
    Tween<dynamic>? seen;
    // ignore: invalid_use_of_protected_member, the tween is the subject.
    state.forEachTween((tween, _, _) {
      seen = tween;
      return tween;
    });
    final keys = (seen!.begin as dynamic).colors as Map<Object, Color>;
    expect(keys.length, lessThanOrEqualTo(2));
  });

  group('intrinsics take the seat', () {
    const seat = SizedBox(width: 500, height: 70);

    // What a parent's intrinsic pass sees: the table's outermost box, which
    // holds the wrap and the seat painted over it outside the fade.
    RenderBox wrapBox(WidgetTester tester) =>
        tester.renderObject<RenderBox>(find.byType(CloudyDataTable));

    testWidgets('an IntrinsicWidth host sizes the wrap to a wider seat', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const IntrinsicWidth(
            child: CloudyDataTable(
              columns: _swapped,
              rows: [],
              failure: seat,
              failureLabel: 'seat',
            ),
          ),
        ),
      );
      expect(wrapBox(tester).getMinIntrinsicWidth(double.infinity), 500);
      expect(wrapBox(tester).getMaxIntrinsicWidth(double.infinity), 500);
    });

    testWidgets('an IntrinsicHeight host counts the header and the seat', (
      tester,
    ) async {
      const sibling = ValueKey('sibling');
      await tester.pumpWidget(
        _app(
          const IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: CloudyDataTable(
                    columns: _swapped,
                    rows: [],
                    failure: seat,
                    failureLabel: 'seat',
                  ),
                ),
                SizedBox(key: sibling, width: 10),
              ],
            ),
          ),
        ),
      );
      final height = tester.getSize(_head(0)).height + 70;
      expect(tester.getSize(find.byKey(sibling)).height, height);
      expect(wrapBox(tester).getMinIntrinsicHeight(700), height);
      expect(wrapBox(tester).getMaxIntrinsicHeight(700), height);
    });
  });

  group('the fade layers', () {
    int layers(WidgetTester tester) =>
        tester.layers.whereType<OpacityLayer>().length;

    Widget table(Object? rowsIn) =>
        CloudyDataTable(columns: _columns, rows: _rows(8), rowsIn: rowsIn);

    testWidgets('a table with rowsIn holds none at rest', (tester) async {
      await tester.pumpWidget(_app(table(null)));
      expect(layers(tester), 0);
      await tester.pumpWidget(_app(table('a')));
      await tester.pumpAndSettle();
      await tester.pumpWidget(_app(table('b')));
      await tester.pumpAndSettle();
      expect(layers(tester), 0);
    });

    testWidgets('mid-play only the cells in flight hold one', (tester) async {
      await tester.pumpWidget(_app(table('a')));
      final rest = layers(tester);
      await tester.pumpWidget(_app(table('b')));
      await tester.pump(const Duration(milliseconds: 60));
      // Rows 1 and 2 are in flight at 60ms, the rest wait at nothing.
      expect(layers(tester), rest + 2 * _columns.length);
      await tester.pumpAndSettle();
      expect(layers(tester), rest);
    });

    testWidgets('a fade in a wrap that scrolls stays under its clip', (
      tester,
    ) async {
      Widget wide(Object rowsIn) => _app(
        CloudyDataTable(
          columns: _wideColumns,
          rows: _wideRows(),
          rowsIn: rowsIn,
        ),
        width: 300,
      );
      await tester.pumpWidget(wide('a'));
      await tester.pumpWidget(wide('b'));
      await tester.pump(const Duration(milliseconds: 60));
      final fade = tester.layers.whereType<OpacityLayer>().first;
      var clipped = false;
      for (var l = fade.parent; l != null; l = l.parent) {
        clipped = clipped || l is ClipRectLayer;
      }
      expect(clipped, isTrue);
      await tester.pumpAndSettle();
    });

    RenderProxyBox fadeOf(WidgetTester tester, String text) =>
        tester.renderObject<RenderProxyBox>(
          find
              .ancestor(
                of: find.text(text),
                matching: find.byType(CloudyTableCellFade),
              )
              .first,
        );

    testWidgets('a fade at rest keeps no layer, played or not', (tester) async {
      await tester.pumpWidget(_app(table('a')));
      expect(fadeOf(tester, 'name-0').debugLayer, isNull);
      await tester.pumpWidget(_app(table('b')));
      await tester.pump(const Duration(milliseconds: 60));
      expect(fadeOf(tester, 'name-0').debugLayer, isNotNull);
      await tester.pumpAndSettle();
      expect(fadeOf(tester, 'name-0').debugLayer, isNull);
    });

    testWidgets('a fade sent back to nothing keeps no layer and paints none', (
      tester,
    ) async {
      await tester.pumpWidget(_app(table('a')));
      await tester.pumpWidget(_app(table('b')));
      await tester.pump(const Duration(milliseconds: 60));
      final fade = fadeOf(tester, 'name-0');
      expect(fade.debugLayer, isNotNull);
      expect(fade.paintsChild(fade.child!), isTrue);
      await tester.pumpWidget(_app(table('c')));
      expect(fade.debugLayer, isNull);
      expect(fade.paintsChild(fade.child!), isFalse);
      await tester.pumpAndSettle();
      expect(fade.paintsChild(fade.child!), isTrue);
    });

    testWidgets('a narrow wrap at rest keeps its clip off the layer tree', (
      tester,
    ) async {
      Widget wide(Object rowsIn) => _app(
        CloudyDataTable(
          columns: _wideColumns,
          rows: _wideRows(),
          rowsIn: rowsIn,
        ),
        width: 300,
      );
      await tester.pumpWidget(wide('a'));
      expect(tester.layers.whereType<ClipRectLayer>(), isEmpty);
      await tester.pumpWidget(wide('b'));
      await tester.pumpAndSettle();
      expect(tester.layers.whereType<ClipRectLayer>(), isEmpty);
    });

    testWidgets('rowsIn going either way remounts no cell', (tester) async {
      var mounts = 0;
      Widget counted(Object? rowsIn) => CloudyDataTable(
        columns: const [CloudyTableColumn(label: 'Service')],
        rows: [
          CloudyTableRow(
            key: 'row',
            cells: [_Counted(onMount: () => mounts++)],
          ),
        ],
        rowsIn: rowsIn,
      );
      await tester.pumpWidget(_app(counted(null)));
      expect(mounts, 1);
      await tester.pumpWidget(_app(counted('a')));
      await tester.pumpAndSettle();
      await tester.pumpWidget(_app(counted(null)));
      expect(tester.hasRunningAnimations, isFalse);
      expect(mounts, 1);
    });
  });

  group('select-all under a load', () {
    final changes = <Set<Object>>[];
    setUp(changes.clear);

    Widget table({bool loading = false, Widget? failure}) => CloudyDataTable(
      columns: _columns,
      rows: _rows(),
      onSortChanged: (_) {},
      onSelectionChanged: changes.add,
      loading: loading,
      failure: failure,
      failureLabel: failure == null ? null : _failureText,
    );

    final box = find.byKey(const ValueKey('cloudyCheckboxBox')).first;

    FocusNode focusBox(WidgetTester tester) {
      final node = Focus.of(tester.element(box))..requestFocus();
      return node;
    }

    for (final (name, load) in [
      ('loading', table(loading: true)),
      ('a failure', table(failure: const Text(_failureText))),
    ]) {
      testWidgets('focus never leaves across $name and back', (tester) async {
        await tester.pumpWidget(_app(table()));
        final node = focusBox(tester);
        await tester.pump();
        expect(primaryFocus, node);
        await tester.pumpWidget(_app(load));
        await tester.pump();
        expect(primaryFocus, node);
        await tester.pumpWidget(_app(table()));
        await tester.pump();
        expect(primaryFocus, node);
      });
    }

    testWidgets('a Space does nothing and a Tab walks on, and back', (
      tester,
    ) async {
      await tester.pumpWidget(_app(table(loading: true)));
      final node = focusBox(tester);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(changes, isEmpty);
      expect(primaryFocus, node);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(Focus.of(tester.element(find.text('SERVICE'))).hasFocus, isTrue);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect(primaryFocus, node);
    });

    testWidgets('holding focus, its node reads focused and offers no action', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_app(table()));
      focusBox(tester);
      await tester.pump();
      await tester.pumpWidget(_app(table(loading: true)));
      await tester.pump();
      expect(tester.takeException(), isNull);
      final data = tester
          .getSemantics(find.bySemanticsLabel('Select all rows on this page'))
          .getSemanticsData();
      expect(data.flagsCollection.isFocused, Tristate.isTrue);
      expect(data.flagsCollection.isEnabled, Tristate.isFalse);
      expect(data.hasAction(SemanticsAction.tap), isFalse);
      expect(data.hasAction(SemanticsAction.focus), isFalse);
      handle.dispose();
    });

    testWidgets('unfocused, its node still reads as a keyboard stop', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_app(table(loading: true)));
      await tester.pump();
      final data = tester
          .getSemantics(find.bySemanticsLabel('Select all rows on this page'))
          .getSemanticsData();
      expect(data.flagsCollection.isFocused, Tristate.isFalse);
      handle.dispose();
    });

    testWidgets('a press on it reaches nothing', (tester) async {
      await tester.pumpWidget(
        _app(table(loading: true), platform: TargetPlatform.android),
      );
      final tick = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method.startsWith('HapticFeedback')) tick.add(call);
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await tester.tap(box, warnIfMissed: false);
      await tester.pump();
      expect(changes, isEmpty);
      expect(tick, isEmpty);
    });
  });

  testWidgets('rowsIn going from null to a value plays', (tester) async {
    Widget t(Object? rowsIn) =>
        CloudyDataTable(columns: _columns, rows: _rows(), rowsIn: rowsIn);
    await tester.pumpWidget(_app(t(null)));
    await tester.pumpWidget(_app(t('a')));
    expect(_opacity(tester, find.text('name-0')), 0);
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
    expect(_opacity(tester, find.text('name-0')), 1);
  });
}

class _Counted extends StatefulWidget {
  /// Constructs the counted cell.
  // ignore: unnecessary_type_name_in_constructor
  const _Counted({required this.onMount});

  final VoidCallback onMount;

  @override
  State<_Counted> createState() => _CountedState();
}

class _CountedState extends State<_Counted> {
  @override
  void initState() {
    super.initState();
    widget.onMount();
  }

  @override
  Widget build(BuildContext context) => const Text('cell');
}
