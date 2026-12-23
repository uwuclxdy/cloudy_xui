// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyCopyChip pins: the web's `.copy-chip` (well fill, line-soft border,
// --r-1, 8 start padding, 8 gap, the mono 12/1.6 text2 value and the bare
// 24px copy button stretched to the chip's height with its 14px glyph), the
// whole chip one press target and one node named by copyLabel with the raw
// value as its value, the 48 Android and 44 iOS rings, the code block's
// 1200ms check, and the value's line breaks: only directly after a dot while
// every dot-ended segment fits the line, never through a grapheme cluster,
// every character kept, in its own left-to-right order under either
// direction, each piece answering its own width as the chip's minimum
// intrinsic width.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/rendering.dart'
    show RenderBox, RenderParagraph, SemanticsAction, SemanticsNode;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/copy_chip.dart';
import 'helpers/hit_ring.dart';
import 'helpers/text_lines.dart';

const String _host = 'box.example.ts.net:8443';

/// The value's face as a `Text` under a `Scaffold` draws it: the token
/// style over the page's default text style, the theme's body style with
/// its English typography geometry, as `Theme.of` resolves it.
TextStyle get _valueStyle {
  final theme = buildCloudyTheme();
  final page = ThemeData.localize(
    theme,
    theme.typography.geometryThemeFor(ScriptCategory.englishLike),
  );
  return page.textTheme.bodyMedium!.merge(
    CloudyType.data.copyWith(height: 1.6),
  );
}

/// The chip in a [width] slot on a fine platform under [direction] and
/// [scale], optionally under a `SelectionArea`.
Widget _chipApp(
  Widget child, {
  double width = 300,
  TextDirection direction = TextDirection.ltr,
  TextScaler scale = TextScaler.noScaling,
  bool select = false,
}) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
  home: Scaffold(
    body: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: scale),
        child: Directionality(
          textDirection: direction,
          child: Center(
            child: SizedBox(
              width: width,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: select ? SelectionArea(child: child) : child,
              ),
            ),
          ),
        ),
      ),
    ),
  ),
);

/// [text]'s width in the value's face on a page at [scale], measured apart
/// from the chip.
double _textWidth(String text, [TextScaler scale = TextScaler.noScaling]) =>
    _measure(text, _valueStyle, scale);

/// [text]'s width in [style] at [scale].
double _measure(String text, TextStyle style, TextScaler scale) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: scale,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

/// The chip's width around a value line of [text] wide: 1 border, 8 start
/// padding, the text, the 8 gap, the 24 button, 1 border.
double _chipAround(double text) => 1 + 8 + text + 8 + 24 + 1;

/// The value cut into its dot-ended segments, the dot ending its segment.
List<String> _segments(String value) =>
    RegExp(r'[^.]*\.|[^.]+$').allMatches(value).map((m) => m[0]!).toList();

/// Every line the chip draws, every character kept and read left to right,
/// each line but the last ending directly after a dot.
void _expectDotBreaks(
  WidgetTester tester,
  String value, {
  required String reason,
}) {
  final lines = drawnLines(tester, copyChipFinder);
  expect(lines.join(), value, reason: '$reason: every character, in order');
  for (final line in lines.take(lines.length - 1)) {
    expect(line, endsWith('.'), reason: '$reason: $lines breaks after a dot');
  }
}

