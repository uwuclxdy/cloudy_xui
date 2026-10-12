// CloudySwatch pins: the 48px r1 chip with the 2px transparent border, the
// hover edge + 2px lift, the button role + label, and the optional mono label.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/spring_oracle.dart';

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: child),
);

void main() {
  testWidgets('the chip is 48px on r1 with a transparent 2px border', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const CloudySwatch(color: Color(0xFF123456))));
    final body = tester.getSize(find.byKey(const ValueKey('cloudySwatchBody')));
    expect(body.width, 48);
    expect(body.height, 48);
    final container = tester.widget<AnimatedContainer>(
      find.byKey(const ValueKey('cloudySwatchBody')),
    );
    final deco = container.decoration! as BoxDecoration;
    expect(deco.color, const Color(0xFF123456));
    expect((deco.border! as Border).top.width, 2);
    expect((deco.border! as Border).top.color, Colors.transparent);
    expect(deco.borderRadius, BorderRadius.circular(CloudyRadii.r1));
  });

  testWidgets('hover takes the text3 edge and lifts 2px', (tester) async {
    await tester.pumpWidget(_app(const CloudySwatch(color: Color(0xFF68BBEF))));
    final body = find.byKey(const ValueKey('cloudySwatchBody'));
    final center = tester.getCenter(body);
    final rest = tester.getRect(body).top;
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    await gesture.moveTo(center);
    await tester.pumpAndSettle();
    final container = tester.widget<AnimatedContainer>(body);
    final deco = container.decoration! as BoxDecoration;
    expect((deco.border! as Border).top.color, cloudyMocha.text3);
    expect(tester.getRect(body).top, closeTo(rest - 2, 0.001));
    await gesture.removePointer();
    await tester.pumpAndSettle();
  });

  testWidgets('android: the lift rides the fast spring, the edge keeps '
      'dur-tint', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
        home: const Center(child: CloudySwatch(color: Color(0xFF68BBEF))),
      ),
    );
    final body = find.byKey(const ValueKey('cloudySwatchBody'));
    final rest = tester.getRect(body).top;
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    await gesture.moveTo(tester.getCenter(body));
    await tester.pump();
    final container = tester.widget<AnimatedContainer>(body);
    expect(container.duration, CloudyMotion.tint);
    expect(container.curve, CloudyMotion.standard);
    var elapsed = Duration.zero;
    for (final step in const [30, 30, 60, 60]) {
      final d = Duration(milliseconds: step);
      await tester.pump(d);
      elapsed += d;
      expect(
        tester.getRect(body).top,
        closeTo(springLerp(m3Fast, rest, rest - 2, elapsed), 1e-6),
        reason: 'lift at ${elapsed.inMilliseconds}ms',
      );
    }
    await gesture.removePointer();
    await tester.pumpAndSettle();
  });

  testWidgets('the swatch carries the button role and label', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        const CloudySwatch(
          color: Color(0xFF68BBEF),
          onTap: _noop,
          semanticLabel: 'pick --accent',
        ),
      ),
    );
    final data = tester.getSemantics(find.byType(CloudySwatch));
    expect(data.flagsCollection.isButton, isTrue);
    expect(data.label, 'pick --accent');
    handle.dispose();
  });

  testWidgets('the optional label is 10px mono text3', (tester) async {
    await tester.pumpWidget(
      _app(const CloudySwatch(color: Color(0xFF68BBEF), label: '--accent')),
    );
    final text = tester.widget<Text>(find.text('--accent'));
    expect(text.style!.fontSize, 10);
    expect(text.style!.fontFamily, CloudyType.monoFamily);
    expect(text.style!.color, cloudyMocha.text3);
  });

  testWidgets('hovering the label does not hover the chip', (tester) async {
    await tester.pumpWidget(
      _app(const CloudySwatch(color: Color(0xFF123456), label: '--accent')),
    );
    final center = tester.getCenter(find.text('--accent'));
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    await gesture.moveTo(center);
    await tester.pumpAndSettle();
    final container = tester.widget<AnimatedContainer>(
      find.byKey(const ValueKey('cloudySwatchBody')),
    );
    final deco = container.decoration! as BoxDecoration;
    expect((deco.border! as Border).top.color, Colors.transparent);
    await gesture.removePointer();
    await tester.pumpAndSettle();
  });
}

void _noop() {}
