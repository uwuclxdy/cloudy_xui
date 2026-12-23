// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyProse: a document's blocks (components.css "---- Prose ----"),
// set on the phone page's scale: h2-h4 each one step under the web's, h1 at 24
// (off the ladder) on a 14px body, the body at --t-3 / 1.65 in text2, and the
// space above a heading tightened one step with it (40 / 32 / 24 / 20).
//
// One gap stands between two blocks, chosen by the block below (`.prose >
// * + *`, the heading rules and `:is(h2..h6) + *`), the first block taking
// none; a quote and a list item hold a flow of their own with the same gaps,
// and a nested list in an item takes the item gap. A list's markers hang in
// its 20px indent on the item's first baseline (`li::marker`, outside), the
// web's marker ladder by depth. Inline code is the web's `code` pill laid out
// left to right whatever the paragraph's direction, a part of the paragraph's
// one screen-reader label. h1-h4 balance their lines (tokens.css
// `text-wrap: balance`); h5 and h6 fold onto h4's look and wrap plainly, as the
// web's rule names only h1-h4. No prose text takes an ambient text setting:
// every size, weight, tracking, line height, wrap and alignment is the
// family's.
import 'dart:math' as math;

import 'package:cloudy_xui/src/balanced_text.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

// tokens.css `--page-narrow`, the prose measure.
const double _pageNarrow = 528;

// The prose h1: the web's h1 rule (600, 1.1, -0.03em) at 24px on the phone
// page's 14px body, a size off the type ladder (the web's h1 is 46).
const double _h1Size = 24;

// components.css `.prose` line height.
const double _bodyHeight = 1.65;

// tokens.css h4 line height, which `.prose :is(h5, h6)` repeats.
const double _h4Height = 1.3;

// The space between a bullet's ink and its item's text at text scale 1.0.
const double _bulletGap = 6.25;

// Onest's U+2022 ink box, in em: 0.222 wide, its centre 0.3655 above the
// baseline (the glyph's outline bounds, 59..281 x 256..475 of 1000 units).
const double _bulletEm = 0.222;
const double _bulletRiseEm = 0.3655;

const Key _markerKey = ValueKey('cloudyProseMarker');
const Key _codeKey = ValueKey('cloudyProseCode');

/// A document laid out as the web's `.prose`: headings, paragraphs, lists,
/// quotes, and a `CloudyCodeBlock` or `CloudyDataTable` seated as a block.
///
/// The column stops at 528 (the web's `--page-narrow`) and sits at the
/// slot's start edge, so a wider slot leaves its end side empty.
///
/// ```dart
/// CloudyProse(children: [
///   const CloudyProseHeading(level: 1, text: 'Why the poller spins'),
///   CloudyProseParagraph(TextSpan(children: [
///     const TextSpan(text: 'The loop reads '),
///     CloudyProse.code(r'$?'),
///     const TextSpan(text: ' after the body.'),
///   ])),
///   CloudyProseList(ordered: true, items: [
///     CloudyProseParagraph(const TextSpan(text: 'capture the status')),
///   ]),
///   CloudyCodeBlock(code: script, fileName: 'watch.sh'),
/// ])
/// ```
///
/// Each block takes one gap above it, chosen by its own class: 40, 32, 24 or
/// 20 above a heading of level 1 to 4, 12 below any heading, 16 between other
/// blocks, none above the first. A block wrapped in another widget counts as
/// a plain block. A `CloudyProse` as a list item or a quote's child lays its
/// blocks out as that item's or quote's own flow.
class CloudyProse extends StatelessWidget {
  /// Constructs a [CloudyProse].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyProse({required this.children, super.key});

  /// The blocks, in reading order.
  final List<Widget> children;

  /// Inline code for a [CloudyProseParagraph]'s span: the web's `code` pill,
  /// mono 12 in text3 on the well, laid out left to right in any direction
  /// and never broken; one wider than the line runs past the paragraph's end.
  /// A screen reader reads it in place inside the paragraph's label.
  static InlineSpan code(String code) => WidgetSpan(
    alignment: PlaceholderAlignment.baseline,
    baseline: TextBaseline.alphabetic,
    child: _InlineCode(code),
  );

