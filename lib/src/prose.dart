// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyProse: running text of headings, paragraphs, lists and quotes, with
// code blocks and tables among them.
//
// Text that arrives a few words at a time hands the whole answer in anew with
// each of them. A block that says what it said before keeps its built widget,
// so a word costs the block it joins and nothing above it: no build, no
// layout. What is kept holds data alone; colours, text sizes and direction are
// read where they are drawn, so a theme or a text size that changes reaches a
// kept block too. What stood keeps its place while more arrives, and a block
// that joins comes up where it stands.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/balanced_text.dart';
import 'package:cloudy_xui/src/code_block.dart';
import 'package:cloudy_xui/src/code_row.dart';
import 'package:cloudy_xui/src/glued_text.dart';
import 'package:cloudy_xui/src/keeper.dart'
    show CloudyRests, cloudyStackedAtRest;
import 'package:cloudy_xui/src/laid_ground.dart';
import 'package:cloudy_xui/src/marks.dart' show CloudyMarkable;
import 'package:cloudy_xui/src/pose.dart';
import 'package:cloudy_xui/src/prose_table.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/words_ground.dart';
import 'package:cloudy_xui/src/words_joined.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

// The widest line that still reads well.
const double _measure = CloudyLayout.column - 2 * CloudySpace.text;

const Key _markerKey = ValueKey('cloudyProseMarker');

/// Running text: headings, paragraphs, lists and quotes, and a
/// `CloudyCodeBlock`, a `CloudyProseTable` or a `CloudyDataTable` among them.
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
/// In a list inset by [CloudySpace.edge] its text starts [CloudySpace.text]
/// from the screen, as the text in every block does, while a code block or a
/// table takes the whole width. The column stops at the reading measure and
/// stands at the slot's start.
///
/// Text that grows costs only the block that grows. Hand the whole answer in
/// again with each word: a heading, a paragraph, a list, a quote, a code block
/// and a [CloudyProseTable] that say what they said before are neither built
/// nor laid out again. A widget of your own among them, a `CloudyDataTable`
/// included, is compared by identity, so hand the same instance in while it
/// has not changed.
///
/// Blocks stand [CloudySpace.part] apart. A heading takes
/// [CloudySpace.chapter] above it and holds what follows close, and what one
/// point of a list says stands closer together than the point and the next one,
/// so whatever belongs together also stands together. A `CloudyProse` as a list
/// item or a quote's child lays its blocks out as that item's or quote's own.
///
/// A copy, in a `CloudyChatView` or an app's own `SelectionArea`, has each
/// block, each point of a list and each row of a table on a line of its own,
/// with a tab between two cells.
class CloudyProse extends StatefulWidget {
  /// Constructs a [CloudyProse].
  const CloudyProse({
    required this.children,
    super.key,
    this.textInset = CloudySpace.inset,
  });

  /// The blocks, in reading order.
  final List<Widget> children;

  /// How far the text stands in from the column's sides. 0 where what holds
  /// the text already insets it: a `CloudyBlockRow`, a card, a sheet.
  final double textInset;

  /// A code word for a [CloudyProseParagraph]'s span, on a quiet ground of its
  /// own, left to right in any direction. It keeps to one line and breaks only
  /// when it alone is wider than one; the punctuation behind it stays with it.
  /// A screen reader and a copy get it as plain text.
  static InlineSpan code(String code) => CloudyCodeSpan(code);

  /// An address in running text: it breaks only after a dot, so a host reads
  /// piece by piece and never ends a line on half a name. A screen reader and
  /// a copy get it as plain text.
  static InlineSpan address(String address) => CloudyAddressSpan(address);

  /// [words] in running text that lead to [address]: a press on them hands it
  /// to [onOpen]. They break like any other words. A screen reader hears a
  /// link, and a copy gets the words. Hand the same function in with every
  /// build, a method of a state for one, or the paragraph is built anew each
  /// time.
  static InlineSpan link(
    String words,
    String address, {
    required ValueChanged<String> onOpen,
  }) => CloudyLinkSpan(words, address: address, onOpen: onOpen);

  @override
  State<CloudyProse> createState() => _CloudyProseState();
}

class _CloudyProseState extends State<CloudyProse> {
  late List<Widget> _blocks = widget.children;
  Widget? _built;