void main() {
  testWidgets('the chip wears the web copy chip', (tester) async {
    await tester.pumpWidget(
      _chipApp(CloudyCopyChip(value: _host, onCopy: () {})),
    );
    final chip = tester.getRect(copyChipFinder);
    const wellKey = ValueKey('cloudyCopyChipBox');
    final box = tester.widget<DecoratedBox>(find.byKey(wellKey));
    final decoration = box.decoration as BoxDecoration;
    expect(decoration.color, cloudyMocha.well);
    expect(decoration.border, Border.all(color: cloudyMocha.lineSoft));
    expect(decoration.borderRadius, BorderRadius.circular(CloudyRadii.r1));
    expect(tester.getRect(find.byKey(wellKey)), chip);

    final value = tester.renderObject<RenderParagraph>(
      find
          .descendant(of: copyChipFinder, matching: find.byType(RichText))
          .first,
    );
    final style = value.text.style!;
    expect(style.fontFamily, CloudyType.monoFamily);
    expect(style.fontSize, 12);
    expect(style.height, 1.6);
    expect(style.fontWeight, CloudyType.w400);
    expect(style.color, cloudyMocha.text2);

    final pieces = find.descendant(
      of: copyChipFinder,
      matching: find.byType(RichText),
    );
    final textLeft = tester.getRect(pieces.first).left;
    final textRight = tester.getRect(pieces.last).right;
    expect(textLeft - chip.left, 1 + CloudySpace.s2, reason: 'start pad');

    final button = tester.getRect(
      find.byKey(const ValueKey('cloudyCopyChipButton')),
    );
    expect(button.width, 24);
    expect(button.right, chip.right - 1, reason: 'no end padding');
    expect(button.top, chip.top + 1);
    expect(button.bottom, chip.bottom - 1, reason: 'stretched to the chip');
    expect(
      button.left - textRight,
      closeTo(CloudySpace.s2, 0.01),
      reason: 'the --space-2 gap',
    );
    expect(chip.height, 26, reason: 'the 24 floor and the 1px borders');
    expect(chip.width, closeTo(_chipAround(_textWidth(_host)), 0.01));
    expect(
      tester.getSize(copyChipIcon(CloudyIcons.copy)),
      const Size.square(14),
    );
  });

  testWidgets('a wrapping value stretches the button with the chip', (
    tester,
  ) async {
    await tester.pumpWidget(
      _chipApp(
        CloudyCopyChip(
          value: 'aaaaaaaaaaaaaaaa.tail1234abcd.ts.net:8443',
          onCopy: () {},
        ),
        width: 200,
      ),
    );
    final chip = tester.getRect(copyChipFinder);
    final button = tester.getRect(
      find.byKey(const ValueKey('cloudyCopyChipButton')),
    );
    expect(chip.height, greaterThan(26));
    expect(button.top, chip.top + 1);
    expect(button.bottom, chip.bottom - 1);
  });

  testWidgets('the chip is one press target and one node named Copy', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var copies = 0;
    await tester.pumpWidget(
      _chipApp(CloudyCopyChip(value: _host, onCopy: () => copies++)),
    );
    final nodes = <SemanticsNode>[];
    final root = tester.getSemantics(copyChipFinder);
    void visit(SemanticsNode node) {
      if (node.getSemanticsData().hasAction(SemanticsAction.tap)) {
        nodes.add(node);
      }
      node.visitChildren((child) {
        visit(child);
        return true;
      });
    }

    visit(root);
    expect(nodes, hasLength(1), reason: 'one tap node in the chip');
    expect(nodes.single, same(root));
    final data = root.getSemanticsData();
    expect(data.label, 'Copy');
    expect(data.value, _host);
    expect(data.flagsCollection.isButton, isTrue);
    expect(semanticsRectInView(tester, root), tester.getRect(copyChipFinder));
    // The value's text is no node of its own.
    expect(find.bySemanticsLabel(_host), findsNothing);

    // A tap on the value, away from the glyph, copies.
    await tester.tapAt(drawnClusters(tester, copyChipFinder).first.rect.center);
    await tester.pump();
    expect(copies, 1);
    await tester.pump(const Duration(seconds: 2));

    await tester.pumpWidget(
      _chipApp(
        CloudyCopyChip(value: _host, onCopy: () {}, copyLabel: 'Copy host'),
      ),
    );
    expect(tester.getSemantics(copyChipFinder).label, 'Copy host');
    handle.dispose();
  });

  testWidgets('Enter on the focused chip copies once', (tester) async {
    var copies = 0;
    await tester.pumpWidget(
      _chipApp(CloudyCopyChip(value: _host, onCopy: () => copies++)),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(copies, 1);
    await tester.pump(const Duration(seconds: 2));
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('the chip takes a tap in its ${platform.name} ring', (
      tester,
    ) async {
      var copies = 0;
      await expectTouchRing(
        tester,
        platform: platform,
        build: () => CloudyCopyChip(value: 'nas.lan', onCopy: () => copies++),
        box: copyChipFinder,
        // The ring's app has no page under the chip: the token style alone.
        size: Size(
          _chipAround(
            _measure(
              'nas.lan',
              CloudyType.data.copyWith(height: 1.6),
              TextScaler.noScaling,
            ),
          ),
          26,
        ),
        count: () => copies,
      );
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('a copy calls onCopy once and holds the check 1200ms', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var copies = 0;
    await tester.pumpWidget(
      _chipApp(CloudyCopyChip(value: _host, onCopy: () => copies++)),
    );
    expect(copyChipIcon(CloudyIcons.copy), findsOneWidget);
    await tester.tap(copyChipFinder);
    await tester.pump();
    expect(copies, 1);
    expect(copyChipIcon(CloudyIcons.check), findsOneWidget);
    expect(copyChipIcon(CloudyIcons.copy), findsNothing);
    expect(tester.getSemantics(copyChipFinder).label, 'Copied');

    // The check pops in: on its first frame it is neither whole nor opaque.
    expect(copyChipOpacity(tester, CloudyIcons.check), lessThan(1));
    var elapsed = CloudyMotion.near ~/ 2;
    await tester.pump(elapsed);
    final mid = copyChipOpacity(tester, CloudyIcons.check);
    expect(mid, greaterThan(0));
    expect(mid, lessThan(1));

    // The glyph turns the success colour.
    await tester.pump(const Duration(milliseconds: 400));
    elapsed += const Duration(milliseconds: 400);
    expect(copyChipOpacity(tester, CloudyIcons.check), 1);
    expect(
      IconTheme.of(tester.element(copyChipIcon(CloudyIcons.check))).color,
      cloudyMocha.success,
    );

    // 1200ms after the copy the copy glyph comes back, fading in.
    const hold = Duration(milliseconds: 1200);
    await tester.pump(hold - elapsed - const Duration(milliseconds: 1));
    expect(copyChipIcon(CloudyIcons.check), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2));
    await tester.pump(const Duration(milliseconds: 16));
    expect(copyChipIcon(CloudyIcons.copy), findsOneWidget);
    expect(copyChipOpacity(tester, CloudyIcons.copy), greaterThan(0));
    expect(copyChipOpacity(tester, CloudyIcons.copy), lessThan(1));
    await tester.pumpAndSettle();
    expect(copyChipOpacity(tester, CloudyIcons.copy), 1);
    expect(tester.getSemantics(copyChipFinder).label, 'Copy');
    handle.dispose();
  });

  testWidgets('reduce motion snaps the check and keeps the 1200ms hold', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(reduceMotion: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    var copies = 0;
    await tester.pumpWidget(
      _chipApp(CloudyCopyChip(value: _host, onCopy: () => copies++)),
    );
    await tester.tap(copyChipFinder);
    await tester.pump();
    expect(copies, 1);
    // No fade or pop: the check stands whole on its first frame (the web's
    // `animation: none`).
    expect(copyChipIcon(CloudyIcons.check), findsOneWidget);
    expect(copyChipOpacity(tester, CloudyIcons.check), 1);
    expect(tester.getSemantics(copyChipFinder).label, 'Copied');
    // The hold is the same 1200ms, and the returning glyph fades in whole.
    await tester.pump(const Duration(milliseconds: 1199));
    expect(copyChipIcon(CloudyIcons.check), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2));
    expect(copyChipIcon(CloudyIcons.copy), findsOneWidget);
    expect(copyChipOpacity(tester, CloudyIcons.copy), 1);
    expect(tester.getSemantics(copyChipFinder).label, 'Copy');
    handle.dispose();
  });

  testWidgets('a chip leaving mid-hold leaves no timer', (tester) async {
    await tester.pumpWidget(
      _chipApp(CloudyCopyChip(value: _host, onCopy: () {})),
    );
    await tester.tap(copyChipFinder);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a long host wraps only after a dot, every character kept', (
    tester,
  ) async {
    const value = 'aaaaaaaaaaaaaaaa.tail1234abcd.ts.net:8443';
    await tester.pumpWidget(
      _chipApp(CloudyCopyChip(value: value, onCopy: () {}), width: 200),
    );
    expect(tester.getSize(copyChipFinder).width, lessThanOrEqualTo(200));
    expect(drawnLines(tester, copyChipFinder), [
      'aaaaaaaaaaaaaaaa.',
      'tail1234abcd.ts.',
      'net:8443',
    ]);
  });

  testWidgets('a short host stays on one line', (tester) async {
    await tester.pumpWidget(
      _chipApp(
        CloudyCopyChip(value: 'nas.lan:8443', onCopy: () {}),
        width: 200,
      ),
    );
    expect(drawnLines(tester, copyChipFinder), ['nas.lan:8443']);
  });

  const ideograph = '\u{4F8B}';
  const ideographHost =
      '$ideograph$ideograph$ideograph$ideograph$ideograph$ideograph'
      '$ideograph$ideograph$ideograph$ideograph$ideograph$ideograph.'
      '$ideograph$ideograph.jp:8443';
  const breakCases = [
    'box.example.ts.net:8443/session/abc',
    'box.example.ts.net:8443/session?token=abc',
    'box.example.ts.net:8443/x!y!z!w!v!u',
    'x|y',
    'build-box-01.example-corp.ts.net:8443',
    ideographHost,
  ];
  for (final value in breakCases) {
    for (final scale in [1.0, 1.3, 2.0]) {
      for (final direction in TextDirection.values) {
        testWidgets(
          '$value breaks only after a dot at ${scale}x, ${direction.name}',
          (tester) async {
            final scaler = TextScaler.linear(scale);
            final segments = _segments(value);
            final widest = segments
                .map((s) => _textWidth(s, scaler))
                .reduce((a, b) => a > b ? a : b);
            // Every segment fits the line; the whole value does not unless
            // it is one segment.
            final width = _chipAround(widest) + 1;
            await tester.pumpWidget(
              _chipApp(
                CloudyCopyChip(value: value, onCopy: () {}),
                width: width,
                direction: direction,
                scale: scaler,
              ),
            );
            expect(tester.takeException(), isNull);
            _expectDotBreaks(tester, value, reason: '$value $scale');
            if (segments.length > 1) {
              expect(drawnLines(tester, copyChipFinder).length, greaterThan(1));
            }
          },
        );
      }
    }
  }

  testWidgets('a long dotted path at 300 wide breaks only after a dot', (
    tester,
  ) async {
    const value = 'box.example.ts.net:8443/x!y!z!w!v!u';
    for (final scale in [1.0, 1.3]) {
      await tester.pumpWidget(
        _chipApp(
          CloudyCopyChip(value: value, onCopy: () {}),
          scale: TextScaler.linear(scale),
        ),
      );
      expect(tester.takeException(), isNull);
      _expectDotBreaks(tester, value, reason: '$value at ${scale}x');
      expect(
        drawnLines(tester, copyChipFinder).length,
        greaterThan(1),
        reason: '$value at ${scale}x wraps',
      );
    }
  });

  testWidgets('an ancestor maxLines 1 never cuts a piece', (tester) async {
    const value = 'aaaaaaaaaaaaaaaa.tail1234abcd.ts.net:8443';
    await tester.pumpWidget(
      _chipApp(
        DefaultTextStyle.merge(
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          child: CloudyCopyChip(value: value, onCopy: () {}),
        ),
        width: 100,
      ),
    );
    expect(tester.takeException(), isNull);
    expect(
      drawnLines(tester, copyChipFinder).join(),
      value,
      reason: 'every character kept under maxLines 1',
    );
  });

  // Every inherited text setting that can cap, wrap off or ellipsize a piece:
  // the `DefaultTextStyle`'s maxLines, softWrap and overflow, and the style's
  // own overflow, which `Text.build` reads ahead of the default style's.
  testWidgets('no ambient text setting cuts a piece', (tester) async {
    const value = 'averyveryverylongsubdomainlabel1234.ts.net:8443';
    final forms = <String, Widget Function(Widget)>{
      'a style overflow': (child) => DefaultTextStyle.merge(
        style: const TextStyle(overflow: TextOverflow.ellipsis),
        child: child,
      ),
      'an overflow': (child) =>
          DefaultTextStyle.merge(overflow: TextOverflow.ellipsis, child: child),
      'a maxLines': (child) =>
          DefaultTextStyle.merge(maxLines: 1, child: child),
      'a maxLines and ellipsis': (child) => DefaultTextStyle.merge(
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        child: child,
      ),
      'a softWrap off': (child) =>
          DefaultTextStyle.merge(softWrap: false, child: child),
    };
    for (final MapEntry(key: name, value: wrap) in forms.entries) {
      await tester.pumpWidget(
        _chipApp(wrap(CloudyCopyChip(value: value, onCopy: () {})), width: 160),
      );
      expect(tester.takeException(), isNull, reason: name);
      expect(
        drawnLines(tester, copyChipFinder).join(),
        value,
        reason: '$name keeps every character',
      );
    }
  });

  testWidgets('a chip in a baseline row answers a dry baseline', (
    tester,
  ) async {
    await tester.pumpWidget(
      _chipApp(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              const Text('Computer'),
              CloudyCopyChip(value: _host, onCopy: () {}),
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final row = tester.renderObject<RenderBox>(find.byType(Row).first);
    expect(
      row.getDryBaseline(
        BoxConstraints.tightFor(
          width: tester.getSize(find.byType(Row).first).width,
        ),
        TextBaseline.alphabetic,
      ),
      isNotNull,
      reason: 'the row walks the chip for a dry baseline',
    );
  });

  testWidgets('a value ending in a dot lays out', (tester) async {
    await tester.pumpWidget(
      _chipApp(CloudyCopyChip(value: 'box.example.', onCopy: () {})),
    );
    expect(tester.takeException(), isNull);
    expect(drawnLines(tester, copyChipFinder), ['box.example.']);
  });

  testWidgets('no grapheme cluster splits, at a dot or inside a segment', (
    tester,
  ) async {
    // A non-BMP letter, a ZWJ emoji, a dot carrying a combining mark and
    // combining marks in a segment wider than the line.
    const mark = '\u{0301}';
    const accented = 'e$mark';
    const value =
        'a\u{1D518}b.\u{1F469}\u{200D}\u{1F4BB}x.${mark}cd.'
        '$accented$accented$accented$accented$accented$accented'
        '$accented$accented$accented$accented$accented$accented'
        '$accented$accented$accented$accented$accented$accented:1';
    for (final width in [80.0, 100.0, 140.0]) {
      await tester.pumpWidget(
        _chipApp(
          CloudyCopyChip(value: value, onCopy: () {}),
          width: width,
        ),
      );
      expect(tester.takeException(), isNull);
      // drawnClusters fails on a cluster whose boxes sit on two lines; a
      // cluster cut between two pieces reads back as two clusters.
      final clusters = drawnClusters(tester, copyChipFinder);
      expect(
        clusters.map((c) => c.text).toList(),
        value.characters.toList(),
        reason: 'at $width',
      );
    }
  });

  for (final direction in TextDirection.values) {
    testWidgets('an address reads left to right in the chip, '
        '${direction.name}', (tester) async {
      final handle = tester.ensureSemantics();
      for (final value in [
        '[2001:db8::1]:8443',
        'https://box.example.ts.net:8443/',
      ]) {
        await tester.pumpWidget(
          _chipApp(
            CloudyCopyChip(value: value, onCopy: () {}),
            direction: direction,
          ),
        );
        expect(drawnLines(tester, copyChipFinder), [value]);
        expect(tester.getSemantics(copyChipFinder).value, value);
      }
      handle.dispose();
    });
  }

  // A piece answers its own width as its minimum intrinsic width,
  // so a host with a break opportunity inside a piece (an ideograph, a space)
  // floors a table at its fixed cost plus its widest dot-ended piece, never at
  // the longest run the piece could break at.
  testWidgets('the chip answers its floor as its minimum intrinsic width', (
    tester,
  ) async {
    for (final direction in TextDirection.values) {
      for (final (value, scale) in [
        ('例例例例例例例例例例例例.例例.jp:8443', TextScaler.noScaling),
        ('例例例例例例例例例例例例.例例.jp:8443', const TextScaler.linear(1.6)),
        ('例例例例例例例例例例例例.例例.jp:8443', const TextScaler.linear(2)),
        ('ssh cloudy@box.example.ts.net', TextScaler.noScaling),
        ('ssh cloudy@box.example.ts.net', const TextScaler.linear(2)),
        ('서버서버서버서버.example.com', TextScaler.noScaling),
      ]) {
        final reason =
            '${value.runes.length} runes at '
            '${scale.scale(1)}x ${direction.name}';
        await tester.pumpWidget(
          _chipApp(
            CloudyCopyChip(value: value, onCopy: () {}),
            width: 500,
            direction: direction,
            scale: scale,
          ),
        );
        var widest = 0.0;
        for (final piece in _segments(value)) {
          final width = _textWidth(piece, scale);
          if (width > widest) widest = width;
        }
        final chip = tester.renderObject<RenderBox>(copyChipFinder);
        expect(
          chip.getMinIntrinsicWidth(double.infinity),
          closeTo(_chipAround(widest), 0.01),
          reason: '$reason: the minimum is the fixed cost and the widest piece',
        );
      }
    }
  });

  testWidgets('the chip lays out its whole host under a SelectionArea', (
    tester,
  ) async {
    const value = 'aaaaaaaaaaaaaaaa.tail1234abcd.ts.net:8443';
    await tester.pumpWidget(
      _chipApp(
        CloudyCopyChip(value: value, onCopy: () {}),
        width: 200,
        select: true,
      ),
    );
    expect(tester.takeException(), isNull);
    _expectDotBreaks(tester, value, reason: 'selection area');
  });
}
