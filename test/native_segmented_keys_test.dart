// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The iOS 26+ native CloudySegmented's own wiring, beside the family's
// native-path pins (native_segmented_test): the selected segment is the
// control's one Tab stop, and each segment keeps the drawn control's Enter
// and Space and its ring (segmented_arrows_test pins the arrows on both
// paths); a pick on Apple's control ticks once and an app-driven change
// plays nothing; an equal new segment list sends native nothing.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';
import 'helpers/haptics.dart';

const _control = 'cloudy_xui/control';

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

const _segments = ['Day', 'Week', 'Month'];

Widget _app(
  int selected,
  ValueChanged<int> onSelected, {
  List<String> segments = _segments,
}) => MaterialApp(
  // On a dark page the ring is the accent's own colour.
  theme: buildCloudyTheme(brightness: Brightness.light),
  home: Center(
    child: CloudySegmented(
      segments: segments,
      selectedIndex: selected,
      onSelected: onSelected,
    ),
  ),
);

/// Each native segment's ring painter, left to right.
List<RenderObject> _rings(WidgetTester tester) => tester
    .renderObjectList(
      find.descendant(
        of: find.byType(CloudySegmented),
        matching: find.descendant(
          of: find.byType(Row),
          matching: find.byType(CustomPaint),
        ),
      ),
    )
    .toList();

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets(
    'Tab reaches the selected native segment; each segment, focused, shows '
    'its ring, and Enter or Space picks it',
    (tester) async {
      GlassNative(tester).install();
      // The app holds the selection where it starts, so each pass has one
      // selected segment: it drops the bg keyline as the drawn selection does.
      for (final selected in [0, 1]) {
        await tester.pumpWidget(const SizedBox());
        final heard = <int>[];
        await tester.pumpWidget(_app(selected, heard.add));
        await tester.pumpAndSettle();
        expect(find.byType(UiKitView), findsOneWidget);
        final p = CloudyTokens.of(tester.element(find.byType(CloudySegmented)))
            .palette;
        void expectRingOn(int i, String reason) {
          final rings = _rings(tester);
          expect(rings, hasLength(_segments.length));
          for (var j = 0; j < rings.length; j++) {
            expect(
              rings[j],
              j != i
                  ? paintsNothing
                  : j == selected
                  ? (paints..drrect(color: p.focusRing))
                  : (paints
                      ..drrect(color: p.bg)
                      ..drrect(color: p.focusRing)),
              reason: '$reason: segment $j',
            );
          }
        }

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expectRingOn(selected, 'selected $selected, Tab');
        for (var i = 0; i < _segments.length; i++) {
          // The other segments are no Tab stop; focus reaches them by the
          // arrows or a pick while the control holds focus.
          final ring = find
              .descendant(
                of: find.byType(Row),
                matching: find.byType(CustomPaint),
              )
              .at(i);
          Focus.of(tester.element(ring)).requestFocus();
          await tester.pump();
          await tester.pump();
          expectRingOn(i, 'selected $selected, focused $i');
          await tester.sendKeyEvent(
            i.isEven ? LogicalKeyboardKey.enter : LogicalKeyboardKey.space,
          );
          await tester.pump();
        }
        expect(heard, [0, 1, 2], reason: 'selected $selected');
      }
    },
    variant: _iOS,
  );

  testWidgets(
    "a pick on Apple's control ticks once; an app-driven change plays nothing",
    (tester) async {
      final native = GlassNative(tester)..install();
      final played = recordHaptics(tester);
      final heard = <int>[];
      await tester.pumpWidget(_app(1, heard.add));
      await tester.pumpAndSettle();
      await native.barEvent(_control, 'changed', {'value': 2});
      await tester.pump();
      expect(heard, [2]);
      expect(played, [tick]);
      await tester.pumpWidget(_app(0, heard.add));
      await tester.pumpAndSettle();
      expect(played, [tick]);
    },
    variant: _iOS,
  );

  testWidgets(
    'an equal new segment list sends native nothing; a changed one sends it '
    'once',
    (tester) async {
      final native = GlassNative(tester)..install();
      List<Map<Object?, Object?>> updates() =>
          native.barUpdates[_control] ?? const [];
      await tester.pumpWidget(_app(0, (_) {}));
      await tester.pumpAndSettle();
      expect(updates(), isEmpty);
      await tester.pumpWidget(_app(0, (_) {}, segments: List.of(_segments)));
      await tester.pumpAndSettle();
      expect(updates(), isEmpty);
      await tester.pumpWidget(
        _app(0, (_) {}, segments: const ['Day', 'Week', 'Year']),
      );
      await tester.pumpAndSettle();
      expect(updates(), hasLength(1));
      expect(
        updates().single,
        containsPair('segments', ['Day', 'Week', 'Year']),
      );
    },
    variant: _iOS,
  );
}
