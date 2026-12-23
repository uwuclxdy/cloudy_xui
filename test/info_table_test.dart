// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyInfoTable pins. The key column layout (the default): the 140px
// sentence-case key column (11px 500 sans text4) grown to the widest key plus
// the web cell's 24px of padding, and the mono value column (12px text), the
// 8/12 row padding, and the line-soft hairline that drops on the last row;
// the value column's floor (42, or a child row's minimum width) narrows the
// 140 down to the widest key plus that padding. The trailing layout: each
// row's content 20 in while its hairline runs the table's whole width, the
// key column the widest key's own width, values end-aligned 24 past it,
// mirrored under right-to-left text, every key's and value's node on its
// drawn box. Both: every row stacks once a key would be cut, the value column
// would fall under its floor, or a text value would hold one word a line; the
// three row kinds, the key on the value's first baseline, the balanced text
// value, mono values in their own left-to-right order, and a select-all copy
// holding only the values' own characters.
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/info_table.dart' show RenderCloudyInfoRows;
import 'package:flutter/rendering.dart'
    show RenderParagraph, RenderProxyBox, TextBaseline;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/hit_ring.dart' show semanticsRectInView;
import 'helpers/rtl.dart' show readOrder;
import 'helpers/text_lines.dart';

const String _host = 'box.example.ts.net:8443';
const String _access = 'Switches accounts and edits the chain';

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: child),
);

Widget _appNarrow(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: SizedBox(width: 200, child: child)),
);

/// [child] in a [width] slot on a fine platform under [direction] and
/// [scale], optionally under a `SelectionArea`.
Widget _scene(
  Widget child, {
  double width = 319,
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
              child: select ? SelectionArea(child: child) : child,
            ),
          ),
        ),
      ),
    ),
  ),
);

/// The sample's rows: a mono value, a text value and a copy chip.
List<CloudyInfoRow> _sampleRows({String access = _access}) => [
  const CloudyInfoRow(key: 'Name', value: 'phone'),
  CloudyInfoRow.text(key: 'Access', text: access),
  CloudyInfoRow.child(
    key: 'Computer',
    child: CloudyCopyChip(value: _host, onCopy: () {}),
  ),
];

/// [style] as a `Text` under a `Scaffold` draws it: the token style over the
/// page's default text style, the theme's body style with its English
/// typography geometry, as `Theme.of` resolves it.
TextStyle _onPage(TextStyle style) {
  final theme = buildCloudyTheme();
  final page = ThemeData.localize(
    theme,
    theme.typography.geometryThemeFor(ScriptCategory.englishLike),
  );
  return page.textTheme.bodyMedium!.merge(style);
}

TextStyle get _keyStyle => _onPage(CloudyType.xs.copyWith(height: 1.5));
TextStyle get _bodyStyle => _onPage(CloudyType.base.copyWith(height: 1.5));
TextStyle get _chipStyle => _onPage(CloudyType.data.copyWith(height: 1.6));

/// The widest dot-ended piece of [value] in the chip's face at [scale].
double _widestPiece(String value, TextScaler scale) {
  var widest = 0.0;
  for (final match in RegExp(r'[^.]*\.|[^.]+$').allMatches(value)) {
    final width = _width(match[0]!, _chipStyle, scale: scale);
    if (width > widest) widest = width;
  }
  return widest;
}

/// The chip's floor for the value column at [scale]: its inner padding, the
/// `--space-2` start and end, the 24px copy button, and its widest piece.
double _chipFloor(String value, TextScaler scale) =>
    2 + 2 * CloudySpace.s2 + 24 + _widestPiece(value, scale);

/// The trailing layout's value column at [width]: past the widest [keys]
/// entry's own width while the rows stand beside their keys, the whole room
/// once they [stacked].
double _trailingColumn(
  double width,
  List<String> keys,
  TextScaler scale, {
  required bool stacked,
}) {
  var key = 0.0;
  for (final text in keys) {
    key = math.max(key, _width(text, _keyStyle, scale: scale));
  }
  final room = width - 2 * CloudySpace.s5;
  return stacked ? room : room - key - CloudySpace.s6;
}

/// The key column layout's key column at [width] while its child value's floor
/// still leaves its key whole: the 140 grown to [key] plus its 24 of padding,
/// narrowed to what the room leaves past the floor.
double _keyColumnRoom(
  double width,
  String chipValue,
  String key,
  TextScaler scale,
) {
  final own = math.max<double>(140, _width(key, _keyStyle, scale: scale) + 24);
  return math.min<double>(
    own,
    width - 2 * CloudySpace.s3 - _chipFloor(chipValue, scale),
  );
}

/// Every character of the chip in an info table draws at its own width, inside
/// the chip's value area, and no two characters overlap. The expected widths
/// come from the chip's face measured apart from the table; each piece fits the
/// area, so each paragraph lays out whole.
void _expectChipPiecesFit(
  WidgetTester tester,
  String value,
  TextScaler scale,
  String reason,
) {
  final chip = tester.getRect(find.byType(CloudyCopyChip));
  final button = tester.getRect(
    find.byKey(const ValueKey('cloudyCopyChipButton')),
  );
  // The copy button takes the chip's ambient end: right under left-to-right
  // text, left under right-to-left.
  final area = button.center.dx > chip.center.dx
      ? Rect.fromLTRB(
          chip.left + 1 + CloudySpace.s2,
          chip.top,
          button.left - CloudySpace.s2,
          chip.bottom,
        )
      : Rect.fromLTRB(
          button.right + CloudySpace.s2,
          chip.top,
          chip.right - 1 - CloudySpace.s2,
          chip.bottom,
        );
  final clusters = drawnClusters(tester, find.byType(CloudyCopyChip));
  expect(clusters.map((c) => c.text).join(), value, reason: reason);
  // A glyph's selection box overhangs its advance by a sub-pixel side bearing
  // (0.2 measured on the test font's 12px face), still inside the 8px gap
  // before the copy button.
  const bearing = 0.5;
  for (final cluster in clusters) {
    expect(
      cluster.rect.width,
      greaterThan(0),
      reason: '$reason: ${cluster.text} draws a box',
    );
    expect(
      cluster.rect.left,
      greaterThanOrEqualTo(area.left - bearing),
      reason: '$reason: ${cluster.text} keeps the value area',
    );
    expect(
      cluster.rect.right,
      lessThanOrEqualTo(area.right + bearing),
      reason: '$reason: ${cluster.text} keeps the value area',
    );
  }
  for (var i = 0; i < clusters.length; i++) {
    for (var j = i + 1; j < clusters.length; j++) {
      final overlap = clusters[i].rect.intersect(clusters[j].rect);
      expect(
        overlap.width > 0 && overlap.height > 0,
        isFalse,
        reason: '$reason: ${clusters[i].text} and ${clusters[j].text} overlap',
      );
    }
  }
  final pieces = find.descendant(
    of: find.byType(CloudyCopyChip),
    matching: find.byType(RichText),
  );
  for (final element in pieces.evaluate()) {
    final paragraph = element.renderObject! as RenderParagraph;
    final text = paragraph.text.toPlainText(includeSemanticsLabels: false);
    final natural = _width(text, _chipStyle, scale: scale);
    if (natural <= area.width + 0.01) {
      expect(
        paragraph.size.width,
        closeTo(natural, 0.01),
        reason: '$reason: $text draws at its own width',
      );
    } else {
      expect(
        paragraph.size.width,
        lessThanOrEqualTo(area.width + 0.01),
        reason: '$reason: $text breaks inside the line',
      );
    }
  }
}

/// [text]'s laid-out painter in [style] at [scale], measured apart from the
/// table; [maxWidth] wraps it as a plain paragraph would.
TextPainter _painter(
  String text,
  TextStyle style, {
  TextScaler scale = TextScaler.noScaling,
  double maxWidth = double.infinity,
}) => TextPainter(
  text: TextSpan(text: text, style: style),
  textDirection: TextDirection.ltr,
  textScaler: scale,
)..layout(maxWidth: maxWidth);

double _width(String text, TextStyle style, {TextScaler? scale}) {
  final painter = _painter(text, style, scale: scale ?? TextScaler.noScaling);
  final width = painter.width;
  painter.dispose();
  return width;
}

/// [text]'s lines as a plain greedy wrap at [maxWidth] lays them out.
List<String> _greedyLines(
  String text,
  TextStyle style,
  double maxWidth, {
  TextScaler scale = TextScaler.noScaling,
}) {
  final painter = _painter(text, style, scale: scale, maxWidth: maxWidth);
  final lines = <String>[];
  var offset = 0;
  while (offset < text.length) {
    final range = painter.getLineBoundary(TextPosition(offset: offset));
    lines.add(text.substring(range.start, range.end).trim());
    offset = range.end > offset ? range.end : offset + 1;
  }
  painter.dispose();
  return lines;
}

Finder get _table => find.byType(CloudyInfoTable);

Finder _paragraph(String text) => find.text(text, findRichText: true);

/// The drawn lines of the paragraph showing [text], trimmed.
List<String> _lines(WidgetTester tester, String text) => [
  for (final line in drawnLines(tester, _paragraph(text).first)) line.trim(),
];

/// The view y of the first alphabetic baseline the first paragraph at or
/// under [of] draws: its dry baseline under the constraints it was laid out
/// at, the same layout read again.
double _firstBaseline(WidgetTester tester, Finder of) {
  final paragraph = tester.renderObject<RenderParagraph>(
    find
        .descendant(
          of: of,
          matching: find.byWidgetPredicate((widget) => widget is RichText),
          matchRoot: true,
        )
        .first,
  );
  final baseline = paragraph.getDryBaseline(
    paragraph.constraints,
    TextBaseline.alphabetic,
  )!;
  return paragraph.localToGlobal(Offset(0, baseline)).dy;
}

double _baselineOfText(WidgetTester tester, String text) =>
    _firstBaseline(tester, _paragraph(text).first);

/// A pumped keyColumn table's geometry, in table-local pixels: each row's top
/// and height, the hairline under every row but the last, and each row's key
/// and value boxes, read off its render object.
class _TableGeometry {
  /// Records one pumped table's geometry.
  // ignore: unnecessary_type_name_in_constructor
  const _TableGeometry({
    required this.size,
    required this.tops,
    required this.heights,
    required this.lines,
    required this.keys,
    required this.values,
  });

  final Size size;
  final List<double> tops;
  final List<double> heights;
  final List<double> lines;
  final List<Rect> keys;
  final List<Rect> values;
}

_TableGeometry _geometry(
  WidgetTester tester, {
  required List<String> keys,
  required List<Finder> values,
}) {
  final table = tester.getRect(find.byType(CloudyInfoTable));
  final tops = <double>[];
  final heights = <double>[];
  final rows = tester.renderObject<RenderCloudyInfoRows>(
    find.byKey(const ValueKey('cloudyInfoRows')),
  );
  var top = 0.0;
  for (final height in rows.debugRowHeights) {
    tops.add(top);
    heights.add(height);
    top += height;
  }
  final lines = [for (final line in rows.debugHairlines) line.top];
  return _TableGeometry(
    size: table.size,
    tops: tops,
    heights: heights,
    lines: lines,
    keys: [
      for (final key in keys)
        tester.getRect(find.text(key)).shift(-table.topLeft),
    ],
    values: [
      for (final value in values) tester.getRect(value).shift(-table.topLeft),
    ],
  );
}

/// The rows of the two tables the parity pins compare: a child row whose
/// value takes the value column at the height of the mono row it stands in
/// for. Its own minimum intrinsic width is zero, so it floors nothing past the
/// 42 value column.
List<CloudyInfoRow> _parityRows({
  required bool baselineFirstRow,
  required bool child,
  double standInHeight = 0,
}) => [
  if (baselineFirstRow)
    const CloudyInfoRow.text(key: 'Access', text: 'Switches accounts')
  else
    const CloudyInfoRow(key: 'Branch', value: 'main'),
  if (child)
    CloudyInfoRow.child(
      key: 'Commit',
      child: IgnoreBaseline(
        child: SizedBox(
          key: const ValueKey('standIn'),
          height: standInHeight,
          child: const Row(),
        ),
      ),
    )
  else
    const CloudyInfoRow(key: 'Commit', value: '3f8a2c1'),
  const CloudyInfoRow(key: 'Region', value: 'eu-1'),
];

List<String> _parityKeys({required bool baselineFirstRow}) => [
  if (baselineFirstRow) 'Access' else 'Branch',
  'Commit',
  'Region',
];

