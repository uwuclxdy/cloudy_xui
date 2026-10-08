// CloudyCallout pins: the 6 percent semantic tint over surface1, the lit edge,
// r2 + the 12/16 padding, the title/body treatments, and the 16px semantic
// icon. Expected values are computed from the const palette, never re-read off
// the widget.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: child),
);

Widget _appNarrow(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: SizedBox(width: 200, child: child)),
);

void main() {
  testWidgets('each variant tints surface1 with its 6 percent colour', (
    tester,
  ) async {
    final variants = <(CloudyCalloutVariant, Color)>[
      (CloudyCalloutVariant.info, cloudyMocha.accent),
      (CloudyCalloutVariant.success, cloudyMocha.success),
      (CloudyCalloutVariant.warning, cloudyMocha.warning),
      (CloudyCalloutVariant.danger, cloudyMocha.danger),
    ];
    for (final (variant, status) in variants) {
      await tester.pumpWidget(
        _app(
          CloudyCallout(
            title: 'Heads up',
            body: 'Your free trial ends in 3 days.',
            variant: variant,
          ),
        ),
      );
      final container = tester.widget<Container>(
        find.byKey(const ValueKey('cloudyCalloutBody')),
      );
      final deco = container.decoration! as BoxDecoration;
      expect(
        deco.color,
        Color.alphaBlend(status.withValues(alpha: 0.06), cloudyMocha.surface1),
        reason: variant.name,
      );
      expect(deco.borderRadius, CloudyRadii.allR2);
      expect(
        container.padding,
        const EdgeInsets.symmetric(horizontal: CloudySpace.s4, vertical: 12),
      );
    }
  });

  testWidgets('the callout carries the lit edge', (tester) async {
    await tester.pumpWidget(
      _app(const CloudyCallout(title: 'Heads up', body: 'Body')),
    );
    final container = tester.widget<Container>(
      find.byKey(const ValueKey('cloudyCalloutBody')),
    );
    final deco = container.decoration! as BoxDecoration;
    expect(deco.border, cloudyMocha.litEdge);
  });

  testWidgets('the title is 14px 500 text and the body 12px text2', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const CloudyCallout(title: 'Heads up', body: 'Trial ends soon.')),
    );
    final title = tester.widget<Text>(find.text('Heads up'));
    expect(title.style!.fontSize, CloudyType.base.fontSize);
    expect(title.style!.fontWeight, CloudyType.w500);
    expect(title.style!.color, cloudyMocha.text);
    final body = tester.widget<Text>(
      find.byKey(const ValueKey('cloudyCalloutBodyText')),
    );
    expect(body.style!.fontSize, CloudyType.sm.fontSize);
    expect(body.style!.color, cloudyMocha.text2);
  });

  testWidgets('each variant draws its status glyph, 16px, in its colour', (
    tester,
  ) async {
    for (final (variant, glyph, status) in [
      (CloudyCalloutVariant.info, CloudyIcons.info, cloudyMocha.accent),
      (CloudyCalloutVariant.success, CloudyIcons.success, cloudyMocha.success),
      (CloudyCalloutVariant.warning, CloudyIcons.warning, cloudyMocha.warning),
      (CloudyCalloutVariant.danger, CloudyIcons.error, cloudyMocha.danger),
    ]) {
      await tester.pumpWidget(
        _app(CloudyCallout(title: 'Heads up', body: 'Body', variant: variant)),
      );
      expect(
        tester.widget<CloudyIcon>(find.byType(CloudyIcon)).icon,
        glyph,
        reason: variant.name,
      );
      expect(tester.getSize(find.byType(CloudyIcon)), const Size(16, 16));
      final theme = tester.widget<IconTheme>(
        find.descendant(
          of: find.byType(CloudyCallout),
          matching: find.byType(IconTheme),
        ),
      );
      expect(theme.data.color, status, reason: variant.name);
    }
  });

  testWidgets('a long unbroken token wraps inside the box', (tester) async {
    const hash =
        '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
    await tester.pumpWidget(
      _appNarrow(const CloudyCallout(title: 'Heads up', body: hash)),
    );
    final size = tester.getSize(
      find.byKey(const ValueKey('cloudyCalloutBodyText')),
    );
    expect(size.height, greaterThan(30));
  });
}
