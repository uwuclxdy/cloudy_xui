// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The app of all the parts, walked through the way a person does: what is
// written to it stays, and nothing overflows with large text on a small phone.
import 'package:cloudy_xui/cloudy_xui.dart' show CloudyTabBar;
import 'package:cloudy_xui_example/show_app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _start(
  WidgetTester tester, {
  Size size = const Size(393, 852),
  double scale = 1,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1
    ..padding = const FakeViewPadding(top: 36, bottom: 16);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(const StudioApp());
  await _wait(tester, 500);
}

// Somebody is always at work in the list, so it never settles.
Future<void> _wait(WidgetTester tester, int milliseconds) async {
  for (var i = 0; i < milliseconds; i += 50) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _press(WidgetTester tester, String label) async {
  final target = find.bySemanticsLabel(RegExp('^$label')).hitTestable();
  expect(target, findsWidgets, reason: label);
  await tester.tap(target.last);
  await _wait(tester, 900);
}

// Who has read on finds the tabs in one round button.
Future<void> _showTabs(WidgetTester tester) async {
  final tabs = tester.getRect(find.byType(CloudyTabBar));
  await tester.tapAt(tabs.centerLeft + Offset(tabs.height / 2, 0));
  await _wait(tester, 600);
}

Future<void> _end(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 30));
}

void main() {
  for (final (size, scale) in [
    (const Size(360, 740), 1.3),
    (const Size(393, 852), 2.0),
  ]) {
    testWidgets('at $scale on ${size.width.round()} nothing overflows', (
      tester,
    ) async {
      await _start(tester, size: size, scale: scale);
      await _press(tester, 'Accounts');
      await _press(tester, 'work');
      await _press(tester, 'Back');
      await _press(tester, 'Settings');
      await tester.drag(
        find.byType(ListView).hitTestable().first,
        const Offset(0, -900),
      );
      await _wait(tester, 600);
      await _showTabs(tester);
      await _press(tester, 'Sessions');
      await _press(tester, 'Publish the new docs');
      await _press(tester, 'Back');
      await _press(tester, 'Fix the login loop');
      await tester.enterText(
        find.byType(EditableText).hitTestable().last,
        'Go on',
      );
      await _wait(tester, 300);
      await _press(tester, 'Send');
      await _wait(tester, 9000);
      expect(tester.takeException(), isNull);
      await _end(tester);
    });
  }

  testWidgets('a message without a connection comes back into the box, and one '
      'written meanwhile stays', (tester) async {
    await _start(tester);
    await _press(tester, 'Settings');
    await tester.drag(
      find.byType(ListView).hitTestable().first,
      const Offset(0, -900),
    );
    await _wait(tester, 600);
    await _press(tester, 'Connected');
    await _showTabs(tester);
    await _press(tester, 'Sessions');
    await tester.drag(
      find.bySemanticsLabel(RegExp('^Upgrade to Flutter')).hitTestable(),
      const Offset(0, -300),
    );
    await _wait(tester, 600);
    await _press(tester, 'Rename the settings page');
    final field = find.byType(EditableText).hitTestable();
    String words() => tester.widget<EditableText>(field.last).controller.text;

    await tester.enterText(field.last, 'Does the old link work?');
    await _wait(tester, 300);
    await tester.tap(find.bySemanticsLabel('Send').hitTestable().last);
    await _wait(tester, 300);
    await tester.enterText(field.last, 'And the menu?');
    await _wait(tester, 1500);
    expect(words(), 'And the menu?');
    expect(find.text('Does the old link work?'), findsOneWidget);
    expect(find.text('studio-pc is unreachable.'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Send').hitTestable().last);
    await _wait(tester, 2500);
    expect(words(), 'And the menu?');
    await _end(tester);
  });
}