void main() {
  testWidgets('the key is 11px 500 sans text4 and the value 12px mono text', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const CloudyInfoTable(
          rows: [
            CloudyInfoRow(key: 'Branch', value: 'main'),
            CloudyInfoRow(key: 'Commit', value: '3f8a2c1'),
          ],
        ),
      ),
    );
    final key = tester.widget<Text>(find.text('Branch'));
    expect(key.style!.fontSize, CloudyType.xs.fontSize);
    expect(key.style!.fontWeight, CloudyType.w500);
    expect(key.style!.fontFamily, CloudyType.sansFamily);
    expect(key.style!.color, cloudyMocha.text4);
    final value = tester.widget<Text>(
      find.byKey(const ValueKey('cloudyInfoValue0')),
    );
    expect(value.style!.fontSize, CloudyType.data.fontSize);
    expect(value.style!.fontFamily, CloudyType.monoFamily);
    expect(value.style!.color, cloudyMocha.text);
  });

  test('the key column layout is the default', () {
    expect(const CloudyInfoTable(rows: []).layout, CloudyInfoLayout.keyColumn);
  });

  testWidgets('rows divide with a line-soft hairline except the last', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const CloudyInfoTable(
          rows: [
            CloudyInfoRow(key: 'Branch', value: 'main'),
            CloudyInfoRow(key: 'Commit', value: '3f8a2c1'),
          ],
        ),
      ),
    );
    final rows = tester.renderObject<RenderCloudyInfoRows>(
      find.byKey(const ValueKey('cloudyInfoRows')),
    );
    expect(rows.debugRowHeights, hasLength(2));
    expect(rows.lineColor, cloudyMocha.lineSoft);
    // One 1px line, on the first row's last pixel row; none under the last.
    expect(rows.debugHairlines, [
      Rect.fromLTWH(0, rows.debugRowHeights.first - 1, rows.size.width, 1),
    ]);
    final table = tester.getRect(_table);
    for (final (key, top) in [
      ('Branch', 0.0),
      ('Commit', rows.debugRowHeights.first),
    ]) {
      final rect = tester.getRect(find.text(key));
      expect(
        rect.left,
        closeTo(table.left + CloudySpace.s3, 0.01),
        reason: key,
      );
      expect(rect.top, closeTo(table.top + top + 8, 0.01), reason: key);
    }
  });

  testWidgets('the key column is 140px wide', (tester) async {
    await tester.pumpWidget(
      _app(
        const CloudyInfoTable(
          rows: [CloudyInfoRow(key: 'Branch', value: 'main')],
        ),
      ),
    );
    expect(tester.getSize(find.text('Branch')).width, 140);
  });

  testWidgets('a long unbroken token wraps inside the box', (tester) async {
    const hash =
        '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
    await tester.pumpWidget(
      _appNarrow(
        const CloudyInfoTable(
          rows: [CloudyInfoRow(key: 'Hash', value: hash)],
        ),
      ),
    );
    final size = tester.getSize(find.byKey(const ValueKey('cloudyInfoValue0')));
    expect(size.height, greaterThan(30));
  });

  testWidgets('a text value is the 14px body face at 1.5 in text', (
    tester,
  ) async {
    for (final layout in CloudyInfoLayout.values) {
      await tester.pumpWidget(
        _scene(CloudyInfoTable(layout: layout, rows: _sampleRows())),
      );
      final style = tester
          .renderObject<RenderParagraph>(_paragraph(_access))
          .text
          .style!;
      expect(style.fontFamily, CloudyType.sansFamily, reason: layout.name);
      expect(style.fontSize, 14, reason: layout.name);
      expect(style.height, 1.5, reason: layout.name);
      expect(style.fontWeight, CloudyType.w400, reason: layout.name);
      expect(style.color, cloudyMocha.text, reason: layout.name);
    }
  });

  testWidgets('a two-line text value never leaves one word alone', (
    tester,
  ) async {
    // The value column is one pixel wider than all but the last word, so a
    // greedy wrap leaves `chain` alone on the second line.
    final prefix = _width('Switches accounts and edits the', _bodyStyle);
    final column = prefix + 1;
    expect(_greedyLines(_access, _bodyStyle, column), [
      'Switches accounts and edits the',
      'chain',
    ]);
    for (final (layout, width) in [
      (CloudyInfoLayout.keyColumn, 12 + 140 + column + 12),
      (
        CloudyInfoLayout.trailing,
        2 * CloudySpace.s5 + _width('Computer', _keyStyle) + 24 + column,
      ),
    ]) {
      await tester.pumpWidget(
        _scene(
          CloudyInfoTable(layout: layout, rows: _sampleRows()),
          width: width,
        ),
      );
      final lines = _lines(tester, _access);
      expect(lines, hasLength(2), reason: layout.name);
      expect(lines.join(' '), _access, reason: layout.name);
      expect(
        lines.last.split(' ').length,
        greaterThan(1),
        reason: '${layout.name}: $lines',
      );
    }
  });

  testWidgets('the balance never splits a word a plain wrap keeps whole', (
    tester,
  ) async {
    const scale = TextScaler.linear(2);
    const text = 'Reads sessions only';
    // Stacked at 200 (beside its key, a three-word value that wraps leaves a
    // word alone), the value takes the whole 160 room, where no two of its
    // words fit one line.
    final rows = _sampleRows(access: text);
    await tester.pumpWidget(
      _scene(
        CloudyInfoTable(layout: CloudyInfoLayout.trailing, rows: rows),
        width: 200,
        scale: scale,
      ),
    );
    expect(_rowsStacked(tester, rows, 'stacked'), isTrue);
    const column = 200 - 2 * CloudySpace.s5;
    final greedy = _greedyLines(text, _bodyStyle, column, scale: scale);
    final lines = _lines(tester, text);
    expect(lines, ['Reads', 'sessions', 'only']);
    expect(lines, hasLength(greedy.length));
  });

  testWidgets('a balanced value keeps a plain wrap line count', (tester) async {
    const long =
        'Reads every session on the chain and switches the active account '
        'when the owner asks for it from the phone';
    // At 2.0x the chip floor would cut `Computer`, so the rows stack.
    for (final (scale, stacked) in [(1.0, false), (1.3, false), (2.0, true)]) {
      final scaler = TextScaler.linear(scale);
      final rows = _sampleRows(access: long);
      await tester.pumpWidget(
        _scene(
          CloudyInfoTable(layout: CloudyInfoLayout.trailing, rows: rows),
          scale: scaler,
        ),
      );
      expect(_rowsStacked(tester, rows, '$scale'), stacked, reason: '$scale');
      final column = _trailingColumn(
        319,
        ['Name', 'Access', 'Computer'],
        scaler,
        stacked: stacked,
      );
      final greedy = _greedyLines(long, _bodyStyle, column, scale: scaler);
      final lines = _lines(tester, long);
      expect(lines.join(' '), long, reason: '$scale');
      expect(lines, hasLength(greedy.length), reason: '$scale');
    }
  });

  testWidgets('a child value lays out any widget', (tester) async {
    for (final layout in CloudyInfoLayout.values) {
      await tester.pumpWidget(
        _scene(
          CloudyInfoTable(
            layout: layout,
            rows: const [
              CloudyInfoRow.child(
                key: 'Status',
                child: SizedBox(key: ValueKey('probe'), width: 40, height: 30),
              ),
            ],
          ),
        ),
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('probe'))),
        const Size(40, 30),
        reason: layout.name,
      );
    }
  });

  testWidgets('the key sits on the value first baseline', (tester) async {
    for (final direction in TextDirection.values) {
      for (final layout in CloudyInfoLayout.values) {
        await tester.pumpWidget(
          _scene(
            CloudyInfoTable(layout: layout, rows: _sampleRows()),
            direction: direction,
          ),
        );
        final reason = '${layout.name} ${direction.name}';
        expect(
          _baselineOfText(tester, 'Access'),
          closeTo(_baselineOfText(tester, _access), 0.01),
          reason: '$reason text',
        );
        expect(
          _baselineOfText(tester, 'Computer'),
          closeTo(_firstBaseline(tester, find.byType(CloudyCopyChip)), 0.01),
          reason: '$reason chip',
        );
        if (layout == CloudyInfoLayout.trailing) {
          expect(
            _baselineOfText(tester, 'Name'),
            closeTo(_baselineOfText(tester, 'phone'), 0.01),
            reason: '$reason mono',
          );
        } else {
          // Today's look: a mono row stays top-aligned.
          expect(
            tester.getRect(find.text('Name')).top,
            tester.getRect(find.text('phone')).top,
            reason: '$reason mono',
          );
        }
      }
    }
  });

  testWidgets('trailing rows sit 20 in with values at the end, mirrored', (
    tester,
  ) async {
    const width = 359.0;
    const long = CloudyInfoRow(
      key: 'Commit',
      value: '3f8a2c1e9b7d4a6f3f8a2c1e9b7d4a6f3f8a2c1e9b7d4a6f3f8a2c1e9b7d4a6f',
    );
    final keyWidth = _width('Computer', _keyStyle);
    for (final direction in TextDirection.values) {
      await tester.pumpWidget(
        _scene(
          CloudyInfoTable(
            layout: CloudyInfoLayout.trailing,
            rows: [..._sampleRows(), long],
          ),
          width: width,
          direction: direction,
        ),
      );
      final ltr = direction == TextDirection.ltr;
      final table = tester.getRect(_table);
      final reason = direction.name;
      expect(table.width, width, reason: reason);
      final start = ltr ? table.left : table.right;
      for (final key in ['Name', 'Access', 'Computer', 'Commit']) {
        final rect = tester.getRect(find.text(key));
        expect(
          ltr ? rect.left : rect.right,
          closeTo(ltr ? start + CloudySpace.s5 : start - CloudySpace.s5, 0.01),
          reason: '$reason $key sits 20 in at the start',
        );
        expect(drawnLines(tester, find.text(key)), [
          key,
        ], reason: '$reason $key on one line');
      }
      expect(tester.getSize(find.text('Computer')).width, keyWidth);
      expect(keyWidth, closeTo(53.5, 0.01), reason: 'the render key column');
      for (final value in [
        find.text('phone'),
        _paragraph(_access),
        find.byType(CloudyCopyChip),
        find.text(long.value!),
      ]) {
        final rect = tester.getRect(value);
        expect(
          ltr ? rect.right : rect.left,
          closeTo(
            ltr ? table.right - CloudySpace.s5 : table.left + CloudySpace.s5,
            0.01,
          ),
          reason: '$reason $value ends the row 20 in',
        );
      }
      // The long value fills its column: the column starts 24 past the
      // widest key, 20 in from the table's edge.
      final column = tester.getRect(find.text(long.value!));
      expect(
        column.width,
        closeTo(width - 2 * CloudySpace.s5 - keyWidth - 24, 0.01),
        reason: reason,
      );
      expect(
        ltr ? column.left : column.right,
        closeTo(
          ltr
              ? table.left + CloudySpace.s5 + keyWidth + 24
              : table.right - CloudySpace.s5 - keyWidth - 24,
          0.01,
        ),
        reason: reason,
      );
    }
  });

  testWidgets('trailing rows are the render heights 34, 58 and 42', (
    tester,
  ) async {
    await tester.pumpWidget(
      _scene(
        CloudyInfoTable(layout: CloudyInfoLayout.trailing, rows: _sampleRows()),
        width: 359,
      ),
    );
    final rows = tester.renderObject<RenderCloudyInfoRows>(
      find.byKey(const ValueKey('cloudyInfoRows')),
    );
    // The render's 34 is the mono value's 18 and the 16 padding; the 11px
    // key's line box (17 in the test font) hangs 0.41 further below the
    // shared baseline than the value's, which the row keeps.
    expect(rows.debugRowHeights[0], closeTo(34, 0.5));
    expect(rows.debugRowHeights[1], 58);
    expect(rows.debugRowHeights[2], 42);
    final chip = tester.getSize(find.byType(CloudyCopyChip));
    expect(chip.width, closeTo(213.4, 0.05), reason: 'the render chip');
    expect(chip.height, 26);
    expect(_lines(tester, _access), hasLength(2));
    expect(drawnLines(tester, find.byType(CloudyCopyChip)), [_host]);
  });

  testWidgets('the trailing table answers intrinsics, a dry layout and a '
      'baseline', (tester) async {
    await tester.pumpWidget(
      _scene(
        CloudyInfoTable(layout: CloudyInfoLayout.trailing, rows: _sampleRows()),
        width: 359,
      ),
    );
    final rows = tester.renderObject<RenderCloudyInfoRows>(
      find.byKey(const ValueKey('cloudyInfoRows')),
    );
    final size = tester.getSize(find.byKey(const ValueKey('cloudyInfoRows')));
    // A dry pass over a chip row: no assert, and the same box the layout made.
    expect(rows.getDryLayout(BoxConstraints.tightFor(width: size.width)), size);
    expect(rows.getMinIntrinsicHeight(size.width), closeTo(size.height, 0.01));
    expect(rows.getMaxIntrinsicHeight(size.width), closeTo(size.height, 0.01));
    final keyWidth = tester.getSize(find.text('Computer')).width;
    final widestValue = [
      tester.getSize(find.text('phone')).width,
      _width(_access, _bodyStyle),
      tester.getSize(find.byType(CloudyCopyChip)).width,
    ].reduce((a, b) => a > b ? a : b);
    expect(
      rows.getMaxIntrinsicWidth(double.infinity),
      closeTo(2 * CloudySpace.s5 + keyWidth + 24 + widestValue, 0.01),
    );
    // The minimum intrinsic width: the insets, the widest key, the gap and
    // the widest value's own minimum.
    final widestMin = [
      for (final value in [
        find.byKey(const ValueKey('cloudyInfoValue0')),
        find.byKey(const ValueKey('cloudyInfoValue1')),
        find.byType(CloudyCopyChip),
      ])
        tester
            .renderObject<RenderBox>(value)
            .getMinIntrinsicWidth(double.infinity),
    ].reduce(math.max);
    expect(
      rows.getMinIntrinsicWidth(double.infinity),
      closeTo(2 * CloudySpace.s5 + keyWidth + 24 + widestMin, 0.01),
    );
    // The first row's shared baseline: the deeper of its two cells' own.
    final baseline = rows.getDryBaseline(
      BoxConstraints.tightFor(width: size.width),
      TextBaseline.alphabetic,
    );
    expect(baseline, isNotNull);
    final shared = [
      _baselineOfText(tester, 'Name'),
      _baselineOfText(tester, 'phone'),
    ].reduce((a, b) => a > b ? a : b);
    expect(rows.localToGlobal(Offset(0, baseline!)).dy, closeTo(shared, 0.01));
  });

  testWidgets('the trailing table sits in a baseline row on its first row', (
    tester,
  ) async {
    await tester.pumpWidget(
      _scene(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              const Text('Computer'),
              Flexible(
                child: CloudyInfoTable(
                  layout: CloudyInfoLayout.trailing,
                  rows: _sampleRows(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    // The row aligns the table on the first row's shared baseline, not its
    // top: the text beside it shifts by the difference.
    final shared = [
      _baselineOfText(tester, 'Name'),
      _baselineOfText(tester, 'phone'),
    ].reduce((a, b) => a > b ? a : b);
    expect(_baselineOfText(tester, 'Computer'), closeTo(shared, 0.01));
  });

  testWidgets('an IntrinsicHeight ancestor sizes the trailing table to its '
      'rows', (tester) async {
    Widget table() =>
        CloudyInfoTable(layout: CloudyInfoLayout.trailing, rows: _sampleRows());
    await tester.pumpWidget(_scene(table()));
    final natural = tester.getSize(
      find.byKey(const ValueKey('cloudyInfoRows')),
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_scene(IntrinsicHeight(child: table())));
    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(find.byKey(const ValueKey('cloudyInfoRows'))),
      natural,
      reason: 'IntrinsicHeight sizes the table to its own rows',
    );
  });

  testWidgets('an ancestor maxLines 1 and ellipsis never cuts a value', (
    tester,
  ) async {
    const long =
        'Reads every session on the chain and switches the active account';
    const hash =
        '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
    for (final layout in CloudyInfoLayout.values) {
      await tester.pumpWidget(
        _scene(
          DefaultTextStyle.merge(
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            child: CloudyInfoTable(
              layout: layout,
              rows: const [
                CloudyInfoRow(key: 'Hash', value: hash),
                CloudyInfoRow.text(key: 'Access', text: long),
              ],
            ),
          ),
        ),
      );
      final reason = layout.name;
      expect(tester.takeException(), isNull, reason: reason);
      expect(
        _lines(tester, long).join(' '),
        long,
        reason: '$reason keeps the text value whole',
      );
      expect(_lines(tester, long).length, greaterThan(1), reason: reason);
      expect(
        drawnLines(tester, find.text(hash)).join(),
        hash,
        reason: '$reason keeps the mono value whole',
      );
    }
  });

  // Every inherited text setting that can cap, wrap off or ellipsize a value:
  // the `DefaultTextStyle`'s maxLines, softWrap and overflow, and the style's
  // own overflow, which `Text.build` reads ahead of the default style's. A
  // plain keyColumn table (no child row) draws whole too.
  testWidgets('no ambient text setting cuts a value', (tester) async {
    const text = 'Reads sessions only';
    const mono = '/var/lib/cloudy/sessions';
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
      for (final layout in CloudyInfoLayout.values) {
        for (final width in [200.0, 393.0]) {
          await tester.pumpWidget(
            _scene(
              wrap(
                CloudyInfoTable(
                  layout: layout,
                  rows: const [
                    CloudyInfoRow.text(key: 'Access', text: text),
                    CloudyInfoRow(key: 'Path', value: mono),
                  ],
                ),
              ),
              width: width,
            ),
          );
          final reason = '$name, ${layout.name}, $width';
          expect(tester.takeException(), isNull, reason: reason);
          expect(
            drawnClusters(
              tester,
              _paragraph(text).first,
            ).map((cluster) => cluster.text).join(),
            text,
            reason: '$reason keeps the text value whole',
          );
          expect(
            drawnClusters(
              tester,
              _paragraph(mono).first,
            ).map((cluster) => cluster.text).join(),
            mono,
            reason: '$reason keeps the mono value whole',
          );
        }
      }
    }
  });

  testWidgets('a 2.0x table stacks rather than squeeze its values under 42', (
    tester,
  ) async {
    const scale = TextScaler.linear(2);
    final keyWidth = _width('Account email', _keyStyle, scale: scale);
    for (final row in const [
      CloudyInfoRow(key: 'Account email', value: 'phone'),
      CloudyInfoRow.text(key: 'Account email', text: 'Reads sessions only'),
    ]) {
      await tester.pumpWidget(
        _scene(
          CloudyInfoTable(layout: CloudyInfoLayout.trailing, rows: [row]),
          width: 200,
          scale: scale,
        ),
      );
      expect(tester.takeException(), isNull);
      expect(_rowsStacked(tester, [row], '200'), isTrue);
      expect(
        tester.getRect(find.text('Account email')).width,
        closeTo(keyWidth, 0.01),
        reason: 'the stacked key is whole',
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('cloudyInfoValue0'))).width,
        greaterThan(0),
        reason: 'the value lays out',
      );
    }
    // The mono row stands beside its whole key while that leaves a 42 value
    // column, and stacks a pixel short of it.
    const row = CloudyInfoRow(key: 'Account email', value: 'phone');
    final threshold = 2 * CloudySpace.s5 + keyWidth + CloudySpace.s6 + 42;
    for (final (width, stacked) in [
      (threshold + 1, false),
      (threshold - 1, true),
    ]) {
      await tester.pumpWidget(
        _scene(
          const CloudyInfoTable(layout: CloudyInfoLayout.trailing, rows: [row]),
          width: width,
          scale: scale,
        ),
      );
      expect(
        _rowsStacked(tester, const [row], '$width'),
        stacked,
        reason: '$width',
      );
    }
  });

  testWidgets('a chip row floors the trailing value column at the chip', (
    tester,
  ) async {
    const value = 'box.tail1234.ts.net:8443';
    // The chip's fixed cost: its 1px inner padding each side, the --space-2
    // start and end, and the 24px copy button.
    const cost = 2 + 2 * CloudySpace.s2 + 24;
    for (final (width, scale, longKey) in [
      (
        280.0,
        TextScaler.noScaling,
        'Notification preferences for this computer',
      ),
      (280.0, const TextScaler.linear(2), 'Notification preferences'),
    ]) {
      final reason = '${width}px at ${scale.scale(1)}x';
      final floor = cost + _widestPiece(value, scale);
      await tester.pumpWidget(
        _scene(
          CloudyInfoTable(
            layout: CloudyInfoLayout.trailing,
            rows: [
              CloudyInfoRow(key: longKey, value: 'phone'),
              CloudyInfoRow.child(
                key: 'Computer',
                child: CloudyCopyChip(value: value, onCopy: () {}),
              ),
            ],
          ),
          width: width,
          scale: scale,
        ),
      );
      expect(tester.takeException(), isNull, reason: reason);
      // The floor leaves the long key no room beside its value: the rows
      // stack, and the key keeps one line, clipped only past the content
      // width.
      expect(
        _rowsStacked(tester, [
          CloudyInfoRow(key: longKey, value: 'phone'),
        ], reason),
        isTrue,
        reason: reason,
      );
      const room = 280 - 2 * CloudySpace.s5;
      expect(
        tester.getSize(find.text(longKey)).width,
        closeTo(math.min(room, _width(longKey, _keyStyle, scale: scale)), 0.01),
        reason: '$reason: the stacked key',
      );
      expect(drawnLines(tester, find.text(longKey)), [
        longKey,
      ], reason: '$reason: the key is one line');
      _expectChipPiecesFit(tester, value, scale, reason);
      // Short keys stand beside their values while the floor leaves the
      // widest key whole, and stack a pixel short of it.
      final keyWidth = _width('Computer', _keyStyle, scale: scale);
      final threshold = 2 * CloudySpace.s5 + keyWidth + CloudySpace.s6 + floor;
      for (final (at, stacked) in [
        (threshold + 1, false),
        (threshold - 1, true),
      ]) {
        final rows = [
          const CloudyInfoRow(key: 'Name', value: 'phone'),
          CloudyInfoRow.child(
            key: 'Computer',
            child: CloudyCopyChip(value: value, onCopy: () {}),
          ),
        ];
        await tester.pumpWidget(
          _scene(
            CloudyInfoTable(layout: CloudyInfoLayout.trailing, rows: rows),
            width: at,
            scale: scale,
          ),
        );
        expect(
          _rowsStacked(tester, rows, '$reason at $at'),
          stacked,
          reason: '$reason at $at',
        );
        if (!stacked) {
          expect(
            at -
                2 * CloudySpace.s5 -
                tester.getSize(find.text('Computer')).width -
                CloudySpace.s6,
            closeTo(floor + 1, 0.01),
            reason: '$reason: the value column is past the whole key',
          );
          _expectChipPiecesFit(tester, value, scale, reason);
        }
      }
    }
    // Two chip rows of different widths pin the floor as the largest child
    // floor, never the first row's: here the short chip leads, and its floor
    // alone would leave `Computer` whole a pixel under the threshold.
    final floor = cost + _widestPiece(value, TextScaler.noScaling);
    final keyWidth = _width('Computer', _keyStyle);
    final threshold = 2 * CloudySpace.s5 + keyWidth + CloudySpace.s6 + floor;
    expect(
      2 * CloudySpace.s5 +
          keyWidth +
          CloudySpace.s6 +
          _chipFloor('a.b', TextScaler.noScaling),
      lessThan(threshold - 1),
    );
    for (final (at, stacked) in [
      (threshold + 1, false),
      (threshold - 1, true),
    ]) {
      final rows = [
        CloudyInfoRow.child(
          key: 'Computer',
          child: CloudyCopyChip(value: 'a.b', onCopy: () {}),
        ),
        CloudyInfoRow.child(
          key: 'Host',
          child: CloudyCopyChip(value: value, onCopy: () {}),
        ),
      ];
      await tester.pumpWidget(
        _scene(
          CloudyInfoTable(layout: CloudyInfoLayout.trailing, rows: rows),
          width: at,
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        _rowsStacked(tester, rows, '$at'),
        stacked,
        reason: 'the floor is the largest chip floor, not the first row',
      );
    }
    await tester.pumpWidget(
      _scene(
        const CloudyInfoTable(
          layout: CloudyInfoLayout.trailing,
          rows: [CloudyInfoRow(key: 'Account email', value: 'phone')],
        ),
        width: 400,
      ),
    );
    expect(
      tester.getSize(find.text('Account email')).width,
      closeTo(_width('Account email', _keyStyle), 0.01),
      reason: "the key column is the widest key's own width",
    );
    expect(drawnLines(tester, find.text('Account email')), [
      'Account email',
    ], reason: 'the multi-word key is drawn whole');
  });

  testWidgets('a squeezed trailing table stacks each key over its value', (
    tester,
  ) async {
    const value = 'box.tail1234.ts.net:8443';
    const cost = 2 + 2 * CloudySpace.s2 + 24;
    const scale = TextScaler.linear(2);
    const longKey = 'Notification preferences for this computer';
    final handle = tester.ensureSemantics();
    Widget table({String key = 'Account email'}) => CloudyInfoTable(
      layout: CloudyInfoLayout.trailing,
      rows: [
        CloudyInfoRow(key: key, value: 'phone'),
        CloudyInfoRow.child(
          key: 'Computer',
          child: CloudyCopyChip(value: value, onCopy: () {}),
        ),
      ],
    );

    // Every row reads key, then value, both at the row's start, each node on
    // its drawn box, no key node empty.
    void expectStacked(String reason, TextDirection direction) {
      final ltr = direction == TextDirection.ltr;
      final rows = tester.getRect(find.byKey(const ValueKey('cloudyInfoRows')));
      double startOf() =>
          ltr ? rows.left + CloudySpace.s5 : rows.right - CloudySpace.s5;
      final key0 = tester.getRect(find.text('Account email'));
      final value0 = tester.getRect(find.text('phone'));
      final key1 = tester.getRect(find.text('Computer'));
      final chip = tester.getRect(find.byType(CloudyCopyChip));
      for (final (key, value) in [(key0, value0), (key1, chip)]) {
        expect(
          key.bottom,
          lessThanOrEqualTo(value.top),
          reason: '$reason: the key sits on its own line above the value',
        );
        expect(
          ltr ? key.left : key.right,
          closeTo(startOf(), 0.01),
          reason: '$reason: the key starts the row',
        );
        expect(
          ltr ? value.left : value.right,
          closeTo(startOf(), 0.01),
          reason: '$reason: the value starts the row',
        );
      }
      // The value keeps the whole content width: the chip fills it and its
      // widest piece breaks inside itself, keeping every character.
      expect(
        chip.width,
        closeTo(200 - 2 * CloudySpace.s5, 0.01),
        reason: '$reason: the chip keeps the whole room',
      );
      _expectChipPiecesFit(tester, value, scale, reason);
      expect(drawnLines(tester, find.text('Account email')), [
        'Account email',
      ], reason: '$reason: the key is one line');
      for (final finder in [
        find.text('Account email'),
        find.text('phone'),
        find.text('Computer'),
        find.byType(CloudyCopyChip),
      ]) {
        final rect = tester.getRect(finder);
        expect(rect.width, greaterThan(0), reason: '$reason: $finder draws');
        expect(
          semanticsRectInView(tester, tester.getSemantics(finder)),
          rectMoreOrLessEquals(rect, epsilon: 0.01),
          reason: '$reason: $finder node',
        );
      }
      expect(readOrder(tester), [
        'Account email',
        'phone',
        'Computer',
        'Copy',
      ], reason: reason);
    }

    for (final direction in TextDirection.values) {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _scene(table(), width: 200, scale: scale, direction: direction),
      );
      expectStacked('fresh ${direction.name}', direction);
    }
    // A live width change across the threshold and back: 400 at 2.0x leaves
    // the floor the room past the whole key, so the rows stand side by side
    // again.
    await tester.pumpWidget(_scene(table(), width: 200, scale: scale));
    await tester.pumpWidget(_scene(table(), width: 400, scale: scale));
    final keyAlone = tester.getRect(find.text('Account email'));
    final phoneAlone = tester.getRect(find.text('phone'));
    expect(
      400 -
          2 * CloudySpace.s5 -
          CloudySpace.s6 -
          cost -
          _widestPiece(value, scale),
      greaterThanOrEqualTo(_width('Account email', _keyStyle, scale: scale)),
      reason: 'the floor leaves the key whole',
    );
    expect(
      keyAlone.width,
      closeTo(_width('Account email', _keyStyle, scale: scale), 0.01),
      reason: "the key column is the key's own width",
    );
    expect(keyAlone.top, lessThan(phoneAlone.bottom), reason: 'side by side');
    expect(phoneAlone.top, lessThan(keyAlone.bottom), reason: 'side by side');
    await tester.pumpWidget(_scene(table(), width: 200, scale: scale));
    expectStacked('width back to 200', TextDirection.ltr);
    // A live direction flip in the stacked state, and back.
    await tester.pumpWidget(
      _scene(table(), width: 200, scale: scale, direction: TextDirection.rtl),
    );
    expectStacked('flipped to rtl', TextDirection.rtl);
    await tester.pumpWidget(_scene(table(), width: 200, scale: scale));
    expectStacked('flipped back to ltr', TextDirection.ltr);
    // A key longer than the content width clips on one line past it.
    await tester.pumpWidget(
      _scene(table(key: longKey), width: 200, scale: scale),
    );
    final clipped = tester.getRect(find.text(longKey));
    expect(
      clipped.width,
      closeTo(200 - 2 * CloudySpace.s5, 0.01),
      reason: 'the key clips at the content width',
    );
    expect(drawnLines(tester, find.text(longKey)), [
      longKey,
    ], reason: 'one drawn line');
    // Pins (a) and (b) stack: the floor leaves the key column less than the
    // key, so every row stacks rather than cut it; the key takes its own
    // width up to the content width, and its node stays non-empty.
    for (final (width, scaler, key) in [
      (280.0, TextScaler.noScaling, longKey),
      (280.0, scale, 'Notification preferences'),
    ]) {
      final reason = '${width}px at ${scaler.scale(1)}x';
      final rows = [
        CloudyInfoRow(key: key, value: 'phone'),
        CloudyInfoRow.child(
          key: 'Computer',
          child: CloudyCopyChip(value: value, onCopy: () {}),
        ),
      ];
      await tester.pumpWidget(
        _scene(
          CloudyInfoTable(layout: CloudyInfoLayout.trailing, rows: rows),
          width: width,
          scale: scaler,
        ),
      );
      expect(_rowsStacked(tester, rows, reason), isTrue, reason: reason);
      final keyRect = tester.getRect(find.text(key));
      expect(
        keyRect.width,
        closeTo(
          math.min(
            width - 2 * CloudySpace.s5,
            _width(key, _keyStyle, scale: scaler),
          ),
          0.01,
        ),
        reason: '$reason: the key column',
      );
      expect(
        semanticsRectInView(tester, tester.getSemantics(find.text(key))).width,
        greaterThan(0),
        reason: '$reason: the key node is not empty',
      );
      expect(
        tester.getSize(find.byType(CloudyCopyChip)).width,
        closeTo(
          tester
              .renderObject<RenderBox>(find.byType(CloudyCopyChip))
              .getDryLayout(
                BoxConstraints(maxWidth: width - 2 * CloudySpace.s5),
              )
              .width,
          0.01,
        ),
        reason: '$reason: the value lays out in the whole room',
      );
    }
    handle.dispose();
  });

  testWidgets('a keyColumn chip row floors the value column at the chip', (
    tester,
  ) async {
    const value = 'box.tail1234.ts.net:8443';
    final handle = tester.ensureSemantics();
    // Each width leaves the room past the floor the key plus its 24 of padding
    // and 3 more, under the 140, and the key still whole.
    for (final direction in TextDirection.values) {
      for (final scale in const [
        TextScaler.noScaling,
        TextScaler.linear(1.3),
        TextScaler.linear(2),
      ]) {
        final width =
            2 * CloudySpace.s3 +
            _chipFloor(value, scale) +
            _width('Computer', _keyStyle, scale: scale) +
            24 +
            3;
        final reason = '${width}px at ${scale.scale(1)}x ${direction.name}';
        final floor = _chipFloor(value, scale);
        await tester.pumpWidget(
          _scene(
            CloudyInfoTable(
              rows: [
                CloudyInfoRow.child(
                  key: 'Computer',
                  child: CloudyCopyChip(value: value, onCopy: () {}),
                ),
              ],
            ),
            width: width,
            scale: scale,
            direction: direction,
          ),
        );
        expect(tester.takeException(), isNull, reason: reason);
        expect(
          tester.getRect(find.byType(CloudyCopyChip)).width,
          closeTo(floor, 0.01),
          reason: '$reason: the value column is the chip floor',
        );
        _expectChipPiecesFit(tester, value, scale, reason);
        final keyRect = tester.getRect(find.text('Computer'));
        expect(
          keyRect.width,
          closeTo(_keyColumnRoom(width, value, 'Computer', scale), 0.01),
          reason: '$reason: the 140 key column gives way',
        );
        expect(
          keyRect.width,
          lessThan(140),
          reason: '$reason: the 140 gives way',
        );
        _expectKeysWhole(tester, const ['Computer'], reason);
        expect(drawnLines(tester, find.text('Computer')), [
          'Computer',
        ], reason: '$reason: the key is one line');
        for (final finder in [
          find.text('Computer'),
          find.byType(CloudyCopyChip),
        ]) {
          expect(
            semanticsRectInView(tester, tester.getSemantics(finder)),
            rectMoreOrLessEquals(tester.getRect(finder), epsilon: 0.01),
            reason: '$reason: $finder node',
          );
        }
        expect(readOrder(tester), ['Computer', 'Copy'], reason: reason);
      }
    }
    handle.dispose();
  });

  testWidgets('a keyColumn table stacks when the chip floor fills the room', (
    tester,
  ) async {
    const value = 'box.tail1234.ts.net:8443';
    const scale = TextScaler.linear(2);
    final handle = tester.ensureSemantics();
    Widget table() => CloudyInfoTable(
      rows: [
        CloudyInfoRow.child(
          key: 'Computer',
          child: CloudyCopyChip(value: value, onCopy: () {}),
        ),
      ],
    );

    void expectStacked(String reason, TextDirection direction, double width) {
      final ltr = direction == TextDirection.ltr;
      final rows = tester.getRect(find.byKey(const ValueKey('cloudyInfoRows')));
      double startOf() =>
          ltr ? rows.left + CloudySpace.s3 : rows.right - CloudySpace.s3;
      final key = tester.getRect(find.text('Computer'));
      final chip = tester.getRect(find.byType(CloudyCopyChip));
      expect(
        key.bottom,
        lessThanOrEqualTo(chip.top),
        reason: '$reason: the key sits above the value',
      );
      expect(
        ltr ? key.left : key.right,
        closeTo(startOf(), 0.01),
        reason: '$reason: the key starts the row',
      );
      expect(
        ltr ? chip.left : chip.right,
        closeTo(startOf(), 0.01),
        reason: '$reason: the value starts the row',
      );
      // The chip lays out in the whole room: at 190 it fills it.
      expect(
        chip.width,
        closeTo(
          tester
              .renderObject<RenderBox>(find.byType(CloudyCopyChip))
              .getDryLayout(
                BoxConstraints(maxWidth: width - 2 * CloudySpace.s3),
              )
              .width,
          0.01,
        ),
        reason: '$reason: the value keeps the whole room',
      );
      if (width == 190) {
        expect(
          chip.width,
          closeTo(width - 2 * CloudySpace.s3, 0.01),
          reason: '$reason: the value fills the whole room',
        );
      }
      _expectChipPiecesFit(tester, value, scale, reason);
      expect(drawnLines(tester, find.text('Computer')), [
        'Computer',
      ], reason: '$reason: the key is one line');
      for (final finder in [
        find.text('Computer'),
        find.byType(CloudyCopyChip),
      ]) {
        expect(
          semanticsRectInView(tester, tester.getSemantics(finder)),
          rectMoreOrLessEquals(tester.getRect(finder), epsilon: 0.01),
          reason: '$reason: $finder node',
        );
      }
      expect(readOrder(tester), ['Computer', 'Copy'], reason: reason);
    }

    void expectTwoColumn(String reason, double width, TextScaler scaler) {
      final key = tester.getRect(find.text('Computer'));
      final chip = tester.getRect(find.byType(CloudyCopyChip));
      expect(
        key.width,
        closeTo(_keyColumnRoom(width, value, 'Computer', scaler), 0.01),
        reason: '$reason: the key column is the room past the floor',
      );
      expect(key.top, lessThan(chip.bottom), reason: '$reason: side by side');
      expect(chip.top, lessThan(key.bottom), reason: '$reason: side by side');
    }

    // 1.0x: 300 keeps the 140 key column, a width that leaves it 27 over
    // `Computer` and its 24 of padding gives it way, back.
    await tester.pumpWidget(_scene(table(), width: 300));
    expect(
      tester.getRect(find.text('Computer')).width,
      closeTo(140, 0.01),
      reason: '1.0x 300: the key column keeps its 140',
    );
    final narrow =
        2 * CloudySpace.s3 +
        _chipFloor(value, TextScaler.noScaling) +
        _width('Computer', _keyStyle) +
        24 +
        3;
    await tester.pumpWidget(_scene(table(), width: narrow));
    expectTwoColumn('1.0x $narrow', narrow, TextScaler.noScaling);
    await tester.pumpWidget(_scene(table(), width: 300));
    expect(
      tester.getRect(find.text('Computer')).width,
      closeTo(140, 0.01),
      reason: '1.0x back at 300: the 140 returns',
    );
    // 2.0x: the same 27-over-padding width is two columns with the 140
    // narrowed to the room past the floor; four less stacks, the room past
    // the floor narrower than `Computer` and its padding though not gone;
    // 190 stacks; back, then a direction flip while stacked.
    final twoColumn =
        2 * CloudySpace.s3 +
        _chipFloor(value, scale) +
        _width('Computer', _keyStyle, scale: scale) +
        24 +
        3;
    await tester.pumpWidget(_scene(table(), width: twoColumn, scale: scale));
    expectTwoColumn('2.0x $twoColumn', twoColumn, scale);
    final computer = _width('Computer', _keyStyle, scale: scale);
    expect(
      _keyColumnRoom(twoColumn - 4, value, 'Computer', scale),
      allOf(greaterThan(0), lessThan(computer + 24 - 0.5)),
      reason: 'the stacked state waits for no cut key, never for no room',
    );
    await tester.pumpWidget(
      _scene(table(), width: twoColumn - 4, scale: scale),
    );
    expectStacked(
      '2.0x ${twoColumn - 4} from a two-column $twoColumn',
      TextDirection.ltr,
      twoColumn - 4,
    );
    await tester.pumpWidget(_scene(table(), width: 190, scale: scale));
    expectStacked('2.0x 190', TextDirection.ltr, 190);
    await tester.pumpWidget(
      _scene(table(), width: 190, scale: scale, direction: TextDirection.rtl),
    );
    expectStacked('flipped to rtl while stacked', TextDirection.rtl, 190);
    await tester.pumpWidget(_scene(table(), width: twoColumn, scale: scale));
    expectTwoColumn('2.0x back at $twoColumn', twoColumn, scale);
    // A table of plain values stacks rather than cut a key the 140 would
    // clip: no child row, and the key wider than 140.
    const plain = [CloudyInfoRow(key: 'Account email', value: 'phone')];
    await tester.pumpWidget(
      _scene(const CloudyInfoTable(rows: plain), width: 200, scale: scale),
    );
    expect(_rowsStacked(tester, plain, 'plain 200'), isTrue);
    _expectKeysWhole(tester, const ['Account email'], 'plain 200');
    handle.dispose();
  });

  // A piece with a break opportunity inside it (an ideograph, a
  // space) still answers its own width as its minimum intrinsic width, so the
  // value column floors at the chip's fixed cost plus its widest dot-ended
  // piece: at the width that leaves the whole key column the room past that
  // floor exactly the rows stand side by side, the chip at its floor, a pixel
  // narrower they stack; every piece that fits the value area draws whole, in
  // both layouts and directions and under a dry pass.
  testWidgets('a chip piece with an inner break opportunity floors the value '
      'column', (tester) async {
    const ideographs = '例例例例例例例例例例例例.例例.jp:8443';
    const spaced = 'ssh cloudy@box.example.ts.net';
    const cost = 2 + 2 * CloudySpace.s2 + 24;
    final handle = tester.ensureSemantics();
    void expectDry(double width, String reason) {
      final rows = tester.renderObject<RenderCloudyInfoRows>(
        find.byKey(const ValueKey('cloudyInfoRows')),
      );
      final size = tester.getSize(find.byKey(const ValueKey('cloudyInfoRows')));
      expect(
        rows.getDryLayout(BoxConstraints.tightFor(width: width)),
        size,
        reason: '$reason: a dry pass makes the box the layout made',
      );
      expect(
        rows.getMinIntrinsicHeight(width),
        closeTo(size.height, 0.01),
        reason: '$reason: the minimum height is the laid-out height',
      );
    }

    for (final direction in TextDirection.values) {
      for (final value in [ideographs, spaced]) {
        for (final scale in const [
          TextScaler.noScaling,
          TextScaler.linear(1.6),
          TextScaler.linear(2),
        ]) {
          final reason =
              '${value.runes.length} runes at '
              '${scale.scale(1)}x ${direction.name}';
          final floor = cost + _widestPiece(value, scale);
          final keyWidth = _width('Computer', _keyStyle, scale: scale);
          final width = 2 * CloudySpace.s5 + keyWidth + CloudySpace.s6 + floor;
          final rows = [
            const CloudyInfoRow(key: 'Name', value: 'phone'),
            CloudyInfoRow.child(
              key: 'Computer',
              child: CloudyCopyChip(value: value, onCopy: () {}),
            ),
          ];
          await tester.pumpWidget(
            _scene(
              CloudyInfoTable(layout: CloudyInfoLayout.trailing, rows: rows),
              width: width - 1,
              scale: scale,
              direction: direction,
            ),
          );
          expect(tester.takeException(), isNull, reason: reason);
          expect(
            _rowsStacked(tester, rows, reason),
            isTrue,
            reason: '$reason: a pixel short of the floor, the rows stack',
          );
          expectDry(width - 1, reason);
          await tester.pumpWidget(
            _scene(
              CloudyInfoTable(layout: CloudyInfoLayout.trailing, rows: rows),
              width: width,
              scale: scale,
              direction: direction,
            ),
          );
          expect(tester.takeException(), isNull, reason: reason);
          expect(_rowsStacked(tester, rows, reason), isFalse, reason: reason);
          final keyRect = tester.getRect(find.text('Computer'));
          expect(
            keyRect.width,
            closeTo(keyWidth, 0.01),
            reason: '$reason: the key column is the whole key',
          );
          expect(
            width - 2 * CloudySpace.s5 - keyRect.width - CloudySpace.s6,
            closeTo(floor, 0.01),
            reason: '$reason: the value column is the chip floor',
          );
          expect(
            tester.getSize(find.byType(CloudyCopyChip)).width,
            closeTo(floor, 0.01),
            reason: '$reason: the chip keeps its floor',
          );
          _expectChipPiecesFit(tester, value, scale, reason);
          expect(
            semanticsRectInView(
              tester,
              tester.getSemantics(find.byType(CloudyCopyChip)),
            ),
            rectMoreOrLessEquals(
              tester.getRect(find.byType(CloudyCopyChip)),
              epsilon: 0.01,
            ),
            reason: '$reason: the chip node sits on its box',
          );
          expect(readOrder(tester), [
            'Name',
            'phone',
            'Computer',
            'Copy',
          ], reason: reason);
          expectDry(width, reason);

          await tester.pumpWidget(
            _scene(
              CloudyInfoTable(
                rows: [
                  CloudyInfoRow.child(
                    key: 'Computer',
                    child: CloudyCopyChip(value: value, onCopy: () {}),
                  ),
                ],
              ),
              width: 280,
              scale: scale,
              direction: direction,
            ),
          );
          expect(tester.takeException(), isNull, reason: reason);
          final keyRoom = 280 - 2 * CloudySpace.s3 - floor;
          final key = tester.getRect(find.text('Computer'));
          final chip = tester.getRect(find.byType(CloudyCopyChip));
          // Side by side while the room past the floor holds the whole key.
          if (keyRoom >= keyWidth - 0.5) {
            expect(
              key.width,
              closeTo(keyRoom, 0.01),
              reason: '$reason: the key column is the room past the floor',
            );
            expect(
              chip.width,
              closeTo(floor, 0.01),
              reason: '$reason: the chip keeps its floor',
            );
            expect(
              key.top,
              lessThan(chip.bottom),
              reason: '$reason: side by side',
            );
          } else {
            expect(
              key.bottom,
              lessThanOrEqualTo(chip.top),
              reason: '$reason: the key takes its own line',
            );
            expect(
              chip.width,
              closeTo(
                tester
                    .renderObject<RenderBox>(find.byType(CloudyCopyChip))
                    .getDryLayout(
                      const BoxConstraints(maxWidth: 280 - 2 * CloudySpace.s3),
                    )
                    .width,
                0.01,
              ),
              reason: '$reason: the value keeps the whole room',
            );
          }
          _expectChipPiecesFit(tester, value, scale, reason);
          expect(key.width, greaterThan(0), reason: '$reason: the key draws');
          _expectKeysWhole(tester, const ['Computer'], reason);
          expect(readOrder(tester), ['Computer', 'Copy'], reason: reason);
          expectDry(280, reason);
        }
      }
    }
    handle.dispose();
  });

  testWidgets(
    'a dry layout at another width leaves the actual baseline alone',
    (tester) async {
      Widget table() => CloudyInfoTable(
        layout: CloudyInfoLayout.trailing,
        rows: [
          const CloudyInfoRow(key: 'Account email', value: 'phone'),
          CloudyInfoRow.child(
            key: 'Computer',
            child: CloudyCopyChip(
              value: 'box.tail1234.ts.net:8443',
              onCopy: () {},
            ),
          ),
        ],
      );
      // 400 at 2.0x stands the rows beside their whole keys.
      Future<double?> baselineAfterDry(double dryWidth) async {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          _scene(
            _DryBaselineProbe(dryWidth: dryWidth, child: table()),
            width: 400,
            scale: const TextScaler.linear(2),
          ),
        );
        expect(
          tester.getRect(find.text('Account email')).bottom,
          greaterThan(tester.getRect(find.text('phone')).top),
          reason: 'side by side',
        );
        return tester
            .renderObject<_RenderDryBaselineProbe>(
              find.byType(_DryBaselineProbe),
            )
            .baseline;
      }

      final laidOut = await baselineAfterDry(400);
      expect(laidOut, isNotNull);
      // The same layout, with a dry pass at a width that stacks run between the
      // table's layout and the baseline the parent asks for.
      expect(
        await baselineAfterDry(200),
        laidOut,
        reason: 'a dry pass leaves the laid-out baseline alone',
      );
    },
  );

  testWidgets('trailing rows sit 20 in and the hairlines span the table', (
    tester,
  ) async {
    const width = 359.0;
    for (final direction in TextDirection.values) {
      await tester.pumpWidget(
        _scene(
          CloudyInfoTable(
            layout: CloudyInfoLayout.trailing,
            rows: _sampleRows(),
          ),
          width: width,
          direction: direction,
        ),
      );
      final ltr = direction == TextDirection.ltr;
      final reason = direction.name;
      final table = tester.getRect(
        find.byKey(const ValueKey('cloudyInfoRows')),
      );
      expect(table.width, width, reason: reason);
      for (final key in ['Name', 'Access', 'Computer']) {
        final rect = tester.getRect(find.text(key));
        expect(
          ltr ? rect.left : rect.right,
          closeTo(
            ltr ? table.left + CloudySpace.s5 : table.right - CloudySpace.s5,
            0.01,
          ),
          reason: '$reason $key sits 20 in',
        );
      }
      for (final value in [
        find.text('phone'),
        _paragraph(_access),
        find.byType(CloudyCopyChip),
      ]) {
        final rect = tester.getRect(value);
        expect(
          ltr ? rect.right : rect.left,
          closeTo(
            ltr ? table.right - CloudySpace.s5 : table.left + CloudySpace.s5,
            0.01,
          ),
          reason: '$reason $value ends 20 in',
        );
      }
      final rows = tester.renderObject<RenderCloudyInfoRows>(
        find.byKey(const ValueKey('cloudyInfoRows')),
      );
      expect(rows.debugHairlines, hasLength(2), reason: reason);
      for (final line in rows.debugHairlines) {
        expect(line.left, 0, reason: '$reason hairline at the table start');
        expect(
          line.width,
          closeTo(width, 0.01),
          reason: '$reason hairline across the table',
        );
      }
      expect(
        width -
            2 * CloudySpace.s5 -
            tester.getSize(find.text('Computer')).width -
            CloudySpace.s6,
        closeTo(241.5, 0.01),
        reason: '$reason: the render value column',
      );
      expect(
        tester.getRect(find.byType(CloudyCopyChip)).width,
        closeTo(213.4, 0.05),
        reason: '$reason: the host stays on one line',
      );
    }
  });

  testWidgets('a long key clips on its one line in both layouts', (
    tester,
  ) async {
    const key = 'Notification preferences for this computer';
    for (final layout in CloudyInfoLayout.values) {
      await tester.pumpWidget(
        _scene(
          CloudyInfoTable(
            layout: layout,
            rows: const [CloudyInfoRow(key: key, value: 'phone')],
          ),
          width: 200,
          scale: const TextScaler.linear(2),
        ),
      );
      expect(tester.takeException(), isNull, reason: layout.name);
      expect(drawnLines(tester, find.text(key)), [
        key,
      ], reason: '${layout.name}: one drawn line');
      final text = tester.widget<Text>(find.text(key));
      expect(text.maxLines, 1, reason: layout.name);
      expect(text.softWrap, isFalse, reason: layout.name);
      expect(text.overflow, TextOverflow.clip, reason: layout.name);
    }
  });

  testWidgets('trailing nodes sit on their drawn boxes, read key first', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    void expectNodes(String reason) {
      for (final finder in [
        find.text('Name'),
        find.text('phone'),
        find.text('Access'),
        _paragraph(_access),
        find.text('Computer'),
        find.byType(CloudyCopyChip),
      ]) {
        final node = tester.getSemantics(finder);
        expect(
          semanticsRectInView(tester, node),
          rectMoreOrLessEquals(tester.getRect(finder), epsilon: 0.01),
          reason: '$reason $finder',
        );
      }
      expect(readOrder(tester), [
        'Name',
        'phone',
        'Access',
        _access,
        'Computer',
        'Copy',
      ], reason: reason);
    }

    Widget table() =>
        CloudyInfoTable(layout: CloudyInfoLayout.trailing, rows: _sampleRows());
    for (final direction in TextDirection.values) {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_scene(table(), direction: direction));
      expectNodes('fresh ${direction.name}');
      await tester.pumpWidget(
        _scene(table(), direction: direction, width: 260),
      );
      expectNodes('${direction.name} 260 wide');
      await tester.pumpWidget(
        _scene(
          table(),
          direction: direction,
          width: 260,
          scale: const TextScaler.linear(1.3),
        ),
      );
      expectNodes('${direction.name} at 1.3x');
    }
    // A fresh mount at 2.0x, and one at 200 wide: a key's node in a row
    // taller than its own cell.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_scene(table(), scale: const TextScaler.linear(2)));
    expectNodes('fresh at 2.0x');
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_scene(table(), width: 200));
    expectNodes('fresh 200 wide');
    await tester.pumpWidget(
      _scene(table(), width: 200, scale: const TextScaler.linear(1.3)),
    );
    expectNodes('200 wide at 1.3x');
    // A live flip from a fresh mount at 2.0x: an RTL first frame, then LTR.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      _scene(
        table(),
        direction: TextDirection.rtl,
        width: 240,
        scale: const TextScaler.linear(2),
      ),
    );
    expectNodes('fresh rtl at 2.0x');
    await tester.pumpWidget(
      _scene(table(), width: 240, scale: const TextScaler.linear(2)),
    );
    expectNodes('flipped to ltr from a fresh rtl 2.0x');
    // A live flip at 1.0: the same table, the direction swapped under it.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_scene(table()));
    await tester.pumpWidget(_scene(table(), direction: TextDirection.rtl));
    expectNodes('flipped to rtl');
    await tester.pumpWidget(_scene(table()));
    expectNodes('flipped back to ltr');
    handle.dispose();
  });

  for (final layout in CloudyInfoLayout.values) {
    testWidgets('an address reads left to right as a ${layout.name} value', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      for (final value in [
        '[2001:db8::1]:8443',
        'https://box.example.ts.net:8443/',
      ]) {
        await tester.pumpWidget(
          _scene(
            CloudyInfoTable(
              layout: layout,
              rows: [CloudyInfoRow(key: 'Host', value: value)],
            ),
            direction: TextDirection.rtl,
            // Wide enough that the key column layout's value is one line.
            width: 500,
          ),
        );
        expect(drawnLines(tester, find.text(value)), [value]);
        expect(tester.getSemantics(find.text(value)).label, value);
        final table = tester.getRect(_table);
        // Aligned to the ambient direction: the key column layout's value
        // starts at its column's right edge, the trailing layout's ends at
        // the table's left.
        if (layout == CloudyInfoLayout.trailing) {
          expect(
            tester.getRect(find.text(value)).left,
            closeTo(table.left + CloudySpace.s5, 0.01),
          );
        } else {
          final glyphs = drawnClusters(tester, find.text(value));
          expect(glyphs.last.rect.right, closeTo(table.right - 12 - 140, 0.01));
        }
      }
      handle.dispose();
    });
  }

  for (final layout in CloudyInfoLayout.values) {
    testWidgets('a ${layout.name} table lays out under a SelectionArea and '
        'copies only its own characters', (tester) async {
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
      const ipv6 = '[2001:db8::1]:8443';
      const ideographs = '例例例例例例例例例例例例.例例.jp:8443';
      await tester.pumpWidget(
        _scene(
          CloudyInfoTable(
            layout: layout,
            rows: [
              ..._sampleRows(),
              const CloudyInfoRow(key: 'Address', value: ipv6),
              CloudyInfoRow.child(
                key: 'Ideographs',
                child: CloudyCopyChip(value: ideographs, onCopy: () {}),
              ),
            ],
          ),
          direction: TextDirection.rtl,
          width: 260,
          select: true,
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        drawnLines(tester, find.byType(CloudyCopyChip).first).join(),
        _host,
      );
      expect(
        drawnLines(tester, find.byType(CloudyCopyChip).last).join(),
        ideographs,
      );
      // A tap on a key focuses the selection area; then select all and copy
      // from the keyboard.
      await tester.tap(find.text('Name'));
      await tester.pump(const Duration(milliseconds: 500));
      for (final key in [LogicalKeyboardKey.keyA, LogicalKeyboardKey.keyC]) {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
        await tester.sendKeyEvent(key);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
        await tester.pump();
      }
      expect(copied, isNotNull);
      // The ideograph chip wraps inside its chip, so the copy breaks it across
      // lines: squashed of its line breaks the host reads once, whole.
      final squashed = copied!.replaceAll(RegExp(r'\s+'), '');
      expect(
        squashed.split(ideographs).length - 1,
        1,
        reason: 'the ideograph host copies every character once',
      );
      final invisible = RegExp(
        r'[\u{200B}\u{2060}\u{2066}-\u{2069}]',
        unicode: true,
      );
      expect(
        invisible.hasMatch(copied!),
        isFalse,
        reason: copied!.runes.map((r) => r.toRadixString(16)).join(' '),
      );
      for (final value in ['phone', _host, ipv6]) {
        expect(copied, contains(value));
      }
    });
  }

  // A stacked table starts every wrapped value line at the row's start; the
  // two-column trailing layout ends it at the row's end, the key column one
  // starts it at its value column. A rebuild that lays nothing out again (an
  // app's setState, a theme switch, an ambient change only the value's text
  // reads) keeps every line where it was, and a live width change across the
  // stack threshold moves them.
  for (final layout in CloudyInfoLayout.values) {
    testWidgets('${layout.name} value lines keep their edges across a '
        'rebuild and a theme switch', (tester) async {
      const scale = TextScaler.linear(2);
      const hash = '3f8a2c1e9b7d4a6f0c2e8b1d5a7f3c9e';
      final trailing = layout == CloudyInfoLayout.trailing;
      final inline = trailing ? CloudySpace.s5 : CloudySpace.s3;
      // The chip's floor fills the room at 2.0x: the trailing layout stacks at
      // 200, the key column one (a 12 inset, no gap) at 190. At 600 every key
      // is whole and the text value wraps two words or more a line.
      final stackedWidth = trailing ? 200.0 : 190.0;
      const sideWidth = 600.0;
      late StateSetter rebuild;
      var brightness = Brightness.dark;
      var selection = const Color(0x40000000);
      // Held, the table's widget is the same instance on a rebuild, so only
      // what reads the changed ambient builds again.
      Widget? held;
      Widget table() => CloudyInfoTable(
        layout: layout,
        rows: [
          const CloudyInfoRow(key: 'Name', value: 'phone'),
          const CloudyInfoRow.text(key: 'Access', text: _access),
          const CloudyInfoRow(key: 'Commit', value: hash),
          CloudyInfoRow.child(
            key: 'Account email',
            child: CloudyCopyChip(
              value: 'box.tail1234.ts.net:8443',
              onCopy: () {},
            ),
          ),
        ],
      );
      Widget host() => StatefulBuilder(
        builder: (context, setState) {
          rebuild = setState;
          return Theme(
            data: buildCloudyTheme(brightness: brightness)
                .copyWith(platform: TargetPlatform.macOS),
            child: DefaultSelectionStyle(
              selectionColor: selection,
              child: held ?? table(),
            ),
          );
        },
      );

      void expectEdges(
        String reason,
        TextDirection direction, {
        required bool stacked,
      }) {
        final ltr = direction == TextDirection.ltr;
        final rows = tester.getRect(
          find.byKey(const ValueKey('cloudyInfoRows')),
        );
        final start = ltr ? rows.left + inline : rows.right - inline;
        final end = ltr ? rows.right - inline : rows.left + inline;
        expect(
          tester.getRect(find.text('Name')).bottom <=
              tester
                      .getRect(find.byKey(const ValueKey('cloudyInfoValue0')))
                      .top +
                  0.01,
          stacked,
          reason: '$reason: the rows stack',
        );
        final values = [
          for (var i = 0; i < 3; i++)
            _lineEdges(tester, find.byKey(ValueKey('cloudyInfoValue$i'))),
        ];
        expect(
          values[1].length,
          greaterThan(1),
          reason: '$reason: the text value wraps',
        );
        expect(
          values[2].length,
          greaterThan(1),
          reason: '$reason: the mono value wraps',
        );
        for (final (i, lines) in values.indexed) {
          final box = tester.getRect(find.byKey(ValueKey('cloudyInfoValue$i')));
          for (final (n, line) in lines.indexed) {
            final lineStart = ltr ? line.left : line.right;
            final lineEnd = ltr ? line.right : line.left;
            final where = '$reason: value $i line $n';
            if (stacked) {
              expect(
                lineStart,
                closeTo(start, 0.5),
                reason: '$where starts the row',
              );
            } else if (trailing) {
              expect(lineEnd, closeTo(end, 0.5), reason: '$where ends the row');
            } else {
              expect(
                lineStart,
                closeTo(ltr ? box.left : box.right, 0.5),
                reason: '$where starts its column',
              );
            }
          }
        }
      }

      for (final (width, stacked) in [
        (stackedWidth, true),
        (sideWidth, false),
      ]) {
        for (final direction in TextDirection.values) {
          final reason = '${width}px ${direction.name}';
          brightness = Brightness.dark;
          selection = const Color(0x40000000);
          held = null;
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(
            _scene(host(), width: width, scale: scale, direction: direction),
          );
          expect(tester.takeException(), isNull, reason: reason);
          expectEdges('$reason fresh', direction, stacked: stacked);
          rebuild(() {});
          await tester.pump();
          expectEdges(
            '$reason after a parent setState',
            direction,
            stacked: stacked,
          );
          rebuild(() => brightness = Brightness.light);
          await tester.pump();
          expectEdges(
            '$reason after a dark to light switch',
            direction,
            stacked: stacked,
          );
          rebuild(() => held = table());
          await tester.pump();
          rebuild(() => selection = const Color(0x4000FF00));
          await tester.pump();
          expectEdges(
            '$reason after a selection style change alone',
            direction,
            stacked: stacked,
          );
        }
      }
      // A live width change across the threshold and back.
      held = null;
      for (final (width, stacked) in [
        (sideWidth, false),
        (stackedWidth, true),
        (sideWidth, false),
      ]) {
        await tester.pumpWidget(_scene(host(), width: width, scale: scale));
        expectEdges('live to ${width}px', TextDirection.ltr, stacked: stacked);
      }
    });
  }

  // The balanced text value holds the same width on both sides of the stack
  // threshold (the stacked width leaves the value the same room the side by
  // side one does), so a flip at this width leaves its constraints untouched:
  // the table's own relay of the stacked state is all that moves its lines
  // from the row's end to its start. Each wrapped line holds two words, so the
  // lone-word rule leaves the rows beside their keys on both sides.
  testWidgets('a stacked flip at an unchanged value width starts the lines', (
    tester,
  ) async {
    const text = 'one two three four';
    final value = find.byKey(const ValueKey('cloudyInfoValue1'));
    final table = CloudyInfoTable(
      layout: CloudyInfoLayout.trailing,
      rows: [
        const CloudyInfoRow(key: 'Name', value: 'phone'),
        const CloudyInfoRow.text(key: 'Access', text: text),
        CloudyInfoRow.child(
          key: 'Computer',
          child: CloudyCopyChip(value: _host, onCopy: () {}),
        ),
      ],
    );
    Future<RenderParagraph> pump(double width, TextDirection direction) async {
      final reason = '${width}px ${direction.name}';
      await tester.pumpWidget(
        _scene(table, width: width, direction: direction),
      );
      expect(tester.takeException(), isNull, reason: reason);
      final stacked =
          tester.getRect(find.text('Name')).bottom <=
          tester.getRect(find.byKey(const ValueKey('cloudyInfoValue0'))).top +
              0.01;
      expect(stacked, width < 200, reason: '$reason: the rows stack');
      return tester.renderObject<RenderParagraph>(
        find
            .descendant(
              of: value,
              matching: find.byWidgetPredicate((widget) => widget is RichText),
              matchRoot: true,
            )
            .first,
      );
    }

    void expectLines(
      String reason,
      TextDirection direction, {
      required bool stacked,
    }) {
      final ltr = direction == TextDirection.ltr;
      final rows = tester.getRect(find.byKey(const ValueKey('cloudyInfoRows')));
      const inline = CloudySpace.s5;
      final start = ltr ? rows.left + inline : rows.right - inline;
      final end = ltr ? rows.right - inline : rows.left + inline;
      final lines = _lineEdges(tester, value);
      expect(lines.length, 2, reason: '$reason: the value wraps');
      for (final (n, line) in lines.indexed) {
        final lineStart = ltr ? line.left : line.right;
        final lineEnd = ltr ? line.right : line.left;
        final where = '$reason: line $n';
        if (stacked) {
          expect(lineStart, closeTo(start, 0.5), reason: '$where starts');
        } else {
          expect(lineEnd, closeTo(end, 0.5), reason: '$where ends');
        }
      }
    }

    // The stacked width leaves the value the same room the side-by-side width
    // does: the 220 table's room past the widest key and the 24 gap.
    const sideWidth = 220.0;
    final valueWidth =
        sideWidth -
        2 * CloudySpace.s5 -
        _width('Computer', _keyStyle) -
        CloudySpace.s6;
    final stackedWidth = 2 * CloudySpace.s5 + valueWidth;
    for (final direction in TextDirection.values) {
      final reason = direction.name;
      final loose = await pump(sideWidth, direction);
      final looseSize = loose.size;
      final looseConstraints = loose.constraints;
      expectLines('$reason unstacked', direction, stacked: false);
      final tight = await pump(stackedWidth, direction);
      expect(
        tight.constraints,
        looseConstraints,
        reason: '$reason: the value keeps its width across the flip',
      );
      expect(tight.size, looseSize, reason: '$reason: the value box holds');
      expectLines('$reason stacked', direction, stacked: true);
    }
  });

  testWidgets('a trailing table whose first value answers no baseline answers '
      'its key baseline', (tester) async {
    const table = CloudyInfoTable(
      layout: CloudyInfoLayout.trailing,
      rows: [
        CloudyInfoRow.child(
          key: 'Status',
          child: SizedBox(width: 40, height: 20),
        ),
        CloudyInfoRow(key: 'Name', value: 'phone'),
      ],
    );
    for (final bounded in [false, true]) {
      final reason = bounded ? '300 wide' : 'at its own width';
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _scene(
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Ref'),
              if (bounded) const SizedBox(width: 300, child: table) else table,
            ],
          ),
          width: 400,
        ),
      );
      expect(tester.takeException(), isNull, reason: reason);
      final key = _baselineOfText(tester, 'Status');
      expect(
        _baselineOfText(tester, 'Ref'),
        closeTo(key, 0.01),
        reason: '$reason: the neighbour sits on the key baseline',
      );
      final rows = tester.renderObject<RenderCloudyInfoRows>(
        find.byKey(const ValueKey('cloudyInfoRows')),
      );
      final depth = key - rows.localToGlobal(Offset.zero).dy;
      // A value answering no baseline reaches a dry pass only as a release
      // build runs it: in debug, its semantics wrapper (an SDK proxy) asserts
      // on a child answering none, unless intrinsics are being checked.
      final checking = RenderObject.debugCheckingIntrinsics;
      RenderObject.debugCheckingIntrinsics = true;
      final double? dry;
      try {
        dry = rows.getDryBaseline(rows.constraints, TextBaseline.alphabetic);
      } finally {
        RenderObject.debugCheckingIntrinsics = checking;
      }
      expect(dry, closeTo(depth, 0.01), reason: '$reason: the dry baseline');
    }
  });

  // The rows of the two tables: a child row standing in for a mono row of its
  // own height and width, so every row's geometry can be compared. The
  // stand-in answers no baseline, as the mono row it replaces top-aligns; its
  // own minimum intrinsic width is zero, so it floors nothing past the 42
  // value column at the widths below. A stacked table lays the stand-in out
  // at the whole room, so every width keeps the rows beside their keys: the
  // two-word text row needs its one line at 2.0x.
  for (final baselineFirstRow in [false, true]) {
    final widths = baselineFirstRow
        ? const [600.0, 440.0]
        : const [393.0, 300.0];
    testWidgets(
      'a keyColumn child row lays out every row as the mono row it replaces '
      '(${baselineFirstRow ? 'baseline' : 'top'}-aligned first row)',
      (tester) async {
        for (final width in widths) {
          for (final scale in const [
            TextScaler.noScaling,
            TextScaler.linear(2),
          ]) {
            for (final direction in TextDirection.values) {
              final reason =
                  '${width}px at ${scale.scale(1)}x ${direction.name}';
              await tester.pumpWidget(const SizedBox());
              await tester.pumpWidget(
                _scene(
                  CloudyInfoTable(
                    rows: _parityRows(
                      baselineFirstRow: baselineFirstRow,
                      child: false,
                    ),
                  ),
                  width: width,
                  scale: scale,
                  direction: direction,
                ),
              );
              final monoRow = _geometry(
                tester,
                keys: _parityKeys(baselineFirstRow: baselineFirstRow),
                values: [
                  find.byKey(const ValueKey('cloudyInfoValue0')),
                  find.byKey(const ValueKey('cloudyInfoValue1')),
                  find.byKey(const ValueKey('cloudyInfoValue2')),
                ],
              );
              await tester.pumpWidget(const SizedBox());
              await tester.pumpWidget(
                _scene(
                  CloudyInfoTable(
                    rows: _parityRows(
                      baselineFirstRow: baselineFirstRow,
                      child: true,
                      standInHeight: monoRow.values[1].height,
                    ),
                  ),
                  width: width,
                  scale: scale,
                  direction: direction,
                ),
              );
              expect(tester.takeException(), isNull, reason: reason);
              final childRow = _geometry(
                tester,
                keys: _parityKeys(baselineFirstRow: baselineFirstRow),
                values: [
                  find.byKey(const ValueKey('cloudyInfoValue0')),
                  find.byKey(const ValueKey('standIn')),
                  find.byKey(const ValueKey('cloudyInfoValue2')),
                ],
              );
              expect(childRow.size, monoRow.size, reason: reason);
              for (var i = 0; i < 3; i++) {
                expect(
                  childRow.tops[i],
                  closeTo(monoRow.tops[i], 0.01),
                  reason: '$reason: row $i top',
                );
                expect(
                  childRow.heights[i],
                  closeTo(monoRow.heights[i], 0.01),
                  reason: '$reason: row $i height',
                );
                expect(
                  childRow.keys[i],
                  rectMoreOrLessEquals(monoRow.keys[i], epsilon: 0.01),
                  reason: '$reason: row $i key box',
                );
                expect(
                  childRow.values[i],
                  rectMoreOrLessEquals(monoRow.values[i], epsilon: 0.01),
                  reason: '$reason: row $i value box',
                );
              }
              for (var i = 0; i < 2; i++) {
                expect(
                  childRow.lines[i],
                  closeTo(monoRow.lines[i], 0.01),
                  reason: '$reason: hairline $i',
                );
              }
            }
          }
        }
      },
    );

    testWidgets(
      'a keyColumn child row answers the baseline of the mono row it replaces '
      '(${baselineFirstRow ? 'baseline' : 'top'}-aligned first row)',
      (tester) async {
        // A `Ref` text beside the table in a baseline `Row`: the table's top
        // sits its own baseline under the text's.
        Future<({double offset, double monoHeight})> measure(
          CloudyInfoTable table, {
          required double width,
          required TextScaler scale,
          required TextDirection direction,
          required bool monoRow,
        }) async {
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(
            _scene(
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Ref'),
                  Flexible(
                    child: SizedBox(width: width, child: table),
                  ),
                ],
              ),
              width: width + 120,
              scale: scale,
              direction: direction,
            ),
          );
          expect(tester.takeException(), isNull);
          return (
            offset:
                tester.getRect(find.byType(CloudyInfoTable)).top -
                _baselineOfText(tester, 'Ref'),
            monoHeight: monoRow
                ? tester
                      .getRect(find.byKey(const ValueKey('cloudyInfoValue1')))
                      .height
                : 0.0,
          );
        }

        for (final width in widths) {
          for (final scale in const [
            TextScaler.noScaling,
            TextScaler.linear(2),
          ]) {
            for (final direction in TextDirection.values) {
              final reason =
                  '${width}px at ${scale.scale(1)}x ${direction.name}';
              final monoRow = await measure(
                CloudyInfoTable(
                  rows: _parityRows(
                    baselineFirstRow: baselineFirstRow,
                    child: false,
                  ),
                ),
                width: width,
                scale: scale,
                direction: direction,
                monoRow: true,
              );
              final childRow = await measure(
                CloudyInfoTable(
                  rows: _parityRows(
                    baselineFirstRow: baselineFirstRow,
                    child: true,
                    standInHeight: monoRow.monoHeight,
                  ),
                ),
                width: width,
                scale: scale,
                direction: direction,
                monoRow: false,
              );
              expect(
                childRow.offset,
                closeTo(monoRow.offset, 0.01),
                reason: '$reason: the table answers the mono row baseline',
              );
            }
          }
        }
      },
    );

    testWidgets('a keyColumn child row answers a dry pass as its own layout '
        '(${baselineFirstRow ? 'baseline' : 'top'}-aligned first row)', (
      tester,
    ) async {
      // The mono-row table's rows plus a chip row, which answers a dry
      // baseline (the stand-in above answers none, which its semantics
      // wrapper cannot pass on in a dry pass).
      for (final width in widths) {
        for (final scale in const [
          TextScaler.noScaling,
          TextScaler.linear(2),
        ]) {
          for (final direction in TextDirection.values) {
            final reason = '${width}px at ${scale.scale(1)}x ${direction.name}';
            await tester.pumpWidget(const SizedBox());
            // A `Ref` text beside the table in a baseline `Row` reads the
            // actual baseline: the row sits the table's under the text's.
            await tester.pumpWidget(
              _scene(
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Ref'),
                    Flexible(
                      child: SizedBox(
                        width: width,
                        child: CloudyInfoTable(
                          rows: [
                            ..._parityRows(
                              baselineFirstRow: baselineFirstRow,
                              child: false,
                            ),
                            CloudyInfoRow.child(
                              key: 'Computer',
                              child: CloudyCopyChip(
                                value: _host,
                                onCopy: () {},
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                width: width + 120,
                scale: scale,
                direction: direction,
              ),
            );
            expect(tester.takeException(), isNull, reason: reason);
            final rows = tester.renderObject<RenderCloudyInfoRows>(
              find.byKey(const ValueKey('cloudyInfoRows')),
            );
            final size = rows.size;
            final dry = rows.getDryLayout(rows.constraints);
            expect(
              dry.width,
              closeTo(size.width, 0.01),
              reason: '$reason: dry width',
            );
            expect(
              dry.height,
              closeTo(size.height, 0.01),
              reason: '$reason: dry height',
            );
            expect(
              rows.getMinIntrinsicHeight(size.width),
              closeTo(size.height, 0.01),
              reason: '$reason: min intrinsic height',
            );
            expect(
              rows.getMaxIntrinsicHeight(size.width),
              closeTo(size.height, 0.01),
              reason: '$reason: max intrinsic height',
            );
            final actual =
                _baselineOfText(tester, 'Ref') -
                rows.localToGlobal(Offset.zero).dy;
            expect(
              rows.getDryBaseline(rows.constraints, TextBaseline.alphabetic),
              closeTo(actual, 0.01),
              reason: '$reason: the dry baseline is the actual one',
            );
          }
        }
      }
    });
  }

  // The app's phone card: a mono name, a text value and a copy chip in the
  // trailing layout, 20 in from a card that fills a page with a 16 gutter.
  for (final (view, scale) in const [
    (Size(360, 640), 2.0),
    (Size(393, 852), 2.0),
  ]) {
    testWidgets('the phone card at ${view.width.toInt()} wide, ${scale}x '
        'never cuts a key or leaves a word alone', (tester) async {
      for (final host in [_tailnetHost, _host]) {
        for (final direction in TextDirection.values) {
          final reason = '$host ${direction.name}';
          await _pumpCard(
            tester,
            view: view,
            scale: scale,
            host: host,
            layout: CloudyInfoLayout.trailing,
            direction: direction,
          );
          expect(tester.takeException(), isNull, reason: reason);
          expect(
            tester.getSize(_table).width,
            view.width - 2 * 16,
            reason: '$reason: the table fills the card',
          );
          _expectKeysWhole(tester, const [
            'Name',
            'Access',
            'Computer',
          ], reason);
          _expectNoLoneWord(tester, _access, reason);
        }
      }
    });
  }

  // A sweep from side by side down to stacked: at every width the table either
  // stacks every row or stands every row beside its key with every key whole
  // and no text line holding one word alone, in either direction.
  for (final layout in CloudyInfoLayout.values) {
    for (final scale in const [1.0, 2.0]) {
      testWidgets('a ${layout.name} table at ${scale}x stacks before it cuts '
          'a key or leaves a word alone', (tester) async {
        for (final MapEntry(key: kind, value: rows) in _sweepTables.entries) {
          for (final direction in TextDirection.values) {
            final seen = <bool>{};
            for (var width = 600.0; width >= 100; width -= 2) {
              final reason = '$kind ${width}px ${direction.name}';
              await tester.pumpWidget(
                _scene(
                  CloudyInfoTable(layout: layout, rows: rows),
                  width: width,
                  scale: TextScaler.linear(scale),
                  direction: direction,
                ),
              );
              expect(tester.takeException(), isNull, reason: reason);
              final stacked = _rowsStacked(tester, rows, reason);
              seen.add(stacked);
              if (!stacked) {
                _expectKeysWhole(tester, [
                  for (final row in rows) row.key,
                ], reason);
                for (final row in rows) {
                  if (row.text != null) {
                    _expectNoLoneWord(tester, row.text!, reason);
                  }
                }
              }
            }
            expect(seen, {
              false,
              true,
            }, reason: '$kind ${direction.name}: the sweep meets both states');
          }
        }
      });
    }
  }

  testWidgets('a keyColumn key wider than 140 widens its column', (
    tester,
  ) async {
    const scale = TextScaler.linear(2);
    const key = 'Account email';
    final keyWidth = _width(key, _keyStyle, scale: scale);
    expect(keyWidth, greaterThan(140), reason: 'the key outgrows the 140');
    for (final direction in TextDirection.values) {
      final reason = direction.name;
      await tester.pumpWidget(
        _scene(
          CloudyInfoTable(
            rows: [
              const CloudyInfoRow(key: key, value: 'phone'),
              const CloudyInfoRow.text(key: 'Access', text: _access),
              CloudyInfoRow.child(
                key: 'Computer',
                child: CloudyCopyChip(value: _host, onCopy: () {}),
              ),
            ],
          ),
          width: 780,
          scale: scale,
          direction: direction,
        ),
      );
      expect(tester.takeException(), isNull, reason: reason);
      final ltr = direction == TextDirection.ltr;
      final table = tester.getRect(_table);
      final keyRect = tester.getRect(find.text(key));
      expect(
        keyRect.width,
        closeTo(keyWidth + 24, 0.01),
        reason: '$reason: the key column is the key plus its padding',
      );
      expect(drawnLines(tester, find.text(key)), [key], reason: reason);
      // The mono value fills the column past the key column.
      final mono = tester.getRect(
        find.byKey(const ValueKey('cloudyInfoValue0')),
      );
      expect(
        ltr ? mono.left : mono.right,
        closeTo(
          ltr
              ? table.left + CloudySpace.s3 + keyWidth + 24
              : table.right - CloudySpace.s3 - keyWidth - 24,
          0.01,
        ),
        reason: '$reason: the value starts past the key and its padding',
      );
      expect(
        mono.width,
        closeTo(780 - 2 * CloudySpace.s3 - keyWidth - 24, 0.01),
        reason: '$reason: the value column',
      );
      expect(
        _rowsStacked(tester, [
          const CloudyInfoRow(key: key, value: 'phone'),
        ], reason),
        isFalse,
      );
      _expectKeysWhole(tester, const [key, 'Access', 'Computer'], reason);
    }
  });

  // The near misses: tables that hold every key whole and no lone word stand
  // side by side.
  for (final layout in CloudyInfoLayout.values) {
    testWidgets('the phone card at 1.0x stands side by side as a '
        '${layout.name} table', (tester) async {
      for (final view in const [Size(393, 852), Size(360, 640)]) {
        for (final host in [_tailnetHost, _host]) {
          for (final direction in TextDirection.values) {
            final reason = '${view.width} $host ${direction.name}';
            final rows = await _pumpCard(
              tester,
              view: view,
              scale: 1,
              host: host,
              layout: layout,
              direction: direction,
            );
            expect(tester.takeException(), isNull, reason: reason);
            expect(_rowsStacked(tester, rows, reason), isFalse, reason: reason);
            _expectKeysWhole(tester, const [
              'Name',
              'Access',
              'Computer',
            ], reason);
            _expectNoLoneWord(tester, _access, reason);
          }
        }
      }
    });

    testWidgets('a ${layout.name} key within half a pixel of its room stands '
        'beside its value', (tester) async {
      const scale = TextScaler.linear(2);
      final inline = layout == CloudyInfoLayout.trailing
          ? CloudySpace.s5
          : CloudySpace.s3;
      final gap = layout == CloudyInfoLayout.trailing ? CloudySpace.s6 : 0.0;
      final padding = layout == CloudyInfoLayout.trailing ? 0.0 : 24.0;
      final keyWidth = _width('Computer', _keyStyle, scale: scale);
      final rows = [
        CloudyInfoRow.child(
          key: 'Computer',
          child: CloudyCopyChip(value: _host, onCopy: () {}),
        ),
      ];
      // The width at which the chip floor leaves the key column exactly the
      // key's own width plus its padding, then less by a sub-pixel, then by
      // more than the slack.
      final exact =
          2 * inline + gap + padding + _chipFloor(_host, scale) + keyWidth;
      for (final direction in TextDirection.values) {
        for (final (short, stacked) in [
          (0.0, false),
          (0.3, false),
          (0.7, true),
        ]) {
          final reason = '$short short ${direction.name}';
          await tester.pumpWidget(
            _scene(
              CloudyInfoTable(layout: layout, rows: rows),
              width: exact - short,
              scale: scale,
              direction: direction,
            ),
          );
          expect(tester.takeException(), isNull, reason: reason);
          expect(_rowsStacked(tester, rows, reason), stacked, reason: reason);
          if (!stacked) {
            expect(
              tester.getSize(find.text('Computer')).width,
              closeTo(keyWidth + padding - short, 0.02),
              reason: '$reason: the key column is the room',
            );
          }
        }
      }
    });

    testWidgets('a one-word or mono value never stacks a ${layout.name} '
        'table', (tester) async {
      const hash = '3f8a2c1e9b7d4a6f0c2e8b1d5a7f3c9e3f8a2c1e9b7d4a6f';
      for (final (rows, scale, width) in [
        // A one-word text value that fits its column.
        (
          const [CloudyInfoRow.text(key: 'Access', text: 'Notifications')],
          1.0,
          319.0,
        ),
        // A one-word text value wider than its column breaks inside the word,
        // and a one-word value is exempt.
        (
          const [CloudyInfoRow.text(key: 'Access', text: 'Notifications')],
          2.0,
          layout == CloudyInfoLayout.trailing ? 200.0 : 240.0,
        ),
        // A mono value wraps at any character.
        (const [CloudyInfoRow(key: 'Commit', value: hash)], 2.0, 260.0),
      ]) {
        for (final direction in TextDirection.values) {
          final reason = '${rows.single.key} ${scale}x ${direction.name}';
          await tester.pumpWidget(
            _scene(
              CloudyInfoTable(layout: layout, rows: rows),
              width: width,
              scale: TextScaler.linear(scale),
              direction: direction,
            ),
          );
          expect(tester.takeException(), isNull, reason: reason);
          expect(_rowsStacked(tester, rows, reason), isFalse, reason: reason);
          _expectKeysWhole(tester, [rows.single.key], reason);
          if (scale == 2.0) {
            expect(
              _lines(tester, rows.single.text ?? rows.single.value!).length,
              greaterThan(1),
              reason: '$reason: the value wraps',
            );
          }
        }
      }
    });
  }

  // A mono value wraps at any character, so a two-word mono value that wraps
  // one word a line is exempt from the lone-word rule.
  testWidgets('a keyColumn two-word mono value that wraps one word a line '
      'never stacks', (tester) async {
    const value = 'us east 1';
    const rows = [CloudyInfoRow(key: 'Commit', value: value)];
    for (final direction in TextDirection.values) {
      final reason = direction.name;
      await tester.pumpWidget(
        _scene(
          const CloudyInfoTable(rows: rows),
          width: 200,
          direction: direction,
        ),
      );
      expect(tester.takeException(), isNull, reason: reason);
      expect(_rowsStacked(tester, rows, reason), isFalse, reason: reason);
      expect(
        _lines(tester, value).length,
        greaterThan(1),
        reason: '$reason: the mono value wraps',
      );
      _expectKeysWhole(tester, const ['Commit'], reason);
    }
  });

  // The key column never narrows for a text value. Beside the 140,
  // a text value that would hold one word alone on a line stacks every row,
  // even where the widest key's own column would hold the whole text.
  testWidgets('a keyColumn 140 never narrows for a text value: a 250px table '
      'stacks', (tester) async {
    const rows = [
      CloudyInfoRow(key: 'Name', value: 'phone'),
      CloudyInfoRow.text(key: 'Access', text: _access),
    ];
    const width = 250.0;
    const room = width - 2 * CloudySpace.s3;
    expect(
      _greedyLines(_access, _bodyStyle, room - 140).any((l) => _words(l) < 2),
      isTrue,
      reason: 'beside the 140, a plain wrap leaves a word alone',
    );
    for (final direction in TextDirection.values) {
      final reason = direction.name;
      await tester.pumpWidget(
        _scene(
          const CloudyInfoTable(rows: rows),
          width: width,
          direction: direction,
        ),
      );
      expect(tester.takeException(), isNull, reason: reason);
      expect(_rowsStacked(tester, rows, reason), isTrue, reason: reason);
      _expectKeysWhole(tester, const ['Name', 'Access'], reason);
      _expectNoLoneWord(tester, _access, reason);
    }
  });

  // A text value that fits beside the 140 keeps the key column at its own
  // 140, the web's held width.
  testWidgets('a keyColumn text value that fits beside the 140 keeps the key '
      'column 140', (tester) async {
    const rows = [
      CloudyInfoRow(key: 'Name', value: 'phone'),
      CloudyInfoRow.text(key: 'Access', text: _access),
    ];
    for (final direction in TextDirection.values) {
      final reason = direction.name;
      await tester.pumpWidget(
        _scene(
          const CloudyInfoTable(rows: rows),
          width: 600,
          direction: direction,
        ),
      );
      expect(tester.takeException(), isNull, reason: reason);
      expect(_rowsStacked(tester, rows, reason), isFalse, reason: reason);
      expect(
        tester.getSize(find.text('Name')).width,
        closeTo(140, 0.01),
        reason: '$reason: the key column is the 140',
      );
      _expectKeysWhole(tester, const ['Name', 'Access'], reason);
      _expectNoLoneWord(tester, _access, reason);
    }
  });

  // A child value's floor still narrows the 140, down to the widest key plus
  // its 24 of padding; a pixel less stacks the rows.
  testWidgets('a keyColumn chip floor narrows the 140 to the widest key plus '
      'the cell padding, then stacks', (tester) async {
    final rows = [
      const CloudyInfoRow(key: 'Name', value: 'phone'),
      CloudyInfoRow.child(
        key: 'Computer',
        child: CloudyCopyChip(value: _host, onCopy: () {}),
      ),
    ];
    final widest = math.max(
      _width('Name', _keyStyle),
      _width('Computer', _keyStyle),
    );
    expect(widest + 24, lessThan(140), reason: 'the key and padding fit 140');
    final exact =
        2 * CloudySpace.s3 +
        24 +
        _chipFloor(_host, TextScaler.noScaling) +
        widest;
    for (final direction in TextDirection.values) {
      for (final (width, stacked) in [(exact, false), (exact - 1, true)]) {
        final reason = '${width}px ${direction.name}';
        await tester.pumpWidget(
          _scene(
            CloudyInfoTable(rows: rows),
            width: width,
            direction: direction,
          ),
        );
        expect(tester.takeException(), isNull, reason: reason);
        expect(_rowsStacked(tester, rows, reason), stacked, reason: reason);
        if (!stacked) {
          expect(
            tester.getRect(find.text('Computer')).width,
            closeTo(widest + 24, 0.01),
            reason: '$reason: the column is the widest key plus its padding',
          );
        }
        _expectKeysWhole(tester, const ['Name', 'Computer'], reason);
      }
    }
  });

  // A text value of two words that would hold one word a line beside the
  // 140 stacks every row: the boundary is two words, not six.
  testWidgets('a keyColumn two-word text value that would hold one word a '
      'line stacks', (tester) async {
    const text = 'Switches accounts';
    const rows = [
      CloudyInfoRow(key: 'Name', value: 'phone'),
      CloudyInfoRow.text(key: 'Access', text: text),
    ];
    const valueMax = 250.0 - 2 * CloudySpace.s3 - 140;
    expect(
      _greedyLines(text, _bodyStyle, valueMax).any((l) => _words(l) < 2),
      isTrue,
      reason: 'beside the 140, a plain wrap leaves a word alone',
    );
    for (final direction in TextDirection.values) {
      final reason = direction.name;
      await tester.pumpWidget(
        _scene(
          const CloudyInfoTable(rows: rows),
          width: 250,
          direction: direction,
        ),
      );
      expect(tester.takeException(), isNull, reason: reason);
      expect(_rowsStacked(tester, rows, reason), isTrue, reason: reason);
      _expectKeysWhole(tester, const ['Name', 'Access'], reason);
      _expectNoLoneWord(tester, text, reason);
    }
  });

  // The value column's floor is 42, or a child value's minimum
  // width when larger. With no child row the key column narrows only for the
  // 42: at 200 the value column keeps 42 and the key column is 134.
  testWidgets('a keyColumn plain table at 200 keeps a 42 value column', (
    tester,
  ) async {
    const rows = [CloudyInfoRow(key: 'Name', value: 'phone')];
    for (final direction in TextDirection.values) {
      final reason = direction.name;
      await tester.pumpWidget(
        _scene(
          const CloudyInfoTable(rows: rows),
          width: 200,
          direction: direction,
        ),
      );
      expect(tester.takeException(), isNull, reason: reason);
      expect(_rowsStacked(tester, rows, reason), isFalse, reason: reason);
      expect(
        tester.getSize(find.text('Name')).width,
        closeTo(134, 0.01),
        reason: '$reason: the key column is the room past the 42',
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('cloudyInfoValue0'))).width,
        closeTo(42, 0.01),
        reason: '$reason: the value column keeps its 42',
      );
      _expectKeysWhole(tester, const ['Name'], reason);
    }
  });

  // A widest key the 42 floor can no longer hold whole beside its 24 of
  // padding stacks the rows: the key column narrows to the widest key plus
  // that padding at the exact width, a pixel under it stacks.
  testWidgets('a keyColumn plain table stacks once the 42 floor would cut '
      'its key', (tester) async {
    const key = 'Computer';
    final widest = _width(key, _keyStyle);
    expect(widest, lessThan(140), reason: 'the widest key fits the 140');
    const rows = [CloudyInfoRow(key: key, value: 'phone')];
    final exact = 2 * CloudySpace.s3 + 24 + 42 + widest;
    for (final direction in TextDirection.values) {
      for (final (width, stacked) in [(exact, false), (exact - 1, true)]) {
        final reason = '${width}px ${direction.name}';
        await tester.pumpWidget(
          _scene(
            const CloudyInfoTable(rows: rows),
            width: width,
            direction: direction,
          ),
        );
        expect(tester.takeException(), isNull, reason: reason);
        expect(_rowsStacked(tester, rows, reason), stacked, reason: reason);
        if (!stacked) {
          expect(
            tester.getSize(find.text(key)).width,
            closeTo(widest + 24, 0.02),
            reason: '$reason: the column is the widest key plus its padding',
          );
        }
        _expectKeysWhole(tester, const [key], reason);
      }
    }
  });

  // A key exactly 0.5 short of its own width plus its 24 of padding
  // counts as whole beside its value; 0.51 short stacks.
  testWidgets('a key exactly half a pixel short stands beside its value, '
      '0.51 short stacks', (tester) async {
    const key = 'Computer';
    const rows = [CloudyInfoRow(key: key, value: 'phone')];
    for (final layout in CloudyInfoLayout.values) {
      final inline = layout == CloudyInfoLayout.trailing
          ? CloudySpace.s5
          : CloudySpace.s3;
      final gap = layout == CloudyInfoLayout.trailing ? CloudySpace.s6 : 0.0;
      final padding = layout == CloudyInfoLayout.trailing ? 0.0 : 24.0;
      // The key's own max intrinsic width, as the table's paragraph answers
      // it, so the deficit is that paragraph's own.
      await tester.pumpWidget(
        _scene(CloudyInfoTable(layout: layout, rows: rows), width: 600),
      );
      final widest = tester
          .renderObject<RenderParagraph>(find.text(key))
          .getMaxIntrinsicWidth(double.infinity);
      final exact = 2 * inline + gap + padding + 42 + widest;
      for (final direction in TextDirection.values) {
        for (final (deficit, stacked) in [(0.5, false), (0.51, true)]) {
          final reason = '${layout.name} $deficit ${direction.name}';
          await tester.pumpWidget(
            _scene(
              CloudyInfoTable(layout: layout, rows: rows),
              width: exact - deficit,
              direction: direction,
            ),
          );
          expect(tester.takeException(), isNull, reason: reason);
          expect(_rowsStacked(tester, rows, reason), stacked, reason: reason);
          if (!stacked) {
            expect(
              tester.getSize(find.text(key)).width,
              closeTo(widest + padding - deficit, 0.02),
              reason: '$reason: the key column is the room',
            );
          }
          _expectKeysWhole(tester, const [key], reason);
        }
      }
    }
  });

  // The web's key cell holds 24px of padding (`2 * CloudySpace.s3`)
  // past its key; the key column layout keeps the same 24 between the widest
  // key's painted end and the value at every side-by-side width, and never
  // narrows its column past the widest key plus that padding.
  testWidgets('a keyColumn table keeps 24 past its widest key at every '
      'side-by-side width', (tester) async {
    const padding = 2 * CloudySpace.s3;
    final rows = [
      const CloudyInfoRow(key: 'Notification preferences', value: 'phone'),
      const CloudyInfoRow(key: 'Name', value: 'phone'),
      const CloudyInfoRow.text(key: 'Access', text: _access),
      CloudyInfoRow.child(
        key: 'Computer',
        child: CloudyCopyChip(value: _host, onCopy: () {}),
      ),
    ];
    for (final scale in const [1.0, 2.0]) {
      final scaler = TextScaler.linear(scale);
      final widest = rows
          .map((row) => _width(row.key, _keyStyle, scale: scaler))
          .reduce(math.max);
      for (final direction in TextDirection.values) {
        final ltr = direction == TextDirection.ltr;
        final seen = <bool>{};
        for (var width = 600.0; width >= 100; width -= 2) {
          final reason = '${scale}x ${width}px ${direction.name}';
          await tester.pumpWidget(
            _scene(
              CloudyInfoTable(rows: rows),
              width: width,
              scale: scaler,
              direction: direction,
            ),
          );
          expect(tester.takeException(), isNull, reason: reason);
          final stacked = _rowsStacked(tester, rows, reason);
          seen.add(stacked);
          if (stacked) continue;
          _expectKeysWhole(tester, [for (final row in rows) row.key], reason);
          final table = tester.getRect(_table);
          final keyStart = ltr
              ? table.left + CloudySpace.s3
              : table.right - CloudySpace.s3;
          final paintedEnd = keyStart + (ltr ? widest : -widest);
          for (var i = 0; i < rows.length; i++) {
            final value = tester.getRect(_valueOf(rows, i));
            final start = ltr ? value.left : value.right;
            expect(
              ltr ? start - paintedEnd : paintedEnd - start,
              greaterThanOrEqualTo(padding - 0.5),
              reason: '$reason: ${rows[i].key} keeps 24 past the widest key',
            );
          }
        }
        expect(seen, {
          false,
          true,
        }, reason: '${scale}x ${direction.name}: the sweep meets both states');
      }
    }
  });

  testWidgets('a keyColumn key between 116 and 140 grows the column by the '
      'cell padding', (tester) async {
    const key = 'Notification preferences';
    final widest = _width(key, _keyStyle);
    expect(widest, greaterThan(116), reason: 'the key outgrows 116');
    expect(widest, lessThan(140), reason: 'the key fits the 140');
    const rows = [CloudyInfoRow(key: key, value: 'phone')];
    for (final direction in TextDirection.values) {
      final reason = direction.name;
      await tester.pumpWidget(
        _scene(
          const CloudyInfoTable(rows: rows),
          width: 600,
          direction: direction,
        ),
      );
      expect(tester.takeException(), isNull, reason: reason);
      final ltr = direction == TextDirection.ltr;
      final table = tester.getRect(_table);
      expect(
        tester.getRect(find.text(key)).width,
        closeTo(widest + 24, 0.01),
        reason: '$reason: the column is the key plus its padding',
      );
      final value = tester.getRect(
        find.byKey(const ValueKey('cloudyInfoValue0')),
      );
      expect(
        ltr
            ? value.left - (table.left + CloudySpace.s3 + widest)
            : (table.right - CloudySpace.s3 - widest) - value.right,
        closeTo(24, 0.01),
        reason: '$reason: the value starts 24 past the key',
      );
      _expectKeysWhole(tester, const [key], reason);
    }
  });

  // A word is a run of non-whitespace characters, so a line
  // holding one word, or one fragment of a word, alone beside its key stacks
  // every row, in both layouts; a punctured word such as `delete.` or
  // `(admin)` is one word.
  for (final (layout, width) in [
    (CloudyInfoLayout.keyColumn, 294.0),
    (CloudyInfoLayout.trailing, 220.0),
  ]) {
    testWidgets('a ${layout.name} table stacks where a punctuated word stands '
        'alone beside its key', (tester) async {
      const value = 'Read, write, delete.';
      const rows = [
        CloudyInfoRow(key: 'Name', value: 'phone'),
        CloudyInfoRow.text(key: 'Access', text: value),
      ];
      for (final direction in TextDirection.values) {
        final reason = direction.name;
        await tester.pumpWidget(
          _scene(
            CloudyInfoTable(layout: layout, rows: rows),
            width: width,
            direction: direction,
          ),
        );
        expect(tester.takeException(), isNull, reason: reason);
        expect(_rowsStacked(tester, rows, reason), isTrue, reason: reason);
      }
    });
  }

  for (final (layout, width) in [
    (CloudyInfoLayout.keyColumn, 280.0),
    (CloudyInfoLayout.trailing, 200.0),
  ]) {
    testWidgets('a ${layout.name} table stacks where a parenthesised word '
        'stands alone beside its key', (tester) async {
      const value = 'Signed in (admin)';
      const rows = [
        CloudyInfoRow(key: 'Name', value: 'phone'),
        CloudyInfoRow.text(key: 'Access', text: value),
      ];
      for (final direction in TextDirection.values) {
        final reason = direction.name;
        await tester.pumpWidget(
          _scene(
            CloudyInfoTable(layout: layout, rows: rows),
            width: width,
            direction: direction,
          ),
        );
        expect(tester.takeException(), isNull, reason: reason);
        expect(_rowsStacked(tester, rows, reason), isTrue, reason: reason);
      }
    });
  }

  // The lone-word rule's limit: a run of CJK characters with no space between
  // them is one word, so a CJK-only value never stacks on the lone-word rule,
  // however its run wraps; a mixed English and CJK value stacks sooner than
  // its lines need, where the CJK run wraps alone onto a line.
  for (final (name, run) in [
    ('kana', 'カ'),
    ('Hangul', '한'),
    ('ideograph', '例'),
  ]) {
    testWidgets('a keyColumn $name-only value never stacks on the lone-word '
        'rule', (tester) async {
      final value = run * 24;
      final rows = [CloudyInfoRow.text(key: 'Access', text: value)];
      // The value's full width, read off the table's own paragraph at a wide
      // slot; the value column holds 23.5 of the run's characters, wrapping
      // the last one alone.
      await tester.pumpWidget(_scene(CloudyInfoTable(rows: rows), width: 600));
      final full = tester
          .renderObject<RenderParagraph>(_paragraph(value))
          .getMaxIntrinsicWidth(double.infinity);
      final valueColumn = full * 23.5 / 24;
      final width = 2 * CloudySpace.s3 + 140 + valueColumn;
      for (final direction in TextDirection.values) {
        final reason = direction.name;
        await tester.pumpWidget(
          _scene(
            CloudyInfoTable(rows: rows),
            width: width,
            direction: direction,
          ),
        );
        expect(tester.takeException(), isNull, reason: reason);
        expect(_rowsStacked(tester, rows, reason), isFalse, reason: reason);
        expect(
          _lines(tester, value).length,
          greaterThan(1),
          reason: '$reason: the value wraps',
        );
      }
    });

    for (final (layout, width) in [
      (CloudyInfoLayout.keyColumn, name == 'ideograph' ? 400.0 : 284.0),
      (CloudyInfoLayout.trailing, name == 'ideograph' ? 300.0 : 284.0),
    ]) {
      testWidgets('a ${layout.name} mixed Latin and $name value stacks where '
          'its run wraps alone', (tester) async {
        final value = 'Switches ${run * 24}';
        final rows = [
          const CloudyInfoRow(key: 'Name', value: 'phone'),
          CloudyInfoRow.text(key: 'Access', text: value),
        ];
        for (final direction in TextDirection.values) {
          final reason = '${direction.name} narrow';
          await tester.pumpWidget(
            _scene(
              CloudyInfoTable(layout: layout, rows: rows),
              width: width,
              direction: direction,
            ),
          );
          expect(tester.takeException(), isNull, reason: reason);
          expect(_rowsStacked(tester, rows, reason), isTrue, reason: reason);
        }
        // The same value at a width holding it on one line stands beside its
        // key: the line the run wraps alone stacks it.
        for (final direction in TextDirection.values) {
          final reason = '${direction.name} wide';
          await tester.pumpWidget(
            _scene(
              CloudyInfoTable(layout: layout, rows: rows),
              width: 800,
              direction: direction,
            ),
          );
          expect(tester.takeException(), isNull, reason: reason);
          expect(_rowsStacked(tester, rows, reason), isFalse, reason: reason);
        }
      });
    }
  }

  // The line breaker ends a line at a hyphen, and the line
  // `Notifications-` then holds one word, so the table stacks (measured: the
  // lines at the value column are `Notifications-` and `prefs and more`).
  for (final (layout, width) in [
    (CloudyInfoLayout.keyColumn, 338.0),
    (CloudyInfoLayout.trailing, 240.0),
  ]) {
    testWidgets('a ${layout.name} value whose hyphen break holds one word '
        'stacks', (tester) async {
      const value = 'Notifications-prefs and more';
      const rows = [
        CloudyInfoRow(key: 'Name', value: 'phone'),
        CloudyInfoRow.text(key: 'Access', text: value),
      ];
      for (final direction in TextDirection.values) {
        final reason = direction.name;
        await tester.pumpWidget(
          _scene(
            CloudyInfoTable(layout: layout, rows: rows),
            width: width,
            direction: direction,
          ),
        );
        expect(tester.takeException(), isNull, reason: reason);
        expect(_rowsStacked(tester, rows, reason), isTrue, reason: reason);
      }
    });
  }

  // A lone symbol or emoji is one word, so a line holding it alone
  // beside the long word of a two-word value stacks the table.
  for (final (name, unit) in [('symbol', '!'), ('emoji', '😀')]) {
    testWidgets('a keyColumn text value with a lone $name line stacks', (
      tester,
    ) async {
      final value = '$unit ${'a' * 10}';
      final rows = [
        const CloudyInfoRow(key: 'Name', value: 'phone'),
        CloudyInfoRow.text(key: 'Access', text: value),
      ];
      // The balanced width is the long word's own, so the unit wraps alone on
      // its line beside it.
      final column = _width('a' * 10, _bodyStyle) + 5;
      final width = 2 * CloudySpace.s3 + 140 + column;
      for (final direction in TextDirection.values) {
        final reason = '$name ${direction.name}';
        await tester.pumpWidget(
          _scene(
            CloudyInfoTable(rows: rows),
            width: width,
            direction: direction,
          ),
        );
        expect(tester.takeException(), isNull, reason: reason);
        expect(_rowsStacked(tester, rows, reason), isTrue, reason: reason);
      }
    });
  }

  // Every text row is checked, never only the first: a first row that wraps
  // with two units a line never hides a later row's lone line (the `break
  // after the first checked row` mutant reds this).
  testWidgets('a keyColumn table checks every text row for a lone line', (
    tester,
  ) async {
    const first = CloudyInfoRow.text(key: 'Name', text: 'aa bb cc dd');
    const second = CloudyInfoRow.text(key: 'Access', text: 'one two !');
    const rows = [first, second];
    const width = 2 * CloudySpace.s3 + 140 + 60;
    for (final direction in TextDirection.values) {
      final reason = direction.name;
      // The first row wraps and passes the check on its own.
      await tester.pumpWidget(
        _scene(
          const CloudyInfoTable(rows: [first]),
          width: width,
          direction: direction,
        ),
      );
      expect(tester.takeException(), isNull, reason: reason);
      expect(
        _rowsStacked(tester, const [first], reason),
        isFalse,
        reason: reason,
      );
      // The first row is wider than its 60px column, so it takes the full
      // check rather than the fits-on-one-line shortcut.
      expect(
        tester
            .renderObject<RenderParagraph>(_paragraph('aa bb cc dd'))
            .getMaxIntrinsicWidth(double.infinity),
        greaterThan(60),
        reason: '$reason: the first row wraps past its column',
      );
      // The second row wraps one word alone, so the table stacks.
      await tester.pumpWidget(
        _scene(
          const CloudyInfoTable(rows: rows),
          width: width,
          direction: direction,
        ),
      );
      expect(tester.takeException(), isNull, reason: reason);
      expect(_rowsStacked(tester, rows, reason), isTrue, reason: reason);
    }
  });

  // Every hard-line run is checked, never only the first: a later run that
  // wraps a word alone stacks the table (the `first run only` mutant reds
  // this).
  testWidgets('a keyColumn table checks every hard-line run for a lone line', (
    tester,
  ) async {
    final value = 'one two\n${'a' * 10} b';
    final rows = [
      const CloudyInfoRow(key: 'Name', value: 'phone'),
      CloudyInfoRow.text(key: 'Access', text: value),
    ];
    final column = _width('a' * 10, _bodyStyle) + 5;
    final width = 2 * CloudySpace.s3 + 140 + column;
    for (final direction in TextDirection.values) {
      final reason = direction.name;
      await tester.pumpWidget(
        _scene(
          CloudyInfoTable(rows: rows),
          width: width,
          direction: direction,
        ),
      );
      expect(tester.takeException(), isNull, reason: reason);
      expect(_rowsStacked(tester, rows, reason), isTrue, reason: reason);
    }
  });

  // A soft hyphen is a break the line breaker takes without
  // painting a character; a fragment line holding one word part alone,
  // `Notifi­` here,
  // is one word, so the table stacks (measured: the lines at the value column
  // are `Notifi­`, `cations` and `and more`).
  testWidgets('a keyColumn soft-hyphenated value whose fragment line holds '
      'one word stacks', (tester) async {
    final shy = String.fromCharCode(0xAD);
    final value = 'Notifi${shy}cations and more';
    final rows = [
      const CloudyInfoRow(key: 'Name', value: 'phone'),
      CloudyInfoRow.text(key: 'Access', text: value),
    ];
    const width = 240.0;
    for (final direction in TextDirection.values) {
      final reason = direction.name;
      await tester.pumpWidget(
        _scene(
          CloudyInfoTable(rows: rows),
          width: width,
          direction: direction,
        ),
      );
      expect(tester.takeException(), isNull, reason: reason);
      expect(_rowsStacked(tester, rows, reason), isTrue, reason: reason);
    }
  });

  // Every line of a hard-break run is judged, the last one before
  // the break included: `delete.` alone there stacks the table (red on the
  // bytes that skipped a run's last line).
  for (final (layout, width) in [
    (CloudyInfoLayout.keyColumn, 270.0),
    (CloudyInfoLayout.trailing, 200.0),
  ]) {
    testWidgets('a ${layout.name} table stacks where a hard-break run wraps a '
        'word alone', (tester) async {
      const value = 'Read, write, delete.\nnext';
      const rows = [
        CloudyInfoRow(key: 'Name', value: 'phone'),
        CloudyInfoRow.text(key: 'Access', text: value),
      ];
      for (final direction in TextDirection.values) {
        final reason = direction.name;
        await tester.pumpWidget(
          _scene(
            CloudyInfoTable(layout: layout, rows: rows),
            width: width,
            direction: direction,
          ),
        );
        expect(tester.takeException(), isNull, reason: reason);
        expect(_rowsStacked(tester, rows, reason), isTrue, reason: reason);
      }
    });
  }

  // The last line of a multi-word run is judged before the hard
  // break that ends it: `three` alone there stacks the table at every width
  // that wraps it alone.
  testWidgets('a keyColumn table stacks where the line before a hard break '
      'holds one word', (tester) async {
    const value = 'one two three\nAdmin';
    const rows = [
      CloudyInfoRow(key: 'Name', value: 'phone'),
      CloudyInfoRow.text(key: 'Access', text: value),
    ];
    for (final width in [220.0, 240.0, 258.0]) {
      for (final direction in TextDirection.values) {
        final reason = '$width ${direction.name}';
        await tester.pumpWidget(
          _scene(
            const CloudyInfoTable(rows: rows),
            width: width,
            direction: direction,
          ),
        );
        expect(tester.takeException(), isNull, reason: reason);
        expect(_rowsStacked(tester, rows, reason), isTrue, reason: reason);
      }
    }
  });

  // U+0085 draws no line break, so it stays inside a run: a line it
  // ends over a two-word run holds one word alone and stacks the table (red
  // on the bytes that split the run at U+0085).
  for (final (layout, width) in [
    (CloudyInfoLayout.keyColumn, 240.0),
    (CloudyInfoLayout.trailing, 180.0),
  ]) {
    testWidgets('a ${layout.name} table treats a next-line character as part '
        'of its run', (tester) async {
      final nel = String.fromCharCode(0x85);
      final value = 'one two${nel}three';
      final rows = [
        const CloudyInfoRow(key: 'Name', value: 'phone'),
        CloudyInfoRow.text(key: 'Access', text: value),
      ];
      for (final direction in TextDirection.values) {
        final reason = direction.name;
        await tester.pumpWidget(
          _scene(
            CloudyInfoTable(layout: layout, rows: rows),
            width: width,
            direction: direction,
          ),
        );
        expect(tester.takeException(), isNull, reason: reason);
        expect(_rowsStacked(tester, rows, reason), isTrue, reason: reason);
      }
    });
  }

  // The engine draws `aa bb` and `cc dd` joined by U+0085 on one
  // line, so the value is not split there and the rows stand beside their
  // keys.
  testWidgets('a keyColumn value joined by a next-line character stays on '
      'its one line', (tester) async {
    final nel = String.fromCharCode(0x85);
    final value = 'aa bb${nel}cc dd';
    final rows = [
      const CloudyInfoRow(key: 'Name', value: 'phone'),
      CloudyInfoRow.text(key: 'Access', text: value),
    ];
    await tester.pumpWidget(_scene(CloudyInfoTable(rows: rows), width: 600));
    expect(tester.takeException(), isNull);
    expect(_rowsStacked(tester, rows, 'one line'), isFalse);
    expect(
      _greedyLines(value, _bodyStyle, 600),
      hasLength(1),
      reason: 'the engine draws the value on one line',
    );
  });

  // The `keyRoom > 0` guard: an empty key a quarter pixel under the
  // value column's 42 lays out without an exception, in either layout.
  testWidgets('an empty key at the 42 floor threshold lays out without an '
      'exception', (tester) async {
    for (final (layout, width) in [
      (CloudyInfoLayout.keyColumn, 2 * CloudySpace.s3 + 42 - 0.25),
      (
        CloudyInfoLayout.trailing,
        2 * CloudySpace.s5 + CloudySpace.s6 + 42 - 0.25,
      ),
    ]) {
      for (final direction in TextDirection.values) {
        final reason = '${layout.name} ${width}px ${direction.name}';
        await tester.pumpWidget(
          _scene(
            CloudyInfoTable(
              layout: layout,
              rows: const [CloudyInfoRow(key: '', value: 'phone')],
            ),
            width: width,
            direction: direction,
          ),
        );
        expect(tester.takeException(), isNull, reason: reason);
        expect(find.text('phone'), findsOneWidget, reason: reason);
      }
    }
  });

  // A hard-break run of one word never counts, so `Admin` alone on
  // its own line leaves the rows beside their keys while the multi-word run
  // before it wraps two words or more a line.
  for (final layout in CloudyInfoLayout.values) {
    testWidgets('a ${layout.name} one-word hard-break run stands beside its '
        'key', (tester) async {
      const text = '$_access\nAdmin';
      const rows = [CloudyInfoRow.text(key: 'Access', text: text)];
      final width = layout == CloudyInfoLayout.trailing ? 319.0 : 400.0;
      for (final direction in TextDirection.values) {
        final reason = direction.name;
        await tester.pumpWidget(
          _scene(
            CloudyInfoTable(layout: layout, rows: rows),
            width: width,
            direction: direction,
          ),
        );
        expect(tester.takeException(), isNull, reason: reason);
        expect(_rowsStacked(tester, rows, reason), isFalse, reason: reason);
        final lines = _lines(tester, text);
        expect(lines.last, 'Admin', reason: '$reason: $lines');
        expect(lines, hasLength(3), reason: '$reason: the run wraps once');
        for (final line in lines.take(2)) {
          expect(_words(line), greaterThan(1), reason: '$reason: $lines');
        }
      }
    });
  }

  // Across both stacking reasons, a cut key and a lone word: a dry pass at one
  // width answers the layout at that width, whatever width the table last
  // laid out at, and the baseline beside a neighbour is the dry one.
  for (final layout in CloudyInfoLayout.values) {
    testWidgets('a ${layout.name} table answers a dry pass across a cut key '
        'and a lone word', (tester) async {
      const scale = TextScaler.linear(2);
      final cases = <String, (List<CloudyInfoRow>, double, double)>{
        // A key the floor would cut.
        'a cut key': (
          [
            const CloudyInfoRow(key: 'Name', value: 'phone'),
            CloudyInfoRow.child(
              key: 'Computer',
              child: CloudyCopyChip(value: _tailnetHost, onCopy: () {}),
            ),
          ],
          330,
          420,
        ),
        // A text value that would hold one word a line.
        'a lone word': (
          [
            const CloudyInfoRow.text(key: 'Access', text: _access),
            const CloudyInfoRow(key: 'Name', value: 'phone'),
          ],
          300,
          600,
        ),
      };
      for (final MapEntry(key: name, value: (rows, stackW, sideW))
          in cases.entries) {
        for (final direction in TextDirection.values) {
          final sizes = <double, Size>{};
          final drys = <double, Size>{};
          for (final (width, other) in [(sideW, stackW), (stackW, sideW)]) {
            final reason = '$name ${width}px ${direction.name}';
            await tester.pumpWidget(const SizedBox());
            await tester.pumpWidget(
              _scene(
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Ref'),
                    SizedBox(
                      width: width,
                      child: _DryBaselineProbe(
                        dryWidth: other,
                        child: CloudyInfoTable(layout: layout, rows: rows),
                      ),
                    ),
                  ],
                ),
                width: 800,
                scale: scale,
                direction: direction,
              ),
            );
            expect(tester.takeException(), isNull, reason: reason);
            expect(
              _rowsStacked(tester, rows, reason),
              width == stackW,
              reason: '$reason: the rows stack at the narrow width only',
            );
            final rows0 = tester.renderObject<RenderCloudyInfoRows>(
              find.byKey(const ValueKey('cloudyInfoRows')),
            );
            final size = rows0.size;
            sizes[width] = size;
            drys[other] = rows0.getDryLayout(
              BoxConstraints.tightFor(width: other),
            );
            expect(
              rows0.getDryLayout(rows0.constraints),
              size,
              reason: '$reason: a dry pass makes the laid-out box',
            );
            expect(
              rows0.getMinIntrinsicHeight(width),
              closeTo(size.height, 0.01),
              reason: '$reason: min intrinsic height',
            );
            expect(
              rows0.getMaxIntrinsicHeight(width),
              closeTo(size.height, 0.01),
              reason: '$reason: max intrinsic height',
            );
            final actual =
                _baselineOfText(tester, 'Ref') -
                rows0.localToGlobal(Offset.zero).dy;
            expect(
              tester
                  .renderObject<_RenderDryBaselineProbe>(
                    find.byType(_DryBaselineProbe),
                  )
                  .baseline,
              closeTo(actual, 0.01),
              reason: '$reason: a dry pass leaves the actual baseline alone',
            );
            expect(
              rows0.getDryBaseline(rows0.constraints, TextBaseline.alphabetic),
              closeTo(actual, 0.01),
              reason: '$reason: the dry baseline is the actual one',
            );
          }
          for (final width in [sideW, stackW]) {
            expect(
              drys[width],
              sizes[width],
              reason:
                  '$name ${direction.name}: a dry pass at ${width}px from '
                  'the other state makes the box its layout made',
            );
          }
        }
      }
    });

    testWidgets('a ${layout.name} table at its own max intrinsic width '
        'stands side by side', (tester) async {
      // Both values stay under the 42 value column, so the floored max
      // intrinsic width is the value floor's, not the value's own. The
      // keyColumn case at 2.0x holds a key past the 140 and a one-character
      // value: without the floor its max intrinsic width would be a stacking
      // width.
      const rows = [
        CloudyInfoRow(key: 'Account email', value: '1'),
        CloudyInfoRow(key: 'Name', value: '1'),
      ];
      for (final direction in TextDirection.values) {
        final reason = direction.name;
        await tester.pumpWidget(
          _scene(
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: IntrinsicWidth(
                child: CloudyInfoTable(layout: layout, rows: rows),
              ),
            ),
            width: 600,
            scale: layout == CloudyInfoLayout.keyColumn
                ? const TextScaler.linear(2)
                : TextScaler.noScaling,
            direction: direction,
          ),
        );
        expect(tester.takeException(), isNull, reason: reason);
        final box = tester.renderObject<RenderCloudyInfoRows>(
          find.byKey(const ValueKey('cloudyInfoRows')),
        );
        expect(
          box.size.width,
          closeTo(box.getMaxIntrinsicWidth(double.infinity), 0.01),
          reason: '$reason: laid out at its max intrinsic width',
        );
        expect(_rowsStacked(tester, rows, reason), isFalse, reason: reason);
        _expectKeysWhole(tester, const ['Account email', 'Name'], reason);
      }
    });
  }

  // The rows' exported constructor takes its text-row flags as a
  // named input with a default, so a caller written before them still builds.
  testWidgets('the rows constructor takes its text rows as a named input', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const _LegacyInfoRows(children: [Text('Name'), Text('phone')])),
    );
    expect(tester.takeException(), isNull);
    final rows = tester.renderObject<RenderCloudyInfoRows>(
      find.byType(_LegacyInfoRows),
    );
    expect(rows.size.width, greaterThan(0));
    expect(rows.debugRowHeights, hasLength(1));
  });
}

