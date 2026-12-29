// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A card that is one button says what stands in it when the app gives it no
// name, and says it anew when that changes.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a card without a name of its own reads out its texts, the new '
      'ones when they change', (tester) async {
    final handle = tester.ensureSemantics();
    var pressed = 0;
    Widget card(String state) => MaterialApp(
      theme: buildCloudyTheme(),
      home: Center(
        child: CloudyCard(
          onTap: () => pressed++,
          child: Column(
            children: [
              const Text('nightly'),
              const ExcludeSemantics(child: Text('·')),
              Text(state),
            ],
          ),
        ),
      ),
    );
    for (final state in ['running', 'failed after 4 min']) {
      await tester.pumpWidget(card(state));
      await tester.pumpAndSettle();
      final spoken = tester.semantics.simulatedAccessibilityTraversal().where(
        (node) => node.label.isNotEmpty,
      );
      expect(spoken.toList(), [
        isSemantics(
          label: 'nightly\n$state',
          isButton: true,
          hasTapAction: true,
        ),
      ]);
    }
    await tester.tap(find.byType(CloudyCard));
    expect(pressed, 1);
    handle.dispose();
  });
}
