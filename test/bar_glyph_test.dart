// The native glyph images every iOS 26+ control takes (the bars, the
// button): a render that fails is reported once, through one path, and the
// control shows without it.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/bar_item.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

const _control = 'cloudy_xui/control';

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(() async {
    debugCloudyGlyphRenderer = null;
    debugCloudyGlyphsReset();
    await CloudyGlassSupport.debugReset();
  });

  testWidgets(
    'a failing glyph render reports once; the button shows its name instead',
    (tester) async {
      final native = GlassNative(tester)..install();
      var renders = 0;
      debugCloudyGlyphRenderer = (icon) async {
        renders++;
        throw StateError('no canvas');
      };
      final errors = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = previous);
      Widget button(String key) => MaterialApp(
        theme: buildCloudyTheme(),
        home: Center(
          child: CloudyButton(
            key: ValueKey(key),
            icon: CloudyIcons.copy,
            semanticLabel: 'Copy',
            onPressed: () {},
          ),
        ),
      );
      await tester.pumpWidget(button('first'));
      await tester.pumpAndSettle();
      // A second button with the same glyph, mounted afresh.
      await tester.pumpWidget(button('second'));
      await tester.pumpAndSettle();
      FlutterError.onError = previous;
      expect(renders, 1);
      expect(errors, hasLength(1));
      expect(errors.single.library, 'cloudy_xui');
      expect(
        errors.single.context.toString(),
        'while rendering the copy glyph for a native control; the control '
        'shows without it',
      );
      expect(native.bar(_control), containsPair('title', 'Copy'));
      expect(native.bar(_control), containsPair('icon', null));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}
