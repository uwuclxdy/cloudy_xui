// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// What a code field shows: every sign is whole in its box at every length,
// width and text size and reads on it, the caret stands where the next one
// comes, and nothing of the way there costs a build.
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/code_cells.dart' show RenderCloudyCodeCells;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/contrast.dart';
import 'helpers/frame_counts.dart';
import 'helpers/os_flags.dart';

const String _code = 'K7M4Q9TX';
const String _error = 'That code expired. Ask the computer for a new one.';

Finder get _cells => find.byKey(const ValueKey('cloudyCodeCells'));

Widget _app(
  Widget field, {
  double width = 320,
  double scale = 1,
  bool reduce = false,
}) => MaterialApp(
  theme: buildCloudyTheme(),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      textScaler: TextScaler.linear(scale),
      disableAnimations: reduce || MediaQuery.disableAnimationsOf(context),
    ),
    child: child!,
  ),
  home: Scaffold(
    body: Center(
      child: SizedBox(width: width, child: field),
    ),
  ),
);

CloudyCodeField _field(
  TextEditingController controller, {
  String? errorText,
  bool busy = false,
  int length = 8,
  List<int>? groups = const [4, 4],
}) => CloudyCodeField(
  length: length,
  groups: groups,
  semanticLabel: 'Pairing code',
  errorText: errorText,
  busy: busy,
  controller: controller,
);

TextEditingController _controller(String text) {
  final controller = TextEditingController(text: text);
  addTearDown(controller.dispose);
  return controller;
}

RenderCloudyCodeCells _render(WidgetTester tester) =>
    tester.renderObject<RenderCloudyCodeCells>(_cells);

Future<void> _focus(WidgetTester tester) async {
  await tester.showKeyboard(find.byType(CloudyCodeField));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the caret stands in the box the next sign goes to, goes there '
      'with it, and costs no build on the way', (tester) async {
    final c = _controller('K7M');
    await tester.pumpWidget(_app(_field(c)));
    await _focus(tester);
    final render = _render(tester);
    expect(render.litOf(3), 1);
    expect(render.caretRect.center, render.cellRect(3).center);
    c.value = const TextEditingValue(
      text: 'K7M4',
      selection: TextSelection.collapsed(offset: 4),
    );
    await tester.pump();
    expect(render.caretRect.center, render.cellRect(3).center);
    expect(await costOf(tester, frames: 3), (builds: 0, layouts: 0));
    expect(
      render.caretRect.center.dx,
      inExclusiveRange(
        render.cellRect(3).center.dx,
        render.cellRect(4).center.dx + 0.01,
      ),
    );
    await tester.pumpAndSettle();
    expect(render.caretRect.center, render.cellRect(4).center);
    expect((render.litOf(3), render.litOf(4)), (0, 1));
  });

  test('every sign reads on the box behind it', () {
    for (final p in [cloudyMocha, cloudyLatte]) {
      for (final ground in [
        p.surface1,
        p.surface2,
        p.surface3,
        p.bg,
        p.dangerQuiet,
      ]) {
        expect(contrastRatio(p.text, ground), greaterThanOrEqualTo(4.5));
      }
      expect(contrastRatio(p.success, p.successQuiet), greaterThan(3));
    }
  });

  testWidgets('every length from 1 to 12 in groups of 1 to 6 keeps to its '
      'place with every sign whole, at any text size', (tester) async {
    for (final scale in [1.0, 1.3, 2.0, 3.0]) {
      for (final length in [1, 4, 6, 8, 12]) {
        for (final size in [1, 3, 6]) {
          final groups = [
            for (var left = length; left > 0; left -= size)
              math.min(left, size),
          ];
          final where = '$length in $groups at $scale';
          await tester.pumpWidget(
            _app(
              _field(_controller('W' * length), length: length, groups: groups),
              scale: scale,
            ),
          );
          expect(tester.takeException(), isNull, reason: where);
          final render = _render(tester);
          expect(render.size.width, lessThanOrEqualTo(320), reason: where);
          for (var i = 0; i < length; i++) {
            final box = render.cellRect(i);
            final sign = render.glyphRect(i)!;
            expect(
              box.contains(sign.topLeft) &&
                  box.contains(sign.bottomRight - const Offset(0.01, 0.01)),
              isTrue,
              reason: '$where, box $i: $sign in $box',
            );
          }
        }
      }
    }
  });

  testWidgets('groups that do not add up are reported once, and the boxes '
      'stand as one group', (tester) async {
    for (final groups in [
      const [4, 3],
      const [0, 8],
    ]) {
      await tester.pumpWidget(_app(_field(_controller(''), groups: groups)));
      expect('${tester.takeException()}', contains('groups $groups'));
      final render = _render(tester);
      expect(render.cellRect(4).left - render.cellRect(3).right, 4);
      await tester.pumpWidget(
        _app(_field(_controller(''), groups: [...groups])),
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('its words never make the field wider than its boxes, and start '
      'where they start, right to left as well', (tester) async {
    tester.view
      ..physicalSize = const Size(1280, 600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const wide = 24 + 16 + 8 * 60.0;
    for (final direction in TextDirection.values) {
      await tester.pumpWidget(
        _app(
          Directionality(
            textDirection: direction,
            child: _field(_controller(_code), errorText: _error * 2),
          ),
          width: 1280,
        ),
      );
      await tester.pumpAndSettle();
      final cells = tester.getRect(_cells);
      final words = tester.getRect(find.text(_error * 2));
      expect(cells.width, wide);
      expect(cells.left, direction == TextDirection.ltr ? 0 : 1280 - wide);
      expect(words.left, greaterThanOrEqualTo(cells.left));
      expect(words.right, lessThanOrEqualTo(cells.right + 1e-6));
    }
  });

  testWidgets('under reduced motion the caret stands still and is in the next '
      'box at once', (tester) async {
    osRemoveAnimations(tester);
    final c = _controller('K7M');
    await tester.pumpWidget(_app(_field(c), reduce: true));
    await _focus(tester);
    final render = _render(tester);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 250));
      expect(render.caretShown, 1, reason: '${i * 250} ms');
    }
    c.value = const TextEditingValue(
      text: 'K7M4',
      selection: TextSelection.collapsed(offset: 4),
    );
    await tester.pump();
    expect(render.caretRect.center, render.cellRect(4).center);
  });

  testWidgets('a parent that asks for its size gets the one it lays out at', (
    tester,
  ) async {
    for (final (error, scale) in [(null, 1.0), (_error, 1.0), (_error, 2.0)]) {
      await tester.pumpWidget(
        _app(_field(_controller(_code), errorText: error), scale: scale),
      );
      await tester.pumpAndSettle();
      final field = tester.renderObject<RenderBox>(
        find.byType(CloudyCodeField),
      );
      expect(field.getDryLayout(field.constraints), field.size);
      expect(
        field.getMaxIntrinsicHeight(field.size.width),
        moreOrLessEquals(field.size.height),
      );
    }
  });
}
