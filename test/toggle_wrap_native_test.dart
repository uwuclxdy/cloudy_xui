// On iOS 26+ a labelled CloudyToggle is Apple's switch beside the package's
// label, and that row wraps a long label the way the web's `.toggle-wrap`
// does (components.css: `display: flex; align-items: center;
// gap: var(--space-3)`): the switch keeps its size and sits centred on the
// wrapped lines, the text 12px past it; a short label still hugs its text.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

/// The probe's reply on an iOS that measured the switch at launch.
const Map<String, Object?> _measured = {
  'available': true,
  'reduceTransparency': false,
  'controls': {
    'switch': {'width': 63.0, 'height': 28.0},
  },
};

// Three lines at 390 wide, so the wrapped block outgrows the 44px floor and a
// switch centred on the floor reads apart from one centred on the lines.
const _long =
    'Deploy every merged branch to the staging cluster before production, '
    'then to every canary region in turn, waiting for each one to report '
    'healthy';

final Finder _switch = find.byType(UiKitView);

void _noop(bool value) {}

/// [child] at the top left of a [width]-wide column, as in a phone's page:
/// loose inside it, so the control may take up to the width, never forced
/// to it.
Widget _column(double width, Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(
      width: width,
      child: Align(alignment: Alignment.topLeft, child: child),
    ),
  ),
);

/// The number of lines [text] lays out on: the distinct tops of its
/// selection boxes.
int _lines(WidgetTester tester, String text) => tester
    .renderObject<RenderParagraph>(find.text(text))
    .getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: text.length),
    )
    .map((box) => box.top)
    .toSet()
    .length;

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets(
    "Apple's switch: a long label wraps in a 390px column, the switch centred "
    'on the lines',
    (tester) async {
      GlassNative(tester)
        ..support = _measured
        ..install();
      await tester.pumpWidget(
        _column(
          390,
          const CloudyToggle(value: true, onChanged: _noop, label: _long),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_switch, findsOneWidget);
      final text = tester.getRect(find.text(_long));
      final control = tester.getRect(_switch);
      expect(control.size, const Size(63, 28));
      expect(text.right, lessThanOrEqualTo(390));
      expect(text.left, control.right + 12);
      expect(_lines(tester, _long), greaterThanOrEqualTo(3));
      expect(text.height, greaterThan(44), reason: 'taller than the floor');
      expect(control.center.dy, closeTo(text.center.dy, 0.5));
    },
    variant: _iOS,
  );

  testWidgets("Apple's switch: a short label still hugs its text", (
    tester,
  ) async {
    GlassNative(tester)
      ..support = _measured
      ..install();
    await tester.pumpWidget(
      _column(
        390,
        const CloudyToggle(value: true, onChanged: _noop, label: 'Wi-Fi'),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final text = tester.getRect(find.text('Wi-Fi'));
    final control = tester.getRect(_switch);
    expect(_lines(tester, 'Wi-Fi'), 1);
    // As wide as the switch, the gap and the text's own width: an
    // `Expanded` label stretches the text box with the row, so the text's
    // laid-out rect alone cannot tell.
    final natural = tester
        .renderObject<RenderParagraph>(find.text('Wi-Fi'))
        .getMaxIntrinsicWidth(double.infinity);
    expect(
      tester.getSize(find.byType(CloudyToggle)).width,
      closeTo(control.width + 12 + natural, 0.01),
    );
    expect(text.left, control.right + 12);
    expect(tester.getSize(find.byType(CloudyToggle)).height, 44);
  }, variant: _iOS);
}
