// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _rest(WidgetTester tester) async {
  await tester.pumpAndSettle(const Duration(milliseconds: 16));
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pumpAndSettle();
}

void main() {
  for (final read in [true, false]) {
    testWidgets('a ${read ? 'read' : 'new'} request needs a fresh reading', (
      tester,
    ) async {
      final allowed = <bool>[];
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      var folded = false;
      late StateSetter change;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          home: Material(
            child: StatefulBuilder(
              builder: (context, set) {
                change = set;
                return SingleChildScrollView(
                  controller: scroll,
                  child: CloudyPermissionCard(
                    id: 1,
                    title: 'Run',
                    folded: folded,
                    onFold: () => set(() => folded = true),
                    body: const SizedBox(height: 780, child: Text('Command')),
                    always: 'tests',
                    onAllow: ({required always}) => allowed.add(always),
                    onDeny: () => fail('Fold denied the request'),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await _rest(tester);
      void end() => scroll.jumpTo(scroll.position.maxScrollExtent);
      if (read) {
        end();
        await _rest(tester);
        await tester.tap(find.text('Always allow'));
        await _rest(tester);
        expect(find.text('Allow').hitTestable(), findsOneWidget);
        scroll.jumpTo(0);
        await _rest(tester);
      }
      await tester.tap(find.bySemanticsLabel('Fold'));
      await _rest(tester);
      expect(tester.getSize(find.byType(CloudyPermissionCard)).height, 0);
      expect(find.semantics.byLabel('Fold'), findsNothing);
      change(() => folded = false);
      await tester.pump();
      const button = Offset(600, 570);
      await tester.tapAt(button);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 20));
        end();
      }
      await tester.tapAt(button);
      await _rest(tester);
      end();
      await _rest(tester);
      expect(allowed, isEmpty);
      expect(find.text('Show the rest').hitTestable(), findsOneWidget);
      scroll.jumpTo(0);
      await _rest(tester);
      end();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tapAt(button);
      expect(allowed, isEmpty);
      await _rest(tester);
      await tester.tap(find.text('Allow'));
      await tester.pump();
      expect(allowed, [read]);
      await _rest(tester);
    });
  }
}