  @override
  Widget build(BuildContext context) {
    final scope = _ProseScope.maybeOf(context);
    if (scope != null) return _Blocks(flow: scope.flow, blocks: children);
    return Align(
      alignment: AlignmentDirectional.topStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _pageNarrow),
        child: _ProseScope(
          flow: _Flow.page,
          lists: 0,
          orderedLists: 0,
          quoted: false,
          child: _Blocks(flow: _Flow.page, blocks: children),
        ),
      ),
    );
  }
}

/// A heading of [level] 1 to 4 (5 and 6 draw as 4, the web's fold), a header
/// node of its level to a screen reader, its lines balanced at levels 1 to 4
/// (`h1, h2, h3, h4 { text-wrap: balance }`) and wrapped plainly at 5 and 6.
class CloudyProseHeading extends StatelessWidget {
  /// Constructs a [CloudyProseHeading].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyProseHeading({required this.level, required this.text, super.key})
    : assert(level >= 1 && level <= 6, 'CloudyProseHeading: level is 1 to 6');

  /// The heading level, 1 to 6.
  final int level;

  /// The heading text.
  final String text;

  // The drawn step: h5 and h6 fold onto h4 (`.prose :is(h5, h6)`).
  int get _step => math.min(level, 4);

  // The web's heading rule one step down the ladder: tokens.css h1 (x3l) at
  // 24, h2 (xl) at lg's 20, h3 (lg) at md's 16, h4 (500, 1.3) at base's 14.
  TextStyle _style() => switch (_step) {
    1 => _stepped(CloudyType.x3l, _h1Size),
    2 => _stepped(CloudyType.xl, CloudyType.lg.fontSize!),
    3 => _stepped(CloudyType.lg, CloudyType.md.fontSize!),
    _ => CloudyType.base.copyWith(
      fontWeight: CloudyType.w500,
      height: _h4Height,
    ),
  };

  // [style]'s weight, line height and em tracking at [size].
  static TextStyle _stepped(TextStyle style, double size) => style.copyWith(
    fontSize: size,
    letterSpacing: style.letterSpacing! / style.fontSize! * size,
  );

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final style = CloudyType.scaled(
      _style(),
      MediaQuery.textScalerOf(context),
    ).copyWith(color: p.text);
    final paragraph = _ProseText(TextSpan(text: text), style: style);
    return Semantics(
      container: true,
      header: true,
      headingLevel: level,
      child: Align(
        alignment: AlignmentDirectional.topStart,
        // tokens.css balances `h1, h2, h3, h4` only; h5 and h6 fold onto h4's
        // look and take the web's plain wrap.
        child: level <= 4 ? CloudyBalancedText(child: paragraph) : paragraph,
      ),
    );
  }
}

/// A paragraph of [span] in the prose body face (14 / 1.65, text2; text3 in
/// a quote), its own node to a screen reader. Inline code is
/// [CloudyProse.code]; a span's own style (a bold run) sits on the body face.
class CloudyProseParagraph extends StatelessWidget {
  /// Constructs a [CloudyProseParagraph].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyProseParagraph(this.span, {super.key});

  /// The paragraph's text.
  final InlineSpan span;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final quoted = _ProseScope.maybeOf(context)?.quoted ?? false;
    return Semantics(
      container: true,
      child: _ProseText(
        span,
        style: _body.copyWith(color: quoted ? p.text3 : p.text2),
      ),
    );
  }
}

/// A list of [items], numbered when [ordered], each item's marker hanging in
/// the list's 20px indent on the item's first baseline, in text4. Items stand
/// 8 apart. The markers follow the web's ladder: unordered disc, ring, then
/// square by how many lists hold this one; ordered `1.`, `a.`, then `i.` by
/// how many ordered lists hold it.
///
/// An item is one block; an item of several blocks is a [CloudyProse].
class CloudyProseList extends StatelessWidget {
  /// Constructs a [CloudyProseList].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyProseList({required this.items, super.key, this.ordered = false});

  /// The items, in order.
  final List<Widget> items;

