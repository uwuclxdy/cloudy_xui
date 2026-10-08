// CloudyCodeHead pins: the head is one construction, so a standalone head
// paints the code block's own head pixel for pixel, for every slot shape, in
// both themes. The head's height comes from the web `.code-head` rule: 8px
// padding above and below an 11px line at line-height 1, plus the 1px top
// border (no bottom border), 28px.
import 'dart:typed_data';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const ValueKey<String> _boundary = ValueKey('boundary');

const double _width = 400;

const _code = 'cargo build --release';

Widget _app(Brightness brightness, Widget child) {
  final ground = brightness == Brightness.dark
      ? cloudyMocha.bg
      : cloudyLatte.bg;
  return MaterialApp(
    theme: buildCloudyTheme(brightness: brightness)
        .copyWith(platform: TargetPlatform.macOS),
    home: Align(
      alignment: Alignment.topLeft,
      child: RepaintBoundary(
        key: _boundary,
        child: ColoredBox(
          color: ground,
          child: SizedBox(width: _width, child: child),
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
}