  @override
  void didUpdateWidget(CloudyProse oldWidget) {
    super.didUpdateWidget(oldWidget);
    final blocks = _keep(_blocks, widget.children);
    if (identical(blocks, _blocks) && oldWidget.textInset == widget.textInset) {
      return;
    }
    _blocks = blocks;
    _built = null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _built = null;
  }

  @override
  Widget build(BuildContext context) => _built ??= _build(context);

  Widget _build(BuildContext context) {
    final scope = _ProseScope.maybeOf(context);
    if (scope != null) return _Blocks(flow: scope.flow, blocks: _blocks);
    return Align(
      alignment: AlignmentDirectional.topStart,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: _measure + 2 * widget.textInset),
        child: _ProseScope(
          flow: _Flow.page,
          inset: widget.textInset,
          lists: 0,
          orderedLists: 0,
          quoted: false,
          child: CloudyMarkable(
            child: CloudyJoinedWords(
              child: _Blocks(flow: _Flow.page, blocks: _blocks),
            ),
          ),
        ),
      ),
    );
  }
}

/// [now] with each block that says what the one at its place in [was] says
/// exchanged for that one; [was] itself when all do.
List<Widget> _keep(List<Widget> was, List<Widget> now) {
  var same = was.length == now.length;
  final kept = <Widget>[];
  for (final (i, block) in now.indexed) {
    if (i < was.length && _says(was[i], block)) {
      kept.add(was[i]);
    } else {
      kept.add(block);
      same = false;
    }
  }
  return same ? was : kept;
}

bool _allSay(List<Widget> a, List<Widget> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (!_says(a[i], b[i])) return false;
  }
  return true;
}

/// Whether [a] and [b] draw the same. Only the package's own blocks are read,
/// and never a subclass of one; anything else is the same only as itself.
bool _says(Widget a, Widget b) {
  if (identical(a, b)) return true;
  if (a.runtimeType != b.runtimeType || a.key != b.key) return false;
  final type = a.runtimeType;
  if (a is CloudyProseParagraph && type == CloudyProseParagraph) {
    return a.span == (b as CloudyProseParagraph).span;
  }
  if (a is CloudyProseHeading && type == CloudyProseHeading) {
    b as CloudyProseHeading;
    return a.level == b.level && a.text == b.text;
  }
  if (a is CloudyProseList && type == CloudyProseList) {
    b as CloudyProseList;
    return a.ordered == b.ordered &&
        a.start == b.start &&
        _allSay(a.items, b.items);
  }
  if (a is CloudyProseQuote && type == CloudyProseQuote) {
    return _says(a.child, (b as CloudyProseQuote).child);
  }
  if (a is CloudyProse && type == CloudyProse) {
    b as CloudyProse;
    return a.textInset == b.textInset && _allSay(a.children, b.children);
  }
  if (a is CloudyCodeBlock && type == CloudyCodeBlock) {
    b as CloudyCodeBlock;
    return a.showsWhat(b) && a.onCopy == b.onCopy;
  }
  if (a is CloudyProseTable && type == CloudyProseTable) {
    return a.showsWhat(b as CloudyProseTable);
  }
  return false;
}

/// A heading of [level] 1 to 6, a header node of its level to a screen
/// reader. Levels 4 to 6 draw alike. Its lines are balanced, so none ends on a
/// lone word; one that arrives word by word fills line by line instead, so no
/// word of it changes its line.
class CloudyProseHeading extends StatefulWidget {
  /// Constructs a [CloudyProseHeading].
  const CloudyProseHeading({required this.level, required this.text, super.key})
    : assert(level >= 1 && level <= 6, 'CloudyProseHeading: level is 1 to 6');

  /// The heading level, 1 to 6.
  final int level;

  /// The heading text.
  final String text;

  TextStyle get _style => switch (level) {
    1 => CloudyType.title,
    2 => CloudyType.chapter,
    3 => CloudyType.name,
    _ => CloudyType.strong,
  };

  @override
  State<CloudyProseHeading> createState() => _CloudyProseHeadingState();
}

class _CloudyProseHeadingState extends State<CloudyProseHeading> {
  bool _grew = false;