  /// Whether the items are numbered; false draws bullets.
  final bool ordered;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final scope = _ProseScope.maybeOf(context);
    final lists = scope?.lists ?? 0;
    final orderedLists = scope?.orderedLists ?? 0;
    final scaler = MediaQuery.textScalerOf(context);
    final markerStyle = _body.copyWith(
      color: p.text4,
      fontFeatures: CloudyType.tnum,
    );
    final size = _body.fontSize!;
    final scale = scaler.scale(size) / size;
    return Semantics(
      container: true,
      role: SemanticsRole.list,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, item) in items.indexed) ...[
            if (i > 0) const SizedBox(height: CloudySpace.s2),
            Semantics(
              container: true,
              role: SemanticsRole.listItem,
              child: _ProseItem(
                indent: CloudySpace.s5,
                gap: ordered ? 0 : _bulletGap * scale,
                textDirection: Directionality.of(context),
                marker: KeyedSubtree(
                  key: _markerKey,
                  child: ordered
                      ? _textMarker(_counter(i + 1, orderedLists), markerStyle)
                      : _Bullet(
                          shape: _BulletShape.values[math.min(lists, 2)],
                          color: p.text4,
                          em: scaler.scale(size),
                        ),
                ),
                content: _ProseScope(
                  flow: _Flow.item,
                  lists: lists + 1,
                  orderedLists: orderedLists + (ordered ? 1 : 0),
                  quoted: scope?.quoted ?? false,
                  child: _Blocks(flow: _Flow.item, blocks: [item]),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // Chrome's marker string, `"1. "`: the trailing space is the marker's own
  // gap to the text. A screen reader hears the label alone; a selection never
  // takes it.
  static Widget _textMarker(String label, TextStyle style) =>
      SelectionContainer.disabled(
        child: _ProseText(
          TextSpan(text: '$label '),
          style: style,
          semanticsLabel: label,
        ),
      );

  // The item's marker label at [orderedLists] ordered lists deep: decimal,
  // then `.prose ol ol`'s lower-alpha, then `ol ol ol`'s lower-roman.
  static String _counter(int n, int orderedLists) => switch (orderedLists) {
    0 => '$n.',
    1 => '${_alpha(n)}.',
    _ => '${_roman(n)}.',
  };

  // CSS `lower-alpha`: a..z, then aa, ab, and on.
  static String _alpha(int n) {
    final letters = <String>[];
    for (var rest = n; rest > 0; rest = (rest - 1) ~/ 26) {
      letters.add(String.fromCharCode(0x61 + (rest - 1) % 26));
    }
    return letters.reversed.join();
  }

  // CSS `lower-roman`, defined for 1 to 3999; outside it CSS falls back to
  // decimal.
  static String _roman(int n) {
    if (n < 1 || n > 3999) return '$n';
    const steps = [
      (1000, 'm'),
      (900, 'cm'),
      (500, 'd'),
      (400, 'cd'),
      (100, 'c'),
      (90, 'xc'),
      (50, 'l'),
      (40, 'xl'),
      (10, 'x'),
      (9, 'ix'),
      (5, 'v'),
      (4, 'iv'),
      (1, 'i'),
    ];
    final out = StringBuffer();
    var rest = n;
    for (final (value, numeral) in steps) {
      while (rest >= value) {
        out.write(numeral);
        rest -= value;
      }
    }
    return out.toString();
  }
}

/// A quote of [child] (the web's `.prose blockquote`): a 2px text4 bar on its
/// start edge, its content inset 20 past the bar, its paragraphs in text3.
/// A quote of several blocks takes a [CloudyProse] as its [child].
class CloudyProseQuote extends StatelessWidget {
  /// Constructs a [CloudyProseQuote].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyProseQuote({required this.child, super.key});

  /// The quoted block.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final scope = _ProseScope.maybeOf(context);
    return Container(
      decoration: BoxDecoration(
        border: BorderDirectional(start: BorderSide(color: p.text4, width: 2)),
      ),
      padding: const EdgeInsetsDirectional.only(start: CloudySpace.s5),
      child: _ProseScope(
        flow: _Flow.quote,
        lists: scope?.lists ?? 0,
        orderedLists: scope?.orderedLists ?? 0,
        quoted: true,
        child: _Blocks(flow: _Flow.quote, blocks: [child]),
      ),
    );
  }
}

// The prose body face: components.css `.prose` at --t-3.
final TextStyle _body = CloudyType.base.copyWith(height: _bodyHeight);

/// Which flow a run of blocks stands in.
enum _Flow { page, item, quote }

/// The flow, depth and colour a block reads from the blocks around it.
class _ProseScope extends InheritedWidget {
  /// Constructs the scope.
  // ignore: unnecessary_type_name_in_constructor
  const _ProseScope({
    required this.flow,
    required this.lists,
    required this.orderedLists,
    required this.quoted,
    required super.child,
  });

  /// The flow this scope's blocks stand in.
  final _Flow flow;

  /// How many lists hold this scope.
  final int lists;

  /// How many ordered lists hold this scope.
  final int orderedLists;

  /// Whether a quote holds this scope.
  final bool quoted;

  static _ProseScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ProseScope>();

  @override
  bool updateShouldNotify(_ProseScope oldWidget) =>
      flow != oldWidget.flow ||
      lists != oldWidget.lists ||
      orderedLists != oldWidget.orderedLists ||
      quoted != oldWidget.quoted;
}

/// [blocks] one under another at the full width, each a gap below the one
/// above it.
class _Blocks extends StatelessWidget {
  /// Constructs the flow.
  // ignore: unnecessary_type_name_in_constructor
  const _Blocks({required this.flow, required this.blocks});

  final _Flow flow;
  final List<Widget> blocks;

  // The space above [below]: a list first in or inside an item takes the
  // item gap (`.prose li > :is(ul, ol)`), the first block none, a block under
  // a heading the short gap (`:is(h2..h6) + *`, every level here), a heading
  // its level's gap, any other block the flow gap.
  double _gap(Widget? above, Widget below) {
    if (flow == _Flow.item && below is CloudyProseList) return CloudySpace.s2;
    if (above == null) return 0;
    if (above is CloudyProseHeading) return CloudySpace.s3;
    if (below is CloudyProseHeading) {
      return switch (below._step) {
        1 => CloudySpace.s10,
        2 => CloudySpace.s8,
        3 => CloudySpace.s6,
        _ => CloudySpace.s5,
      };
    }
    return CloudySpace.s4;
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, block) in blocks.indexed) ...[
        if (_gap(i == 0 ? null : blocks[i - 1], block) case final gap
            when gap > 0)
          SizedBox(height: gap),
        block,
      ],
    ],
  );
}

