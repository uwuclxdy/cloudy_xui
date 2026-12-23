// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyAnnot pins: the rule form (the caps label in accent-2, kept on one
// line, a 12px gap, a 2px pill rule in accent-2 to the row's end, centred on
// the label) and the mark form (a 2px accent-2 bar the row's full height, in
// the gutter 14px before the row, which lays out exactly where an unmarked row
// does, on the inline-start side in either direction).
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/label.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(
  Widget child, {
  Brightness brightness = Brightness.dark,
  TextDirection direction = TextDirection.ltr,
}) => MaterialApp(
  theme: buildCloudyTheme(brightness: brightness),
  home: Directionality(
    textDirection: direction,
    child: Center(child: SizedBox(width: 240, child: child)),
  ),
);

const _row = '14:02:11 build 4812 rolled out';

Widget _rows() => const Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Text('14:02:09 build 4812 started', key: ValueKey('plain')),
    CloudyAnnot(
      variant: CloudyAnnotVariant.mark,
      child: Text(_row, key: ValueKey('marked')),
    ),
  ],
);

void main() {
  for (final (brightness, p) in [
    (Brightness.dark, cloudyMocha),
    (Brightness.light, cloudyLatte),
  ]) {
    testWidgets('${brightness.name} rule form inks label and rule accent-2', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(const CloudyAnnot(label: 'rollout'), brightness: brightness),
      );
      final caps = tester.widget<CloudyCaps>(find.byType(CloudyCaps));
      expect(caps.color, p.accent2);
      final rule = tester.widget<Container>(
        find.byKey(const ValueKey('cloudyAnnotRule')),
      );
      expect((rule.decoration! as BoxDecoration).color, p.accent2);
    });

    testWidgets('${brightness.name} mark bar is accent-2', (tester) async {
      await tester.pumpWidget(_app(_rows(), brightness: brightness));
      final bar = tester.widget<ColoredBox>(
        find.byKey(const ValueKey('cloudyAnnotMark')),
      );
      expect(bar.color, p.accent2);
    });
  }

  testWidgets('the label is the tracked caps, kept on one line', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const CloudyAnnot(label: 'rollout')));
    expect(find.text('ROLLOUT'), findsOneWidget);
    final text = tester.widget<Text>(find.text('ROLLOUT'));
    expect(text.maxLines, 1);
    expect(text.softWrap, isFalse);
    expect(text.style!.fontSize, 11);
    expect(text.style!.letterSpacing, closeTo(0.99, 1e-9));
  });

  testWidgets('the rule is a 2px pill 12px after the label to the row end', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const CloudyAnnot(label: 'rollout')));
    final label = tester.getRect(find.text('ROLLOUT'));
    final rule = tester.getRect(find.byKey(const ValueKey('cloudyAnnotRule')));
    final row = tester.getRect(find.byType(CloudyAnnot));
    expect(rule.height, 2);
    expect(rule.left - label.right, 12);
    expect(rule.right, row.right);
    expect(rule.center.dy, closeTo(label.center.dy, 0.5));
    final deco =
        tester
                .widget<Container>(
                  find.byKey(const ValueKey('cloudyAnnotRule')),
                )
                .decoration!
            as BoxDecoration;
    expect(deco.borderRadius, BorderRadius.circular(CloudyRadii.pill));
  });

  testWidgets('the marked row lays out where an unmarked row does', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_rows()));
    final plain = tester.getRect(find.byKey(const ValueKey('plain')));
    final marked = tester.getRect(find.byKey(const ValueKey('marked')));
    expect(marked.left, plain.left);
    expect(
      tester.getSize(find.byType(CloudyAnnot)),
      tester.getSize(find.byKey(const ValueKey('marked'))),
    );
  });

  testWidgets('the bar sits in the gutter, 2px wide, 14px before the row', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_rows()));
    final marked = tester.getRect(find.byKey(const ValueKey('marked')));
    final bar = tester.getRect(find.byKey(const ValueKey('cloudyAnnotMark')));
    expect(bar.width, 2);
    expect(bar.left, marked.left - 14);
    expect(bar.top, marked.top);
    expect(bar.height, marked.height);
  });

  testWidgets('right to left, the bar takes the inline-start gutter', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_rows(), direction: TextDirection.rtl));
    final marked = tester.getRect(find.byKey(const ValueKey('marked')));
    final bar = tester.getRect(find.byKey(const ValueKey('cloudyAnnotMark')));
    expect(bar.left, marked.right + 12);
    expect(bar.width, 2);
  });

  testWidgets('a screen reader hears the authored label', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(const CloudyAnnot(label: 'rollout')));
    expect(find.bySemanticsLabel('rollout'), findsOneWidget);
    handle.dispose();
  });
}
