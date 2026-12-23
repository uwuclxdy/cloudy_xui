// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A screen reader's action on an iOS 26+ native control's own Flutter node
// runs as a touch on the control does: a throw in the app's callback is
// reported naming the control, as a native event's is; the picked segment's
// node picks nothing, as Apple's segment reports no change there; and each
// segment's node carries a wrapping tooltip's message as its hint.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

const Map<String, Object?> _measured = {
  'available': true,
  'reduceTransparency': false,
  'controls': {
    'switch': {'width': 63.0, 'height': 28.0},
  },
};

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Scaffold(body: Center(child: child)),
);

SemanticsNode _node(String label) =>
    find.semantics.byLabel(label).evaluate().single;

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets(
    'a node tap whose onChanged throws is reported once, naming the screen '
    "reader's action on the native switch",
    (tester) async {
      final semantics = tester.ensureSemantics();
      GlassNative(tester)
        ..support = Map.of(_measured)
        ..install();
      final error = StateError('flip failed');
      await tester.pumpWidget(
        _app(
          CloudyToggle(
            value: true,
            onChanged: (_) => throw error,
            semanticLabel: 'Wi-Fi',
          ),
        ),
      );
      await tester.pumpAndSettle();
      final reported = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = reported.add;
      tester.semantics.tap(find.semantics.byLabel('Wi-Fi'));
      await tester.pump();
      FlutterError.onError = previous;
      expect(reported, hasLength(1));
      expect(reported.single.exception, same(error));
      expect(reported.single.library, 'cloudy_xui');
      expect(
        reported.single.context.toString(),
        "while handling a screen reader's action on the native switch",
      );
      semantics.dispose();
    },
    variant: _iOS,
  );

  testWidgets(
    "the picked segment's node picks nothing; another's picks it; Enter on "
    'the picked one still picks it',
    (tester) async {
      final semantics = tester.ensureSemantics();
      GlassNative(tester).install();
      final heard = <int>[];
      await tester.pumpWidget(
        _app(
          CloudySegmented(
            segments: const ['Day', 'Week'],
            selectedIndex: 0,
            onSelected: heard.add,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_node('Day'), isSemantics(isSelected: true, hasTapAction: true));
      tester.semantics.tap(find.semantics.byLabel('Day'));
      await tester.pump();
      expect(heard, isEmpty);
      tester.semantics.tap(find.semantics.byLabel('Week'));
      await tester.pump();
      expect(heard, [1]);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(heard, [1, 0]);
      semantics.dispose();
    },
    variant: _iOS,
  );

  testWidgets("a tooltip's message is each native segment node's hint", (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    GlassNative(tester).install();
    await tester.pumpWidget(
      _app(
        CloudyTooltip(
          message: 'Range of the chart',
          child: CloudySegmented(
            segments: const ['Day', 'Week'],
            selectedIndex: 0,
            onSelected: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      {
        for (final label in ['Day', 'Week']) label: _node(label).hint,
      },
      {'Day': 'Range of the chart', 'Week': 'Range of the chart'},
    );
    semantics.dispose();
  }, variant: _iOS);
}