/// Prose text in [style] alone: no ambient text setting reaches it (an app's
/// tracking, decoration, line count, wrap, alignment or text height), the
/// lines start at the start edge and wrap whole.
class _ProseText extends StatelessWidget {
  /// Constructs the text.
  // ignore: unnecessary_type_name_in_constructor
  const _ProseText(
    this.span, {
    required this.style,
    this.textDirection,
    this.textScaler,
    this.softWrap = true,
    this.semanticsLabel,
  });

  final InlineSpan span;
  final TextStyle style;
  final TextDirection? textDirection;
  final TextScaler? textScaler;
  final bool softWrap;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) => DefaultTextStyle(
    style: const TextStyle(inherit: false),
    overflow: TextOverflow.visible,
    textHeightBehavior: const TextHeightBehavior(),
    child: Text.rich(
      span,
      style: style,
      textAlign: TextAlign.start,
      textDirection: textDirection,
      textScaler: textScaler,
      softWrap: softWrap,
      semanticsLabel: semanticsLabel,
    ),
  );
}

/// The inline code pill. Its text lays out left to right at the code's own
/// size: the paragraph scales a placeholder's child itself, so the text
/// reads no text scale of its own. A screen reader hears the code as a part
/// of the paragraph's label, in the paragraph's direction.
class _InlineCode extends StatelessWidget {
  /// Constructs the inline code.
  // ignore: unnecessary_type_name_in_constructor
  const _InlineCode(this.code);

  final String code;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final direction = Directionality.of(context);
    return Semantics(
      label: code,
      textDirection: direction,
      child: ExcludeSemantics(
        child: _CodePill(
          key: _codeKey,
          fill: p.well,
          line: p.lineSoft,
          textDirection: direction,
          child: _ProseText(
            TextSpan(text: code),
            style: CloudyType.code.copyWith(color: p.text3),
            textDirection: TextDirection.ltr,
            textScaler: TextScaler.noScaling,
            softWrap: false,
          ),
        ),
      ),
    );
  }
}

