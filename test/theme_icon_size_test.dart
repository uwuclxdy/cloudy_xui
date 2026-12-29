// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The theme's ambient icon size is the web's `.icon` base, so a bare
// CloudyIcon (no rung, no holder) sits on the ladder.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a bare icon under the cloudy theme sits on the .icon base', (
    tester,
  ) async {
    // components.css `.icon { --icon-size: 16px }`.
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: const Center(child: CloudyIcon(CloudyIcons.plus)),
      ),
    );
    expect(tester.getSize(find.byType(CloudyIcon)), const Size(16, 16));
  });
}
