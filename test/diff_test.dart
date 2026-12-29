// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('the strip announces both totals and asks for the other layout', (
    tester,
  ) async {
    final requests = <bool>[];
    final words = CloudyDiffWords(
      counts: (added, removed) => '$added in, $removed out',
      beside: 'two',
      inline: 'one',
    );
    final diff = CloudyDiff.between('a\nb\nc', 'a\nd');
    for (final beside in [false, false, true]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          home: Center(
            child: CloudyDiffView(
              diff,
              fileName: 'main',
              words: words,
              sideBySide: beside,
              onSideBySide: requests.add,
            ),
          ),
        ),
      );
      expect(find.bySemanticsLabel('1 in, 2 out'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel(beside ? 'one' : 'two'));
    }
    expect(requests, [true, true, false]);
  });
}
