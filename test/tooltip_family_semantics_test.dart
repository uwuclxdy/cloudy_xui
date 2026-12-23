// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A tooltip or a menu anchor around one control: tabs are one control, each
// tab keeping its own node, and the message and the open state stay visual
// only on them, as on the drawn segments; a merged node carries the message
// as its tooltip in the ambient text direction.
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

Widget _app(Widget child, {TextDirection direction = TextDirection.ltr}) =>
    MaterialApp(
      theme: buildCloudyTheme(),
      home: Directionality(
        textDirection: direction,
        child: Scaffold(
          body: Center(
            child: SizedBox(
              width: 480,
              child: CloudyTooltip(message: 'More', child: child),
            ),
          ),
        ),
      ),
    );

/// The tab nodes a screen reader visits, in its order.
List<SemanticsNode> _tabNodes(WidgetTester tester) => tester.semantics
    .simulatedAccessibilityTraversal()
    .where((n) => _labels.contains(n.label))
    .toList();

/// Whether any node in the tree, tab or not, reads expanded.
bool _anyExpanded(WidgetTester tester) {
  var found = false;
  void walk(SemanticsNode node) {
    if (node.getSemanticsData().flagsCollection.isExpanded == Tristate.isTrue) {
      found = true;
    }
    node.visitChildren((child) {
      walk(child);
      return true;
    });
  }

  walk(
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  return found;
}

/// Every node in the tree whose tooltip or hint carries the message.
List<SemanticsData> _messageNodes(WidgetTester tester) {
  final found = <SemanticsData>[];
  void walk(SemanticsNode node) {
    final data = node.getSemanticsData();
    if (data.tooltip.contains('More') || data.hint.contains('More')) {
      found.add(data);
    }
    node.visitChildren((child) {
      walk(child);
      return true;
    });
  }

  walk(
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  return found;
}

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets(
    'a tooltip around tabs leaves each tab its own selectable node, in order, '
    'its message visual only',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(_app(_tabs()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final tabs = _tabNodes(tester);
      expect(tabs.map((n) => n.label), _labels);
      for (final (i, node) in tabs.indexed) {
        expect(
          node,
          isSemantics(
            label: _labels[i],
            hint: '',
            tooltip: '',
            isSelected: i == 1,
            hasSelectedState: true,
            hasTapAction: true,
          ),
        );
      }
      semantics.dispose();
    },
    variant: _both,
  );

  testWidgets(
    'a menu anchored on tabs opens without a refusal, its open state visual '
    'only',
    (tester) async {
      final semantics = tester.ensureSemantics();
      GlassNative(tester).install();
      Widget app({required bool open}) => MaterialApp(
        theme: buildCloudyTheme(),
        home: Scaffold(
          body: Center(
            child: CloudyMenu(
              open: open,
              onOpenChanged: (_) {},
              anchor: _tabs(),
              items: [CloudyMenuItem(label: 'Rename', onPressed: () {})],
            ),
          ),
        ),
      );
      // Mounted closed first: a menu mounted open over a drawn anchor on iOS
      // with glass leaves the semantics tree at the test's placeholder.
      await tester.pumpWidget(app(open: false));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(app(open: true));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        {
          for (final node in _tabNodes(tester))
            node.label: node.getSemanticsData().flagsCollection.isExpanded,
        },
        {for (final label in _labels) label: Tristate.none},
      );
      expect(_anyExpanded(tester), isFalse);
      semantics.dispose();
    },
    variant: _both,
  );

  testWidgets(
    'a menu anchored on a whole tab bar opens without a refusal, its open '
    'state on no node',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final native = GlassNative(tester)..install();
      await tester.runAsync(
        () => cloudyBarGlyphs(tabItems.map((item) => item.icon)),
      );
      Widget app({required bool open}) => MaterialApp(
        theme: buildCloudyTheme(),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 480,
              child: CloudyMenu(
                open: open,
                onOpenChanged: (_) {},
                anchor: CloudyTabBar(
                  items: tabItems,
                  selectedIndex: 0,
                  onSelected: (_) {},
                ),
                items: [CloudyMenuItem(label: 'Rename', onPressed: () {})],
              ),
            ),
          ),
        ),
      );
      await tester.pumpWidget(app(open: false));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(app(open: true));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_anyExpanded(tester), isFalse);
      if (debugDefaultTargetPlatformOverride == TargetPlatform.iOS) {
        // Apple's bar: no Flutter node per item, the bar itself on native.
        expect(native.barCreated['cloudy_xui/tabbar'], isNotEmpty);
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
              node.label: (
                node.getSemanticsData().flagsCollection.isSelected,
                node.getSemanticsData().flagsCollection.isExpanded,
              ),
          },
          {
            for (final (i, label) in labels.indexed)
              label: (
                i == 0 ? Tristate.isTrue : Tristate.isFalse,
                Tristate.none,
              ),
          },
        );
      }
      semantics.dispose();
    },
    variant: _both,
  );

  group('a tooltip around a whole tab bar', () {
    /// Installs the native fake and renders the bar's glyphs, which the iOS
    /// 26+ bar waits for before it goes to native.
    Future<void> ready(WidgetTester tester) async {
      GlassNative(tester).install();
      await tester.runAsync(
        () => cloudyBarGlyphs(tabItems.map((item) => item.icon)),
      );
    }

    Widget bar() =>
        CloudyTabBar(items: tabItems, selectedIndex: 0, onSelected: (_) {});

    for (final direction in TextDirection.values) {
      testWidgets('counts the bar as one control, its message on no node, in '
          '${direction.name}', (tester) async {
        final semantics = tester.ensureSemantics();
        await ready(tester);
        await tester.pumpWidget(_app(bar(), direction: direction));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(_messageNodes(tester), isEmpty);
        semantics.dispose();
      }, variant: _both);
    }

    testWidgets('beside a button is refused', (tester) async {
      final semantics = tester.ensureSemantics();
      await ready(tester);
      await tester.pumpWidget(
        _app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              bar(),
              CloudyButton(label: 'Go', onPressed: () {}),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.takeException(),
        isA<FlutterError>().having(
          (e) => e.message,
          'message',
          startsWith('CloudyTooltip wraps exactly one trigger.\n'),
        ),
      );
      semantics.dispose();
    }, variant: _both);
  });

  testWidgets("a tooltip around a whole tab bar on iOS 26+ holds Apple's bar", (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final native = GlassNative(tester)..install();
    await tester.runAsync(
      () => cloudyBarGlyphs(tabItems.map((item) => item.icon)),
    );
    await tester.pumpWidget(
      _app(CloudyTabBar(items: tabItems, selectedIndex: 0, onSelected: (_) {})),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(native.barCreated['cloudy_xui/tabbar'], hasLength(1));
    expect(_messageNodes(tester), isEmpty);
    semantics.dispose();
  }, variant: const TargetPlatformVariant({TargetPlatform.iOS}));

  testWidgets(
    "Apple's button swapped for a drawn checkbox: the message on the merged "
    'node',
    (tester) async {
      final semantics = tester.ensureSemantics();
      GlassNative(tester).install();
      await tester.pumpWidget(
        _app(CloudyButton(label: 'Go', onPressed: () {})),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(_app(Checkbox(value: false, onChanged: (_) {})));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final data = tester
          .getSemantics(find.byType(Checkbox))
          .getSemanticsData();
      expect(data.tooltip, 'More');
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      semantics.dispose();
    },
    variant: const TargetPlatformVariant({TargetPlatform.iOS}),
  );

  group('a control leaving a tooltip', () {
    Future<void> ready(WidgetTester tester) async {
      GlassNative(tester).install();
      await tester.runAsync(
        () => cloudyBarGlyphs(tabItems.map((item) => item.icon)),
      );
    }

    Widget go() => CloudyButton(label: 'Go', onPressed: () {});

    final leaving = <String, Widget Function()>{
      'a tab bar': () =>
          CloudyTabBar(items: tabItems, selectedIndex: 0, onSelected: (_) {}),
      'tabs': _tabs,
      'a segmented control': () => CloudySegmented(
        segments: const ['Day', 'Week'],
        selectedIndex: 0,
        onSelected: (_) {},
      ),
    };

    for (final MapEntry(key: name, value: build) in leaving.entries) {
      testWidgets(
        '$name swapped for a button: no refusal, the message on the button',
        (tester) async {
          final semantics = tester.ensureSemantics();
          await ready(tester);
          await tester.pumpWidget(_app(build()));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: name);
          await tester.pumpWidget(_app(go()));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: name);
          expect(_messageNodes(tester).map((d) => d.label), [
            'Go',
          ], reason: name);
          semantics.dispose();
        },
        variant: _both,
      );
    }

    testWidgets('a bar re-added beside a button is refused again', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await ready(tester);
      Widget column({required bool bar}) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (bar)
            CloudyTabBar(items: tabItems, selectedIndex: 0, onSelected: (_) {}),
          go(),
        ],
      );
      final refusal = isA<FlutterError>().having(
        (e) => e.message,
        'message',
        startsWith('CloudyTooltip wraps exactly one trigger.\n'),
      );
      await tester.pumpWidget(_app(column(bar: false)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(_app(column(bar: true)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), refusal);
      await tester.pumpWidget(_app(column(bar: false)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_messageNodes(tester).map((d) => d.label), ['Go']);
      await tester.pumpWidget(_app(column(bar: true)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), refusal);
      semantics.dispose();
    }, variant: _both);
  });

  for (final direction in TextDirection.values) {
    testWidgets('a tooltip around an unlabelled checkbox reads the message in '
        '${direction.name}', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(Checkbox(value: false, onChanged: (_) {}), direction: direction),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final data = tester
          .getSemantics(find.byType(Checkbox))
          .getSemanticsData();
      expect(data.tooltip, 'More');
      expect(data.textDirection, direction);
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      semantics.dispose();
    }, variant: _both);
  }

  testWidgets('a tooltip follows a text direction flipped under it', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    Widget checkbox() => Checkbox(value: false, onChanged: (_) {});
    await tester.pumpWidget(_app(checkbox()));
    await tester.pumpAndSettle();
    SemanticsData data() =>
        tester.getSemantics(find.byType(Checkbox)).getSemanticsData();
    expect(data().textDirection, TextDirection.ltr);
    await tester.pumpWidget(_app(checkbox(), direction: TextDirection.rtl));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(data().tooltip, 'More');
    expect(data().textDirection, TextDirection.rtl);
    semantics.dispose();
  }, variant: _both);
}
