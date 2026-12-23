// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The overlays' screen off glass (the test platform): the modal opens over
// the plate and resolves to the action's value.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/overlays.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the modal opens and resolves', (tester) async {
    await tester.pumpWidget(const OverlaysApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open modal'));
    await tester.pumpAndSettle();
    expect(find.byType(CloudyModal), findsOneWidget);
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.byType(CloudyModal), findsNothing);
    expect(find.text('Result: modal true'), findsOneWidget);
  });

  testWidgets('OVERLAY_OPEN=modal opens it on launch', (tester) async {
    await tester.pumpWidget(const OverlaysApp(open: 'modal'));
    await tester.pumpAndSettle();
    expect(find.byType(CloudyModal), findsOneWidget);
  });

  testWidgets('the sheet opens and resolves to the row picked', (tester) async {
    await tester.pumpWidget(const OverlaysApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open sheet'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Target 2'));
    await tester.pumpAndSettle();
    expect(find.text('Result: sheet target 2'), findsOneWidget);
  });

  testWidgets('OVERLAY_STOP=full taps the grabber to the full stop', (
    tester,
  ) async {
    await tester.pumpWidget(const OverlaysApp(open: 'sheet', stop: 'full'));
    await tester.pumpAndSettle();
    final before = tester.getTopLeft(find.text('Share deployment')).dy;
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Share deployment')).dy,
      lessThan(before),
    );
  });
}
