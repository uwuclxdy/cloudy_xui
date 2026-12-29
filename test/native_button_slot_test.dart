// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The iOS 26+ native button in a slot narrower than its title: Dart sends
// UIKit the whole title, lays the view out inside the slot whatever size
// native measured or reports, and keeps the reader's node, with the whole
// label, on that box. The phone case: `Switch to <a 20-char name>` beside
// `Save` on a 320 dp screen at a 2x text size, where native's probe measures
// Apple's fonts doubled.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

const String _control = 'cloudy_xui/control';
const String _long = 'Switch to abcdefghijklmnopqrst';

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

/// [metrics] with every font and height doubled, as a 2x text size.
Object? _doubled(Object? metrics) => switch (metrics) {
  final Map<String, Object?> map => {
    for (final MapEntry(:key, :value) in map.entries)
      key: switch ((key, value)) {
        ('font' || 'height', final double v) => v * 2,
        _ => _doubled(value),
      },
  },
  _ => metrics,
};

void _window(WidgetTester tester) {
  tester.view
    ..physicalSize = const Size(320, 640)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  builder: (context, page) => MediaQuery(
    data: MediaQuery.of(context)
        .copyWith(textScaler: const TextScaler.linear(2)),
    child: page!,
  ),
  home: Align(alignment: Alignment.topLeft, child: child),
);

/// The control the semantics node labelled [label] sits on.
SemanticsNode _node(WidgetTester tester, String label) =>
    tester.getSemantics(find.bySemanticsLabel(label));

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets(
    "320 dp at 2x: the switch button's view stays in its slot beside Save, "
    'no overflow, UIKit gets the whole title',
    (tester) async {
      _window(tester);
      final handle = tester.ensureSemantics();
      final native = GlassNative(tester)
        ..buttonMetrics = _doubled(GlassNative.measuredButtonMetrics)
        ..install();
      await tester.pumpWidget(
        _app(
          Row(
            children: [
              Flexible(
                child: CloudyButton(
                  key: const ValueKey('long'),
                  label: _long,
                  size: CloudyButtonSize.sm,
                  onPressed: () {},
                ),
              ),
              CloudyButton(
                key: const ValueKey('save'),
                label: 'Save',
                variant: CloudyButtonVariant.secondary,
                onPressed: () {},
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(UiKitView), findsNWidgets(2));
      final save = tester.getSize(find.byKey(const ValueKey('save')));
      final long = tester.getSize(find.byKey(const ValueKey('long')));
      expect(long.width, 320 - save.width, reason: 'the slot Save leaves');
      // Doubled small title height (25.333 x 2), as native measured it.
      expect(long.height, closeTo(50.666, 1e-9));
      final titles = [
        for (final params in native.barCreated[_control]!) params['title'],
      ];
      expect(titles, unorderedEquals([_long, 'Save']));
      final node = _node(tester, _long);
      expect(node.rect.size, long);
      handle.dispose();
    },
    variant: _iOS,
  );

  testWidgets('a size report wider than the slot keeps the view in the slot; a '
      'narrower one lays out at its own width', (tester) async {
    _window(tester);
    final handle = tester.ensureSemantics();
    final native = GlassNative(tester)..install();
    await tester.pumpWidget(
      _app(
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 200),
          child: CloudyButton(
            key: const ValueKey('long'),
            label: _long,
            onPressed: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await native.barEvent(_control, 'size', {'width': 900.0, 'height': 32.0});
    await tester.pump();
    expect(tester.takeException(), isNull);
    final box = find.byKey(const ValueKey('long'));
    expect(tester.getSize(box), const Size(200, 32));
    expect(_node(tester, _long).rect.size, const Size(200, 32));
    await native.barEvent(_control, 'size', {'width': 150.0, 'height': 32.0});
    await tester.pump();
    expect(tester.getSize(box), const Size(150, 32));
    expect(native.barCreated[_control]!.single['title'], _long);
    handle.dispose();
  }, variant: _iOS);
}
