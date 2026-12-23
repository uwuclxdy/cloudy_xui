// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The bars' screen off glass (the test platform): the top bar's slab and the
// tab bar's tonal capsule over the plates, a tab tap moving the selection and
// the Save CTA firing.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/bars.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the bars mount and take taps', (tester) async {
    await tester.pumpWidget(const BarsApp());
    await tester.pumpAndSettle();
    expect(find.byType(CloudyTopBar), findsOneWidget);
    expect(find.byType(CloudyTabBar), findsOneWidget);

    await tester.tap(find.text('Files'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<CloudyTabBar>(find.byType(CloudyTabBar)).selectedIndex,
      2,
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
  });
}
