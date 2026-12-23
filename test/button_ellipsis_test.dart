// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyButton's long label: one line ending in `…` inside whatever room the
// button is given, at every size and variant, the button staying on the
// control ladder (coarse 36, fine 30 / 36 / 44) and a screen reader hearing
// the whole label. The phone case: `Switch to <a 20-char name>` beside
// `Save` on a 320 dp screen at text scale 2.0, where coarse draws 36 and the
// large size grows to its line.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/press.dart' show CloudyPress;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const String _name = 'abcdefghijklmnopqrst';
const String _long = 'Switch to $_name';

void _window(WidgetTester tester, double width) {
  tester.view
    ..physicalSize = Size(width, 640)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget _app(
  Widget child, {
  double scale = 2,
  TargetPlatform platform = TargetPlatform.android,
  TextDirection direction = TextDirection.ltr,
}) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: platform),
  builder: (context, page) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: Directionality(textDirection: direction, child: page!),
  ),
  home: Align(alignment: Alignment.topLeft, child: child),
);

/// The phone row: the long switch button gives way beside `Save`.
Widget _row({
  String label = _long,
  CloudyButtonSize size = CloudyButtonSize.sm,
}) => Row(
  children: [
    Flexible(
      child: CloudyButton(
        key: const ValueKey('long'),
        label: label,
        size: size,
        onPressed: () {},
      ),
    ),
    CloudyButton(
      key: const ValueKey('save'),
      label: 'Save',
      variant: CloudyButtonVariant.secondary,
      onPressed: () {},
    ),
  ],
);

RenderParagraph _paragraph(WidgetTester tester, String key) =>
    tester.renderObject<RenderParagraph>(
      find.descendant(
        of: find.byKey(ValueKey(key)),
        matching: find.byType(RichText),
      ),
    );

Rect _body(WidgetTester tester, String key) => tester.getRect(
  find.descendant(
    of: find.byKey(ValueKey(key)),
    matching: find.byKey(const ValueKey('cloudyButtonBody')),
  ),
);

/// The label's one line, laid out with no width limit: the height a
/// one-line label draws at.
double _oneLine(RenderParagraph paragraph) {
  final painter = TextPainter(
    text: paragraph.text,
    textScaler: paragraph.textScaler,
    textDirection: TextDirection.ltr,
  )..layout();
  final height = painter.height;
  painter.dispose();
  return height;
}

/// Expects [key]'s label drawn on one line ending in `…`, inside its box.
void _expectCut(WidgetTester tester, String key) {
  final paragraph = _paragraph(tester, key);
  expect(paragraph.maxLines, 1);
  expect(paragraph.overflow, TextOverflow.ellipsis);
  expect(paragraph.didExceedMaxLines, isTrue, reason: '$key is cut');
  // A fine small button's 28px content box is under one 2.0x line (28.8):
  // the line keeps the control's height rather than growing it.
  expect(paragraph.size.height, lessThanOrEqualTo(_oneLine(paragraph)));
  final label = paragraph.localToGlobal(Offset.zero) & paragraph.size;
  final body = _body(tester, key);
  expect(label.left, greaterThanOrEqualTo(body.left));
  expect(label.right, lessThanOrEqualTo(body.right));
}

