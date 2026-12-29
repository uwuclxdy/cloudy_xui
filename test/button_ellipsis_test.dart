// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyButton's long label: a second line, then `…`, inside whatever room the
// button is given, at every size and variant, the button as high as its lines
// and a screen reader hearing the whole label. The phone case: `Switch to <a
// 20-char name>` beside `Save` on a 320 dp screen at text scale 2.0.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/press.dart' show CloudyPress;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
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

/// Expects [key]'s label drawn on two lines, inside its box, the second one
/// ending in `…` where [cut].
void _expectTwoLines(WidgetTester tester, String key, {bool cut = false}) {
  final paragraph = _paragraph(tester, key);
  expect(paragraph.overflow, TextOverflow.ellipsis);
  expect(paragraph.didExceedMaxLines, cut, reason: '$key is cut');
  expect(
    paragraph.size.height,
    moreOrLessEquals(2 * _oneLine(paragraph), epsilon: 2),
  );
  final label = paragraph.localToGlobal(Offset.zero) & paragraph.size;
  final body = _body(tester, key);
  expect(label.left, greaterThanOrEqualTo(body.left));
  expect(label.right, lessThanOrEqualTo(body.right));
}

// At the tests' 2.0x: an 18px line for a small button and a 20px one for the
// others, twice as high, and the space above and below them.
double _high(CloudyButtonSize size, int lines) => switch (size) {
  CloudyButtonSize.sm => 36 * lines + 14,
  CloudyButtonSize.md => 40 * lines + 16,
  CloudyButtonSize.lg => 40 * lines + 20,
};

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.macOS]) {
    testWidgets(
      '320 dp at 2.0x, ${platform.name}: the switch label takes a second line '
      'beside Save, no overflow, both as high as their lines',
      (tester) async {
        _window(tester, 320);
        await tester.pumpWidget(_app(_row(), platform: platform));
        expect(tester.takeException(), isNull);
        _expectTwoLines(tester, 'long');
        expect(_paragraph(tester, 'save').didExceedMaxLines, isFalse);
        expect(_body(tester, 'long').height, _high(CloudyButtonSize.sm, 2));
        expect(_body(tester, 'save').height, _high(CloudyButtonSize.md, 1));
        expect(_body(tester, 'save').right, lessThanOrEqualTo(320));
      },
    );
  }

  testWidgets('the account card: a switch button in a 320 dp column at 2.0x '
      'says its whole label with no overflow', (tester) async {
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
    _expectTwoLines(tester, 'long');
    expect(_body(tester, 'long').width, lessThanOrEqualTo(320));
  });

  testWidgets('every size and variant, with and without a glyph, busy or '
      'not, coarse and fine: two lines ending in …, as high as they are', (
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
              // Past the theme's lerp; a busy spinner never rests.
              await tester.pump(const Duration(seconds: 1));
              final shape =
                  '${platform.name} ${size.name} ${variant.name} '
                  'icon: ${icon != null} loading: $loading';
              expect(tester.takeException(), isNull, reason: shape);
              _expectTwoLines(tester, 'long', cut: true);
              expect(
                _body(tester, 'long').height,
                _high(size, 2),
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
    _expectTwoLines(tester, 'long');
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

  testWidgets('a label that two lines can hold loses no letter', (
    tester,
  ) async {
    for (final width in [140.0, 130.0, 120.0]) {
      _window(tester, width);
      await tester.pumpWidget(
        _app(
          scale: 1,
          CloudyButton(
            key: const ValueKey('long'),
            label: 'Allow for this project',
            onPressed: () {},
          ),
        ),
      );
      _expectTwoLines(tester, 'long');
      expect(_body(tester, 'long').height, 56, reason: '$width');
    }
  });

  testWidgets("an app's text defaults never reach the label's two lines", (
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
    _expectTwoLines(tester, 'long');
  });

  for (final (script, label) in const [
    ('CJK', '切り替え先: 東京本社の開発用アカウント'),
    ('Hangul', '전환: 서울 본사 개발용 계정으로 바꾸기'),
    ('Arabic', 'التبديل إلى حساب التطوير الرئيسي'),
    ('emoji', 'Switch to 👩‍👩‍👧‍👦🚀 team 🇯🇵 night shift'),
  ]) {
    for (final direction in TextDirection.values) {
      testWidgets(
        '$script, ${direction.name}: the label takes two lines with no '
        'overflow, the reader hears it whole',
        (tester) async {
          _window(tester, 320);
          final handle = tester.ensureSemantics();
          await tester.pumpWidget(
            _app(_row(label: label), direction: direction),
          );
          expect(tester.takeException(), isNull);
          final paragraph = _paragraph(tester, 'long');
          _expectTwoLines(tester, 'long', cut: paragraph.didExceedMaxLines);
          expect(
            Directionality.of(tester.element(find.text(label))),
            direction,
          );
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
