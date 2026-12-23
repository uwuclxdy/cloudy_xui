// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyCodeField's look: the rules, caret and glyphs as painted, the gaps,
// the control ladder, the 44 a cell's width cap, the error and busy lines with
// the glyph centred on a wrapped message and the slot growing to it, the tint
// clock and the kept fades, the caret's blink and its reduced-motion rest,
// ambient text settings, the debug report for groups that miss the length,
// every length and group size at 320 wide and text scale 2.0, and intrinsics
// against the layout.
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/code_field.dart'
    show RenderCloudyCodeCells, RenderCloudyCodeFieldBody;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/oklab.dart';
import 'helpers/os_flags.dart';

const String _code = 'K7M4Q9TX';
const String _error = 'That code expired. Ask the computer for a new one.';

/// The cells' left edges at 320 wide, two groups of four: each cell
/// (320 - 3 * 4 * 2 - 12) / 8 = 35.5 wide, 4 apart in a group, 12 between.
const List<double> _lefts = [0, 39.5, 79, 118.5, 166, 205.5, 245, 284.5];
const double _cellWidth = 35.5;

Finder get _box => find.byKey(const ValueKey('cloudyCodeBox'));
Finder get _cells => find.byKey(const ValueKey('cloudyCodeCells'));

Widget _app(
  Widget field, {
  TargetPlatform platform = TargetPlatform.macOS,
  double width = 320,
  TextScaler scaler = TextScaler.noScaling,
  bool reduce = false,
  bool bold = false,
}) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: platform),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      textScaler: scaler,
      disableAnimations: reduce || MediaQuery.disableAnimationsOf(context),
      boldText: bold,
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
  TextEditingController? controller, {
  String? errorText,
  bool busy = false,
  FocusNode? focusNode,
  int length = 8,
  List<int>? groups = const [4, 4],
}) => CloudyCodeField(
  length: length,
  groups: groups,
  semanticLabel: 'Pairing code',
  errorText: errorText,
  busy: busy,
  controller: controller,
  focusNode: focusNode,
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

/// The caret bar in cell [i] standing empty: 2 wide on the cell's centre,
/// 16 x 1.2 = 19.2 tall, its foot 5 above the 2px rule's top (36 - 2 - 5).
Rect _emptyCaret(int i, {double height = 36}) => Rect.fromLTWH(
  _lefts[i] + _cellWidth / 2 - 1,
  height - 2 - 5 - 19.2,
  2,
  19.2,
);

/// The paint calls of the eight rules at 36 tall, every one at rest but
/// [current], then the caret bar when given. A pattern names every
/// `drawRect` in order: the matcher checks each one it meets.
PaintPattern _painted({int? current, Rect? caret}) {
  final pattern = paints;
  for (final (i, left) in _lefts.indexed) {
    final width = i == current ? 2.0 : 1.0;
    pattern.rect(
      rect: Rect.fromLTWH(left, 36 - width, _cellWidth, width),
      color: i == current ? cloudyMocha.accent : cloudyMocha.text4,
    );
  }
  if (caret != null) pattern.rect(rect: caret, color: cloudyMocha.text);
  return pattern;
}

void main() {
  testWidgets('at rest each cell stands over a 1px text4 rule, 4 apart in a '
      'group and 12 between groups, with no box and no fill', (tester) async {
    await tester.pumpWidget(_app(_field(_controller(_code))));
    final render = _render(tester);
    expect(render.size, const Size(320, 36));
    expect(render, _painted());
    expect(render, paintsExactlyCountTimes(#drawRect, 8));
    expect(render, paintsExactlyCountTimes(#drawRRect, 0));
    expect(render, paintsExactlyCountTimes(#drawParagraph, 8));
    for (var i = 0; i < 8; i++) {
      expect(render.cellRect(i), Rect.fromLTWH(_lefts[i], 0, _cellWidth, 36));
    }
    expect(render.caretRect, isNull);
  });

  testWidgets('the glyphs are JetBrains Mono 16, 500, tabular, in text, '
      'centred in their cells, whatever text style the app sets around '
      'them', (tester) async {
    await tester.pumpWidget(
      _app(
        DefaultTextStyle(
          style: const TextStyle(
            fontSize: 30,
            letterSpacing: 5,
            color: Color(0xFFFF0000),
            decoration: TextDecoration.underline,
            fontStyle: FontStyle.italic,
          ),
          child: _field(_controller(_code)),
        ),
      ),
    );
    final render = _render(tester);
    for (var i = 0; i < 8; i++) {
      final style = render.glyphStyle(i)!;
      expect(style.fontFamily, CloudyType.monoFamily);
      expect(style.fontSize, 16);
      expect(style.fontWeight, FontWeight.w500);
      expect(style.fontFeatures, CloudyType.tnum);
      expect(style.color, cloudyMocha.text);
      expect(style.letterSpacing, isNull);
      expect(style.decoration, isNull);
      expect(style.fontStyle, isNull);
      final glyph = render.glyphRect(i)!;
      expect(glyph.center.dx, moreOrLessEquals(_lefts[i] + _cellWidth / 2));
      // Its line box's foot shares the caret's: 5 above the 2px rule.
      expect(glyph.bottom, moreOrLessEquals(29));
    }
  });

  testWidgets('bold text bolds the glyphs', (tester) async {
    await tester.pumpWidget(_app(_field(_controller(_code)), bold: true));
    expect(_render(tester).glyphStyle(0)!.fontWeight, FontWeight.bold);
  });

  testWidgets('the current cell is a 2px accent rule with the caret bar, '
      '2 x 19.2 in text, standing 5 above it', (tester) async {
    final c = _controller('K7M');
    await tester.pumpWidget(_app(_field(c)));
    await _focus(tester);
    final render = _render(tester);
    expect(render.rule(3), (color: cloudyMocha.accent, width: 2.0));
    for (final i in [0, 1, 2, 4, 5, 6, 7]) {
      expect(render.rule(i), (color: cloudyMocha.text4, width: 1.0));
    }
    expect(render.caretRect, _emptyCaret(3));
    expect(render, _painted(current: 3, caret: _emptyCaret(3)));
  });

  testWidgets('a caret before a typed character stands left of its glyph; a '
      'full focused code draws it after the last character', (tester) async {
    final c = _controller(_code);
    await tester.pumpWidget(_app(_field(c)));
    await _focus(tester);
    final render = _render(tester);
    expect(c.selection, const TextSelection.collapsed(offset: 8));
    expect(render.rule(7), (color: cloudyMocha.accent, width: 2.0));
    var caret = render.caretRect!;
    expect(caret.left, greaterThan(render.glyphRect(7)!.right));
    expect(caret.right, lessThanOrEqualTo(render.cellRect(7).right));
    expect(caret.size, const Size(2, 19.2));
    c.selection = const TextSelection.collapsed(offset: 2);
    await tester.pumpAndSettle();
    expect(render.rule(2), (color: cloudyMocha.accent, width: 2.0));
    expect(render.rule(7), (color: cloudyMocha.text4, width: 1.0));
    caret = render.caretRect!;
    expect(caret.right, lessThan(render.glyphRect(2)!.left));
    expect(caret.left, greaterThanOrEqualTo(render.cellRect(2).left));
  });

  testWidgets('a selection lights every cell it holds and draws no caret', (
    tester,
  ) async {
    final c = _controller(_code);
    await tester.pumpWidget(_app(_field(c)));
    await _focus(tester);
    c.selection = const TextSelection(baseOffset: 1, extentOffset: 4);
    await tester.pumpAndSettle();
    final render = _render(tester);
    for (var i = 0; i < 8; i++) {
      expect(
        render.rule(i),
        i >= 1 && i < 4
            ? (color: cloudyMocha.accent, width: 2.0)
            : (color: cloudyMocha.text4, width: 1.0),
        reason: 'cell $i',
      );
    }
    expect(render.caretRect, isNull);
  });

  testWidgets('error turns every rule danger, the current one 2px, and shows '
      'the message line in danger with the danger glyph', (tester) async {
    final c = _controller('K7M');
    await tester.pumpWidget(_app(_field(c, errorText: _error)));
    await _focus(tester);
    final render = _render(tester);
    for (var i = 0; i < 8; i++) {
      expect(render.rule(i), (
        color: cloudyMocha.danger,
        width: i == 3 ? 2.0 : 1.0,
      ), reason: 'cell $i');
    }
    final text = tester.renderObject<RenderParagraph>(find.text(_error));
    expect(text.text.style!.color, cloudyMocha.danger);
    final glyph = find.byWidgetPredicate(
      (w) => w is CloudyIcon && w.icon == CloudyIcons.error,
    );
    expect(glyph, findsOneWidget);
    expect(IconTheme.of(tester.element(glyph)).color, cloudyMocha.danger);
    expect(
      tester.getTopLeft(find.text(_error)).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(_box).dy),
    );
  });

  testWidgets('the message line keeps its own type under the app text style', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        DefaultTextStyle(
          style: const TextStyle(
            letterSpacing: 5,
            decoration: TextDecoration.underline,
          ),
          child: _field(_controller(''), errorText: _error),
        ),
      ),
    );
    final style = tester
        .renderObject<RenderParagraph>(find.text(_error))
        .text
        .style!;
    expect(style.letterSpacing ?? 0, 0);
    expect(style.decoration ?? TextDecoration.none, TextDecoration.none);
    expect(style.fontSize, 12);
  });

  testWidgets('busy keeps the characters and shows the small spinner in the '
      "message line's slot", (tester) async {
    await tester.pumpWidget(
      _app(_field(_controller(_code), busy: true), reduce: true),
    );
    await tester.pumpAndSettle();
    final render = _render(tester);
    for (var i = 0; i < 8; i++) {
      expect(render.glyphRect(i), isNotNull);
    }
    final spinner = find.byType(CloudySpinner);
    expect(spinner, findsOneWidget);
    expect(
      tester.widget<CloudySpinner>(spinner).variant,
      CloudySpinnerVariant.standalone,
    );
    expect(
      tester.getTopLeft(spinner).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(_box).dy),
    );
    expect(tester.getTopLeft(spinner).dx, tester.getTopLeft(_box).dx);
  });

  testWidgets('busy fades the caret out on the tint clock and back on leaving '
      'busy, and the keyboard stays up', (tester) async {
    final c = _controller('K7M');
    final node = FocusNode();
    addTearDown(node.dispose);
    Widget app({required bool busy}) =>
        _app(_field(c, busy: busy, focusNode: node));
    await tester.pumpWidget(app(busy: false));
    await _focus(tester);
    expect(_render(tester).caretOpacity, 1);
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.pumpWidget(app(busy: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(_render(tester).caretOpacity, inExclusiveRange(0, 1));
    await tester.pump(const Duration(milliseconds: 60));
    expect(_render(tester).caretOpacity, 0);
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.pumpWidget(app(busy: false));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(_render(tester).caretOpacity, inExclusiveRange(0, 1));
    await tester.pump(const Duration(milliseconds: 60));
    expect(_render(tester).caretOpacity, 1);
  });

  testWidgets('busy over an error keeps every rule danger and yields the '
      'message slot to the spinner', (tester) async {
    await tester.pumpWidget(
      _app(_field(_controller('K7M'), errorText: _error, busy: true)),
    );
    await tester.pump();
    final render = _render(tester);
    for (var i = 0; i < 8; i++) {
      expect(render.rule(i).color, cloudyMocha.danger, reason: 'cell $i');
    }
    expect(find.byType(CloudySpinner), findsOneWidget);
    expect(
      tester
          .renderObject<RenderAnimatedOpacity>(
            find
                .ancestor(
                  of: find.text(_error),
                  matching: find.byWidgetPredicate((w) => w is AnimatedOpacity),
                )
                .first,
          )
          .opacity
          .value,
      0,
    );
  });

  testWidgets('a message that wraps grows its slot on the height motion', (
    tester,
  ) async {
    final c = _controller('K7M');
    double height() => tester.getSize(find.byType(CloudyCodeField)).height;
    await tester.pumpWidget(_app(_field(c), width: 300));
    await tester.pumpAndSettle();
    final oneLine = height();
    await tester.pumpWidget(_app(_field(c, errorText: _error), width: 300));
    await tester.pump();
    // The run starts from the height the slot had, on the near clock.
    expect(height(), moreOrLessEquals(oneLine));
    await tester.pump(const Duration(milliseconds: 90));
    final mid = height();
    expect(mid, greaterThan(oneLine));
    await tester.pumpAndSettle();
    final wrapped = height();
    expect(wrapped, greaterThan(mid));
    // The message took a second line's room, no more.
    expect(wrapped - oneLine, lessThan(2 * 19 + 1));
  });

  testWidgets('reduced motion snaps the message height and keeps its fade', (
    tester,
  ) async {
    final c = _controller('K7M');
    double height() => tester.getSize(find.byType(CloudyCodeField)).height;
    await tester.pumpWidget(_app(_field(c), width: 300, reduce: true));
    await tester.pumpAndSettle();
    final oneLine = height();
    await tester.pumpWidget(
      _app(_field(c, errorText: _error), width: 300, reduce: true),
    );
    await tester.pump();
    await tester.pump();
    final snapped = height();
    expect(snapped, greaterThan(oneLine));
    await tester.pump(const Duration(milliseconds: 60));
    expect(
      tester
          .renderObject<RenderAnimatedOpacity>(
            find
                .ancestor(
                  of: find.text(_error),
                  matching: find.byWidgetPredicate((w) => w is AnimatedOpacity),
                )
                .first,
          )
          .opacity
          .value,
      inExclusiveRange(0, 1),
    );
    expect(height(), snapped);
  });

  testWidgets('a message that wraps centres the danger glyph on its text '
      'block', (tester) async {
    const long =
        'That code expired. Ask the computer for a new one. Type a fresh one '
        'from the screen.';
    for (final (scale, rtl) in [
      (1.0, false),
      (2.0, false),
      (3.0, false),
      (2.0, true),
    ]) {
      final reason = '${scale}x ${rtl ? 'rtl' : 'ltr'}';
      Widget field = _field(_controller('K7M'), errorText: long);
      if (rtl) {
        field = Directionality(textDirection: TextDirection.rtl, child: field);
      }
      await tester.pumpWidget(
        _app(field, width: 360, scaler: TextScaler.linear(scale)),
      );
      await tester.pumpAndSettle();
      final paragraph = tester.renderObject<RenderParagraph>(find.text(long));
      final tops = {
        for (final box in paragraph.getBoxesForSelection(
          const TextSelection(baseOffset: 0, extentOffset: long.length),
        ))
          box.top.roundToDouble(),
      };
      expect(tops.length, greaterThanOrEqualTo(2), reason: 'wraps: $reason');
      final text = tester.getRect(find.text(long));
      final glyph = tester.getRect(
        find.byWidgetPredicate(
          (w) => w is CloudyIcon && w.icon == CloudyIcons.error,
        ),
      );
      expect(
        glyph.center.dy,
        moreOrLessEquals(text.center.dy, epsilon: 0.5),
        reason: reason,
      );
      if (rtl) {
        expect(glyph.center.dx, greaterThan(text.center.dx), reason: reason);
      }
    }
  });

  testWidgets('the height is the control ladder: 36 fine, 36 on iOS and '
      'Android', (tester) async {
    for (final (platform, height) in [
      (TargetPlatform.macOS, 36.0),
      (TargetPlatform.windows, 36.0),
      (TargetPlatform.iOS, 36.0),
      (TargetPlatform.android, 36.0),
    ]) {
      await tester.pumpWidget(
        _app(_field(_controller('')), platform: platform),
      );
      // The theme's own lerp carries the old platform until it settles.
      await tester.pumpAndSettle();
      expect(tester.getSize(_box).height, height, reason: platform.name);
    }
  });

  testWidgets('text scale grows the field so no character is cut', (
    tester,
  ) async {
    for (final (scale, height) in [
      (1.0, 36.0),
      // 16 x 2 x 1.2 + 2 + 5: the line, the current rule, the caret's rise.
      (2.0, 45.4),
      (3.0, 64.6),
    ]) {
      final c = _controller(_code);
      await tester.pumpWidget(
        _app(_field(c), scaler: TextScaler.linear(scale)),
      );
      await _focus(tester);
      final render = _render(tester);
      // The test engine lays a line box out on a whole pixel (57.6 as 58.0
      // at 3.0x, measured 2026-11-25), so the field may stand up to a pixel
      // taller than the line's own height asks.
      expect(
        render.size.height,
        inInclusiveRange(height - 1e-6, height + 1),
        reason: '$scale',
      );
      expect(render.caretRect!.top, greaterThanOrEqualTo(0), reason: '$scale');
      for (var i = 0; i < 8; i++) {
        final glyph = render.glyphRect(i)!;
        expect(glyph.top, greaterThanOrEqualTo(-1e-6), reason: '$scale $i');
        expect(glyph.left, greaterThanOrEqualTo(render.cellRect(i).left));
        expect(glyph.right, lessThanOrEqualTo(render.cellRect(i).right));
      }
    }
  });

  testWidgets('groups that do not sum to the length report a FlutterError in '
      'debug and lay out as one group', (tester) async {
    await tester.pumpWidget(
      _app(_field(_controller(''), groups: const [4, 3])),
    );
    final error = tester.takeException();
    expect(error, isA<FlutterError>());
    expect('$error', contains('groups'));
    // One group: (320 - 7 * 4) / 8 = 36.5 each, 4 apart.
    final render = _render(tester);
    expect(render.cellRect(4).left, 4 * 40.5);
    expect(render.cellRect(7).right, 320);
    // A size under 1 is refused too, not a zero-width group.
    await tester.pumpWidget(
      _app(_field(_controller(''), groups: const [0, 8])),
    );
    final zero = tester.takeException();
    expect(zero, isA<FlutterError>());
    expect('$zero', contains('groups'));
    expect(_render(tester).cellRect(7).right, 320);
    // A rebuild holding the same refused groups reports nothing more.
    await tester.pumpWidget(
      _app(_field(_controller(''), groups: const [0, 8])),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('every length 1-12 in groups of 1-6 lays out at 320 wide and '
      'text scale 2.0 with no overflow and no character cut', (tester) async {
    final shapes = <(int, List<int>)>[];
    for (var length = 1; length <= 12; length++) {
      for (final size in [1, 2, 3, 4, 5, 6]) {
        final groups = [
          for (var left = length; left > 0; left -= size) math.min(left, size),
        ];
        shapes.add((length, groups));
      }
    }
    for (final (length, groups) in shapes) {
      await tester.pumpWidget(
        _app(
          _field(_controller('W' * length), length: length, groups: groups),
          scaler: const TextScaler.linear(2),
        ),
      );
      expect(tester.takeException(), isNull, reason: '$length $groups');
      final render = _render(tester);
      // The slot fills to 320 until the 44 a cell's cap stops it.
      final gaps =
          [for (final size in groups) (size - 1) * CloudySpace.s1]
              .fold<double>(0, (sum, gap) => sum + gap) +
          (groups.length - 1) * CloudySpace.s3;
      expect(
        render.size.width,
        math.min(320, gaps + length * CloudyControls.lg),
        reason: '$length $groups',
      );
      for (var i = 0; i < length; i++) {
        final cell = render.cellRect(i);
        final glyph = render.glyphRect(i)!;
        expect(cell.right, lessThanOrEqualTo(320 + 1e-6));
        expect(
          glyph.left,
          greaterThanOrEqualTo(cell.left - 1e-6),
          reason: '$length $groups cell $i',
        );
        expect(
          glyph.right,
          lessThanOrEqualTo(cell.right + 1e-6),
          reason: '$length $groups cell $i',
        );
      }
    }
  });

  testWidgets('a bounded slot fills its width up to 44 a cell, and the field '
      'then rests at its natural width, start-aligned', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
        home: Scaffold(
          body: Align(
            alignment: AlignmentDirectional.topStart,
            child: SizedBox(
              width: 1280,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [_field(_controller(_code), errorText: _error)],
              ),
            ),
          ),
        ),
      ),
    );
    final render = _render(tester);
    // (4 - 1) * 4 twice inside the groups, 12 between them, then 8 cells of
    // 44: the slot is wider than the field, so the field stops here.
    expect(render.size.width, 24 + 12 + 8 * CloudyControls.lg);
    expect(render.cellRect(0).left, 0);
    for (var i = 0; i < 8; i++) {
      expect(render.cellRect(i).width, moreOrLessEquals(CloudyControls.lg));
      if (i == 0) continue;
      final gap = i == 4 ? CloudySpace.s3 : CloudySpace.s1;
      expect(
        render.cellRect(i).left,
        moreOrLessEquals(render.cellRect(i - 1).right + gap, epsilon: 1e-6),
        reason: 'cell $i',
      );
    }
    final field = tester.getRect(find.byType(CloudyCodeField));
    expect(field.width, 24 + 12 + 8 * CloudyControls.lg);
    expect(field.left, tester.getRect(_cells).left);
    // The message line stays under the field, never past its end.
    expect(
      tester.getRect(find.text(_error)).right,
      lessThanOrEqualTo(field.right + 1e-6),
    );
  });

  testWidgets("a tight wide slot keeps the message at the cells' width; "
      "under RTL the field's content starts at the slot's right", (
    tester,
  ) async {
    // flutter_test's view is 800 wide: widen it so the 1280 slot fits.
    tester.view
      ..physicalSize = const Size(1280, 600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Widget slot(Widget field, {TextDirection direction = TextDirection.ltr}) =>
        MaterialApp(
          theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
          home: Directionality(
            textDirection: direction,
            child: Scaffold(
              body: Center(child: SizedBox(width: 1280, child: field)),
            ),
          ),
        );
    await tester.pumpWidget(
      slot(_field(_controller(_code), errorText: _error)),
    );
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byType(CloudyCodeField)).width, 1280);
    final cells = tester.getRect(_cells);
    expect(cells.width, 388);
    // The message ends with the cells, never at the slot's end.
    expect(
      tester.getRect(find.text(_error)).right,
      moreOrLessEquals(cells.right, epsilon: 1e-6),
    );
    await tester.pumpWidget(
      slot(
        _field(_controller(_code), errorText: _error),
        direction: TextDirection.rtl,
      ),
    );
    await tester.pumpAndSettle();
    final rtlCells = tester.getRect(_cells);
    expect(rtlCells.left, moreOrLessEquals(1280 - 388));
    expect(rtlCells.right, moreOrLessEquals(1280));
    expect(
      tester.getRect(find.text(_error)).left,
      moreOrLessEquals(rtlCells.left, epsilon: 1e-6),
    );
    final glyph = tester.getRect(
      find.byWidgetPredicate(
        (w) => w is CloudyIcon && w.icon == CloudyIcons.error,
      ),
    );
    expect(glyph.left, greaterThanOrEqualTo(rtlCells.left));
    expect(glyph.right, lessThanOrEqualTo(rtlCells.right));
    // The busy spinner sits at the field's start too, the right under RTL.
    await tester.pumpWidget(
      slot(
        _field(_controller(_code), busy: true),
        direction: TextDirection.rtl,
      ),
    );
    await tester.pump();
    final spinner = tester.getRect(find.byType(CloudySpinner));
    expect(spinner.right, moreOrLessEquals(rtlCells.right));
    expect(spinner.left, greaterThanOrEqualTo(rtlCells.left));
  });

  testWidgets("with no width given the message takes the cells' natural "
      'width', (tester) async {
    const long =
        'That code expired. Ask the computer for a new one. Type a fresh one '
        'from the screen.';
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
        home: Scaffold(
          body: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: _field(_controller(_code), errorText: long),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final render = _render(tester);
    expect(render.size.width, render.getMaxIntrinsicWidth(double.infinity));
    expect(
      tester.getRect(find.text(long)).right,
      moreOrLessEquals(render.size.width, epsilon: 1e-6),
    );
  });

  testWidgets('with no width given each cell takes CloudyControls.md', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
        home: Scaffold(
          body: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: _field(_controller(_code)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // (4 - 1) * 4 twice inside the groups, 12 between them, then 8 cells of
    // the md rung.
    expect(_render(tester).size.width, 24 + 12 + 8 * CloudyControls.md);
  });

  testWidgets('IntrinsicWidth around an error never widens the field past '
      'its cells', (tester) async {
    const long =
        'That code expired. Ask the computer for a new one, then type the '
        'fresh one from the screen.';
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 400,
              child: Align(
                alignment: Alignment.topLeft,
                child: IntrinsicWidth(
                  child: _field(_controller(_code), errorText: long),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final field = tester.getRect(find.byType(CloudyCodeField));
    expect(field.width, 24 + 12 + 8 * CloudyControls.lg);
    expect(tester.getRect(_cells).width, field.width);
  });

  testWidgets('clearing the error shrinks the slot back on the height motion', (
    tester,
  ) async {
    final c = _controller('K7M');
    double height() => tester.getSize(find.byType(CloudyCodeField)).height;
    await tester.pumpWidget(_app(_field(c), width: 300));
    await tester.pumpAndSettle();
    final oneLine = height();
    await tester.pumpWidget(_app(_field(c, errorText: _error), width: 300));
    await tester.pumpAndSettle();
    final wrapped = height();
    expect(wrapped, greaterThan(oneLine));
    await tester.pumpWidget(_app(_field(c), width: 300));
    await tester.pump();
    expect(
      height(),
      moreOrLessEquals(wrapped),
      reason: 'the fade-out holds it',
    );
    await tester.pump(const Duration(milliseconds: 60));
    expect(
      find.text(_error),
      findsOneWidget,
      reason: 'the message stays mounted to fade, no hard cut',
    );
    expect(
      tester
          .renderObject<RenderAnimatedOpacity>(
            find
                .ancestor(
                  of: find.text(_error),
                  matching: find.byWidgetPredicate((w) => w is AnimatedOpacity),
                )
                .first,
          )
          .opacity
          .value,
      inExclusiveRange(0, 1),
    );
    final heights = <double>[];
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      heights.add(height());
    }
    expect(heights.last, moreOrLessEquals(oneLine));
    expect(
      heights.any((h) => h > oneLine + 0.5 && h < wrapped - 0.5),
      isTrue,
      reason: 'the shrink runs between its two heights',
    );
  });

  testWidgets('a message taller than its slot paints clipped to the slot', (
    tester,
  ) async {
    final c = _controller('K7M');
    await tester.pumpWidget(_app(_field(c), width: 300));
    await tester.pumpAndSettle();
    await tester.pumpWidget(_app(_field(c, errorText: _error), width: 300));
    await tester.pump();
    final body = tester.renderObject<RenderCloudyCodeFieldBody>(
      find.byType(CloudyCodeField),
    );
    final cells = _render(tester).size.height;
    final shown = body.size.height - cells;
    final message = tester.getRect(find.text(_error)).height;
    expect(shown, lessThan(message), reason: 'the message outruns its slot');
    expect(
      body,
      paints..clipRect(rect: Rect.fromLTWH(0, cells, body.size.width, shown)),
    );
  });

  testWidgets('focus tints the current rule on CloudyMotion.tint in Oklab', (
    tester,
  ) async {
    final c = _controller('K7M');
    await tester.pumpWidget(_app(_field(c)));
    await tester.showKeyboard(find.byType(CloudyCodeField));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final rule = _render(tester).rule(3);
    final t = CloudyMotion.standard.transform(0.5);
    expectWithinLevel(
      rule.color,
      oklabLerp(cloudyMocha.text4, cloudyMocha.accent, t),
    );
    expect(rule.width, moreOrLessEquals(1 + t));
    await tester.pump(const Duration(milliseconds: 60));
    expect(_render(tester).rule(3), (color: cloudyMocha.accent, width: 2.0));
  });

  testWidgets('errorText arriving tints every rule to danger on the tint '
      'clock', (tester) async {
    final c = _controller('K7M');
    await tester.pumpWidget(_app(_field(c)));
    await tester.pumpWidget(_app(_field(c, errorText: _error)));
    // A clock's first tick lands on the frame after the build that starts it.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final t = CloudyMotion.standard.transform(0.5);
    expectWithinLevel(
      _render(tester).rule(0).color,
      oklabLerp(cloudyMocha.text4, cloudyMocha.danger, t),
    );
  });

  for (final osFlag in [false, true]) {
    testWidgets('the message and the spinner arrive on a kept fade under '
        'reduced motion${osFlag ? ' and the OS flag' : ''}', (tester) async {
      if (osFlag) osRemoveAnimations(tester);
      final c = _controller('K7M');
      await tester.pumpWidget(_app(_field(c), reduce: true));
      await tester.pumpWidget(_app(_field(c, errorText: _error), reduce: true));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      double opacityAbove(Finder f) => tester
          .renderObject<RenderAnimatedOpacity>(
            find
                .ancestor(
                  of: f,
                  matching: find.byWidgetPredicate((w) => w is AnimatedOpacity),
                )
                .first,
          )
          .opacity
          .value;
      final message = opacityAbove(find.text(_error));
      expect(message, greaterThan(0));
      expect(message, lessThan(1));
      // The rules' tint is a colour change, kept whole too.
      expectWithinLevel(
        _render(tester).rule(0).color,
        oklabLerp(
          cloudyMocha.text4,
          cloudyMocha.danger,
          CloudyMotion.standard.transform(0.5),
        ),
      );
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        _app(_field(c, errorText: _error, busy: true), reduce: true),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final spinner = opacityAbove(find.byType(CloudySpinner));
      expect(spinner, greaterThan(0));
      expect(spinner, lessThan(1));
      await tester.pumpAndSettle();
    });
  }

  testWidgets('the caret blinks on a 1s period, on opacity only', (
    tester,
  ) async {
    final c = _controller('K7M');
    await tester.pumpWidget(_app(_field(c)));
    await _focus(tester);
    // A caret move restarts the blink at a known instant.
    c.selection = const TextSelection.collapsed(offset: 2);
    await tester.pump();
    final render = _render(tester);
    final caret = render.caretRect;
    expect(render.caretOpacity, 1);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 60));
    expect(render.caretOpacity, greaterThan(0));
    expect(render.caretOpacity, lessThan(1));
    await tester.pump(const Duration(milliseconds: 100));
    expect(render.caretOpacity, 0);
    expect(render, paintsExactlyCountTimes(#drawRect, 8));
    expect(render.caretRect, caret);
    await tester.pump(const Duration(milliseconds: 340));
    await tester.pump(const Duration(milliseconds: 200));
    expect(render.caretOpacity, 1);
    expect(render, _painted(current: 2, caret: caret));
  });

  testWidgets('Reduce Motion turning on mid-blink shows the caret and holds '
      'it', (tester) async {
    final c = _controller('K7M');
    await tester.pumpWidget(_app(_field(c)));
    await _focus(tester);
    c.selection = const TextSelection.collapsed(offset: 2);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 200));
    expect(_render(tester).caretOpacity, 0);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(reduceMotion: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pump();
    expect(_render(tester).caretOpacity, 1);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 250));
      expect(_render(tester).caretOpacity, 1, reason: '${i * 250}ms');
    }
  });

  testWidgets('an edit shows the caret again at once', (tester) async {
    final c = _controller('K7');
    await tester.pumpWidget(_app(_field(c)));
    await _focus(tester);
    c.selection = const TextSelection.collapsed(offset: 1);
    await tester.pump();
    // The hide starts on the frame after the 500ms tick.
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 200));
    expect(_render(tester).caretOpacity, 0);
    c.value = const TextEditingValue(
      text: 'K7M',
      selection: TextSelection.collapsed(offset: 3),
    );
    await tester.pump();
    expect(_render(tester).caretOpacity, 1);
  });

  for (final (name, setUp) in <(String, void Function(WidgetTester))>[
    ('reduced motion', (_) {}),
    (
      'iOS Reduce Motion',
      (tester) {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(reduceMotion: true);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
      },
    ),
    ('the OS remove-animations flag', osRemoveAnimations),
  ]) {
    testWidgets('the caret holds steady under $name', (tester) async {
      setUp(tester);
      final c = _controller('K7M');
      await tester.pumpWidget(
        _app(_field(c), reduce: name == 'reduced motion'),
      );
      await _focus(tester);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 250));
        expect(_render(tester).caretOpacity, 1, reason: '${i * 250}ms');
      }
    });
  }

  testWidgets('intrinsics and dry layout equal the laid-out size', (
    tester,
  ) async {
    for (final (error, busy, scaler) in [
      (null, false, TextScaler.noScaling),
      (_error, false, TextScaler.noScaling),
      (_error, false, const TextScaler.linear(2)),
      (null, true, TextScaler.noScaling),
    ]) {
      await tester.pumpWidget(
        _app(
          _field(_controller(_code), errorText: error, busy: busy),
          scaler: scaler,
          reduce: true,
        ),
      );
      await tester.pumpAndSettle();
      final field = tester.renderObject<RenderBox>(
        find.byType(CloudyCodeField),
      );
      final reason = '$error $busy $scaler';
      expect(field.getDryLayout(field.constraints), field.size, reason: reason);
      expect(
        field.getMinIntrinsicHeight(field.size.width),
        moreOrLessEquals(field.size.height),
        reason: reason,
      );
      expect(
        field.getMaxIntrinsicHeight(field.size.width),
        moreOrLessEquals(field.size.height),
        reason: reason,
      );
    }
    await tester.pumpWidget(
      _app(
        Align(
          alignment: Alignment.topLeft,
          child: IntrinsicWidth(child: _field(_controller(_code))),
        ),
        width: 400,
      ),
    );
    expect(tester.takeException(), isNull);
    final cells = _render(tester);
    expect(cells.size.width, cells.getMaxIntrinsicWidth(double.infinity));
    expect(
      cells.getDryLayout(const BoxConstraints(maxWidth: 200)),
      const Size(200, 36),
    );
  });
}
