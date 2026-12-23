// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyProse text pins: the inline code pill (the web's `code`, scaled once
// by the paragraph, left to right in any direction, run past the line when
// it is wider), the heading balance (`text-wrap: balance`), a paragraph's own
// screen-reader node with one merged label, ambient text settings that never
// reach prose text in any script or direction, a select-all copy, and every
// node on its drawn box after a width, scale or direction change.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/hit_ring.dart' show semanticsRectInView;
import 'helpers/text_lines.dart';

Key _k(String id) => ValueKey('prose $id');

const Key _pill = ValueKey('cloudyProseCode');

/// The example gallery's h4 (`example/lib/gallery_content.dart`).
const String _galleryH4 = 'What each health check returns';

/// [child] in a [width] slot at the start of a scrolling page under
/// [direction] and [scale], optionally under a `SelectionArea` and inside
/// [ambient].
Widget _scene(
  Widget child, {
  double width = 359,
  TextDirection direction = TextDirection.ltr,
  TextScaler scale = TextScaler.noScaling,
  bool select = false,
  Widget Function(Widget child)? ambient,
}) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
  home: Scaffold(
    body: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: scale),
        child: Directionality(
          textDirection: direction,
          child: SingleChildScrollView(
            child: Align(
              alignment: AlignmentDirectional.topStart,
              child: SizedBox(
                width: width,
                child: Builder(
                  builder: (context) {
                    var out = select ? SelectionArea(child: child) : child;
                    if (ambient != null) out = ambient(out);
                    return out;
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  ),
);

/// The outermost paragraph at or under [of].
Finder _para(Finder of) => find
    .descendant(
      of: of,
      matching: find.byWidgetPredicate((w) => w is RichText),
      matchRoot: true,
    )
    .first;

/// Every paragraph at or under [of], in tree order.
Iterable<RenderParagraph> _paragraphs(WidgetTester tester, Finder of) => find
    .descendant(
      of: of,
      matching: find.byWidgetPredicate((w) => w is RichText),
      matchRoot: true,
    )
    .evaluate()
    .map((e) => e.renderObject! as RenderParagraph);

/// The view y of [paragraph]'s first alphabetic baseline: its dry baseline
/// under the constraints it was laid out at, the same layout read again.
double _baseline(WidgetTester tester, Finder paragraph) {
  final render = tester.renderObject<RenderParagraph>(paragraph);
  final local = render.getDryBaseline(
    render.constraints,
    TextBaseline.alphabetic,
  )!;
  return render.localToGlobal(Offset(0, local)).dy;
}

InlineSpan _lead() => TextSpan(
  children: [
    const TextSpan(text: 'The loop reads '),
    CloudyProse.code(r'$?'),
    const TextSpan(text: ' after the body, so the '),
    const TextSpan(
      text: 'first',
      style: TextStyle(fontWeight: FontWeight.w600),
    ),
    const TextSpan(text: ' zero exit still runs one more pass.'),
  ],
);

/// The plain lines a normal wrap of [paragraph]'s own text gives at [width].
List<String> _normalWrap(RenderParagraph paragraph, double width) {
  final painter = TextPainter(
    text: paragraph.text,
    textDirection: paragraph.textDirection,
    textScaler: paragraph.textScaler,
  )..layout(maxWidth: width);
  final text = paragraph.text.toPlainText();
  final lines = [
    for (final line in painter.computeLineMetrics())
      painter.getLineBoundary(
        painter.getPositionForOffset(
          Offset(1, line.baseline - line.ascent + line.height / 2),
        ),
      ),
  ];
  painter.dispose();
  return [for (final range in lines) range.textInside(text).trim()];
}

void main() {
  testWidgets('CloudyProse.code is a baseline inline span drawn as the web '
      'code: mono 12 text3 on the well, a line-soft border, 2/6 padding', (
    tester,
  ) async {
    final span = CloudyProse.code(r'$?');
    expect(
      span,
      isA<WidgetSpan>()
          .having(
            (s) => s.alignment,
            'alignment',
            PlaceholderAlignment.baseline,
          )
          .having((s) => s.baseline, 'baseline', TextBaseline.alphabetic),
    );
    await tester.pumpWidget(
      _scene(
        CloudyProse(children: [CloudyProseParagraph(_lead(), key: _k('p'))]),
      ),
    );
    expect(find.byKey(_pill), findsOneWidget);
    final code = tester.renderObject<RenderParagraph>(_para(find.byKey(_pill)));
    final style = code.text.style!;
    expect(style.fontFamily, CloudyType.monoFamily);
    expect(style.fontSize, 12);
    expect(style.fontWeight, FontWeight.w400);
    expect(style.height, 1);
    expect(style.color, cloudyMocha.text3);
    final pill = tester.getRect(find.byKey(_pill));
    final text = tester.getRect(_para(find.byKey(_pill)));
    expect(text.left - pill.left, 7, reason: '1px border + 6px padding');
    expect(pill.right - text.right, 7);
    expect(
      tester.renderObject(find.byKey(_pill)),
      paints
        ..rrect(
          rrect: RRect.fromRectAndRadius(
            Rect.fromLTWH(0, -3, pill.width, text.height + 6),
            const Radius.circular(CloudyRadii.r1),
          ),
          color: cloudyMocha.well,
        )
        ..drrect(color: cloudyMocha.lineSoft),
    );
    // The code sits on the paragraph's baseline as a baseline placeholder of
    // a bare `Text` does: the test engine rounds a placeholder's offset, so
    // the SDK's own control lands 0.1 above its line at 1.0 (measured
    // 2026-11-24).
    final drop =
        _baseline(tester, _para(find.byKey(_pill))) -
        _baseline(tester, _para(find.byKey(_k('p'))));
    expect(drop.abs(), lessThan(0.25));
    await tester.pumpWidget(
      _scene(
        Text.rich(
          key: _k('control'),
          TextSpan(
            style: CloudyType.base.copyWith(height: 1.65),
            children: [
              const TextSpan(text: 'The loop reads '),
              WidgetSpan(
                alignment: PlaceholderAlignment.baseline,
                baseline: TextBaseline.alphabetic,
                child: Text(
                  r'$?',
                  key: _k('control code'),
                  textScaler: TextScaler.noScaling,
                  style: CloudyType.code,
                ),
              ),
              const TextSpan(text: ' after the body.'),
            ],
          ),
        ),
      ),
    );
    expect(
      drop,
      closeTo(
        _baseline(tester, _para(find.byKey(_k('control code')))) -
            _baseline(tester, _para(find.byKey(_k('control')))),
        1e-6,
      ),
    );
  });

  for (final scale in [1.0, 1.3, 2.0]) {
    testWidgets('the painted code text is 12 x $scale against the body '
        '14 x $scale', (tester) async {
      await tester.pumpWidget(
        _scene(
          CloudyProse(children: [CloudyProseParagraph(_lead(), key: _k('p'))]),
          scale: TextScaler.linear(scale),
        ),
      );
      final code = tester.renderObject<RenderParagraph>(
        _para(find.byKey(_pill)),
      );
      expect(code.textScaler, TextScaler.noScaling);
      expect(
        tester.getRect(_para(find.byKey(_pill))).height,
        closeTo(12 * scale, 1e-6),
      );
      final body = tester.renderObject<RenderParagraph>(
        _para(find.byKey(_k('p'))),
      );
      expect(body.textScaler.scale(body.text.style!.fontSize!), 14 * scale);
    });
  }

  for (final (before, after) in [('run ', ' now'), ('הרץ ', ' עכשיו')]) {
    for (final code in [r'$?', '--force', '/healthz', '[2001:db8::1]:8443']) {
      testWidgets('under RTL, $code draws in source order beside "$before" '
          'and the paragraph reads as one node', (tester) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          _scene(
            CloudyProse(
              children: [
                CloudyProseParagraph(
                  TextSpan(
                    children: [
                      TextSpan(text: before),
                      CloudyProse.code(code),
                      TextSpan(text: after),
                    ],
                  ),
                ),
              ],
            ),
            direction: TextDirection.rtl,
          ),
        );
        expect(drawnLines(tester, find.byKey(_pill)), [code]);
        final labels = [
          for (final node in tester.semantics.simulatedAccessibilityTraversal())
            if (node.label.contains(code)) node.label,
        ];
        expect(labels, hasLength(1), reason: '$labels');
        final label = labels.single;
        expect(label.indexOf(before.trim()), lessThan(label.indexOf(code)));
        expect(label.indexOf(code), lessThan(label.indexOf(after.trim())));
        expect(
          RegExp(
            r'[\u{200E}\u{200F}\u{202A}-\u{202E}\u{2066}-\u{2069}\u{FFFC}]',
            unicode: true,
          ).hasMatch(label),
          isFalse,
          reason: label.runes.map((r) => r.toRadixString(16)).join(' '),
        );
        handle.dispose();
      });
    }
  }

  for (final direction in TextDirection.values) {
    testWidgets('a code wider than the line draws every character on one '
        'line past the paragraph end (${direction.name})', (tester) async {
      const long = 'kubectl-rollout-restart-deployment-checkout-api';
      await tester.pumpWidget(
        _scene(
          CloudyProse(
            children: [
              CloudyProseParagraph(
                TextSpan(
                  children: [
                    const TextSpan(text: 'run '),
                    CloudyProse.code(long),
                    const TextSpan(text: ' now'),
                  ],
                ),
                key: _k('p'),
              ),
            ],
          ),
          width: 200,
          direction: direction,
        ),
      );
      expect(tester.takeException(), isNull);
      expect(drawnLines(tester, find.byKey(_pill)), [long]);
      final paragraph = tester.getRect(_para(find.byKey(_k('p'))));
      final text = tester.getRect(_para(find.byKey(_pill)));
      expect(text.width, greaterThan(paragraph.width));
      if (direction == TextDirection.ltr) {
        expect(text.left, greaterThanOrEqualTo(paragraph.left));
        expect(text.right, greaterThan(paragraph.right));
      } else {
        expect(text.right, lessThanOrEqualTo(paragraph.right));
        expect(text.left, lessThan(paragraph.left));
      }
    });
  }

  for (final (text, level, width, scale) in [
    (_galleryH4, 4, 360.0, 2.0),
    ('Why the poller spins on a zero exit status', 1, 361.0, 1.0),
  ]) {
    testWidgets('h$level "$text" at $width wide $scale x balances: no lone '
        'last word, as many lines as a normal wrap', (tester) async {
      await tester.pumpWidget(
        _scene(
          CloudyProse(
            children: [
              CloudyProseHeading(level: level, text: text, key: _k('h')),
            ],
          ),
          width: width,
          scale: TextScaler.linear(scale),
        ),
      );
      final paragraph = tester.renderObject<RenderParagraph>(
        _para(find.byKey(_k('h'))),
      );
      final normal = _normalWrap(paragraph, width);
      expect(normal.length, greaterThan(1), reason: 'the fixture wraps');
      final lines = [
        for (final line in drawnLines(tester, _para(find.byKey(_k('h')))))
          line.trim(),
      ];
      expect(lines, hasLength(normal.length));
      expect(lines.last.split(' ').length, greaterThan(1), reason: '$lines');
      expect(
        lines.last.length,
        greaterThan(normal.last.length),
        reason: 'the balance carries words down: $lines against $normal',
      );
      expect(lines.join(' '), text);
    });
  }

  for (final level in [5, 6]) {
    testWidgets("an h$level heading folds onto h4's look and takes the plain "
        'wrap: tokens.css balances h1-h4 only', (tester) async {
      await tester.pumpWidget(
        _scene(
          CloudyProse(
            children: [
              CloudyProseHeading(level: level, text: _galleryH4, key: _k('h')),
            ],
          ),
          width: 360,
          scale: const TextScaler.linear(2),
        ),
      );
      final paragraph = tester.renderObject<RenderParagraph>(
        _para(find.byKey(_k('h'))),
      );
      final normal = _normalWrap(paragraph, 360);
      expect(normal.length, greaterThan(1), reason: 'the fixture wraps');
      expect([
        for (final line in drawnLines(tester, _para(find.byKey(_k('h')))))
          line.trim(),
      ], normal);
    });
  }

  testWidgets('a paragraph keeps its own node under an app container '
      'semantics', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _scene(
        Semantics(
          container: true,
          child: const CloudyProse(
            children: [
              CloudyProseParagraph(TextSpan(text: 'First paragraph.')),
              CloudyProseParagraph(TextSpan(text: 'Second paragraph.')),
            ],
          ),
        ),
      ),
    );
    final labels = [
      for (final node in tester.semantics.simulatedAccessibilityTraversal())
        if (node.label.isNotEmpty) node.label,
    ];
    expect(labels, ['First paragraph.', 'Second paragraph.']);
    handle.dispose();
  });

  const samples = {
    'latin':
        'The loop reads the status after the body, so the first zero exit '
        'still runs one more pass.',
    'cjk': '循环在主体之后读取状态，因此第一次零退出仍会再运行一次，然后才停下来。',
    'hangul': '루프는 본문 뒤에 상태를 읽으므로 첫 번째 0 종료도 한 번 더 실행됩니다.',
    'hebrew':
        'הלולאה קוראת את המצב אחרי הגוף, '
        'ולכן היציאה הראשונה עדיין מריצה סבב נוסף.',
    'arabic':
        'تقرأ الحلقة الحالة بعد الجسم، '
        'لذلك يظل الخروج الأول يشغل جولة أخرى كاملة.',
  };
  for (final MapEntry(key: script, value: sample) in samples.entries) {
    for (final direction in TextDirection.values) {
      testWidgets('ambient text settings never reach prose text ($script, '
          '${direction.name})', (tester) async {
        Widget prose() => CloudyProse(
          key: _k('prose'),
          children: [
            CloudyProseHeading(level: 2, text: sample),
            CloudyProseParagraph(
              TextSpan(
                children: [
                  TextSpan(text: sample),
                  CloudyProse.code('--force'),
                ],
              ),
            ),
            CloudyProseList(
              ordered: true,
              items: [CloudyProseParagraph(TextSpan(text: sample))],
            ),
            CloudyProseQuote(
              child: CloudyProseParagraph(TextSpan(text: sample)),
            ),
          ],
        );
        List<(String, Rect)> drawn() => [
          for (final p in _paragraphs(tester, find.byKey(_k('prose'))))
            (p.text.toPlainText(), p.localToGlobal(Offset.zero) & p.size),
        ];
        await tester.pumpWidget(
          _scene(prose(), direction: direction, width: 240),
        );
        final plain = drawn();
        await tester.pumpWidget(
          _scene(
            prose(),
            direction: direction,
            width: 240,
            ambient: (child) => DefaultTextHeightBehavior(
              textHeightBehavior: const TextHeightBehavior(
                applyHeightToFirstAscent: false,
                applyHeightToLastDescent: false,
                leadingDistribution: TextLeadingDistribution.even,
              ),
              child: DefaultTextStyle(
                style: const TextStyle(
                  letterSpacing: 3,
                  wordSpacing: 6,
                  height: 3,
                  decoration: TextDecoration.lineThrough,
                  fontStyle: FontStyle.italic,
                ),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                softWrap: false,
                child: child,
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(drawn(), plain);
        for (final p in _paragraphs(tester, find.byKey(_k('prose')))) {
          final style = p.text.style!;
          expect(p.maxLines, isNull);
          expect(p.overflow, TextOverflow.visible);
          // Inline code never breaks (the web's `white-space: nowrap`).
          expect(p.softWrap, p.text.toPlainText() != '--force');
          expect(p.textAlign, TextAlign.start);
          expect(
            p.textHeightBehavior ?? const TextHeightBehavior(),
            const TextHeightBehavior(),
          );
          expect(style.decoration ?? TextDecoration.none, TextDecoration.none);
          expect(style.fontStyle ?? FontStyle.normal, FontStyle.normal);
          expect(style.wordSpacing ?? 0, 0);
        }
      });
    }
  }

  for (final direction in TextDirection.values) {
    testWidgets('a select-all copy reads the code in place with no invisible '
        'character (${direction.name})', (tester) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied =
                (call.arguments as Map<Object?, Object?>)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await tester.pumpWidget(
        _scene(
          CloudyProse(
            children: [
              const CloudyProseHeading(level: 1, text: 'Why it spins'),
              CloudyProseParagraph(_lead()),
              const CloudyProseList(
                ordered: true,
                items: [
                  CloudyProseParagraph(TextSpan(text: 'capture the status')),
                ],
              ),
            ],
          ),
          direction: direction,
          select: true,
        ),
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Why it spins'));
      await tester.pump(const Duration(milliseconds: 500));
      for (final key in [LogicalKeyboardKey.keyA, LogicalKeyboardKey.keyC]) {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
        await tester.sendKeyEvent(key);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
        await tester.pump();
      }
      expect(copied, isNotNull);
      expect(
        copied,
        contains(r'The loop reads $? after the body, so the first'),
      );
      expect(copied, contains('Why it spins'));
      expect(copied, contains('capture the status'));
      expect(copied, isNot(contains('1.')), reason: 'a marker is not content');
      expect(
        RegExp(
          r'[\u{200B}\u{200E}\u{200F}\u{202A}-\u{202E}\u{2060}\u{2066}-\u{2069}\u{FFFC}]',
          unicode: true,
        ).hasMatch(copied!),
        isFalse,
        reason: copied!.runes.map((r) => r.toRadixString(16)).join(' '),
      );
    });
  }

  testWidgets('every paragraph and heading node sits on its drawn box after a '
      'width change, a text-scale change and a live direction flip', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    // A view tall enough that no node is clipped by the page's scroll view.
    tester.view.physicalSize = const Size(2400, 6000);
    addTearDown(tester.view.reset);
    Widget doc() => CloudyProse(
      children: [
        CloudyProseHeading(level: 1, text: 'Why it spins', key: _k('h')),
        CloudyProseParagraph(_lead(), key: _k('p')),
        CloudyProseList(
          items: [
            CloudyProseParagraph(
              const TextSpan(text: 'read the status in the command'),
              key: _k('li'),
            ),
          ],
        ),
      ],
    );
    void expectOnBoxes(String when) {
      final nodes = tester.semantics.simulatedAccessibilityTraversal();
      for (final (id, needle) in [
        ('h', 'Why it spins'),
        ('p', 'The loop reads'),
        ('li', 'read the status'),
      ]) {
        final node = nodes.firstWhere((n) => n.label.contains(needle));
        final rect = semanticsRectInView(tester, node);
        final box = tester.getRect(find.byKey(_k(id)));
        expect(rect.width, greaterThan(0), reason: '$id $when');
        for (final (a, b) in [
          (rect.left, box.left),
          (rect.top, box.top),
          (rect.right, box.right),
          (rect.bottom, box.bottom),
        ]) {
          expect(a, closeTo(b, 0.5), reason: '$id $when: $rect vs $box');
        }
      }
    }

    await tester.pumpWidget(_scene(doc()));
    expectOnBoxes('at first');
    await tester.pumpWidget(_scene(doc(), width: 240));
    expectOnBoxes('after a width change');
    await tester.pumpWidget(
      _scene(doc(), width: 240, scale: const TextScaler.linear(2)),
    );
    expectOnBoxes('after a text-scale change');
    await tester.pumpWidget(
      _scene(
        doc(),
        width: 240,
        scale: const TextScaler.linear(2),
        direction: TextDirection.rtl,
      ),
    );
    expectOnBoxes('after a direction flip');
    handle.dispose();
  });
}
