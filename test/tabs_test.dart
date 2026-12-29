// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The tabs: what they report and say, the tile that goes on from where it
// stands, and the picked one kept in sight when there are more than fit.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/moving.dart'
    show CloudyTileTrack, RenderCloudyTileTrack;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glide_oracle.dart';
import 'helpers/painted.dart';

const _tabs = [
  CloudyTab('Newest'),
  CloudyTab('Folders', badge: '3'),
  CloudyTab('Shared with me'),
  CloudyTab('Large files'),
  CloudyTab('Bin'),
];

Future<void> _pump(
  WidgetTester tester,
  int picked, {
  ValueChanged<int>? onSelected,
  double width = 700,
  TextDirection direction = TextDirection.ltr,
}) => tester.pumpWidget(
  MaterialApp(
    theme: buildCloudyTheme(),
    home: Directionality(
      textDirection: direction,
      child: Center(
        child: SizedBox(
          width: width,
          child: CloudyTabs(
            tabs: _tabs,
            selectedIndex: picked,
            onSelected: onSelected ?? (_) {},
          ),
        ),
      ),
    ),
  ),
);

Rect _tile(WidgetTester tester) =>
    tester.allRenderObjects.whereType<RenderCloudyTileTrack>().first.tile!;

void main() {
  testWidgets('a tab says its count and whether it is picked, and reports a '
      'press', (tester) async {
    final handle = tester.ensureSemantics();
    final heard = <int>[];
    await _pump(tester, 0, onSelected: heard.add);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Newest')),
      isSemantics(isSelected: true, isButton: false, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Folders 3')),
      isSemantics(isSelected: false, hasTapAction: true),
    );
    await tester.tap(find.text('Folders'));
    expect(heard, [1]);
    handle.dispose();
  });

  testWidgets('holding a tab leaves just the tile, even on release', (
    tester,
  ) async {
    await _pump(tester, 0);
    final track = find.byType(CloudyTileTrack);
    final ground = boxesOf(tester, track).single;
    final finger = await tester.startGesture(
      tester.getCenter(find.text('Bin')),
    );
    await tester.pumpAndSettle();
    expect(boxesOf(tester, track), [ground]);
    await finger.up();
    await _pump(tester, 4);
    await tester.pump(const Duration(milliseconds: 48));
    final moving = boxesOf(tester, track).single;
    expect(moving.box.left, greaterThan(ground.box.left));
  });

  testWidgets('cancelling a slide gives the tile back without a pick', (
    tester,
  ) async {
    final heard = <int>[];
    await _pump(tester, 0, onSelected: heard.add);
    final first = _tile(tester);
    final finger = await tester.startGesture(
      tester.getCenter(find.text('Newest')),
    );
    await finger.moveTo(tester.getCenter(find.text('Bin')));
    await tester.pumpAndSettle();
    expect(_tile(tester).left, greaterThan(first.right));
    await finger.cancel();
    await tester.pumpAndSettle();
    expect(heard, isEmpty);
    expect(_tile(tester), first);
  });

  for (final from in ['Newest', 'Folders']) {
    testWidgets('sliding from $from picks on release only when the row fits', (
      tester,
    ) async {
      final heard = <int>[];
      await _pump(tester, 0, onSelected: heard.add);
      final first = _tile(tester);
      final finger = await tester.startGesture(
        tester.getCenter(find.text(from)),
      );
      final end = tester.getCenter(find.text('Bin'));
      await finger.moveTo(end);
      await tester.pumpAndSettle();
      expect(heard, isEmpty);
      expect(_tile(tester) == first, from != 'Newest');
      await finger.up();
      expect(heard, [4]);
      await tester.pumpAndSettle();
      expect(_tile(tester), first, reason: 'the app kept its pick');

      heard.clear();
      await _pump(tester, 0, width: 240, onSelected: heard.add);
      await tester.pumpAndSettle();
      final word = find.text(from);
      final start = tester.getCenter(word);
      await tester.dragFrom(start, const Offset(-90, 0));
      await tester.pumpAndSettle();
      expect(tester.getCenter(word).dx, lessThan(start.dx));
      expect(heard, isEmpty);
    });
  }

  testWidgets('another pick on the way sends the tile on from where it stands '
      'at the speed it has', (tester) async {
    await _pump(tester, 0);
    final first = _tile(tester);
    await _pump(tester, 1);
    const frame = Duration(milliseconds: 16);
    await tester.pump(frame * 5);
    await _pump(tester, 0);
    final turned = glideFrom(travelSpring, 0, 1, 0, frame * 5);
    for (var i = 1; i < 12; i++) {
      await tester.pump(frame);
      final at = glideFrom(travelSpring, turned.at, 0, turned.speed, frame * i);
      final next =
          tester.getRect(find.text('Folders')).left -
          tester.getRect(find.text('Newest')).left;
      expect(
        _tile(tester).left - first.left,
        closeTo(next * at.at, 0.1),
        reason: '$i',
      );
    }
    await tester.pumpAndSettle();
    expect(_tile(tester), first);
  });

  for (final direction in TextDirection.values) {
    testWidgets('the picked tab is in sight where not all of them fit, '
        '${direction.name}', (tester) async {
      await _pump(tester, 4, width: 240, direction: direction);
      await tester.pumpAndSettle();
      final row = tester.getRect(find.byType(CloudyTabs));
      for (final (picked, name) in [(4, 'Bin'), (0, 'Newest'), (2, 'Shared')]) {
        await _pump(tester, picked, width: 240, direction: direction);
        await tester.pumpAndSettle();
        final word = tester.getRect(find.textContaining(name));
        expect(word.left, greaterThanOrEqualTo(row.left), reason: name);
        expect(word.right, lessThanOrEqualTo(row.right), reason: name);
      }
    });
  }
}
