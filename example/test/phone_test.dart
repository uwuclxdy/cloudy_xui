// The phone screens hold what they say at every size: large text, a narrow
// phone, a wide window. And the walk a person takes through them works.
import 'package:cloudy_xui_example/phone_chat.dart';
import 'package:cloudy_xui_example/phone_sessions.dart';
import 'package:cloudy_xui_example/phone_settings.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(
  WidgetTester tester, {
  Size size = const Size(393, 852),
  double scale = 1,
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size
    ..padding = const FakeViewPadding(top: 36, bottom: 16);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(const PhoneApp());
  await _run(tester);
}

// A running mark never settles, so every wait has an end.
Future<void> _run(WidgetTester tester) async {
  for (var i = 0; i < 60; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// Every paragraph in sight is as tall as its text, so no line is cut in half.
void _expectWhole(WidgetTester tester) {
  for (final element in find.byType(RichText).evaluate()) {
    final text = element.renderObject! as RenderParagraph;
    expect(
      text.size.height + 0.5,
      greaterThanOrEqualTo(
        text.getMaxIntrinsicHeight(text.constraints.maxWidth),
      ),
      reason: text.text.toPlainText(),
    );
  }
}

void main() {
  setUpAll(() async {
    for (final (family, file) in [
      ('packages/cloudy_xui/Onest', 'Onest-wght.ttf'),
      ('packages/cloudy_xui/JetBrainsMono', 'JetBrainsMono-wght.ttf'),
    ]) {
      final font = rootBundle.load('packages/cloudy_xui/fonts/$file');
      await (FontLoader(family)..addFont(font)).load();
    }
  });

  for (final (name, size, scale, platform) in [
    ('text at 2.0', const Size(393, 852), 2.0, TargetPlatform.android),
    (
      'text at 1.3 on a 360 phone',
      const Size(360, 740),
      1.3,
      TargetPlatform.android,
    ),
    ('a window 1280 wide', const Size(1280, 800), 1.0, TargetPlatform.linux),
  ]) {
    testWidgets('$name: every screen holds and no line is cut', (tester) async {
      await _pump(tester, size: size, scale: scale);
      _expectWhole(tester);
      await tester.tap(find.text('Fix the login loop'));
      await _run(tester);
      expect(find.byType(ChatPage), findsOneWidget);
      _expectWhole(tester);
      await tester.drag(find.byType(ListView).last, const Offset(0, 600));
      await _run(tester);
      _expectWhole(tester);
      await tester.tap(find.bySemanticsLabel('Attach').first);
      await _run(tester);
      expect(find.text('Photos'), findsOneWidget);
      _expectWhole(tester);
      await tester.tap(find.text('Photos'));
      await _run(tester);
      await tester.tap(find.bySemanticsLabel('Back'));
      await _run(tester);
      expect(find.byType(ChatPage), findsNothing);
      await tester.tap(find.bySemanticsLabel('Settings'));
      await _run(tester);
      expect(find.byType(SettingsPage), findsOneWidget);
      _expectWhole(tester);
      await tester.drag(find.byType(ListView).last, const Offset(0, -900));
      await _run(tester);
      _expectWhole(tester);
    }, variant: TargetPlatformVariant.only(platform));
  }

  testWidgets('the slider stands at the finger in the frame it moves and '
      'settles on a step', (tester) async {
    await _pump(tester);
    await tester.tap(find.bySemanticsLabel('Settings'));
    await _run(tester);
    final box = tester.getRect(
      find.byWidgetPredicate((w) => '${w.runtimeType}' == 'ShareSlider'),
    );
    // The knob's centre runs from 11 off one end to 11 off the other.
    final travel = box.width - 22;
    final knob = Offset(box.left + 11 + 0.8 * travel, box.center.dy);
    PaintPattern knobAt(double x) =>
        paints..circle(x: x - box.left, radius: 11);
    final line = find.byWidgetPredicate(
      (w) => w is CustomPaint && '${w.painter.runtimeType}' == '_SliderPainter',
    );
    expect(line, knobAt(knob.dx));
    final finger = await tester.startGesture(knob + const Offset(4, 0));
    await finger.moveBy(const Offset(-6, 1));
    await tester.pump();
    expect(line, knobAt(knob.dx - 6), reason: 'the first pixels');
    await finger.moveBy(const Offset(-60, 0));
    await tester.pump();
    expect(line, knobAt(knob.dx - 66));
    final share = 0.8 - 66 / travel;
    final step = (share * 20).round() / 20;
    expect(
      find.text('${(step * 100).round()}% of the weekly limit'),
      findsOneWidget,
    );
    await tester.pump(const Duration(milliseconds: 400));
    await finger.up();
    await _run(tester);
    expect(line, knobAt(box.left + 11 + step * travel));
  });
}
