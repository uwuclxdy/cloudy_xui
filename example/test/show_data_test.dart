// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The usage and services pages at large text on narrow phones, in every state
// they have: waiting, read, old, and failed.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/show_data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final (size, scale) in [
    (const Size(360, 740), 1.3),
    (const Size(393, 852), 2.0),
  ]) {
    Future<void> open(WidgetTester tester, Widget page) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        CloudyThemeBuilder(
          brightness: Brightness.dark,
          builder: (context, theme) => MaterialApp(theme: theme, home: page),
        ),
      );
    }

    // Overflow is an exception of its own, which fails the test by itself.
    Future<void> walk(WidgetTester tester) async {
      final list = find.byType(ListView);
      for (var i = 0; i < 8; i++) {
        await tester.drag(list, const Offset(0, -400));
        await tester.pump(const Duration(milliseconds: 400));
      }
    }

    testWidgets('the usage page holds at ${scale}x on ${size.width}', (
      tester,
    ) async {
      await open(tester, const UsagePage());
      await tester.pump(const Duration(milliseconds: 400));
      await walk(tester);
      await tester.pumpAndSettle();
      expect(find.text('Rebuild the search index'), findsOneWidget);
      await tester.tap(find.text('Offline'));
      await tester.pumpAndSettle();
      expect(find.text('The numbers are old'), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, 4000));
      await tester.pumpAndSettle();
      await walk(tester);
      await tester.pumpAndSettle();
    });

    testWidgets('the services page holds at ${scale}x on ${size.width}', (
      tester,
    ) async {
      await open(tester, ServicesPage(server: UsageServer()));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('checkout'), findsOneWidget);
      await tester.tap(find.text('checkout'));
      await tester.pumpAndSettle();
      expect(find.text('1 picked'), findsOneWidget);
      await walk(tester);
      await tester.tap(find.text('Read without an answer'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, 4000));
      await tester.pumpAndSettle();
      expect(find.text('Try again'), findsOneWidget);
    });
  }
}
