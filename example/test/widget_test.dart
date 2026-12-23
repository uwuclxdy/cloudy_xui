// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The native check app off glass (the test platform): both capsules paint
// their tonal surface, the status reads glass off, and each capsule's own
// Flutter control takes a real tap.
import 'package:cloudy_xui_example/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('off glass both capsules take real taps', (tester) async {
    await tester.pumpWidget(const CheckApp());
    await tester.pumpAndSettle();
    expect(find.text('glass off 0'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);

    // The host sits 4px under the (zero) safe area.
    const hostTop = Offset(0, 4);
    await tester.tapAt(backCapsule.center + hostTop);
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);

    final width = tester.view.physicalSize.width / tester.view.devicePixelRatio;
    await tester.tapAt(statusCapsule(width).center + hostTop);
    await tester.pumpAndSettle();
    expect(find.text('glass off 1'), findsOneWidget);
  });
}
