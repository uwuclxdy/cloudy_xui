// A tooltip or a menu anchor around one control: tabs are one control, each
// tab keeping its own node, and the message and the open state stay visual
// only on them, as on the drawn segments; a merged node carries the message
// as its tooltip in the ambient text direction.
import 'dart:ui' show Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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