/// The web's `code` box around a text: a 1px [line] border and 6px of
/// padding take inline room, while the border and 2px padding above and
/// below paint outside the box without growing the line, as an inline box's
/// block padding does.
class _CodePill extends SingleChildRenderObjectWidget {
  /// Constructs the pill.
  // ignore: unnecessary_type_name_in_constructor
  const _CodePill({
    required this.fill,
    required this.line,
    required this.textDirection,
    required super.child,
    super.key,
  });

  final Color fill;
  final Color line;
  final TextDirection textDirection;

  @override
  _RenderCodePill createRenderObject(BuildContext context) =>
      _RenderCodePill(fill, line, textDirection);

  @override
  void updateRenderObject(BuildContext context, _RenderCodePill renderObject) {
    renderObject
      ..fill = fill
      ..line = line
      ..textDirection = textDirection;
  }
}

/// Lays its text out on one line at its own width; a pill wider than the
/// room it is given keeps that width and runs past its box on the end side
/// of [textDirection], every character drawn.
class _RenderCodePill extends RenderBox
    with RenderObjectWithChildMixin<RenderBox> {
  /// Constructs the pill.
  // ignore: unnecessary_type_name_in_constructor
  _RenderCodePill(this._fill, this._line, this._textDirection);

  // `code`'s 1px border and 6px inline padding.
  static const double _inline = 7;

  // `code`'s 1px border and 2px block padding.
  static const double _block = 3;

  Color _fill;

  /// The pill's fill.
  Color get fill => _fill;
  set fill(Color value) {
    if (value == _fill) return;
    _fill = value;
    markNeedsPaint();
  }

  Color _line;

  /// The pill's border colour.
  Color get line => _line;
  set line(Color value) {
    if (value == _line) return;
    _line = value;
    markNeedsPaint();
  }

  TextDirection _textDirection;

  /// The paragraph's direction: the pill overhangs on its end side.
  TextDirection get textDirection => _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  // The pill at its own width.
  Size _natural(Size text) => Size(text.width + 2 * _inline, text.height);

  // The text's x in a box of [width] holding a pill of [natural]: past the
  // inline edge on the start side, the overhang on the end side.
  double _textDx(double width, Size natural) =>
      _textDirection == TextDirection.ltr
      ? _inline
      : width - natural.width + _inline;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! BoxParentData) child.parentData = BoxParentData();
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(const BoxConstraints(), parentUsesSize: true);
    final natural = _natural(child.size);
    size = constraints.constrain(natural);
    (child.parentData! as BoxParentData).offset = Offset(
      _textDx(size.width, natural),
      0,
    );
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final child = this.child;
    if (child == null) return constraints.smallest;
    return constraints.constrain(
      _natural(child.getDryLayout(const BoxConstraints())),
    );
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      child?.getDistanceToActualBaseline(baseline);

  @override
  double? computeDryBaseline(
    covariant BoxConstraints constraints,
    TextBaseline baseline,
  ) => child?.getDryBaseline(const BoxConstraints(), baseline);

  double _width() =>
      (child?.getMaxIntrinsicWidth(double.infinity) ?? 0) + 2 * _inline;

  double _height() => child?.getDryLayout(const BoxConstraints()).height ?? 0;

  @override
  double computeMinIntrinsicWidth(double height) => _width();

  @override
  double computeMaxIntrinsicWidth(double height) => _width();

  @override
  double computeMinIntrinsicHeight(double width) => _height();

  @override
  double computeMaxIntrinsicHeight(double width) => _height();

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    final textOffset = (child.parentData! as BoxParentData).offset;
    final natural = _natural(child.size);
    final pill = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        offset.dx + textOffset.dx - _inline,
        offset.dy - _block,
        natural.width,
        natural.height + 2 * _block,
      ),
      const Radius.circular(CloudyRadii.r1),
    );
    context.canvas
      ..drawRRect(pill, Paint()..color = _fill)
      ..drawDRRect(pill, pill.deflate(1), Paint()..color = _line);
    context.paintChild(child, offset + textOffset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final child = this.child;
    if (child == null) return false;
    return result.addWithPaintOffset(
      offset: (child.parentData! as BoxParentData).offset,
      position: position,
      hitTest: (result, transformed) =>
          child.hitTest(result, position: transformed),
    );
  }
}

