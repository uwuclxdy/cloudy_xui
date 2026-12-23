// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The iOS 26+ native segmented control's size before its own report: each
// control's first frame follows its own titles, measured by native in the
// launch probe as the button's are, never another control's report and never
// an empty box.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

const _control = 'cloudy_xui/control';

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

const _short = ['Day', 'Week', 'Month'];
const _long = ['Yesterday', 'Last week', 'Last month'];

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: child),
);

Widget _segmented(String key, List<String> segments) => CloudySegmented(
  key: ValueKey(key),
  segments: segments,
  selectedIndex: 0,
  onSelected: (_) {},
);

Size _size(WidgetTester tester, String key) =>
    tester.getSize(find.byKey(ValueKey(key)));

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets(
    'a segmented control mounting after the first frame lays out on its own '
    'first frame, wider for longer titles',
    (tester) async {
      GlassNative(tester).install();
      await tester.pumpWidget(
        _app(
          CloudyToggle(value: true, onChanged: (_) {}, semanticLabel: 'Wi-Fi'),
        ),
      );
      await tester.pumpAndSettle();
      expect(CloudyGlassSupport.instance.available, isTrue);
      await tester.pumpWidget(
        _app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [_segmented('short', _short), _segmented('long', _long)],
          ),
        ),
      );
      expect(find.byType(UiKitView), findsNWidgets(2));
      final short = _size(tester, 'short');
      final long = _size(tester, 'long');
      expect(short.width, greaterThan(0));
      expect(short.height, greaterThan(0));
      expect(long.height, short.height);
      expect(long.width, greaterThan(short.width));
    },
    variant: _iOS,
  );

  testWidgets(
    "a second control with other titles never takes the first one's report",
    (tester) async {
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(_app(_segmented('a', _short)));
      await tester.pumpAndSettle();
      await native.barEvent(_control, 'size', {'width': 174.0, 'height': 32.0});
      await tester.pump();
      expect(_size(tester, 'a'), const Size(174, 32));
      await tester.pumpWidget(
        _app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [_segmented('a', _short), _segmented('b', _long)],
          ),
        ),
      );
      expect(_size(tester, 'a'), const Size(174, 32));
      expect(_size(tester, 'b').width, greaterThan(174));
    },
    variant: _iOS,
  );

  testWidgets(
    'a tooltip around a segmented control is never refused: one control, '
    'however many segments',
    (tester) async {
      GlassNative(tester).install();
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          CloudyTooltip(
            message: 'Pick a range',
            child: _segmented('s', _short),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      semantics.dispose();
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );
}
