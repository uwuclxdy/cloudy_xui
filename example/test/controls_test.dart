// The controls' screen off glass (the test platform): the buttons, the pager,
// the toggle, the slider and a setting row each take the user's press or
// change and show it as the receipt.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/controls.dart';
import 'package:flutter_test/flutter_test.dart';

/// Past every press and tint tween; the loading button's spinner never
/// settles.
Future<void> _settle(WidgetTester tester) =>
    tester.pump(const Duration(seconds: 1));

/// Scrolls [finder] into the list's view and taps it.
Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await _settle(tester);
  await tester.tap(finder);
  await _settle(tester);
}

void main() {
  testWidgets('each control reports its change as the receipt', (tester) async {
    await tester.pumpWidget(const ControlsApp());
    await _settle(tester);
    expect(find.text('Last: none'), findsOneWidget);

    await _tap(tester, find.text('Wi-Fi 0'));
    expect(find.text('Last: toggle 0 on'), findsOneWidget);

    await _tap(tester, find.text('Notifications 0'));
    expect(find.text('Last: row 0 on'), findsOneWidget);

    final slider = find.byType(CloudySlider).first;
    await tester.ensureVisible(slider);
    await _settle(tester);
    await tester.tapAt(tester.getTopRight(slider) + const Offset(-1, 22));
    await _settle(tester);
    expect(find.textContaining('Last: slider 0 '), findsOneWidget);
  });

  testWidgets('a button and the pager report their press as the receipt', (
    tester,
  ) async {
    await tester.pumpWidget(const ControlsApp());
    await _settle(tester);
    await _tap(tester, find.text('Danger off'));
    expect(find.textContaining('Last: button'), findsNothing);

    await _tap(tester, find.text('Danger'));
    expect(find.text('Last: button danger'), findsOneWidget);

    await _tap(tester, find.bySemanticsLabel('Next page'));
    expect(find.text('Last: page 2'), findsOneWidget);
  });

  testWidgets('on Android a tap 1px above a button in a wrapped row '
      'reaches it', (tester) async {
    await tester.pumpWidget(const ControlsApp());
    await _settle(tester);
    final copy = find.widgetWithText(CloudyButton, 'Copy');
    await tester.ensureVisible(copy);
    await _settle(tester);
    final rect = tester.getRect(copy);
    await tester.tapAt(Offset(rect.center.dx, rect.top - 1));
    await _settle(tester);
    expect(find.text('Last: button copy'), findsOneWidget);
  });

  testWidgets('CONTROL_ON starts every switch on', (tester) async {
    await tester.pumpWidget(const ControlsApp(on: true));
    await _settle(tester);
    for (final toggle in tester.widgetList<CloudyToggle>(
      find.byType(CloudyToggle),
    )) {
      expect(toggle.value, isTrue);
    }
  });
}