/// An unordered marker's shape: Chrome's disc, circle and square.
enum _BulletShape { disc, ring, square }

/// A bullet of [shape] in [color], its box its ink, sized and raised as
/// Onest's bullet at a font size of [em]; it answers the baseline its ink
/// sits on, so the item seats it as it seats a text marker.
class _Bullet extends LeafRenderObjectWidget {
  /// Constructs the bullet.
  // ignore: unnecessary_type_name_in_constructor
  const _Bullet({required this.shape, required this.color, required this.em});

  final _BulletShape shape;
  final Color color;
  final double em;

  @override
  _RenderBullet createRenderObject(BuildContext context) =>
      _RenderBullet(shape, color, em);

  @override
  void updateRenderObject(BuildContext context, _RenderBullet renderObject) {
    renderObject
      ..shape = shape
      ..color = color
      ..em = em;
  }
}

class _RenderBullet extends RenderBox {
  /// Constructs the bullet.
  // ignore: unnecessary_type_name_in_constructor
  _RenderBullet(this._shape, this._color, this._em);

  _BulletShape _shape;

  /// The bullet's shape.
  _BulletShape get shape => _shape;
  set shape(_BulletShape value) {
    if (value == _shape) return;
    _shape = value;
    markNeedsPaint();
  }

  Color _color;

  /// The bullet's colour.
  Color get color => _color;
  set color(Color value) {
    if (value == _color) return;
    _color = value;
    markNeedsPaint();
  }

  double _em;

  /// The font size the bullet is sized at.
  double get em => _em;
  set em(double value) {
    if (value == _em) return;
    _em = value;
    markNeedsLayout();
  }

  double get _side => _bulletEm * _em;

  // The ink's top to the baseline it sits on.
  double get _baseline => _bulletRiseEm * _em + _side / 2;

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      constraints.constrain(Size.square(_side));

  @override
  double computeMinIntrinsicWidth(double height) => _side;

  @override
  double computeMaxIntrinsicWidth(double height) => _side;

  @override
  double computeMinIntrinsicHeight(double width) => _side;

  @override
  double computeMaxIntrinsicHeight(double width) => _side;

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) => _baseline;

  @override
  double? computeDryBaseline(
    covariant BoxConstraints constraints,
    TextBaseline baseline,
  ) => _baseline;

  @override
  void paint(PaintingContext context, Offset offset) {
    final rect = offset & size;
    final paint = Paint()..color = _color;
    switch (_shape) {
      case _BulletShape.disc:
        context.canvas.drawCircle(rect.center, _side / 2, paint);
      case _BulletShape.ring:
        // The stroke sits inside the ink box.
        final stroke = _side / 4;
        context.canvas.drawCircle(
          rect.center,
          (_side - stroke) / 2,
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = stroke,
        );
      case _BulletShape.square:
        context.canvas.drawRect(rect, paint);
    }
  }
}

/// A list item: its marker hanging in the [indent] on the start side, [gap]
/// short of the content, on the content's first baseline; the content laid
/// out at the width past the indent.
class _ProseItem extends MultiChildRenderObjectWidget {
  /// Constructs the item.
  // ignore: unnecessary_type_name_in_constructor
  _ProseItem({
    required this.indent,
    required this.gap,
    required this.textDirection,
    required Widget marker,
    required Widget content,
  }) : super(children: [marker, content]);

  final double indent;
  final double gap;
  final TextDirection textDirection;

  @override
  _RenderProseItem createRenderObject(BuildContext context) =>
      _RenderProseItem(indent, gap, textDirection);

  @override
  void updateRenderObject(BuildContext context, _RenderProseItem renderObject) {
    renderObject
      ..indent = indent
      ..gap = gap
      ..textDirection = textDirection;
  }
}

class _ItemParentData extends ContainerBoxParentData<RenderBox>;

/// Where an item's children sit and how big it is.
typedef _ItemPlacement = ({Size size, Offset marker, Offset content});

