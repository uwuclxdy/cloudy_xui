// CloudyInfoTable pins. The key column layout (the default): the 140px
// sentence-case key column (11px 500 sans text4) and the mono value column
// (12px text), the 8/12 row padding, and the line-soft hairline that drops on
// the last row; a child row floors the value column so the key column gives
// way and clips, and every row stacks once the floor leaves it no room. The
// trailing layout: each row's content 20 in while its hairline runs the
// table's whole width, the key column the widest key's own width (or the room
// the value floor leaves), values end-aligned 24 past it, mirrored under
// right-to-left text, every key's and value's node on its drawn box. Both:
// the three row kinds, the key on the value's first baseline, the balanced
// text value, mono values in their own left-to-right order, and a select-all
// copy holding only the values' own characters.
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

/// The V2 render's rows: a mono value, a text value and a copy chip.
List<CloudyInfoRow> _v2Rows({String access = _access}) => [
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

/// The trailing layout's value column at [width] (checks 21 and 24): the
/// widest [keys] entry's own width, unless the chip row's floor needs the
/// room; when the floor leaves no room for the key column the table stacks
/// and the value takes the whole room.
double _trailingColumn(
  double width,
  List<String> keys,
  String chipValue,
  TextScaler scale,
) {
  var key = 0.0;
  for (final text in keys) {
    key = math.max(key, _width(text, _keyStyle, scale: scale));
  }
  final room = width - 2 * CloudySpace.s5;
  final keyRoom = room - CloudySpace.s6 - _chipFloor(chipValue, scale);
  if (keyRoom <= 0) return room;
  return room - math.min(key, keyRoom) - CloudySpace.s6;
}

/// The key column layout's key column at [width] while its child value's floor
/// still leaves it room: the fixed 140, clipped to what the room leaves past
/// the floor.
double _keyColumnRoom(double width, String chipValue, TextScaler scale) =>
    math.min<double>(
      140,
      width - 2 * CloudySpace.s3 - _chipFloor(chipValue, scale),
    );

/// Every character of the chip in an info table draws at its own width, inside
/// the chip's value area, and no two characters overlap (check 21). The
/// expected widths come from the chip's face measured apart from the table;
/// each piece fits the area, so each paragraph lays out whole.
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
/// and value boxes. The routed table (one holding a child row) reads its
/// render object; the plain one reads its row [Container]s, whose bottom
/// border is the hairline's pixel.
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
  required bool routed,
}) {
  final table = tester.getRect(find.byType(CloudyInfoTable));
  final tops = <double>[];
  final heights = <double>[];
  final lines = <double>[];
  if (routed) {
    final rows = tester.renderObject<RenderCloudyInfoRows>(
      find.byKey(const ValueKey('cloudyInfoRows')),
    );
    var top = 0.0;
    for (final height in rows.debugRowHeights) {
      tops.add(top);
      heights.add(height);
      top += height;
    }
    lines.addAll([for (final line in rows.debugHairlines) line.top]);
  } else {
    final containers = find.descendant(
      of: find.byType(CloudyInfoTable),
      matching: find.byType(Container),
    );
    for (var i = 0; i < keys.length; i++) {
      final rect = tester.getRect(containers.at(i)).shift(-table.topLeft);
      tops.add(rect.top);
      heights.add(rect.height);
      // The row's bottom border draws its one pixel inside the box.
      lines.add(rect.bottom - 1);
    }
    lines.removeLast();
  }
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
/// for. Its own minimum intrinsic width is zero, so no floor, clip or stacked
/// state applies.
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
    final rows = tester
        .widgetList<Container>(
          find.descendant(
            of: find.byType(CloudyInfoTable),
            matching: find.byType(Container),
          ),
        )
        .toList();
    expect(rows, hasLength(2));
    final first = rows.first.decoration! as BoxDecoration;
    expect((first.border! as Border).bottom.color, cloudyMocha.lineSoft);
    expect((first.border! as Border).bottom.width, 1);
    expect(rows.last.decoration, isNull);
    expect(
      rows.first.padding,
      const EdgeInsets.symmetric(horizontal: CloudySpace.s3, vertical: 8),
    );
  });

  testWidgets('the key column is 140px wide', (tester) async {
    await tester.pumpWidget(
      _app(
        const CloudyInfoTable(
          rows: [CloudyInfoRow(key: 'Branch', value: 'main')],
        ),
      ),
    );
    expect(
      tester
          .getSize(
            find.descendant(
              of: find.byType(CloudyInfoTable),
              matching: find.byType(SizedBox),
            ),
          )
          .width,
      140,
    );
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
        _scene(CloudyInfoTable(layout: layout, rows: _v2Rows())),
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
          CloudyInfoTable(layout: layout, rows: _v2Rows()),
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
    await tester.pumpWidget(
      _scene(
        CloudyInfoTable(
          layout: CloudyInfoLayout.trailing,
          rows: _v2Rows(access: text),
        ),
        width: 300,
        scale: scale,
      ),
    );
    final column =
        300 -
        2 * CloudySpace.s5 -
        _width('Computer', _keyStyle, scale: scale) -
        24;
    final greedy = _greedyLines(text, _bodyStyle, column, scale: scale);
    final lines = _lines(tester, text);
    expect(lines, ['Reads', 'sessions', 'only']);
    expect(lines, hasLength(greedy.length));
  });

  testWidgets('a balanced value keeps a plain wrap line count', (tester) async {
    const long =
        'Reads every session on the chain and switches the active account '
        'when the owner asks for it from the phone';
    for (final scale in [1.0, 1.3, 2.0]) {
      final scaler = TextScaler.linear(scale);
      await tester.pumpWidget(
        _scene(
          CloudyInfoTable(
            layout: CloudyInfoLayout.trailing,
            rows: _v2Rows(access: long),
          ),
          scale: scaler,
        ),
      );
      final column = _trailingColumn(
        319,
        ['Name', 'Access', 'Computer'],
        _host,
        scaler,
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
            CloudyInfoTable(layout: layout, rows: _v2Rows()),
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
            rows: [..._v2Rows(), long],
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
        CloudyInfoTable(layout: CloudyInfoLayout.trailing, rows: _v2Rows()),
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
        CloudyInfoTable(layout: CloudyInfoLayout.trailing, rows: _v2Rows()),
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
                  rows: _v2Rows(),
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
        CloudyInfoTable(layout: CloudyInfoLayout.trailing, rows: _v2Rows());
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

  testWidgets('a 200-wide table at 2.0x keeps the value column 42 wide', (
    tester,
  ) async {
    for (final row in const [
      CloudyInfoRow(key: 'Account email', value: 'phone'),
      CloudyInfoRow.text(key: 'Account email', text: 'Reads sessions only'),
    ]) {
      await tester.pumpWidget(
        _scene(
          CloudyInfoTable(layout: CloudyInfoLayout.trailing, rows: [row]),
          width: 200,
          scale: const TextScaler.linear(2),
        ),
      );
      expect(tester.takeException(), isNull);
      final keyWidth = tester.getRect(find.text('Account email')).width;
      expect(
        200 - 2 * CloudySpace.s5 - CloudySpace.s6 - keyWidth,
        greaterThanOrEqualTo(42 - 0.01),
        reason: 'the key column gives way to a 42 value column',
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('cloudyInfoValue0'))).width,
        greaterThan(0),
        reason: 'the value lays out',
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
      final keyWidth = tester.getSize(find.text('Computer')).width;
      expect(
        width - 2 * CloudySpace.s5 - keyWidth - CloudySpace.s6,
        closeTo(floor, 0.01),
        reason: '$reason: the value column is the chip floor',
      );
      expect(drawnLines(tester, find.text(longKey)), [
        longKey,
      ], reason: '$reason: the key is one clipped line');
      _expectChipPiecesFit(tester, value, scale, reason);
    }
    // Two chip rows of different widths pin the floor as the largest child
    // floor, never the first row's: here the short chip leads.
    const longKey = 'Notification preferences for this computer';
    await tester.pumpWidget(
      _scene(
        CloudyInfoTable(
          layout: CloudyInfoLayout.trailing,
          rows: [
            const CloudyInfoRow(key: longKey, value: 'phone'),
            CloudyInfoRow.child(
              key: 'Computer',
              child: CloudyCopyChip(value: 'a.b', onCopy: () {}),
            ),
            CloudyInfoRow.child(
              key: 'Host',
              child: CloudyCopyChip(value: value, onCopy: () {}),
            ),
          ],
        ),
        width: 280,
      ),
    );
    expect(tester.takeException(), isNull);
    final floor = cost + _widestPiece(value, TextScaler.noScaling);
    final keyRoom = 280 - 2 * CloudySpace.s5 - CloudySpace.s6 - floor;
    expect(
      tester.getSize(find.text(longKey)).width,
      closeTo(keyRoom, 0.01),
      reason: 'the widest key clips to the room the floor leaves',
    );
    expect(
      280 - 2 * CloudySpace.s5 - keyRoom - CloudySpace.s6,
      closeTo(floor, 0.01),
      reason: 'the floor is the largest chip floor, not the first row',
    );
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
    // A live width change across the threshold and back: 280 at 2.0x leaves
    // the key column its own room, so the rows stand side by side again.
    await tester.pumpWidget(_scene(table(), width: 200, scale: scale));
    await tester.pumpWidget(_scene(table(), width: 280, scale: scale));
    final keyAlone = tester.getRect(find.text('Account email'));
    final phoneAlone = tester.getRect(find.text('phone'));
    expect(
      keyAlone.width,
      closeTo(
        280 -
            2 * CloudySpace.s5 -
            CloudySpace.s6 -
            cost -
            _widestPiece(value, scale),
        0.01,
      ),
      reason: 'the key column keeps what the floor leaves',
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
    // Pins (a) and (b) do not stack: the key column gives way and clips while
    // the floor still leaves it room, and its node stays non-empty.
    for (final (width, scaler, key) in [
      (280.0, TextScaler.noScaling, longKey),
      (280.0, scale, 'Notification preferences'),
    ]) {
      final reason = '${width}px at ${scaler.scale(1)}x';
      final floor = cost + _widestPiece(value, scaler);
      await tester.pumpWidget(
        _scene(
          CloudyInfoTable(
            layout: CloudyInfoLayout.trailing,
            rows: [
              CloudyInfoRow(key: key, value: 'phone'),
              CloudyInfoRow.child(
                key: 'Computer',
                child: CloudyCopyChip(value: value, onCopy: () {}),
              ),
            ],
          ),
          width: width,
          scale: scaler,
        ),
      );
      final keyRect = tester.getRect(find.text(key));
      final phone = tester.getRect(find.text('phone'));
      expect(
        keyRect.width,
        closeTo(width - 2 * CloudySpace.s5 - CloudySpace.s6 - floor, 0.01),
        reason: '$reason: the key column',
      );
      expect(
        keyRect.top,
        lessThan(phone.bottom),
        reason: '$reason: side by side',
      );
      expect(
        phone.top,
        lessThan(keyRect.bottom),
        reason: '$reason: side by side',
      );
      expect(
        semanticsRectInView(tester, tester.getSemantics(find.text(key))).width,
        greaterThan(0),
        reason: '$reason: the key node is not empty',
      );
      expect(
        width - 2 * CloudySpace.s5 - keyRect.width - CloudySpace.s6,
        closeTo(floor, 0.01),
        reason: '$reason: the value column is the floor',
      );
    }
    handle.dispose();
  });

  testWidgets('a keyColumn chip row floors the value column at the chip', (
    tester,
  ) async {
    const value = 'box.tail1234.ts.net:8443';
    final handle = tester.ensureSemantics();
    for (final direction in TextDirection.values) {
      for (final (width, scale) in [
        (200.0, TextScaler.noScaling),
        (200.0, const TextScaler.linear(1.3)),
        (200.0, const TextScaler.linear(2)),
        (220.0, const TextScaler.linear(2)),
      ]) {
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
          closeTo(_keyColumnRoom(width, value, scale), 0.01),
          reason: '$reason: the 140 key column gives way',
        );
        expect(drawnLines(tester, find.text('Computer')), [
          'Computer',
        ], reason: '$reason: the key is one clipped line');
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
      expect(
        chip.width,
        closeTo(width - 2 * CloudySpace.s3, 0.01),
        reason: '$reason: the value keeps the whole room',
      );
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
        closeTo(_keyColumnRoom(width, value, scaler), 0.01),
        reason: '$reason: the key column is the room past the floor',
      );
      expect(key.top, lessThan(chip.bottom), reason: '$reason: side by side');
      expect(chip.top, lessThan(key.bottom), reason: '$reason: side by side');
    }

    // 1.0x: 300 keeps the 140 key column, 200 gives it way, back.
    await tester.pumpWidget(_scene(table(), width: 300));
    expect(
      tester.getRect(find.text('Computer')).width,
      closeTo(140, 0.01),
      reason: '1.0x 300: the key column keeps its 140',
    );
    await tester.pumpWidget(_scene(table(), width: 200));
    expectTwoColumn('1.0x 200', 200, TextScaler.noScaling);
    await tester.pumpWidget(_scene(table(), width: 300));
    expect(
      tester.getRect(find.text('Computer')).width,
      closeTo(140, 0.01),
      reason: '1.0x back at 300: the 140 returns',
    );
    // 2.0x: 200 is two columns with the last few points of key room; 190
    // stacks; back, then a direction flip while stacked.
    await tester.pumpWidget(_scene(table(), width: 200, scale: scale));
    expectTwoColumn('2.0x 200', 200, scale);
    expect(
      _keyColumnRoom(200, value, scale),
      greaterThan(0),
      reason: 'the stacked state waits for no room',
    );
    await tester.pumpWidget(_scene(table(), width: 190, scale: scale));
    expectStacked('2.0x 190 from a two-column 200', TextDirection.ltr, 190);
    await tester.pumpWidget(
      _scene(table(), width: 190, scale: scale, direction: TextDirection.rtl),
    );
    expectStacked('flipped to rtl while stacked', TextDirection.rtl, 190);
    await tester.pumpWidget(_scene(table(), width: 200, scale: scale));
    expectTwoColumn('2.0x back at 200', 200, scale);
    // A table of plain values keeps today's fixed 140 key column at a width
    // the chip floor would have taken room from.
    await tester.pumpWidget(
      _scene(
        const CloudyInfoTable(
          rows: [CloudyInfoRow(key: 'Account email', value: 'phone')],
        ),
        width: 200,
        scale: scale,
      ),
    );
    expect(
      tester
          .getSize(
            find.descendant(
              of: find.byType(CloudyInfoTable),
              matching: find.byType(SizedBox),
            ),
          )
          .width,
      140,
      reason: 'a keyColumn table with no child row keeps the 140 key column',
    );
    handle.dispose();
  });

  // Check 26: a piece with a break opportunity inside it (an ideograph, a
  // space) still answers its own width as its minimum intrinsic width, so the
  // value column floors at the chip's fixed cost plus its widest dot-ended
  // piece, the key column takes the room past that floor, and every piece
  // that fits the value area draws whole, in both layouts and directions and
  // under a dry pass.
  testWidgets('a chip piece with an inner break opportunity floors the value '
      'column', (tester) async {
    const ideographs = '例例例例例例例例例例例例.例例.jp:8443';
    const spaced = 'ssh cloudy@box.example.ts.net';
    const longKey = 'Notification preferences for this computer';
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
          await tester.pumpWidget(
            _scene(
              CloudyInfoTable(
                layout: CloudyInfoLayout.trailing,
                rows: [
                  const CloudyInfoRow(key: longKey, value: 'phone'),
                  CloudyInfoRow.child(
                    key: 'Computer',
                    child: CloudyCopyChip(value: value, onCopy: () {}),
                  ),
                ],
              ),
              width: 360,
              scale: scale,
              direction: direction,
            ),
          );
          expect(tester.takeException(), isNull, reason: reason);
          final keyRect = tester.getRect(find.text(longKey));
          expect(
            keyRect.width,
            closeTo(360 - 2 * CloudySpace.s5 - CloudySpace.s6 - floor, 0.01),
            reason: '$reason: the key column is the room past the floor',
          );
          expect(
            360 - 2 * CloudySpace.s5 - keyRect.width - CloudySpace.s6,
            closeTo(floor, 0.01),
            reason: '$reason: the value column is the chip floor',
          );
          expect(
            tester.getSize(find.byType(CloudyCopyChip)).width,
            closeTo(floor, 0.01),
            reason: '$reason: the chip keeps its floor',
          );
          expect(drawnLines(tester, find.text(longKey)), [
            longKey,
          ], reason: '$reason: the key is one clipped line');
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
            longKey,
            'phone',
            'Computer',
            'Copy',
          ], reason: reason);
          expectDry(360, reason);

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
          if (keyRoom > 0) {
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
              closeTo(280 - 2 * CloudySpace.s3, 0.01),
              reason: '$reason: the value keeps the whole room',
            );
          }
          _expectChipPiecesFit(tester, value, scale, reason);
          expect(key.width, greaterThan(0), reason: '$reason: the key draws');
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
      Future<double?> baselineAfterDry(double dryWidth) async {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          _scene(
            _DryBaselineProbe(dryWidth: dryWidth, child: table()),
            width: 280,
            scale: const TextScaler.linear(2),
          ),
        );
        return tester
            .renderObject<_RenderDryBaselineProbe>(
              find.byType(_DryBaselineProbe),
            )
            .baseline;
      }

      final laidOut = await baselineAfterDry(280);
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
          CloudyInfoTable(layout: CloudyInfoLayout.trailing, rows: _v2Rows()),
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
        CloudyInfoTable(layout: CloudyInfoLayout.trailing, rows: _v2Rows());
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
              ..._v2Rows(),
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
      // 200, the key column one (a 12 inset, no gap) at 190.
      final stackedWidth = trailing ? 200.0 : 190.0;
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

      for (final (width, stacked) in [(stackedWidth, true), (393.0, false)]) {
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
        (393.0, false),
        (stackedWidth, true),
        (393.0, false),
      ]) {
        await tester.pumpWidget(_scene(host(), width: width, scale: scale));
        expectEdges('live to ${width}px', TextDirection.ltr, stacked: stacked);
      }
    });
  }

  // The balanced text value holds the same width on both sides of the stack
  // threshold, so a flip at this width leaves its constraints untouched: the
  // table's own relay of the stacked state is all that moves its lines from
  // the row's end to its start.
  testWidgets('a stacked flip at an unchanged value width starts the lines', (
    tester,
  ) async {
    const text = 'Notifications prefs';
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

    for (final direction in TextDirection.values) {
      final reason = direction.name;
      final loose = await pump(220, direction);
      final looseSize = loose.size;
      final looseConstraints = loose.constraints;
      expectLines('$reason unstacked', direction, stacked: false);
      final tight = await pump(160, direction);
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
  // own minimum intrinsic width is zero, so no floor, clip or stacked state
  // applies at the widths below.
  for (final baselineFirstRow in [false, true]) {
    testWidgets(
      'a keyColumn child row lays out every row as the plain path does '
      '(${baselineFirstRow ? 'baseline' : 'top'}-aligned first row)',
      (tester) async {
        for (final width in [393.0, 300.0]) {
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
              final plain = _geometry(
                tester,
                keys: _parityKeys(baselineFirstRow: baselineFirstRow),
                values: [
                  find.byKey(const ValueKey('cloudyInfoValue0')),
                  find.byKey(const ValueKey('cloudyInfoValue1')),
                  find.byKey(const ValueKey('cloudyInfoValue2')),
                ],
                routed: false,
              );
              await tester.pumpWidget(const SizedBox());
              await tester.pumpWidget(
                _scene(
                  CloudyInfoTable(
                    rows: _parityRows(
                      baselineFirstRow: baselineFirstRow,
                      child: true,
                      standInHeight: plain.values[1].height,
                    ),
                  ),
                  width: width,
                  scale: scale,
                  direction: direction,
                ),
              );
              expect(tester.takeException(), isNull, reason: reason);
              final routed = _geometry(
                tester,
                keys: _parityKeys(baselineFirstRow: baselineFirstRow),
                values: [
                  find.byKey(const ValueKey('cloudyInfoValue0')),
                  find.byKey(const ValueKey('standIn')),
                  find.byKey(const ValueKey('cloudyInfoValue2')),
                ],
                routed: true,
              );
              expect(routed.size, plain.size, reason: reason);
              for (var i = 0; i < 3; i++) {
                expect(
                  routed.tops[i],
                  closeTo(plain.tops[i], 0.01),
                  reason: '$reason: row $i top',
                );
                expect(
                  routed.heights[i],
                  closeTo(plain.heights[i], 0.01),
                  reason: '$reason: row $i height',
                );
                expect(
                  routed.keys[i],
                  rectMoreOrLessEquals(plain.keys[i], epsilon: 0.01),
                  reason: '$reason: row $i key box',
                );
                expect(
                  routed.values[i],
                  rectMoreOrLessEquals(plain.values[i], epsilon: 0.01),
                  reason: '$reason: row $i value box',
                );
              }
              for (var i = 0; i < 2; i++) {
                expect(
                  routed.lines[i],
                  closeTo(plain.lines[i], 0.01),
                  reason: '$reason: hairline $i',
                );
              }
            }
          }
        }
      },
    );

    testWidgets(
      'a keyColumn child row answers the baseline the plain path does '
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

        for (final width in [393.0, 300.0]) {
          for (final scale in const [
            TextScaler.noScaling,
            TextScaler.linear(2),
          ]) {
            for (final direction in TextDirection.values) {
              final reason =
                  '${width}px at ${scale.scale(1)}x ${direction.name}';
              final plain = await measure(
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
              final routed = await measure(
                CloudyInfoTable(
                  rows: _parityRows(
                    baselineFirstRow: baselineFirstRow,
                    child: true,
                    standInHeight: plain.monoHeight,
                  ),
                ),
                width: width,
                scale: scale,
                direction: direction,
                monoRow: false,
              );
              expect(
                routed.offset,
                closeTo(plain.offset, 0.01),
                reason: '$reason: the table answers the plain path baseline',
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
      // The plain rows plus a chip row, which routes the table through its
      // own layout and answers a dry baseline (the stand-in above answers
      // none, which its semantics wrapper cannot pass on in a dry pass).
      for (final width in [393.0, 300.0]) {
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