  @override
  void didUpdateWidget(CloudyProseHeading oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.text == oldWidget.text) return;
    _grew = widget.text.startsWith(oldWidget.text);
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final text = _ProseText(
      TextSpan(text: widget.text),
      style: widget._style.copyWith(color: p.text),
    );
    return Semantics(
      container: true,
      header: true,
      headingLevel: widget.level,
      child: _Inset(
        child: Align(
          alignment: AlignmentDirectional.topStart,
          child: _grew ? text : CloudyBalancedText(child: text),
        ),
      ),
    );
  }
}

/// A paragraph of [span] in [CloudyType.reading], its own node to a screen
/// reader. A code word is [CloudyProse.code]; a span's own style (a bold run,
/// a link) sits on the paragraph's.
class CloudyProseParagraph extends StatelessWidget {
  /// Constructs a [CloudyProseParagraph].
  const CloudyProseParagraph(this.span, {super.key});

  /// The paragraph's text.
  final InlineSpan span;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final quoted = _ProseScope.maybeOf(context)?.quoted ?? false;
    return Semantics(
      container: true,
      child: _Inset(
        child: _ProseText(
          span,
          style: CloudyType.reading.copyWith(color: quoted ? p.text2 : p.text),
        ),
      ),
    );
  }
}

/// A list of [items], numbered when [ordered], each marker on its item's first
/// line. Numbers count from [start] and end beside the words they lead, one
/// under the other, in a column with room for two figures or for the widest of
/// them, so the words stay where they are when the tenth item arrives.
/// The markers change with the depth: a disc, a ring, then a square; `1.`,
/// `a.`, then `i.`.
///
/// An item is one block; an item of several blocks is a [CloudyProse].
class CloudyProseList extends StatefulWidget {
  /// Constructs a [CloudyProseList].
  const CloudyProseList({
    required this.items,
    super.key,
    this.ordered = false,
    this.start = 1,
  });

  /// The items, in order.
  final List<Widget> items;

  /// Whether the items are numbered; false draws bullets.
  final bool ordered;

  /// The first item's number, for a list that goes on after something else.
  final int start;

  @override
  State<CloudyProseList> createState() => _CloudyProseListState();
}

class _CloudyProseListState extends State<CloudyProseList> {
  late List<Widget> _items = widget.items;
  List<_ListRow> _rows = const [];
  final _Comings _comings = _Comings();

  @override
  void didUpdateWidget(CloudyProseList oldWidget) {
    super.didUpdateWidget(oldWidget);
    _items = _keep(_items, widget.items);
  }

  static const TextStyle _number = CloudyType.reading;

  @override
  Widget build(BuildContext context) {
    final scope = _ProseScope.maybeOf(context);
    final lists = scope?.lists ?? 0;
    final orderedLists = scope?.orderedLists ?? 0;
    final scaler = MediaQuery.textScalerOf(context);
    final scale = scaler.scale(_number.fontSize!) / _number.fontSize!;
    final labels = [
      if (widget.ordered)
        for (var i = 0; i < _items.length; i++)
          _counter(widget.start + i, orderedLists),
    ];
    final hang = math.max(
      CloudySpace.hang * scale,
      labels.isEmpty
          ? 0.0
          : _widest(context, [...labels, _roomy(orderedLists)], scaler) +
                CloudySpace.point * scale,
    );
    final rows = <_ListRow>[];
    for (final (i, item) in _items.indexed) {
      final row = _ListRow(
        item: item,
        label: widget.ordered ? labels[i] : null,
        over: i == 0 ? 0 : _Blocks._afterPoint(_items[i - 1]),
        hang: hang,
        scale: scale,
        lists: lists,
        orderedLists: orderedLists,
        quoted: scope?.quoted ?? false,
      );
      rows.add(i < _rows.length && _rows[i].draws(row) ? _rows[i] : row);
    }
    _rows = rows;
    return _Inset(
      child: Semantics(
        container: true,
        role: SemanticsRole.list,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: _comings.of(rows),
        ),
      ),
    );
  }

  // Digits are all of one width, so among the labels only the longest can be
  // the widest; letters are few enough to measure each.
  static double _widest(
    BuildContext context,
    List<String> labels,
    TextScaler scaler,
  ) {
    final longest = labels.fold(0, (n, label) => math.max(n, label.length));
    final painter = TextPainter(
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    );
    final style = _number.copyWith(
      fontFeatures: CloudyType.tnum,
      fontWeight: MediaQuery.boldTextOf(context) ? FontWeight.bold : null,
    );
    var widest = 0.0;
    final measured = <int>{};
    for (final label in labels) {
      if (label.length < longest) continue;
      if (int.tryParse(label.substring(0, label.length - 1)) != null &&
          !measured.add(label.length)) {
        continue;
      }
      painter
        ..text = TextSpan(text: label, style: style)
        ..layout();
      widest = math.max(widest, painter.width);
    }
    painter.dispose();
    return widest;
  }

  // The item's label at [orderedLists] ordered lists deep. Letters and roman
  // numerals count from one; what they cannot say is said in digits.
  static String _counter(int n, int orderedLists) => switch (orderedLists) {
    0 => '$n.',
    1 => '${_alpha(n)}.',
    _ => '${_roman(n)}.',
  };

  // The label a column has room for from the start: few lists get past it.
  static String _roomy(int orderedLists) => switch (orderedLists) {
    0 => '10.',
    1 => 'm.',
    _ => 'viii.',
  };

  // a..z, then aa, ab, and on.
  static String _alpha(int n) {
    if (n < 1) return '$n';
    final letters = <String>[];
    for (var rest = n; rest > 0; rest = (rest - 1) ~/ 26) {
      letters.add(String.fromCharCode(0x61 + (rest - 1) % 26));
    }
    return letters.reversed.join();
  }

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

