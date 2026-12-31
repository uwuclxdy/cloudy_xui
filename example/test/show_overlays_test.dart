// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The backup's page with everything it opens, at the text sizes a person can
// set: nothing overflows, and each way through it ends where it says.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/show_overlays.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final (size, scale) in const [
    (Size(360, 740), 1.3),
    (Size(393, 852), 2.0),
  ]) {
    testWidgets('at $scale on ${size.width.toInt()} wide', (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = size
        ..padding = const FakeViewPadding(top: 36, bottom: 20)
        ..viewPadding = const FakeViewPadding(top: 36, bottom: 20);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        CloudyThemeBuilder(
          brightness: Brightness.dark,
          builder: (context, theme) => MaterialApp(
            theme: theme,
            builder: (context, child) => CloudyToastStack(child: child!),
            home: const OverlaysShow(),
          ),
        ),
      );
      Future<void> tap(Finder what) async {
        await tester.ensureVisible(what);
        await tester.pumpAndSettle();
        await tester.tap(what);
        await tester.pumpAndSettle();
      }

      await tap(find.text('12 files changed'));
      await tester.fling(
        find.text('notes/shopping.md'),
        const Offset(0, -200),
        2000,
      );
      await tester.pumpAndSettle();
      await tap(find.text('letters/landlord.md'));
      expect(
        find.textContaining(RegExp(r'(^|\n)new line 1(\n|$)')).hitTestable(),
        findsOneWidget,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      await tap(find.text('Kept on'));
      await tap(find.text('Laptop'));
      expect(find.text('Laptop'), findsOneWidget);

      await tap(find.text('Name'));
      await tester.enterText(find.byType(EditableText), 'Monday');
      await tap(find.text('Save'));
      expect(find.text('Monday'), findsNWidgets(2));

      final semantics = tester.ensureSemantics();
      await tap(find.text('Delete this backup'));
      await tap(find.text('Delete'));
      // The alert works on it for as long.
      await tester.pump(const Duration(milliseconds: 1200));
      await tester.pumpAndSettle();
      expect(find.text('Delete this backup').hitTestable(), findsNothing);
      expect(
        find.bySemanticsLabel(RegExp('^Delete this backup')),
        findsNothing,
      );
      await tap(find.text('Undo'));
      await tester.ensureVisible(find.text('Delete this backup'));
      await tester.pumpAndSettle();
      expect(find.text('Delete this backup').hitTestable(), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('^Delete this backup')),
        findsOneWidget,
      );
      semantics.dispose();
    });
  }
}
