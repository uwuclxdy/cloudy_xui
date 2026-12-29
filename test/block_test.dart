// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Whatever an app puts in a block stands on the block's ground. A row draws
// that ground itself, however deep the app hides it and however late it is
// built: the block must neither take it for no row nor lay a second room
// round it.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A part of an app that is a text until it has something to show in a row, as
/// one that loads.
class _Loads extends StatefulWidget {
  const _Loads({required this.late, super.key});

  /// Whether what it shows is built only as it is laid out.
  final bool late;

  @override
  State<_Loads> createState() => _LoadsState();
}

class _LoadsState extends State<_Loads> {
  bool _there = false;
  int taps = 0;

  void turn() => setState(() => _there = !_there);

  Widget get _shows => _there
      ? CloudyRow('Desktop', onPressed: () => taps++)
      : const Text('Looking for it');

  @override
  Widget build(BuildContext context) => widget.late
      ? LayoutBuilder(builder: (context, constraints) => _shows)
      : _shows;
}

const Key _picture = ValueKey('picture');

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Material(
    child: Align(
      alignment: Alignment.topLeft,
      child: RepaintBoundary(
        key: _picture,
        child: SizedBox(width: 377, child: child),
      ),
    ),
  ),
);

/// The colour drawn 6 px from the left edge at each of [heights].
Future<List<Color>> _edge(WidgetTester tester, List<double> heights) async {
  final box = tester.renderObject<RenderRepaintBoundary>(find.byKey(_picture));
  final colours = await tester.runAsync(() async {
    final image = await box.toImage();
    final bytes = (await image.toByteData())!;
    final colours = [
      for (final y in heights)
        Color(
          0xff000000 | bytes.getUint32((y.round() * image.width + 6) * 4) >> 8,
        ),
    ];
    image.dispose();
    return colours;
  });
  return colours!;
}

void main() {
  for (final late in [false, true]) {
    testWidgets('what turns into a row and back keeps its state, its press and '
        'the ground in every picture${late ? ', built in the layout' : ''}', (
      tester,
    ) async {
      final part = GlobalKey<_LoadsState>();
      await tester.pumpWidget(
        _app(
          CloudyBlock(
            children: [
              const CloudyRow('Phone'),
              _Loads(key: part, late: late),
              const CloudyRow('Tablet'),
            ],
          ),
        ),
      );
      final state = part.currentState!;
      const row = CloudyControls.row;
      for (var turn = 0; turn < 4; turn++) {
        final top = tester.getTopLeft(find.byType(CloudyBlock)).dy;
        // One row's height, never a row in the room of another.
        expect(tester.getSize(find.byType(CloudyBlock)).height, 3 * row + 4);
        expect(
          await _edge(tester, [top + row / 2, top + row + 2 + row / 2]),
          everyElement(cloudyMocha.surface1),
          reason: 'turn $turn',
        );
        if (state._there) await tester.tap(find.text('Desktop'));
        state.turn();
        await tester.pump();
      }
      expect(part.currentState, same(state));
      expect(state.taps, 2);
    });
  }

  testWidgets('a drawing with a height alone is as wide as its row has room, '
      'straight in a block and in a row, and one with a width keeps it', (
    tester,
  ) async {
    const drawing = Key('drawing');
    Widget high(double? width) => SizedBox(
      width: width,
      height: 80,
      child: const CustomPaint(key: drawing),
    );
    // The block is 377 wide, and a row keeps 12 at either side.
    for (final (child, width) in [
      (high(null), 353.0),
      (Padding(padding: const EdgeInsets.all(16), child: high(null)), 345.0),
      (
        CloudyBlockRow.pressable(
          onPressed: () {},
          semanticLabel: 'Use',
          child: high(null),
        ),
        353.0,
      ),
      (high(90), 90.0),
    ]) {
      await tester.pumpWidget(_app(CloudyBlock(children: [child])));
      expect(tester.getSize(find.byKey(drawing)), Size(width, 80));
    }
  });
}
