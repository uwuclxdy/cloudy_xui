// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyFilterBar's picker beyond filter_picker_test.dart's pins: the open
// picker's accessible name, the onAdd assert, and an untick reporting the
// chip's own filter.
import 'dart:ui' show SemanticsRole;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
  home: Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: 760, child: child),
    ),
  ),
);

Finder _picker(String label) =>
    find.byWidgetPredicate((w) => w is CloudyButton && w.label == label);

void main() {
  test('a picker needs onAdd', () {
    expect(
      () => CloudyFilterBar(
        filters: const [],
        options: const [CloudyFilter(id: 'live', label: 'live')],
        onRemove: (_) {},
      ),
      throwsAssertionError,
    );
  });

  testWidgets('the open picker is a menu named by pickerLabel', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        CloudyFilterBar(
          filters: const [],
          options: const [CloudyFilter(id: 'live', label: 'live')],
          onAdd: (_) {},
          onRemove: (_) {},
          pickerLabel: 'Status',
        ),
      ),
    );
    await tester.tap(_picker('Status'));
    await tester.pumpAndSettle();
    final menus = tester.semantics
        .simulatedAccessibilityTraversal()
        .map((n) => n.getSemanticsData())
        .where((d) => d.role == SemanticsRole.menu)
        .map((d) => d.label);
    expect(menus, ['Status']);
    handle.dispose();
  });

  testWidgets('options going away while the picker is open close it for '
      'when they return', (tester) async {
    const options = [CloudyFilter(id: 'live', label: 'live')];
    Widget bar(List<CloudyFilter>? options) => _app(
      CloudyFilterBar(
        filters: const [],
        options: options,
        onAdd: (_) {},
        onRemove: (_) {},
      ),
    );
    const panel = ValueKey('cloudyMenuPanel');
    await tester.pumpWidget(bar(options));
    await tester.tap(_picker('Filters'));
    await tester.pumpAndSettle();
    expect(find.byKey(panel), findsOneWidget);
    await tester.pumpWidget(bar(null));
    await tester.pumpAndSettle();
    expect(find.byKey(panel), findsNothing);
    await tester.pumpWidget(bar(options));
    await tester.pumpAndSettle();
    expect(find.byKey(panel), findsNothing);
  });

  testWidgets("an untick reports the chip's own filter", (tester) async {
    final removed = <CloudyFilter>[];
    const chip = CloudyFilter(id: 'live', label: 'live (3)');
    await tester.pumpWidget(
      _app(
        CloudyFilterBar(
          filters: const [chip],
          options: const [CloudyFilter(id: 'live', label: 'live')],
          onAdd: (_) {},
          onRemove: removed.add,
        ),
      ),
    );
    await tester.tap(_picker('Filters'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('cloudyMenuRow:live')));
    await tester.pumpAndSettle();
    expect(removed, [chip]);
  });
}