const String _tailnetHost = 'my-boxx.tail1a2b3c.ts.net:8443';

/// The sweep's tables: one of each value kind, and the three together.
final Map<String, List<CloudyInfoRow>> _sweepTables = {
  'mono': const [
    CloudyInfoRow(key: 'Fingerprint', value: 'SHA256:9f2c4e1a'),
    CloudyInfoRow(key: 'Name', value: 'phone'),
  ],
  'text': const [
    CloudyInfoRow(key: 'Name', value: 'phone'),
    CloudyInfoRow.text(key: 'Access', text: _access),
  ],
  'child': [
    CloudyInfoRow.child(
      key: 'Computer',
      child: CloudyCopyChip(value: _host, onCopy: () {}),
    ),
  ],
  'all three': _sampleRows(),
};

/// The app's phone card in a [view]-sized window at [scale]: a page with a 16
/// gutter holding a card with no side padding, its title, then the table.
/// Answers the table's rows.
Future<List<CloudyInfoRow>> _pumpCard(
  WidgetTester tester, {
  required Size view,
  required double scale,
  required String host,
  required CloudyInfoLayout layout,
  required TextDirection direction,
}) async {
  tester.view
    ..physicalSize = view
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final rows = [
    const CloudyInfoRow(key: 'Name', value: 'phone'),
    const CloudyInfoRow.text(key: 'Access', text: _access),
    CloudyInfoRow.child(
      key: 'Computer',
      child: CloudyCopyChip(value: host, onCopy: () {}),
    ),
  ];
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
      home: Scaffold(
        body: Directionality(
          textDirection: direction,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              CloudyCard(
                padding: const EdgeInsets.symmetric(vertical: CloudySpace.s5),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: CloudySpace.s5),
                      child: Text('This device'),
                    ),
                    CloudyInfoTable(layout: layout, rows: rows),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  return rows;
}

/// The value box of each of [rows], by its kind.
Finder _valueOf(List<CloudyInfoRow> rows, int i) => rows[i].child != null
    ? find.byWidget(rows[i].child!)
    : find.byKey(ValueKey('cloudyInfoValue$i'));

/// Whether every row of [rows] stacks (its key on its own line above its
/// value) or every row stands its key beside its value; fails on a mix.
bool _rowsStacked(
  WidgetTester tester,
  List<CloudyInfoRow> rows,
  String reason,
) {
  final states = <bool>{};
  for (var i = 0; i < rows.length; i++) {
    final key = tester.getRect(find.text(rows[i].key));
    final value = tester.getRect(_valueOf(rows, i));
    final stacked = key.bottom <= value.top + 0.01;
    if (!stacked) {
      expect(
        key.top < value.bottom && value.top < key.bottom,
        isTrue,
        reason: '$reason: ${rows[i].key} stands beside its value',
      );
    }
    states.add(stacked);
  }
  expect(states, hasLength(1), reason: '$reason: every row takes one state');
  return states.single;
}

/// Every key in [keys] paints whole: its painted line at least its own
/// maximum intrinsic width less half a pixel.
void _expectKeysWhole(WidgetTester tester, List<String> keys, String reason) {
  for (final key in keys) {
    final paragraph = tester.renderObject<RenderParagraph>(find.text(key));
    expect(
      paragraph.size.width,
      greaterThanOrEqualTo(
        paragraph.getMaxIntrinsicWidth(double.infinity) - 0.5,
      ),
      reason: '$reason: $key paints whole',
    );
  }
}

/// No drawn line of the text value [text] holds one word alone, unless the
/// value is one word.
void _expectNoLoneWord(WidgetTester tester, String text, String reason) {
  final lines = _lines(tester, text);
  expect(lines.join(' '), text, reason: '$reason: $lines');
  if (_words(text) < 2) return;
  for (final line in lines) {
    expect(
      _words(line),
      greaterThan(1),
      reason: '$reason: "$line" holds one word in $lines',
    );
  }
}

int _words(String text) => RegExp(r'\S+').allMatches(text).length;

/// A caller's rows built without the text-row input: the constructor's named
/// parameter takes its default.
class _LegacyInfoRows extends MultiChildRenderObjectWidget {
  /// Constructs the rows.
  // ignore: unnecessary_type_name_in_constructor
  const _LegacyInfoRows({super.children});

  @override
  RenderCloudyInfoRows createRenderObject(BuildContext context) =>
      RenderCloudyInfoRows(
        CloudyInfoLayout.keyColumn,
        0,
        CloudySpace.s3,
        const Color(0x00000000),
        TextDirection.ltr,
        const [false],
        const [false],
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyInfoRows renderObject,
  ) {
    renderObject
      ..infoLayout = CloudyInfoLayout.keyColumn
      ..gap = 0
      ..inline = CloudySpace.s3
      ..lineColor = const Color(0x00000000)
      ..textDirection = TextDirection.ltr
      ..childRows = const [false]
      ..baselineRows = const [false];
  }
}

/// Each drawn line of the paragraphs at or under [of], top to bottom: the
/// left and right view edges of its non-space clusters (a wrapped line's
/// selection box keeps the space it broke at, past an aligned edge).
List<({double left, double right})> _lineEdges(WidgetTester tester, Finder of) {
  final clusters =
      drawnClusters(
          tester,
          of,
        ).where((cluster) => cluster.text.trim().isNotEmpty).toList()
        ..sort((a, b) => a.rect.center.dy.compareTo(b.rect.center.dy));
  final lines = <List<Rect>>[];
  for (final cluster in clusters) {
    final last = lines.isEmpty ? null : lines.last.first;
    if (last != null &&
        (last.center.dy - cluster.rect.center.dy).abs() <
            cluster.rect.height / 2) {
      lines.last.add(cluster.rect);
    } else {
      lines.add([cluster.rect]);
    }
  }
  return [
    for (final line in lines)
      (
        left: line.map((rect) => rect.left).reduce(math.min),
        right: line.map((rect) => rect.right).reduce(math.max),
      ),
  ];
}

/// A baseline parent that lays its child out, runs a dry layout of it at
/// [dryWidth], then asks its actual baseline, as a real baseline ancestor
/// would.
class _DryBaselineProbe extends SingleChildRenderObjectWidget {
  /// Constructs the probe.
  // ignore: unnecessary_type_name_in_constructor
  const _DryBaselineProbe({required this.dryWidth, required super.child});

  final double dryWidth;

  @override
  _RenderDryBaselineProbe createRenderObject(BuildContext context) =>
      _RenderDryBaselineProbe(dryWidth);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderDryBaselineProbe renderObject,
  ) => renderObject.dryWidth = dryWidth;
}

class _RenderDryBaselineProbe extends RenderProxyBox {
  /// Constructs the probe's render box.
  // ignore: unnecessary_type_name_in_constructor
  _RenderDryBaselineProbe(this._dryWidth);

  double _dryWidth;

  /// The width of the dry pass.
  double get dryWidth => _dryWidth;

  set dryWidth(double value) {
    if (value == _dryWidth) return;
    _dryWidth = value;
    markNeedsLayout();
  }

  /// The baseline the child answered after the dry pass.
  double? baseline;

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      baseline = null;
      return;
    }
    child.layout(constraints, parentUsesSize: true);
    size = child.size;
    child.getDryLayout(BoxConstraints.tightFor(width: _dryWidth));
    baseline = child.getDistanceToBaseline(
      TextBaseline.alphabetic,
      onlyReal: true,
    );
  }
}
