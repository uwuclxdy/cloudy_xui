// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyCodeHead pins: the head is one construction, so a standalone head
// paints the code block's own head pixel for pixel, for every slot shape, in
// both themes. The head's height comes from the web `.code-head` rule: 8px
// padding above and below an 11px line at line-height 1, plus the 1px top
// border (no bottom border), 28px. A name wider than the strip keeps the
// strip one line: the 12px gap (`--space-3`) holds, the name gives way and
// ends in `…`, a screen reader hearing it whole, and the trailing slot stays
// whole at the right padding (`.code-head > :last-child`).
import 'dart:typed_data';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const ValueKey<String> _boundary = ValueKey('boundary');

const double _width = 400;

const _code = 'cargo build --release';

Widget _app(
  Brightness brightness,
  Widget child, {
  double width = _width,
  double scale = 1,
  TextDirection direction = TextDirection.ltr,
}) {
  final ground = brightness == Brightness.dark
      ? cloudyMocha.bg
      : cloudyLatte.bg;
  return MaterialApp(
    theme: buildCloudyTheme(brightness: brightness)
        .copyWith(platform: TargetPlatform.macOS),
    builder: (context, page) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(scale)),
      child: Directionality(textDirection: direction, child: page!),
    ),
    home: Align(
      alignment: Alignment.topLeft,
      child: RepaintBoundary(
        key: _boundary,
        child: ColoredBox(
          color: ground,
          child: SizedBox(width: width, child: child),
        ),
      ),
    ),
  );
}

/// The boundary's painted RGBA, with its pixel width and height.
Future<(Uint8List, int, int)> _capture(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_boundary),
  );
  // An empty boundary cannot rasterize; it reads as its own zero height.
  if (boundary.size.isEmpty) {
    return (Uint8List(0), boundary.size.width.round(), 0);
  }
  final result = await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData();
    final shot = (data!.buffer.asUint8List(), image.width, image.height);
    image.dispose();
    return shot;
  });
  return result!;
}

/// How many RGBA pixels differ between two equally long buffers.
int _differing(Uint8List a, Uint8List b) {
  var n = 0;
  for (var i = 0; i < a.length; i += 4) {
    if (a[i] != b[i] ||
        a[i + 1] != b[i + 1] ||
        a[i + 2] != b[i + 2] ||
        a[i + 3] != b[i + 3]) {
      n++;
    }
  }
  return n;
}

/// The labels a screen reader is handed, in reading order, empty ones out.
List<String> _heard(WidgetTester tester) => [
  for (final node in tester.semantics.simulatedAccessibilityTraversal())
    if (node.getSemanticsData().label.isNotEmpty) node.getSemanticsData().label,
];

/// How many glyph runs the paragraph draws: empty when it paints nothing.
int _drawn(RenderParagraph paragraph) => paragraph
    .getBoxesForSelection(
      TextSelection(
        baseOffset: 0,
        extentOffset: paragraph.text.toPlainText().length,
      ),
    )
    .length;

