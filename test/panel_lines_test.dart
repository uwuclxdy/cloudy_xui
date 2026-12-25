// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// What stands on a panel that opens: its lines have their last size, and each
// is there whole or not at all, whichever way the panel grows, while a finger
// and a screen reader find them where they come to rest; and on a line of
// values one that comes waits for the one it takes the place of.
//
// ignore_for_file: unnecessary_type_name_in_constructor
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/grown.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/whole_things.dart';

const Key _picture = Key('picture');

const Widget _things = Padding(
  padding: EdgeInsets.all(14),
  child: SizedBox(
    width: 200,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 14,
      children: [Thing(0), Thing(1), Thing(2)],
    ),
  ),
);

class _Panel extends StatefulWidget {
  const _Panel(this.at);

  final Alignment at;

  @override
  State<_Panel> createState() => _PanelState();
}

class _PanelState extends State<_Panel> with TickerProviderStateMixin {
  late final CloudyPanelGrowth growth = CloudyPanelGrowth(
    vsync: this,
    onGone: () => setState(() => shown = false),
  );
  bool shown = false;

  void open() {
    setState(() => shown = true);
    growth.open(context);
  }

  @override
  void dispose() {
    growth.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Align(
        alignment: widget.at,
        child: CloudyPanelAnchor(
          growth: growth,
          child: const SizedBox(width: 60, height: 40),
        ),
      ),
      if (shown)
        Positioned.fill(
          child: CloudyGrownPanel(growth: growth, child: _things),
        ),
    ],
  );
}

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(
    child: RepaintBoundary(
      key: _picture,
      child: SizedBox(width: 260, height: 300, child: child),
    ),
  ),
);

List<Offset> _places() => [
  for (final thing in find.byType(Thing).evaluate())
    (thing.renderObject! as RenderBox).localToGlobal(Offset.zero),
];

void main() {
  for (final (way, at) in [
    ('down', Alignment.topLeft),
    ('up', Alignment.bottomRight),
  ]) {
    testWidgets('a panel that opens $way out of its button', (tester) async {
      await tester.pumpWidget(_app(_Panel(at)));
      final panel = tester.state<_PanelState>(find.byType(_Panel))..open();
      await tester.pump();
      final places = _places();
      final shown = await expectWholeThings(tester, find.byKey(_picture));
      expect(shown.keys, unorderedEquals([0, 1, 2]));
      expect(_places(), places);
      panel.growth.close(panel.context);
      await tester.pump();
      await expectWholeThings(tester, find.byKey(_picture), frames: 6);
      expect(_places(), places);
      await expectWholeThings(tester, find.byKey(_picture));
      expect(panel.shown, isFalse);
    });
  }

  testWidgets('a popover', (tester) async {
    await tester.pumpWidget(
      _app(
        const Align(
          alignment: Alignment.topRight,
          child: CloudyPopover(origin: Alignment.topRight, child: _things),
        ),
      ),
    );
    final shown = await expectWholeThings(tester, find.byKey(_picture));
    expect(shown.keys, unorderedEquals([0, 1, 2]));
  });

  testWidgets('of two values in one place one is gone before the other comes', (
    tester,
  ) async {
    Widget line(int thing) => _app(
      Align(
        alignment: Alignment.topLeft,
        child: CloudyOneLine(
          parts: [
            SizedBox(key: ValueKey(thing), width: 250, child: Thing(thing)),
          ],
        ),
      ),
    );
    await tester.pumpWidget(line(0));
    await tester.pumpWidget(line(1));
    final box = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(_picture),
    );
    for (var frame = 0; frame < 30; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      final (red, green) = (await tester.runAsync(() async {
        final image = await box.toImage();
        final bytes = (await image.toByteData())!;
        final at = 4 * (10 * image.width + 100);
        image.dispose();
        return (bytes.getUint8(at), bytes.getUint8(at + 1));
      }))!;
      // Over the dark page a tenth of either is hardly seen.
      expect(red < 26 || green < 26, isTrue, reason: '$frame: $red $green');
    }
  });
}
