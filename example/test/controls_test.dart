// The controls' screen off glass (the test platform): the toggle, the slider
// and a setting row each take the user's change and show it as the receipt.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/controls.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('each control reports its change as the receipt', (tester) async {
    await tester.pumpWidget(const ControlsApp());
    await tester.pumpAndSettle();
    expect(find.text('Last: none'), findsOneWidget);

    await tester.tap(find.text('Wi-Fi 0'));
    await tester.pumpAndSettle();
    expect(find.text('Last: toggle 0 on'), findsOneWidget);

    await tester.tap(find.text('Notifications 0'));
    await tester.pumpAndSettle();
    expect(find.text('Last: row 0 on'), findsOneWidget);

    final slider = find.byType(CloudySlider).first;
    await tester.tapAt(tester.getTopRight(slider) + const Offset(-1, 22));
    await tester.pumpAndSettle();
    expect(find.textContaining('Last: slider 0 '), findsOneWidget);
  });

  testWidgets('CONTROL_ON starts every switch on', (tester) async {
    await tester.pumpWidget(const ControlsApp(on: true));
    await tester.pumpAndSettle();
    for (final toggle in tester.widgetList<CloudyToggle>(
      find.byType(CloudyToggle),
    )) {
      expect(toggle.value, isTrue);
    }
  });
}
