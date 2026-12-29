// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The copy chip's value reads the way it is written: left to right in any
// language, broken only after a dot while its pieces fit, whole whatever its
// surroundings do to text. How a copy went is in copy_beat_test.dart.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/hit_ring.dart';

const String _mark = '\u{301}';
const String _accented = 'e$_mark';

final Finder _value = find.descendant(
  of: find.byType(CloudyCopyChip),
  matching: find.byWidgetPredicate((w) => w is RichText),
);

Future<void> _pump(
  WidgetTester tester,
  String value, {
  double width = 300,
  double scale = 1,
  TextDirection direction = TextDirection.ltr,
  bool select = false,
}) {
  final chip = CloudyCopyChip(value: value, onCopy: () {});
  return tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme(),
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(scale)),
        child: Directionality(
          textDirection: direction,
          child: DefaultTextStyle(
            style: const TextStyle(letterSpacing: 9, height: 4),
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            child: Center(
              child: SizedBox(
                width: width,
                child: Align(child: select ? SelectionArea(child: chip) : chip),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The drawn lines, each grapheme cluster in its place from left to right,
/// without what only steers the breaks.
List<String> _lines(WidgetTester tester) {
  final paragraph = tester.renderObject<RenderParagraph>(_value);
  final text = paragraph.text.toPlainText(includeSemanticsLabels: false);
  final height = paragraph.textScaler.scale(19);
  final lines = <int, List<(double, String)>>{};
  var at = 0;
  for (final cluster in text.characters) {
    final boxes = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: at, extentOffset: at + cluster.length),
    );
    at += cluster.length;
    if (boxes.isEmpty || cluster == '\u{FEFF}' || cluster == '\u{2009}') {
      continue;
    }
    final rect = boxes.first.toRect();
    (lines[rect.center.dy ~/ height] ??= []).add((rect.left, cluster));
  }
  return [
    for (final line in lines.values)
      (line..sort((a, b) => a.$1.compareTo(b.$1))).map((c) => c.$2).join(),
  ];
}

void main() {
  testWidgets('a value breaks only after a dot, left to right, at every size '
      'and in a selection', (tester) async {
    for (final value in [
      'build-box-01.example-corp.ts.net:8443',
      'deploy.sh',
      'box.example.',
      '[2001:db8::1].example.net:8443',
      'ssh mira@box.example.net',
    ]) {
      for (final (width, scale) in [(300.0, 1.0), (240.0, 1.3), (330.0, 2.0)]) {
        for (final direction in TextDirection.values) {
          for (final select in [false, true]) {
            final reason = '$value: $width at $scale, $direction, $select';
            await _pump(
              tester,
              value,
              width: width,
              scale: scale,
              direction: direction,
              select: select,
            );
            expect(tester.takeException(), isNull, reason: reason);
            final lines = _lines(tester);
            expect(lines.join(), value, reason: reason);
            for (final line in lines.take(lines.length - 1)) {
              expect(line, endsWith('.'), reason: reason);
            }
          }
        }
      }
    }
  });

  testWidgets('a piece wider than the line loses no sign and splits none', (
    tester,
  ) async {
    final value = 'a\u{1D518}b.\u{1F469}\u{200D}\u{1F4BB}x.${_accented * 40}:1';
    for (final width in [90.0, 140.0]) {
      await _pump(tester, value, width: width);
      expect(tester.takeException(), isNull);
      expect(_lines(tester).join(), value);
    }
  });

  testWidgets('its least width holds its widest piece', (tester) async {
    await _pump(tester, 'a.build-box-01.net', width: 400);
    final chip = tester.renderObject<RenderBox>(find.byType(CloudyCopyChip));
    final least = chip.getMinIntrinsicWidth(double.infinity);
    await _pump(tester, 'a.build-box-01.net', width: least + 0.01);
    expect(_lines(tester), ['a.', 'build-box-01.', 'net']);
  });

  testWidgets('it is one button named Copy with the value as its value, and a '
      'finger reaches it at its full target', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, 'box.example.net');
    expect(
      tester.getSemantics(find.byType(CloudyCopyChip)),
      matchesSemantics(
        label: 'Copy',
        value: 'box.example.net',
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        isFocusable: true,
        hasTapAction: true,
        hasFocusAction: true,
      ),
    );
    var copies = 0;
    await expectPhoneRings(
      tester,
      build: () => CloudyCopyChip(value: 'box.net', onCopy: () => copies++),
      box: find.byType(CloudyCopyChip),
      height: 32,
      count: () => copies,
    );
    await tester.pumpAndSettle(CloudyMotion.copied);
    handle.dispose();
  });
}
