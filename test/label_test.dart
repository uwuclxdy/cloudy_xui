// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyLabel pins: the widget uppercases (the web's text-transform) while the
// screen reader keeps the authored string, the 11px weight-500 face at 1.4,
// the 0.09em tracking applied to the rendered size at every text scale, and
// the colour per tone in both themes.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(
  Widget child, {
  Brightness brightness = Brightness.dark,
  TextScaler scaler = TextScaler.noScaling,
}) => MaterialApp(
  theme: buildCloudyTheme(brightness: brightness),
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: scaler),
      child: Center(child: child),
    ),
  ),
);

Text _text(WidgetTester tester) => tester.widget<Text>(
  find.descendant(of: find.byType(CloudyLabel), matching: find.byType(Text)),
);

void main() {
  testWidgets('the widget paints the caps, the caller writes sentence case', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const CloudyLabel('Components')));
    expect(find.text('COMPONENTS'), findsOneWidget);
    expect(find.text('Components'), findsNothing);
  });

  testWidgets('a screen reader hears the authored string', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(const CloudyLabel('Components')));
    expect(tester.getSemantics(find.byType(CloudyLabel)).label, 'Components');
    handle.dispose();
  });

  testWidgets('the face is Onest 11px weight 500 on a 1.4 line', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const CloudyLabel('Components')));
    final style = _text(tester).style!;
    expect(style.fontFamily, 'packages/cloudy_xui/Onest');
    expect(style.fontSize, 11);
    expect(style.fontWeight, FontWeight.w500);
    expect(style.height, 1.4);
  });

  // 0.09em (tokens.css --caps) on the rendered size: 11 * 0.09 = 0.99 and
  // 11 * 1.3 * 0.09 = 1.287.
  for (final (name, scaler, tracking) in [
    ('1.0x', TextScaler.noScaling, 0.99),
    ('1.3x', const TextScaler.linear(1.3), 1.287),
  ]) {
    testWidgets('the tracking is 0.09em of the rendered size at $name', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(const CloudyLabel('Components'), scaler: scaler),
      );
      expect(_text(tester).style!.letterSpacing, closeTo(tracking, 1e-9));
    });
  }

  for (final (brightness, p) in [
    (Brightness.dark, cloudyMocha),
    (Brightness.light, cloudyLatte),
  ]) {
    for (final (tone, color) in [
      (CloudyLabelTone.standard, p.text3),
      (CloudyLabelTone.eyebrow, p.text4),
    ]) {
      testWidgets('${brightness.name} ${tone.name} label inks its tone', (
        tester,
      ) async {
        await tester.pumpWidget(
          _app(CloudyLabel('Components', tone: tone), brightness: brightness),
        );
        expect(_text(tester).style!.color, color);
      });
    }
  }
}
