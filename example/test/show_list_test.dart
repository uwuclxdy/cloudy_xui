// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The list screens hold what they say at every size, and what happens to a row
// happens to that row.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/show_list.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(
  WidgetTester tester, {
  Size size = const Size(393, 852),
  double scale = 1,
  bool people = false,
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(ListShowApp(people: people));
  await _run(tester);
}

// A mark at work never settles, so every wait has an end.
Future<void> _run(WidgetTester tester) async {
  for (var i = 0; i < 60; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

Future<void> _happens(WidgetTester tester, String what) async {
  await tester.tap(find.bySemanticsLabel('Let something happen'));
  await _run(tester);
  await tester.tap(find.text(what));
  await _run(tester);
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

  for (final (size, scale) in [
    (const Size(360, 740), 1.3),
    (const Size(393, 852), 2.0),
  ]) {
    testWidgets('both lists hold at $scale on ${size.width}', (tester) async {
      await _pump(tester, size: size, scale: scale);
      await _happens(tester, 'One finishes');
      await tester.drag(
        find.byType(CloudyGlideList<AgentSession>),
        const Offset(0, -900),
      );
      await _run(tester);
      await tester.pumpWidget(const SizedBox());
      await _pump(tester, size: size, scale: scale, people: true);
      await _happens(tester, 'Somebody writes');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a command is allowed in the list only where all of it stands '
      'there', (tester) async {
    for (final (size, scale, allows) in [
      (const Size(393, 852), 1.0, true),
      // Its two lines have no room for all of it.
      (const Size(360, 740), 2.0, false),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await _pump(tester, size: size, scale: scale);
      expect(
        find.bySemanticsLabel('Allow'),
        allows ? findsOneWidget : findsNothing,
        reason: '$scale on ${size.width}',
      );
    }
  });

  testWidgets('allowed, the session goes to work; finished, it leaves the '
      'block', (tester) async {
    await _pump(tester);
    double top(String name) => tester.getTopLeft(find.text(name)).dy;
    await tester.tap(find.bySemanticsLabel('Allow'));
    await _run(tester);
    expect(find.text('Running the command'), findsOneWidget);
    expect(top('Publish the new docs'), greaterThan(top('Fix the login loop')));
    await _happens(tester, 'One finishes');
    expect(
      top('Publish the new docs'),
      greaterThan(top('Upgrade to Flutter 3.50')),
    );
  });
}