/// Lays out an item's two children, the marker then the content. The marker
/// lays out at its own size and may run past the item's start edge (a wide
/// number), as the web's outside marker does; the item grows to hold it
/// above and below. Answers the intrinsic sizes, dry layout and baselines an
/// ancestor asks for from the same placement it lays out.
class _RenderProseItem extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _ItemParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _ItemParentData> {
  /// Constructs the item.
  // ignore: unnecessary_type_name_in_constructor
  _RenderProseItem(this._indent, this._gap, this._textDirection);

  double _indent;

  /// The list's indent the content sits past.
  double get indent => _indent;
  set indent(double value) {
    if (value == _indent) return;
    _indent = value;
    markNeedsLayout();
  }

  double _gap;

  /// The space between the marker's box and the content.
  double get gap => _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  TextDirection _textDirection;

  /// The list's direction: the indent and the marker on its start side.
  TextDirection get textDirection => _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  RenderBox get _marker => firstChild!;
  RenderBox get _content => lastChild!;

  static const BoxConstraints _markerConstraints = BoxConstraints();

  BoxConstraints _contentConstraints(BoxConstraints constraints) =>
      BoxConstraints(
        minWidth: math.max(0, constraints.minWidth - _indent),
        maxWidth: math.max(0, constraints.maxWidth - _indent),
      );

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ItemParentData) {
      child.parentData = _ItemParentData();
    }
  }

  // The marker's baseline on the content's first one; a content with no
  // baseline takes the marker's own at its top. A marker reaching above the
  // content's top lowers the content to hold it.
  _ItemPlacement _place(
    BoxConstraints constraints,
    Size marker,
    double? markerBaseline,
    Size content,
    double? contentBaseline,
  ) {
    final markerLine = markerBaseline ?? marker.height;
    final contentLine = contentBaseline ?? markerLine;
    final contentTop = math.max(0, markerLine - contentLine).toDouble();
    final markerTop = contentTop + contentLine - markerLine;
    final size = constraints.constrain(
      Size(
        _indent + content.width,
        math.max(contentTop + content.height, markerTop + marker.height),
      ),
    );
    final ltr = _textDirection == TextDirection.ltr;
    final contentLeft = ltr ? _indent : size.width - _indent - content.width;
    final markerLeft = ltr
        ? contentLeft - _gap - marker.width
        : contentLeft + content.width + _gap;
    return (
      size: size,
      marker: Offset(markerLeft, markerTop),
      content: Offset(contentLeft, contentTop),
    );
  }

  _ItemPlacement _dry(BoxConstraints constraints) {
    final content = _contentConstraints(constraints);
    return _place(
      constraints,
      _marker.getDryLayout(_markerConstraints),
      _marker.getDryBaseline(_markerConstraints, TextBaseline.alphabetic),
      _content.getDryLayout(content),
      _content.getDryBaseline(content, TextBaseline.alphabetic),
    );
  }

  @override
  void performLayout() {
    _marker.layout(_markerConstraints, parentUsesSize: true);
    _content.layout(_contentConstraints(constraints), parentUsesSize: true);
    final placed = _place(
      constraints,
      _marker.size,
      _marker.getDistanceToBaseline(TextBaseline.alphabetic, onlyReal: true),
      _content.size,
      _content.getDistanceToBaseline(TextBaseline.alphabetic, onlyReal: true),
    );
    (_marker.parentData! as _ItemParentData).offset = placed.marker;
    (_content.parentData! as _ItemParentData).offset = placed.content;
    size = placed.size;
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _dry(constraints).size;

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final content = _content.getDistanceToActualBaseline(baseline);
    if (content != null) {
      return content + (_content.parentData! as _ItemParentData).offset.dy;
    }
    final marker = _marker.getDistanceToActualBaseline(baseline);
    return marker == null
        ? null
        : marker + (_marker.parentData! as _ItemParentData).offset.dy;
  }

  @override
  double? computeDryBaseline(
    covariant BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final placed = _dry(constraints);
    final content = _content.getDryBaseline(
      _contentConstraints(constraints),
      baseline,
    );
    if (content != null) return content + placed.content.dy;
    final marker = _marker.getDryBaseline(_markerConstraints, baseline);
    return marker == null ? null : marker + placed.marker.dy;
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _indent + _content.getMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _indent + _content.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) => _dry(
    width.isFinite
        ? BoxConstraints.tightFor(width: width)
        : const BoxConstraints(),
  ).size.height;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