void main() {
  for (final brightness in Brightness.values) {
    for (final (fileName, language) in const [
      ('deploy.sh', 'bash'),
      ('deploy.sh', null),
      (null, 'exit 0'),
    ]) {
      testWidgets(
        'a standalone head paints the code block head pixel for pixel, '
        '${brightness.name}, $fileName / $language',
        (tester) async {
          await tester.pumpWidget(
            _app(
              brightness,
              CloudyCodeBlock(
                code: _code,
                fileName: fileName,
                language: language,
                onCopy: () {},
              ),
            ),
          );
          final (block, blockWidth, _) = await _capture(tester);
          await tester.pumpWidget(
            _app(
              brightness,
              CloudyCodeHead(fileName: fileName, language: language),
            ),
          );
          final (head, headWidth, headHeight) = await _capture(tester);
          expect((headWidth, headHeight), (blockWidth, 28));
          expect(
            _differing(
              head,
              Uint8List.sublistView(block, 0, blockWidth * 28 * 4),
            ),
            0,
          );
        },
      );
    }

    // The log view's scroll-edge fade masks the log alone (the web masks
    // `pre.log-view`, not the head), so a scrolled log, its top window open,
    // leaves the head untouched.
    for (final scrolled in [false, true]) {
      testWidgets(
        'a headed log view paints the code block head pixel for pixel, '
        '${brightness.name}${scrolled ? ', scrolled' : ''}',
        (tester) async {
          const head = ('edge-1.log', 'tail');
          await tester.pumpWidget(
            _app(
              brightness,
              CloudyCodeBlock(
                code: _code,
                fileName: head.$1,
                language: head.$2,
                onCopy: () {},
              ),
            ),
          );
          final (block, blockWidth, _) = await _capture(tester);
          await tester.pumpWidget(
            _app(
              brightness,
              CloudyLogView(
                head: CloudyCodeHead(fileName: head.$1, language: head.$2),
                text: [
                  for (var i = 0; i < (scrolled ? 60 : 3); i++)
                    '14:02:${i.toString().padLeft(2, '0')} line $i',
                ].join('\n'),
              ),
            ),
          );
          if (scrolled) {
            await tester.drag(
              find.byKey(const ValueKey('cloudyLogScroll')),
              const Offset(0, -200),
            );
            await tester.pumpAndSettle();
          }
          final (log, logWidth, logHeight) = await _capture(tester);
          expect(logWidth, blockWidth);
          expect(logHeight, greaterThan(28));
          expect(
            _differing(
              Uint8List.sublistView(log, 0, logWidth * 28 * 4),
              Uint8List.sublistView(block, 0, blockWidth * 28 * 4),
            ),
            0,
          );
        },
      );
    }
  }

  // Measured in Chrome on the web kit's reference sheet: a 280px column holding
  // `.code-head` with this name and `bash` does not overflow, 12px separates
  // the name from the language, and the language ends at the strip's right
  // padding (16px in, inside the 1px border).
  const longName = 'deploy/edge-nodes/healthcheck-runner.log';

  RenderParagraph paragraph(WidgetTester tester, String text) =>
      tester.renderObject<RenderParagraph>(
        find.descendant(of: find.text(text), matching: find.byType(RichText)),
      );

  void expectCut(WidgetTester tester, String text) {
    final cut = paragraph(tester, text);
    expect(cut.maxLines, 1);
    expect(cut.softWrap, isFalse);
    expect(cut.overflow, TextOverflow.ellipsis);
    expect(cut.didExceedMaxLines, isTrue);
  }

  final hosts = <(String, Widget Function(String?, String?))>[
    ('head', (f, l) => CloudyCodeHead(fileName: f, language: l)),
    (
      'code block',
      (f, l) => CloudyCodeBlock(code: _code, fileName: f, language: l),
    ),
    (
      'headed log view',
      (f, l) => CloudyLogView(
        head: CloudyCodeHead(fileName: f, language: l),
        text: '14:02:08 build 4812 queued',
      ),
    ),
  ];
  for (final (host, build) in hosts) {
    testWidgets('$host: a name wider than the strip does not overflow', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(Brightness.dark, build(longName, 'bash'), width: 280),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('$host: the 12px gap holds, the name ends in … on its one '
        'line and the language stays whole at the right padding', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(Brightness.dark, build(longName, 'bash'), width: 280),
      );
      // The overflow is the other test's subject; this one reads geometry.
      tester.takeException();
      final head = tester.getRect(find.byKey(const ValueKey('cloudyCodeHead')));
      final name = tester.getRect(find.text(longName));
      final language = tester.getRect(find.text('bash'));
      expect(language.left - name.right, 12);
      expect(name.left, head.left + 17);
      expect(language.right, head.right - 17);
      // JetBrains Mono advances 0.6em: four glyphs at 11px.
      expect(language.width, closeTo(4 * 6.6, 0.01));
      expect(paragraph(tester, 'bash').didExceedMaxLines, isFalse);
      // Chrome's name span: 207.6px wide.
      expect(name.width, closeTo(207.6, 0.01));
      expectCut(tester, longName);
      expect(name.height, 11);
      expect(head.height, 28);
      expect(language.center.dy, name.center.dy);
      expect(find.bySemanticsLabel(longName), findsOneWidget);
      expect(_heard(tester), containsAllInOrder([longName, 'bash']));
      handle.dispose();
    });

    testWidgets('$host: a lone long name ends in … across the strip', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(Brightness.dark, build(longName, null), width: 280),
      );
      expect(tester.takeException(), isNull);
      final head = tester.getRect(find.byKey(const ValueKey('cloudyCodeHead')));
      final name = tester.getRect(find.text(longName));
      expect(name.left, head.left + 17);
      expect(name.right, head.right - 17);
      expectCut(tester, longName);
      expect(name.height, 11);
      expect(head.height, 28);
      expect(find.bySemanticsLabel(longName), findsOneWidget);
      handle.dispose();
    });

    testWidgets("$host: an app's text defaults never reach the strip's one "
        'line', (tester) async {
      await tester.pumpWidget(
        _app(
          Brightness.dark,
          DefaultTextStyle(
            style: const TextStyle(),
            maxLines: 3,
            overflow: TextOverflow.visible,
            child: build(longName, 'bash'),
          ),
          width: 280,
        ),
      );
      expect(tester.takeException(), isNull);
      expectCut(tester, longName);
      expect(
        tester.getRect(find.byKey(const ValueKey('cloudyCodeHead'))).height,
        28,
      );
    });
  }

  // A language alone wider than the strip: the file name gives way first and
  // only once it is gone does the language itself cut to `…` on its one
  // line. The web pins that slot to the end (`.code-head > :last-child`).
  const loneLanguage = 'Line position unknown';
  const sentence = 'Change 2 of 3, from line 120';
  const stripWidth = 216.0;

  for (final (language, scale) in const [(sentence, 1.0), (sentence, 1.3)]) {
    for (final (host, build) in hosts) {
      testWidgets(
        '$host: a language alone wider than a ${scale}x 216 strip cuts on '
        'one line, the name gone, both read whole',
        (tester) async {
          final handle = tester.ensureSemantics();
          await tester.pumpWidget(
            _app(
              Brightness.dark,
              build(longName, language),
              width: stripWidth,
              scale: scale,
            ),
          );
          expect(tester.takeException(), isNull);
          final head = tester.getRect(
            find.byKey(const ValueKey('cloudyCodeHead')),
          );
          final languageBox = tester.getRect(find.text(language));
          expect(languageBox.left, head.left + 17);
          expect(languageBox.right, head.right - 17);
          expect(paragraph(tester, language).didExceedMaxLines, isTrue);
          final name = paragraph(tester, longName);
          expect(
            name.size.width,
            lessThanOrEqualTo(1),
            reason: 'the name is gone',
          );
          expect(_drawn(name), 0, reason: 'the gone name draws nothing');
          expect(head.height, languageBox.height + 17);
          expect(_heard(tester), containsAllInOrder([longName, language]));
          handle.dispose();
        },
      );
    }
  }

  testWidgets('a 1.3x language that fits once the name is gone overflows '
      'nothing and stays whole', (tester) async {
    final handle = tester.ensureSemantics();
    // `Line position unknown` at 1.3x measures 180.14 in the strip's 182
    // content: the name's 12px gap was the pre-change overflow, and once the
    // name is gone the language fits whole.
    await tester.pumpWidget(
      _app(
        Brightness.dark,
        const CloudyCodeHead(fileName: longName, language: loneLanguage),
        width: stripWidth,
        scale: 1.3,
      ),
    );
    expect(tester.takeException(), isNull);
    final head = tester.getRect(find.byKey(const ValueKey('cloudyCodeHead')));
    final languageBox = tester.getRect(find.text(loneLanguage));
    expect(languageBox.width, closeTo(180.14, 0.01));
    expect(languageBox.right, head.right - 17);
    expect(paragraph(tester, loneLanguage).didExceedMaxLines, isFalse);
    final name = paragraph(tester, longName);
    expect(name.size.width, lessThanOrEqualTo(1));
    expect(_drawn(name), 0);
    expect(_heard(tester), containsAllInOrder([longName, loneLanguage]));
    handle.dispose();
  });

  for (final direction in TextDirection.values) {
    testWidgets('a lone short name or language is pinned to the logical end, '
        '${direction.name}', (tester) async {
      await tester.pumpWidget(
        _app(
          Brightness.dark,
          const CloudyCodeHead(fileName: 'deploy.sh'),
          width: 280,
          direction: direction,
        ),
      );
      final head = tester.getRect(find.byKey(const ValueKey('cloudyCodeHead')));
      final name = tester.getRect(find.text('deploy.sh'));
      expect(name.width, closeTo(9 * 6.6, 0.01));
      expect(
        direction == TextDirection.ltr ? name.right : name.left,
        direction == TextDirection.ltr ? head.right - 17 : head.left + 17,
      );
      await tester.pumpWidget(
        _app(
          Brightness.dark,
          const CloudyCodeHead(language: 'bash'),
          width: 280,
          direction: direction,
        ),
      );
      final language = tester.getRect(find.text('bash'));
      expect(language.width, closeTo(4 * 6.6, 0.01));
      expect(
        direction == TextDirection.ltr ? language.right : language.left,
        direction == TextDirection.ltr ? head.right - 17 : head.left + 17,
      );
    });
  }

  testWidgets(
    'right to left: the name sits at the start and the language at the end',
    (tester) async {
      await tester.pumpWidget(
        _app(
          Brightness.dark,
          const CloudyCodeHead(fileName: longName, language: 'bash'),
          width: 280,
          direction: TextDirection.rtl,
        ),
      );
      expect(tester.takeException(), isNull);
      final head = tester.getRect(find.byKey(const ValueKey('cloudyCodeHead')));
      final name = tester.getRect(find.text(longName));
      final language = tester.getRect(find.text('bash'));
      expect(name.right, head.right - 17);
      expect(language.left, head.left + 17);
      expect(language.width, closeTo(4 * 6.6, 0.01));
      expect(name.left, closeTo(language.right + 12, 0.01));
      expect(paragraph(tester, longName).didExceedMaxLines, isTrue);
      expect(paragraph(tester, 'bash').didExceedMaxLines, isFalse);
      // The name's own paragraph runs right to left with the strip, so its
      // cut falls at the logical end.
      final nameParagraph = paragraph(tester, longName);
      expect(nameParagraph.textDirection, TextDirection.rtl);
      expect(_heard(tester), containsAllInOrder([longName, 'bash']));
    },
  );

  testWidgets('a lone long language fills the strip and cuts on its one line', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        Brightness.dark,
        const CloudyCodeHead(language: sentence),
        width: stripWidth,
        scale: 1.3,
      ),
    );
    expect(tester.takeException(), isNull);
    final head = tester.getRect(find.byKey(const ValueKey('cloudyCodeHead')));
    final languageBox = tester.getRect(find.text(sentence));
    expect(languageBox.left, head.left + 17);
    expect(languageBox.right, head.right - 17);
    expect(languageBox.height, 14);
    expect(paragraph(tester, sentence).maxLines, 1);
    expect(paragraph(tester, sentence).didExceedMaxLines, isTrue);
    expect(_heard(tester), contains(sentence));
    handle.dispose();
  });

  testWidgets('a language that fits once the name is gone stays whole', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    // 28 mono glyphs at 11px measure 184.8; the 12px gap no longer fits
    // beside them in the 230 strip's 196 content, so the name goes and the
    // language keeps its whole width.
    await tester.pumpWidget(
      _app(
        Brightness.dark,
        const CloudyCodeHead(
          fileName: 'healthcheck-runner.log',
          language: sentence,
        ),
        width: 230,
      ),
    );
    expect(tester.takeException(), isNull);
    final languageBox = tester.getRect(find.text(sentence));
    expect(languageBox.width, closeTo(28 * 6.6, 0.01));
    expect(paragraph(tester, sentence).didExceedMaxLines, isFalse);
    final name = paragraph(tester, 'healthcheck-runner.log');
    expect(name.size.width, lessThanOrEqualTo(1));
    expect(_drawn(name), 0);
    expect(
      _heard(tester),
      containsAllInOrder(['healthcheck-runner.log', sentence]),
    );
    handle.dispose();
  });

  testWidgets('a language that fits the strip stays whole in the band where '
      'the name is gone', (tester) async {
    final handle = tester.ensureSemantics();
    // `Line position unknown` at 1.3x measures 180.14; the 215 strip's 181
    // content fits it whole, and the name's 12px gap does not.
    await tester.pumpWidget(
      _app(
        Brightness.dark,
        const CloudyCodeHead(fileName: longName, language: loneLanguage),
        width: 215,
        scale: 1.3,
      ),
    );
    expect(tester.takeException(), isNull);
    final language = paragraph(tester, loneLanguage);
    expect(language.size.width, closeTo(180.14, 0.01));
    expect(language.didExceedMaxLines, isFalse);
    final name = paragraph(tester, longName);
    expect(name.size.width, lessThanOrEqualTo(1));
    expect(_drawn(name), 0);
    expect(_heard(tester), containsAllInOrder([longName, loneLanguage]));
    handle.dispose();
  });

  testWidgets('the equal case of the room test keeps the name for a reader', (
    tester,
  ) async {
    // The language and its gap fill the strip exactly: the name is gone and
    // a reader still hears it.
    await tester.pumpWidget(
      _app(
        Brightness.dark,
        const CloudyCodeHead(fileName: longName, language: loneLanguage),
        scale: 1.3,
      ),
    );
    final natural = paragraph(tester, loneLanguage).size.width;
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        Brightness.dark,
        const CloudyCodeHead(fileName: longName, language: loneLanguage),
        width: 34 + natural + 12,
        scale: 1.3,
      ),
    );
    expect(tester.takeException(), isNull);
    expect(paragraph(tester, loneLanguage).didExceedMaxLines, isFalse);
    final name = paragraph(tester, longName);
    expect(name.size.width, 1, reason: 'the room-zero carrier');
    expect(_drawn(name), 0);
    expect(_heard(tester), containsAllInOrder([longName, loneLanguage]));
    handle.dispose();
  });

  testWidgets('right to left: the name gives way and the language cuts at '
      "the strip's logical end", (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        Brightness.dark,
        const CloudyCodeHead(fileName: longName, language: sentence),
        width: stripWidth,
        scale: 1.3,
        direction: TextDirection.rtl,
      ),
    );
    expect(tester.takeException(), isNull);
    final head = tester.getRect(find.byKey(const ValueKey('cloudyCodeHead')));
    final languageParagraph = paragraph(tester, sentence);
    expect(languageParagraph.textDirection, TextDirection.rtl);
    final languageBox = tester.getRect(find.text(sentence));
    expect(languageBox.left, head.left + 17);
    expect(languageBox.right, head.right - 17);
    expect(languageParagraph.didExceedMaxLines, isTrue);
    final name = paragraph(tester, longName);
    expect(name.size.width, lessThanOrEqualTo(1));
    expect(_drawn(name), 0);
    expect(_heard(tester), containsAllInOrder([longName, sentence]));
    // In its own direction the first cluster keeps its place at the line's
    // start edge: an Arabic language cut in an RTL strip.
    const arabic = 'اللغة غير معروفة بالنسبة لهذا الملف';
    await tester.pumpWidget(
      _app(
        Brightness.dark,
        const CloudyCodeHead(fileName: longName, language: arabic),
        width: stripWidth,
        scale: 1.3,
        direction: TextDirection.rtl,
      ),
    );
    final arabicParagraph = paragraph(tester, arabic);
    expect(arabicParagraph.textDirection, TextDirection.rtl);
    expect(arabicParagraph.didExceedMaxLines, isTrue);
    expect(
      arabicParagraph
          .getBoxesForSelection(
            TextSelection(
              baseOffset: 0,
              extentOffset: arabic.characters.first.length,
            ),
          )
          .first
          .right,
      arabicParagraph.size.width,
    );
    handle.dispose();
  });

  testWidgets('the strip dry-lays out and sizes by intrinsics as it lays out', (
    tester,
  ) async {
    for (final (fileName, language) in const [
      ('deploy.sh', 'bash'),
      (longName, 'bash'),
      (longName, sentence),
      (longName, null),
      (null, sentence),
    ]) {
      await tester.pumpWidget(
        _app(
          Brightness.dark,
          CloudyCodeHead(fileName: fileName, language: language),
          width: 280,
        ),
      );
      final box = tester.renderObject<RenderBox>(
        find.byKey(const ValueKey('cloudyCodeHead')),
      );
      expect(
        box.getDryLayout(box.constraints),
        box.size,
        reason: '$fileName / $language',
      );
    }
    // The strip's intrinsic width is its two slots' whole widths, its height
    // one line: 9 mono glyphs, the 12px gap, 4 glyphs, the 16px padding and
    // the 1px edge each side.
    await tester.pumpWidget(
      _app(
        Brightness.dark,
        const Align(
          alignment: Alignment.topLeft,
          child: IntrinsicWidth(
            child: IntrinsicHeight(
              child: CloudyCodeHead(fileName: 'deploy.sh', language: 'bash'),
            ),
          ),
        ),
        width: 280,
      ),
    );
    final natural = tester.getSize(
      find.byKey(const ValueKey('cloudyCodeHead')),
    );
    expect(natural.width, closeTo(34 + 9 * 6.6 + 12 + 4 * 6.6, 0.01));
    expect(natural.height, 28);
  });

  testWidgets("a taller box centres the strip's one line", (tester) async {
    await tester.pumpWidget(
      _app(
        Brightness.dark,
        const SizedBox(
          width: 280,
          height: 160,
          child: CloudyCodeHead(fileName: 'deploy.sh', language: 'bash'),
        ),
        width: 280,
      ),
    );
    expect(tester.takeException(), isNull);
    final head = tester.getRect(find.byKey(const ValueKey('cloudyCodeHead')));
    final name = tester.getRect(find.text('deploy.sh'));
    expect(head.height, 160);
    expect(name.center.dy, closeTo(head.center.dy, 1));
  });

  testWidgets(
    'a baseline row puts the strip on the row baseline, dry and wet',
    (tester) async {
      Widget row(Widget head) => Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          const Text('Label', style: TextStyle(fontSize: 30)),
          head,
        ],
      );

      double drawnBaseline(String text) {
        final p = paragraph(tester, text);
        final baseline = p.getDryBaseline(
          p.constraints,
          TextBaseline.alphabetic,
        );
        expect(baseline, isNotNull, reason: text);
        return p.localToGlobal(Offset(0, baseline!)).dy;
      }

      double? dryBaseline(RenderBox box) =>
          box.getDryBaseline(box.constraints, TextBaseline.alphabetic);

      double baselineWithin(RenderBox box, String text) {
        final p = paragraph(tester, text);
        final baseline = p.getDryBaseline(
          p.constraints,
          TextBaseline.alphabetic,
        )!;
        return p.localToGlobal(Offset(0, baseline)).dy -
            box.localToGlobal(Offset.zero).dy;
      }

      await tester.pumpWidget(
        _app(
          Brightness.dark,
          row(const CloudyCodeHead(fileName: 'deploy.sh', language: 'bash')),
        ),
      );
      expect(tester.takeException(), isNull);
      final head = tester.renderObject<RenderBox>(
        find.byKey(const ValueKey('cloudyCodeHead')),
      );
      expect(drawnBaseline('deploy.sh'), closeTo(drawnBaseline('Label'), 0.01));
      expect(drawnBaseline('bash'), closeTo(drawnBaseline('Label'), 0.01));
      expect(
        dryBaseline(head),
        closeTo(baselineWithin(head, 'deploy.sh'), 0.01),
      );

      // A one-slot strip reports its slot's baseline, wet and dry.
      for (final strip in const [
        CloudyCodeHead(fileName: 'deploy.sh'),
        CloudyCodeHead(language: 'bash'),
      ]) {
        await tester.pumpWidget(_app(Brightness.dark, row(strip)));
        expect(tester.takeException(), isNull);
        final box = tester.renderObject<RenderBox>(
          find.byKey(const ValueKey('cloudyCodeHead')),
        );
        final text = strip.fileName ?? strip.language!;
        expect(drawnBaseline(text), closeTo(drawnBaseline('Label'), 0.01));
        expect(dryBaseline(box), closeTo(baselineWithin(box, text), 0.01));
      }

      // A tight height's centring reaches the dry baseline too.
      await tester.pumpWidget(
        _app(
          Brightness.dark,
          const SizedBox(
            width: stripWidth,
            height: 80,
            child: CloudyCodeHead(fileName: 'deploy.sh', language: 'bash'),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final tall = tester.renderObject<RenderBox>(
        find.byKey(const ValueKey('cloudyCodeHead')),
      );
      expect(tall.size.height, 80);
      expect(
        dryBaseline(tall),
        closeTo(baselineWithin(tall, 'deploy.sh'), 0.01),
      );

      // The name gone to its 1px carrier: the language keeps the baseline.
      await tester.pumpWidget(
        _app(
          Brightness.dark,
          row(
            const SizedBox(
              width: stripWidth,
              child: CloudyCodeHead(fileName: longName, language: sentence),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final squeezed = tester.renderObject<RenderBox>(
        find.byKey(const ValueKey('cloudyCodeHead')),
      );
      expect(paragraph(tester, longName).size.width, lessThanOrEqualTo(1));
      expect(drawnBaseline(sentence), closeTo(drawnBaseline('Label'), 0.01));
      expect(
        dryBaseline(squeezed),
        closeTo(baselineWithin(squeezed, sentence), 0.01),
      );

      // An empty strip reports no baseline and the row lays it out at the top.
      // The dry query reads the strip's own row: a proxy above a missing
      // baseline cannot dry-report it (the SDK's proxy fallback treats a null
      // child baseline as "computeDryBaseline not implemented").
      await tester.pumpWidget(
        _app(Brightness.dark, row(const CloudyCodeHead())),
      );
      expect(tester.takeException(), isNull);
      final empty = tester.renderObject<RenderBox>(
        find.byKey(const ValueKey('cloudyCodeHead')),
      );
      var emptyRow = empty;
      while (true) {
        RenderBox? next;
        emptyRow.visitChildren((child) {
          if (child is RenderBox) next = child;
        });
        if (next == null) break;
        emptyRow = next!;
      }
      expect(
        emptyRow.getDryBaseline(emptyRow.constraints, TextBaseline.alphabetic),
        isNull,
      );
      expect(
        tester.getRect(find.byKey(const ValueKey('cloudyCodeHead'))).top,
        tester.getRect(find.text('Label')).top,
      );
    },
  );
}