// At the tests' 2.0x a phone draws every size 36 but the large one, whose
// 16px label at 1.2 lays out a 38 line (38.4, whole in the test font) inside
// its 1px edges.
double _ladder(TargetPlatform platform, CloudyButtonSize size) =>
    platform == TargetPlatform.android || platform == TargetPlatform.iOS
    ? (size == CloudyButtonSize.lg ? 40 : 36)
    : switch (size) {
        CloudyButtonSize.sm => 30,
        CloudyButtonSize.md => 36,
        CloudyButtonSize.lg => 44,
      };

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.macOS]) {
    testWidgets(
      '320 dp at 2.0x, ${platform.name}: the switch label ends in … beside '
      'Save, no overflow, both on the ladder',
      (tester) async {
        _window(tester, 320);
        await tester.pumpWidget(_app(_row(), platform: platform));
        expect(tester.takeException(), isNull);
        _expectCut(tester, 'long');
        expect(_paragraph(tester, 'save').didExceedMaxLines, isFalse);
        expect(
          _body(tester, 'long').height,
          _ladder(platform, CloudyButtonSize.sm),
        );
        expect(
          _body(tester, 'save').height,
          _ladder(platform, CloudyButtonSize.md),
        );
        expect(_body(tester, 'save').right, lessThanOrEqualTo(320));
      },
    );
  }

  testWidgets('the account card: a switch button in a 320 dp column at 2.0x '
      'ends in … with no overflow', (tester) async {
    _window(tester, 320);
    await tester.pumpWidget(
      _app(
        SizedBox(
          width: 320,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CloudyButton(
                key: const ValueKey('long'),
                label: _long,
                size: CloudyButtonSize.sm,
                onPressed: () {},
              ),
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    _expectCut(tester, 'long');
    expect(_body(tester, 'long').width, 320);
  });

  testWidgets('every size and variant, with and without a glyph, busy or '
      'not, coarse and fine: one line ending in …, on the ladder', (
    tester,
  ) async {
    _window(tester, 200);
    for (final platform in [TargetPlatform.android, TargetPlatform.macOS]) {
      for (final size in CloudyButtonSize.values) {
        for (final variant in CloudyButtonVariant.values) {
          for (final icon in [null, CloudyIcons.copy]) {
            for (final loading in [false, true]) {
              await tester.pumpWidget(
                _app(
                  SizedBox(
                    width: 200,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CloudyButton(
                          key: const ValueKey('long'),
                          label: _long,
                          size: size,
                          variant: variant,
                          icon: icon,
                          loading: loading,
                          onPressed: () {},
                        ),
                      ],
                    ),
                  ),
                  platform: platform,
                ),
              );
              // Past the theme's lerp; a busy spinner never settles.
              await tester.pump(const Duration(seconds: 1));
              final shape =
                  '${platform.name} ${size.name} ${variant.name} '
                  'icon: ${icon != null} loading: $loading';
              expect(tester.takeException(), isNull, reason: shape);
              _expectCut(tester, 'long');
              expect(
                _body(tester, 'long').height,
                _ladder(platform, size),
                reason: shape,
              );
            }
          }
        }
      }
    }
  });

  testWidgets('a screen reader hears the whole cut label', (tester) async {
    _window(tester, 320);
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(_row()));
    _expectCut(tester, 'long');
    final node = tester.getSemantics(
      find.descendant(
        of: find.byKey(const ValueKey('long')),
        matching: find.byType(CloudyPress),
      ),
    );
    expect(node.label, _long);
    expect(
      find.bySemanticsLabel(RegExp('…')),
      findsNothing,
      reason: 'no node reads the drawn cut',
    );
    handle.dispose();
  });

  testWidgets('a label that fits is drawn whole', (tester) async {
    _window(tester, 320);
    await tester.pumpWidget(_app(_row(label: 'Switch'), scale: 1));
    final paragraph = _paragraph(tester, 'long');
    expect(paragraph.didExceedMaxLines, isFalse);
    expect(
      paragraph.size.width,
      paragraph.getMaxIntrinsicWidth(double.infinity),
    );
  });

  testWidgets("an app's text defaults never reach the label's one line", (
    tester,
  ) async {
    _window(tester, 320);
    await tester.pumpWidget(
      _app(
        DefaultTextStyle(
          style: const TextStyle(letterSpacing: 3),
          maxLines: 3,
          overflow: TextOverflow.visible,
          child: _row(),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    _expectCut(tester, 'long');
  });

  for (final (script, label, natural) in const [
    ('CJK', '切り替え先: 東京本社の開発用アカウント', TextDirection.ltr),
    ('Hangul', '전환: 서울 본사 개발용 계정으로 바꾸기', TextDirection.ltr),
    ('Arabic', 'التبديل إلى حساب التطوير الرئيسي', TextDirection.rtl),
    (
      'emoji',
      'Switch to 👩‍👩‍👧‍👦🚀 team 🇯🇵 night shift',
      TextDirection.ltr,
    ),
  ]) {
    for (final direction in TextDirection.values) {
      testWidgets(
        '$script, ${direction.name}: the label ends in … with no overflow, '
        'the reader hears it whole',
        (tester) async {
          _window(tester, 320);
          final handle = tester.ensureSemantics();
          await tester.pumpWidget(
            _app(_row(label: label), direction: direction),
          );
          expect(tester.takeException(), isNull);
          _expectCut(tester, 'long');
          final paragraph = _paragraph(tester, 'long');
          expect(paragraph.textDirection, direction);
          // The cut falls at the logical end: in its own direction the
          // first cluster keeps its place at the line's start edge.
          if (direction == natural) {
            final first = paragraph
                .getBoxesForSelection(
                  TextSelection(
                    baseOffset: 0,
                    extentOffset: label.characters.first.length,
                  ),
                )
                .first;
            switch (direction) {
              case TextDirection.ltr:
                expect(first.left, 0);
              case TextDirection.rtl:
                expect(first.right, paragraph.size.width);
            }
          }
          expect(
            tester
                .getSemantics(
                  find.descendant(
                    of: find.byKey(const ValueKey('long')),
                    matching: find.byType(CloudyPress),
                  ),
                )
                .label,
            label,
          );
          handle.dispose();
        },
      );
    }
  }

  testWidgets("the reader's node stays on the button's box through a width "
      'change, a text-scale change and a live direction flip', (tester) async {
    final handle = tester.ensureSemantics();
    // [node]'s rect in the root's coordinates: every transform up the
    // semantics chain, never the node's own one level.
    Rect globalRect(SemanticsNode node) {
      var rect = node.rect;
      for (var at = node; at.parent != null; at = at.parent!) {
        final transform = at.transform;
        if (transform != null) {
          rect = MatrixUtils.transformRect(transform, rect);
        }
      }
      return rect;
    }

    Future<void> expectOnBox(String step) async {
      expect(tester.takeException(), isNull, reason: step);
      final press = find.descendant(
        of: find.byKey(const ValueKey('long')),
        matching: find.byType(CloudyPress),
      );
      final node = tester.getSemantics(press);
      final box = tester.renderObject<RenderBox>(press);
      final global = globalRect(node);
      expect(global.size, box.size, reason: step);
      expect(
        global.topLeft,
        offsetMoreOrLessEquals(box.localToGlobal(Offset.zero), epsilon: 1e-6),
        reason: step,
      );
      expect(node.label, _long, reason: step);
    }

    for (final (width, scale, direction) in const [
      (320.0, 1.0, TextDirection.ltr),
      (240.0, 1.0, TextDirection.ltr),
      (240.0, 2.0, TextDirection.ltr),
      (240.0, 2.0, TextDirection.rtl),
    ]) {
      _window(tester, width);
      await tester.pumpWidget(_app(_row(), scale: scale, direction: direction));
      await tester.pumpAndSettle();
      await expectOnBox('$width $scale ${direction.name}');
    }
    handle.dispose();
  });

  testWidgets("the button's dry layout is its wet layout, cut or whole", (
    tester,
  ) async {
    _window(tester, 320);
    for (final label in [_long, 'Switch']) {
      await tester.pumpWidget(_app(_row(label: label)));
      final box = tester.renderObject<RenderBox>(
        find.byKey(const ValueKey('long')),
      );
      expect(box.getDryLayout(box.constraints), box.size, reason: label);
    }
  });
}