/// One item of a list with its marker, built from data alone.
class _ListRow extends StatelessWidget {
  const _ListRow({
    required this.item,
    required this.label,
    required this.over,
    required this.hang,
    required this.scale,
    required this.lists,
    required this.orderedLists,
    required this.quoted,
  });

  final Widget item;

  /// Its number; null draws a bullet.
  final String? label;

  /// The room between it and the item over it.
  final double over;
  final double hang;
  final double scale;

  /// How many lists, and how many ordered ones, hold this one's list.
  final int lists;
  final int orderedLists;
  final bool quoted;

  bool draws(_ListRow other) =>
      identical(item, other.item) &&
      label == other.label &&
      over == other.over &&
      hang == other.hang &&
      scale == other.scale &&
      lists == other.lists &&
      orderedLists == other.orderedLists &&
      quoted == other.quoted;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final label = this.label;
    final em = CloudyType.reading.fontSize! * scale;
    return Padding(
      padding: EdgeInsets.only(top: over),
      child: Semantics(
        container: true,
        role: SemanticsRole.listItem,
        child: _ProseItem(
          indent: hang,
          gap: label == null ? null : CloudySpace.point * scale,
          textDirection: Directionality.of(context),
          marker: KeyedSubtree(
            key: _markerKey,
            child: label == null
                ? _Bullet(
                    shape: _BulletShape.values[math.min(lists, 2)],
                    color: p.text4,
                    em: em,
                  )
                // A selection never takes a number.
                : SelectionContainer.disabled(
                    child: _ProseText(
                      TextSpan(text: label),
                      style: CloudyType.reading.copyWith(
                        color: p.text4,
                        fontFeatures: CloudyType.tnum,
                      ),
                    ),
                  ),
          ),
          content: _FurtherIn(
            by: hang,
            child: _ProseScope(
              flow: _Flow.item,
              inset: 0,
              lists: lists + 1,
              orderedLists: orderedLists + (label == null ? 0 : 1),
              quoted: quoted,
              child: _Blocks(flow: _Flow.item, blocks: [item]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Stands what is in [child] in, [by] further than what holds it, and tells
/// the code in there so. The text round it is inset too, and the code is not.
class _FurtherIn extends StatelessWidget {
  const _FurtherIn({required this.by, required this.child});

  final double by;
  final Widget child;

  @override
  Widget build(BuildContext context) => CloudyCodeFurtherIn(
    by:
        CloudyCodeFurtherIn.of(context) +
        by +
        2 * (_ProseScope.maybeOf(context)?.inset ?? 0),
    child: child,
  );
}

/// A quote of [child]: what somebody else said, on a ground of its own as wide
/// as the column, its words under those round it. A quote of several blocks
/// takes a [CloudyProse] as its [child].
class CloudyProseQuote extends StatefulWidget {
  /// Constructs a [CloudyProseQuote].
  const CloudyProseQuote({required this.child, super.key});

  /// The quoted block.
  final Widget child;

  @override
  State<CloudyProseQuote> createState() => _CloudyProseQuoteState();
}

class _CloudyProseQuoteState extends State<CloudyProseQuote> {
  late Widget _child = widget.child;

  @override
  void didUpdateWidget(CloudyProseQuote oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_says(_child, widget.child)) _child = widget.child;
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final scope = _ProseScope.maybeOf(context);
    final ground = cloudyLaidGround(
      context,
      child: _ProseScope(
        flow: _Flow.quote,
        inset: 0,
        lists: scope?.lists ?? 0,
        orderedLists: scope?.orderedLists ?? 0,
        quoted: true,
        child: _Blocks(flow: _Flow.quote, blocks: [_child]),
      ),
    );
    final fill = ground.fills(p).rest;
    // The corner a message of somebody else has at its foot.
    const round = Radius.circular(CloudyRadii.nested);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: const BorderRadiusDirectional.only(
          topStart: round,
          topEnd: round,
          bottomEnd: round,
          bottomStart: Radius.circular(CloudyRadii.word),
        ).resolve(Directionality.of(context)),
      ),
      // With the room round the words in it: the ground then comes whole, its
      // foot with it, as its words are written.
      child: CloudyWordsGround(
        ground: fill,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: CloudySpace.inset,
            vertical: CloudySpace.beside,
          ),
          child: CloudyCodeFurtherIn(
            by: CloudyCodeFurtherIn.of(context) + 2 * CloudySpace.inset,
            child: ground,
          ),
        ),
      ),
    );
  }
}

/// Which flow a run of blocks stands in.
enum _Flow { page, item, quote }

/// The flow, depth and colour a block reads from the blocks around it.
class _ProseScope extends InheritedWidget {
  const _ProseScope({
    required this.flow,
    required this.inset,
    required this.lists,
    required this.orderedLists,
    required this.quoted,
    required super.child,
  });

  /// The flow this scope's blocks stand in.
  final _Flow flow;

  /// How far this scope's text stands in from the sides.
  final double inset;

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
      inset != oldWidget.inset ||
      lists != oldWidget.lists ||
      orderedLists != oldWidget.orderedLists ||
      quoted != oldWidget.quoted;
}

/// Stands text in from the column's sides, where the blocks beside it take
/// the whole width.
class _Inset extends StatelessWidget {
  const _Inset({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(
      horizontal: _ProseScope.maybeOf(context)?.inset ?? 0,
    ),
    child: child,
  );
}

/// [blocks] one under another at the full width, each a gap below the one
/// above it. One that joins them later comes up where it stands.
class _Blocks extends StatefulWidget {
  const _Blocks({required this.flow, required this.blocks});

  final _Flow flow;
  final List<Widget> blocks;

  // One rule: the room says how much two blocks belong together. Text carries
  // some of its room inside its lines; a block with a ground has none, so it
  // takes a little more where they stand close.
  double _gap(Widget? above, Widget below) {
    if (above == null) {
      // A point that is nothing but a list starts under the words before it.
      return flow == _Flow.item && below is CloudyProseList
          ? CloudySpace.point
          : 0;
    }
    final grounds = !_isText(above) || !_isText(below);
    final close = grounds ? CloudySpace.beside : CloudySpace.point;
    if (above is CloudyProseHeading) return close;
    if (below is CloudyProseHeading) return CloudySpace.chapter;
    return flow == _Flow.item ? close : CloudySpace.part;
  }

  static bool _isText(Widget block) =>
      block is CloudyProseParagraph ||
      block is CloudyProseHeading ||
      block is CloudyProseList ||
      block is CloudyProse;

  /// What stands between the point [above] and the one under it: more than
  /// inside a point that says more than one thing.
  static double _afterPoint(Widget above) =>
      above is CloudyProse &&
          above.children.skip(1).any((block) => block is! CloudyProseList)
      ? CloudySpace.part
      : CloudySpace.point;

  @override
  State<_Blocks> createState() => _BlocksState();
}

/// Parts one under another, of which some join later: each of those comes up
/// where it stands.
class _Comings {
  // How many were there from the start.
  int? _first;

  // The parts that joined and what draws them: one that says what it said
  // keeps its widget.
  Map<int, (Widget, Widget)> _came = {};

  List<Widget> of(List<Widget> parts) {
    final first = _first = math.min(_first ?? parts.length, parts.length);
    _came = {
      for (var i = first; i < parts.length; i++)
        i: (parts[i], _coming(i, parts[i])),
    };
    return [for (final (i, part) in parts.indexed) _came[i]?.$2 ?? part];
  }

  Widget _coming(int i, Widget part) {
    if (_came[i] case (final was, final built) when identical(was, part)) {
      return built;
    }
    return cloudyComing(
      key: part.key == null ? null : ValueKey<Key>(part.key!),
      child: part,
    );
  }
}

class _BlocksState extends State<_Blocks> {
  final _Comings _comings = _Comings();

  @override
  Widget build(BuildContext context) {
    final blocks = widget.blocks;
    final drawn = _comings.of(blocks);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, block) in blocks.indexed) ...[
          if (widget._gap(i == 0 ? null : blocks[i - 1], block) case final gap
              when gap > 0)
            SizedBox(height: gap),
          drawn[i],
        ],
      ],
    );
  }
}

