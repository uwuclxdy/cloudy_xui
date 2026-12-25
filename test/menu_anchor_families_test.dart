// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// A menu anchor around one control: tabs, a tab bar and a segmented control are
// one control each, however many targets they hold. Each target keeps its own
// node, the open state stays visual only on them, and a second control beside
// them is refused.
import 'dart:ui' show Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/bar_item.dart' show cloudyBarGlyphs;
import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/bar_samples.dart' show tabItems;
import 'helpers/glass_native.dart';
import 'helpers/menu_anchor.dart';

const _both = TargetPlatformVariant({
  TargetPlatform.iOS,
  TargetPlatform.android,
});

const _labels = ['Day', 'Week', 'Month'];

Widget _tabs() => CloudyTabs(
  tabs: [for (final label in _labels) CloudyTab(label)],
  selectedIndex: 1,
  onSelected: (_) {},
);

Widget _bar() =>
    CloudyTabBar(items: tabItems, selectedIndex: 0, onSelected: (_) {});

Widget _go() => CloudyButton(label: 'Go', onPressed: () {});

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Scaffold(
    body: Center(child: SizedBox(width: 480, child: child)),
  ),
);

/// The tab nodes a screen reader visits, in its order.
List<SemanticsNode> _tabNodes(WidgetTester tester) => tester.semantics
    .simulatedAccessibilityTraversal()
    .where((n) => _labels.contains(n.label))
    .toList();

/// The labels of the nodes that read whether they are expanded, any node in the
/// tree.
List<String> _expandable(WidgetTester tester) {
  final found = <String>[];
  bool walk(SemanticsNode node) {
    final data = node.getSemanticsData();
    if (data.flagsCollection.isExpanded != Tristate.none) found.add(data.label);
    node.visitChildren(walk);
    return true;
  }

  walk(
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  return found;
}

/// Installs the native fake and renders the bar's glyphs, which the iOS 26+ bar
/// waits for before it goes to native.
Future<GlassNative> _ready(WidgetTester tester) async {
  final native = GlassNative(tester)..install();
  await tester.runAsync(
    () => cloudyBarGlyphs(tabItems.map((item) => item.icon)),
  );
  return native;
}

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  Widget anchored(Widget anchor, {required bool open}) => _app(
    CloudyMenu(
      open: open,
      onOpenChanged: (_) {},
      anchor: anchor,
      items: [CloudyMenuItem(label: 'Rename', onPressed: () {})],
    ),
  );

  testWidgets(
    'tabs open a menu without a refusal, each tab its own selectable node in '
    'order, the open state on none',
    (tester) async {
      final semantics = tester.ensureSemantics();
      GlassNative(tester).install();
      // Mounted closed first: a menu mounted open over a drawn anchor on iOS
      // with glass leaves the semantics tree at the test's placeholder.
      await tester.pumpWidget(anchored(_tabs(), open: false));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final tabs = _tabNodes(tester);
      expect(tabs.map((n) => n.label), _labels);
      for (final (i, node) in tabs.indexed) {
        expect(
          node,
          isSemantics(
            label: _labels[i],
            isSelected: i == 1,
            hasSelectedState: true,
            hasTapAction: true,
          ),
        );
      }
      await tester.pumpWidget(anchored(_tabs(), open: true));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_expandable(tester), isEmpty);
      semantics.dispose();
    },
    variant: _both,
  );

  testWidgets(
    'a whole tab bar opens a menu without a refusal, the open state on no node',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final native = await _ready(tester);
      await tester.pumpWidget(anchored(_bar(), open: false));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(anchored(_bar(), open: true));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_expandable(tester), isEmpty);
      if (debugDefaultTargetPlatformOverride == TargetPlatform.iOS) {
        // Apple's bar: no Flutter node per item, the bar itself on native.
        expect(native.barCreated['cloudy_xui/tabbar'], hasLength(1));
      } else {
        final labels = [
          for (final item in tabItems)
            if (item.badge == null)
              item.label
            else
              '${item.label} ${item.badge}',
        ];
        final items = tester.semantics.simulatedAccessibilityTraversal().where(
          (n) => labels.contains(n.label),
        );
        expect(
          {
            for (final node in items)
              node.label: node.getSemanticsData().flagsCollection.isSelected,
          },
          {
            for (final (i, label) in labels.indexed)
              label: i == 0 ? Tristate.isTrue : Tristate.isFalse,
          },
        );
      }
      semantics.dispose();
    },
    variant: _both,
  );

  final leaving = <String, Widget Function()>{
    'a tab bar': _bar,
    'tabs': _tabs,
    'a segmented control': () => CloudySegmented(
      segments: const ['Day', 'Week'],
      selectedIndex: 0,
      onSelected: (_) {},
    ),
  };
  for (final MapEntry(key: name, value: build) in leaving.entries) {
    testWidgets(
      '$name swapped for a button: no refusal, the open state on the button',
      (tester) async {
        final semantics = tester.ensureSemantics();
        await _ready(tester);
        await tester.pumpWidget(_app(menuAround(build())));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(_expandable(tester), isEmpty);
        await tester.pumpWidget(_app(menuAround(_go())));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(_expandable(tester), ['Go']);
        semantics.dispose();
      },
      variant: _both,
    );
  }

  testWidgets(
    "Apple's button swapped for a drawn checkbox: the open state on the merged "
    'node',
    (tester) async {
      final semantics = tester.ensureSemantics();
      GlassNative(tester).install();
      await tester.pumpWidget(_app(menuAround(_go())));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(
        _app(menuAround(Checkbox(value: false, onChanged: (_) {}))),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        tester.getSemantics(find.byType(Checkbox)),
        isSemantics(hasExpandedState: true, hasTapAction: true),
      );
      semantics.dispose();
    },
    variant: const TargetPlatformVariant({TargetPlatform.iOS}),
  );

  testWidgets('a bar beside a button is refused each time it comes back', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _ready(tester);
    Widget column({required bool bar}) => _app(
      menuAround(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [if (bar) _bar(), _go()],
        ),
      ),
    );
    for (final bar in [true, false, true]) {
      await tester.pumpWidget(column(bar: bar));
      await tester.pumpAndSettle();
      expect(tester.takeException(), bar ? refusesAnchor : isNull);
    }
    semantics.dispose();
  }, variant: _both);
}
