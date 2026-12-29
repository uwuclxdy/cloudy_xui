// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A native control's own Flutter node must stay the element VoiceOver gets
// under a merging ancestor (`CloudyField`, an app's `MergeSemantics`): a
// merged node that also carries the platform view's id is built by the iOS
// engine as the platform view's container, which hands VoiceOver the hidden
// UIKit control instead of the merged label and actions. The native
// progress bar's own node is pinned beside it: UIKit's 24pt touch target around
// the 4pt bar, the percent alone when unlabelled, and no announcement on
// appearing, as neither the drawn bar nor Apple's makes one.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

const Map<String, Object?> _measured = {
  'available': true,
  'reduceTransparency': false,
  'controls': {
    'switch': {'width': 63.0, 'height': 28.0},
    'slider': {'width': null, 'height': 34.0},
    'spinner': {'width': 20.0, 'height': 20.0},
    'progress': {'width': null, 'height': 4.0},
  },
};

const List<CloudySelectOption<String>> _environments = [
  CloudySelectOption(value: 'production', label: 'Production'),
  CloudySelectOption(value: 'staging', label: 'Staging'),
];

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Scaffold(
    body: Center(child: SizedBox(width: 320, child: child)),
  ),
);

/// Every node the tree sends to the engine (none merged into a parent).
List<SemanticsNode> _sent(WidgetTester tester) {
  final nodes = <SemanticsNode>[];
  bool visit(SemanticsNode node) {
    if (!node.isMergedIntoParent) nodes.add(node);
    node.visitChildren(visit);
    return true;
  }

  var root = tester.getSemantics(find.byType(Scaffold));
  while (root.parent != null) {
    root = root.parent!;
  }
  visit(root);
  return nodes;
}

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  final kinds = <String, (Widget, SemanticsAction)>{
    'select': (
      CloudySelect<String>(
        value: 'production',
        options: _environments,
        semanticLabel: 'Environment',
        onChanged: (_) {},
      ),
      SemanticsAction.tap,
    ),
    'slider': (
      CloudySlider(value: 30, onChanged: (_) {}),
      SemanticsAction.increase,
    ),
    'button': (
      CloudyButton(label: 'Save', onPressed: () {}),
      SemanticsAction.tap,
    ),
    'switch': (
      CloudyToggle(value: true, onChanged: (_) {}, semanticLabel: 'Wi-Fi'),
      SemanticsAction.tap,
    ),
  };

  for (final MapEntry(key: name, value: (control, action)) in kinds.entries) {
    testWidgets(
      "a native $name inside a CloudyField: the platform view's id never "
      "rides the node that carries the control's label and action",
      (tester) async {
        final semantics = tester.ensureSemantics();
        GlassNative(tester)
          ..support = Map.of(_measured)
          ..install();
        await tester.pumpWidget(
          _app(
            CloudyField(
              label: 'Deploy target',
              hint: 'Where it goes',
              child: control,
            ),
          ),
        );
        await tester.pumpAndSettle();
        final sent = _sent(tester);
        final acting = [
          for (final node in sent)
            if (node.getSemanticsData().hasAction(action)) node,
        ];
        expect(acting, isNotEmpty, reason: 'some node carries the action');
        for (final node in acting) {
          expect(
            node.getSemanticsData().platformViewId,
            isNull,
            reason: 'the acting node is not built as the platform view',
          );
        }
        for (final node in sent) {
          final data = node.getSemanticsData();
          if (data.platformViewId == null) continue;
          expect(data.label, isEmpty, reason: 'platform view node unlabelled');
          expect(data.actions, 0, reason: 'platform view node takes no action');
        }
        semantics.dispose();
      },
      variant: _iOS,
    );
  }

  testWidgets("the native bar's node: UIKit's 24pt target around the bar, no "
      'announcement on appearing', (tester) async {
    final semantics = tester.ensureSemantics();
    GlassNative(tester)
      ..support = Map.of(_measured)
      ..install();
    await tester.pumpWidget(
      _app(const CloudyProgress(value: 0.4, semanticLabel: 'Uploading')),
    );
    await tester.pumpAndSettle();
    final nodes = find.semantics.byLabel('Uploading').evaluate().toList();
    expect(nodes, hasLength(1));
    final node = nodes.single;
    expect(node, isSemantics(value: '40%', isLiveRegion: false));
    expect(node.rect.height, 24);
    expect(node.rect.width, 320);
    semantics.dispose();
  }, variant: _iOS);

  testWidgets('an unlabelled native bar reads the percent alone', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    GlassNative(tester)
      ..support = Map.of(_measured)
      ..install();
    await tester.pumpWidget(_app(const CloudyProgress(value: 0.4)));
    await tester.pumpAndSettle();
    final nodes = find.semantics
        .byPredicate((n) => n.getSemanticsData().value == '40%')
        .evaluate()
        .toList();
    expect(nodes, hasLength(1));
    expect(nodes.single, isSemantics(label: '', isLiveRegion: false));
    semantics.dispose();
  }, variant: _iOS);
}
