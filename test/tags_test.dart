// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Pills that come and go: whatever the app changes on the way, what stands in
// the end are the pills there are, and one on its way out can no longer be
// pressed or heard.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final ran = <String>[];

  Future<void> show(WidgetTester tester, List<String> labels) =>
      tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          home: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 220,
              child: CloudyTags(
                margin: const EdgeInsets.only(bottom: 8),
                tags: [
                  for (final label in labels)
                    CloudyTag(
                      label,
                      onRemove: () => ran.add(label),
                      removeLabel: 'Remove $label',
                    ),
                ],
              ),
            ),
          ),
        ),
      );

  Map<String, Rect> places(WidgetTester tester) => {
    for (final pill in tester.widgetList<CloudyTag>(find.byType(CloudyTag)))
      pill.label: tester.getRect(
        find.byWidgetPredicate((w) => w is CloudyTag && w.label == pill.label),
      ),
  };

  testWidgets('whatever comes and goes on the way, the pills there are stand '
      'where they would have stood from the start', (tester) async {
    const steps = [
      ['one', 'two', 'three', 'four', 'five'],
      ['one', 'three', 'four', 'five'],
      ['one', 'two', 'three', 'four', 'five'],
      ['five', 'one'],
      <String>[],
      ['two'],
      ['two', 'one', 'six'],
    ];
    for (final gap in [0, 1, 4]) {
      for (var last = 1; last <= steps.length; last++) {
        final reason = 'after $last steps, $gap frames apart';
        await tester.pumpWidget(const SizedBox());
        await show(tester, steps[last - 1]);
        final alone = places(tester);
        final height = tester.getSize(find.byType(CloudyTags)).height;
        expect(height, last == 5 ? 0 : greaterThan(32), reason: reason);
        await tester.pumpWidget(const SizedBox());
        for (final labels in steps.take(last)) {
          await show(tester, labels);
          for (var i = 0; i < gap; i++) {
            await tester.pump(const Duration(milliseconds: 16));
          }
        }
        await tester.pumpAndSettle();
        expect(places(tester), alone, reason: reason);
        expect(
          tester.getSize(find.byType(CloudyTags)).height,
          height,
          reason: reason,
        );
      }
    }
  });

  testWidgets('a pill on its way out runs nothing and is not heard', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    ran.clear();
    await show(tester, ['errors', 'nights']);
    final at = tester.getCenter(find.text('nights'));
    await tester.tapAt(at);
    expect(ran, ['nights']);
    await show(tester, ['errors']);
    await tester.pump(const Duration(milliseconds: 32));
    expect(find.text('nights'), findsOneWidget, reason: 'it still fades');
    await tester.tapAt(at);
    expect(ran, ['nights']);
    expect(
      [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          node.label,
      ],
      ['Remove errors'],
    );
    await tester.pumpAndSettle();
    expect(find.text('nights'), findsNothing);
    handle.dispose();
  });
}
