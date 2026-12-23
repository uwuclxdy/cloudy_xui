// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The panels' screen off glass (the test platform): the menu, the popover
// and the command palette open over the plate and report what they ran.
import 'package:cloudy_xui_example/panels.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the menu opens and runs a row', (tester) async {
    await tester.pumpWidget(const PanelsApp());
    await tester.pumpAndSettle();
    expect(find.text('Rename'), findsNothing);
    await tester.tap(find.text('Open menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    expect(find.text('Rename'), findsNothing);
    expect(find.text('Result: menu rename'), findsOneWidget);
  });

  testWidgets('the popover opens and closes on a tap outside', (tester) async {
    await tester.pumpWidget(const PanelsApp());
    await tester.pumpAndSettle();
    expect(find.text('Build 482'), findsNothing);
    await tester.tap(find.text('Open popover'));
    await tester.pumpAndSettle();
    expect(find.text('Build 482'), findsOneWidget);
    await tester.tapAt(
      tester.getBottomRight(find.byType(PanelsPage)) - const Offset(8, 8),
    );
    await tester.pumpAndSettle();
    expect(find.text('Build 482'), findsNothing);

    await tester.tap(find.text('Open popover'));
    await tester.pumpAndSettle();
    expect(find.text('Build 482'), findsOneWidget);
    await tester.tap(find.text('Open popover'));
    await tester.pumpAndSettle();
    expect(find.text('Build 482'), findsNothing, reason: 'its trigger');
  });

  testWidgets('the palette button opens it on an empty query', (tester) async {
    await tester.pumpWidget(const PanelsApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open palette'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), 'deploy');
    await tester.pumpAndSettle();
    expect(find.text('Go to logs'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Redeploy production'), findsNothing);

    await tester.tap(find.text('Open palette'));
    await tester.pumpAndSettle();
    expect(find.text('Go to logs'), findsOneWidget);

    await tester.enterText(find.byType(EditableText), 'deploy');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(find.text('Go to logs'), findsOneWidget, reason: 'Ctrl+K reopen');
  });

  testWidgets('Ctrl+K opens the palette and a command runs', (tester) async {
    await tester.pumpWidget(const PanelsApp());
    await tester.pumpAndSettle();
    expect(find.text('Go to logs'), findsNothing);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Go to logs'));
    await tester.pumpAndSettle();
    expect(find.text('Go to logs'), findsNothing);
    expect(find.text('Result: palette go to logs'), findsOneWidget);
  });

  testWidgets('PANEL_OPEN opens each panel on launch', (tester) async {
    final panels = {
      'menu': find.text('Rename'),
      'popover': find.text('Build 482'),
      'palette': find.text('Go to logs'),
    };
    for (final open in panels.keys) {
      await tester.pumpWidget(PanelsApp(key: ValueKey(open), open: open));
      await tester.pumpAndSettle();
      for (final MapEntry(key: panel, value: finder) in panels.entries) {
        expect(
          finder,
          panel == open ? findsOneWidget : findsNothing,
          reason: 'PANEL_OPEN=$open, $panel',
        );
      }
    }
  });
}