/// Prose text in [style] alone: no ambient text setting reaches it (an app's
/// tracking, decoration, line count, wrap, alignment or text height), the
/// lines start at the start edge and wrap whole.
class _ProseText extends StatelessWidget {
  const _ProseText(this.span, {required this.style});

  final InlineSpan span;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => DefaultTextStyle(
    style: const TextStyle(inherit: false),
    overflow: TextOverflow.visible,
    textHeightBehavior: const TextHeightBehavior(),
    child: cloudyHoldsGlue(span)
        ? CloudyGluedText(span, style: style)
        : Text.rich(span, style: style, textAlign: TextAlign.start),
  );
}

/// An unordered marker's shape.
enum _BulletShape { disc, ring, square }

/// A bullet of [shape] in [color], its box its ink, sized and raised for a
/// font size of [em]; it answers the baseline its ink sits on, so the item
/// seats it as it seats a number.
class _Bullet extends LeafRenderObjectWidget {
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
  _RenderBullet(this._shape, this._color, this._em);

  // The bullet's side, and how far its centre stands over the line, in em: on
  // the middle of Onest's small letters.
  static const double _sideEm = 0.28;
  static const double _riseEm = 0.3;

  /// The side of a bullet at a font size of [em].
  static double sideOf(double em) => _sideEm * em;

