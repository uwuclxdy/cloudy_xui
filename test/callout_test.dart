// CloudyCallout pins: the 6 percent semantic tint over surface1, the lit edge,
// r2 + the 12/16 padding, the title/body treatments, and the 16px semantic
// icon. Expected values are computed from the const palette, never re-read off
// the widget.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/content_inset.dart';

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
    // Chrome 155's paint of `.callout-<variant>`'s `color-mix(in srgb,
    // var(--<status>) 6%, var(--surface-1))`, dark (a screenshot pixel).
    final variants = <(CloudyCalloutVariant, int)>[
      (CloudyCalloutVariant.info, 0xFF2F3545),
      (CloudyCalloutVariant.success, 0xFF30373F),
      (CloudyCalloutVariant.warning, 0xFF36363D),
      (CloudyCalloutVariant.danger, 0xFF37313F),
    ];
    for (final (variant, web) in variants) {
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
      expect(Color(deco.color!.toARGB32()), Color(web), reason: variant.name);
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

  testWidgets('the lit edge takes no layout: the content sits 12px in', (
    tester,
  ) async {
    // `.callout { padding: 12px var(--space-4) }` under `--lit-1`, an inset
    // box-shadow: a top edge dark, a bottom edge light, neither moving the
    // content.
    for (final brightness in Brightness.values) {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(brightness: brightness),
          home: const Center(
            child: CloudyCallout(title: 'Heads up', body: 'Body'),
          ),
        ),
      );
      final insets = contentInsets(
        tester,
        find.byKey(const ValueKey('cloudyCalloutBody')),
      );
      expect(insets.top, 12, reason: brightness.name);
      expect(insets.bottom, 12, reason: brightness.name);
    }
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
