// CloudyButton takes its icon as data, a CloudyIcons value (cloudy's ruling,
// 2026-10-14): the drawn button draws the glyph, and on iOS 26+ Apple's
// button gets it as an image, as the native bars do.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/bar_item.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

const _control = 'cloudy_xui/control';

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: child),
);

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets('the drawn button draws the CloudyIcons glyph it is given', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        CloudyButton(
          icon: CloudyIcons.chevronLeft,
          semanticLabel: 'Previous page',
          onPressed: () {},
        ),
      ),
    );
    final icon = tester.widget<CloudyIcon>(find.byType(CloudyIcon));
    expect(icon.icon, CloudyIcons.chevronLeft);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets(
    "iOS with Liquid Glass: the icon-only form sends the glyph's image, its "
    "name on the view's own node",
    (tester) async {
      final semantics = tester.ensureSemantics();
      final native = GlassNative(tester)..install();
      await tester.runAsync(() => cloudyBarGlyphs([CloudyIcons.chevronLeft]));
      await tester.pumpWidget(
        _app(
          CloudyButton(
            icon: CloudyIcons.chevronLeft,
            semanticLabel: 'Previous page',
            onPressed: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      final params = native.bar(_control);
      expect(params, containsPair('kind', 'button'));
      expect(params, containsPair('title', null));
      expect(find.semantics.byLabel('Previous page'), findsOne);
      final image = params['icon'];
      expect(image, isA<Uint8List>());
      // A PNG, as UIImage(data:) reads it.
      expect((image! as Uint8List).sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
      semantics.dispose();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}
