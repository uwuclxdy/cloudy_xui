// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyBeads: what a screen reader hears, that a row never overflows for
// them, and that a step done costs a list nothing.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/frame_counts.dart';

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: child),
);

void main() {
  testWidgets('a reader hears how many of how many', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(const CloudyBeads(count: 6, done: 4, semanticLabel: 'Steps')),
    );
    final node = tester.getSemantics(find.byType(CloudyBeads));
    expect((node.label, node.value), ('Steps', '4 / 6'));
    handle.dispose();
  });

  testWidgets('any number of steps takes the room of ten at most, and less '
      'where there is less', (tester) async {
    for (final (count, width) in [
      (0, 0.0),
      (1, 7.0),
      (6, 57.0),
      (10, 97.0),
      (40, 97.0),
    ]) {
      await tester.pumpWidget(
        _app(CloudyBeads(count: count, done: 1, semanticLabel: 's')),
      );
      expect(tester.getSize(find.byType(CloudyBeads)).width, width);
    }
    await tester.pumpWidget(
      _app(
        const SizedBox(
          width: 30,
          child: CloudyBeads(count: 6, done: 4, semanticLabel: 's'),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a step done builds and lays out nothing on its way', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const CloudyBeads(count: 6, done: 3, semanticLabel: 's')),
    );
    await tester.pumpWidget(
      _app(const CloudyBeads(count: 6, done: 4, semanticLabel: 's')),
    );
    expect(await costOf(tester), (builds: 0, layouts: 0));
    expect(tester.hasRunningAnimations, isTrue);
  });
}