  _BulletShape _shape;
  _BulletShape get shape => _shape;
  set shape(_BulletShape value) {
    if (value == _shape) return;
    _shape = value;
    markNeedsPaint();
  }

  Color _color;
  Color get color => _color;
  set color(Color value) {
    if (value == _color) return;
    _color = value;
    markNeedsPaint();
  }

  double _em;
  double get em => _em;
  set em(double value) {
    if (value == _em) return;
    _em = value;
    markNeedsLayout();
  }

  double get _side => sideOf(_em);

  // The ink's top to the baseline it sits on.
  double get _baseline => _riseEm * _em + _side / 2;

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

/// A list item: its marker in the [indent], where the text round the list
/// begins or a [gap] before the content, on the content's first baseline; the
/// content laid out at the width past the indent.
class _ProseItem extends MultiChildRenderObjectWidget {
  _ProseItem({
    required this.indent,
    required this.gap,
    required this.textDirection,
    required Widget marker,
    required Widget content,
  }) : super(children: [marker, content]);

  final double indent;

  /// The room between the marker and the content; null stands the marker at
  /// the indent's start.
  final double? gap;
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
/// lays out at its own size; the item grows to hold it above and below.
/// Answers the intrinsic sizes, dry layout and baselines an ancestor asks for
/// from the same placement it lays out.
class _RenderProseItem extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _ItemParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _ItemParentData>
    implements CloudyRests {
  _RenderProseItem(this._indent, this._gap, this._textDirection);

  @override
  double restsAt(double Function(RenderBox child) of) =>
      cloudyStackedAtRest(this, of);

  double? _gap;

  /// The room between the marker's end and the content; null stands the marker
  /// at the indent's start.
  double? get gap => _gap;
  set gap(double? value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  double _indent;

  /// The list's indent the content sits past.
  double get indent => _indent;
  set indent(double value) {
    if (value == _indent) return;
    _indent = value;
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
    // How far the marker reaches out from the content, its own width included.
    final reach = switch (_gap) {
      null => _indent,
      final gap => gap + marker.width,
    };
    final markerLeft = ltr
        ? contentLeft - reach
        : contentLeft + content.width + reach - marker.width;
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
