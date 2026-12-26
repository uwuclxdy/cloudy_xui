// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The rail of a run of steps: a head, and under it the steps' drawings and
// their rows, on one render object. The rows stand at their places while the
// rail opens and shuts, and each is seen once the edge of the block has passed
// it; the line between two drawings runs from the one to the other wherever a
// row pushes them. A row that waits for somebody stays in sight while the
// others are folded, and folds like them once it does not. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:cloudy_xui/src/ask_motion.dart' show cloudyFoldSeen;
import 'package:cloudy_xui/src/foundations.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/growing.dart' show cloudyEdgeRamp;
import 'package:cloudy_xui/src/keeper.dart';
import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/seen.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/words_turn.dart' show CloudyTurning;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// One row on the rail.
@immutable
class CloudyRailRow {
  /// Constructs the row.
  const CloudyRailRow({
    required this.id,
    required this.icon,
    required this.running,
    required this.body,
    this.waits = false,
    this.leaves = false,
  });

  /// What the row is found by when the rows change.
  final Object id;

  /// Its drawing, [CloudyStepsRail.iconEdge] wide and high.
  final Widget icon;

  /// Whether it is at work: the line from it to the next one is lit.
  final bool running;

  /// Whether it waits for somebody. It is then a part of its own at the lower
  /// end of the rail, in sight whole while the rail is folded too. These stand
  /// after all the others.
  final bool waits;

  /// Whether it is on its way out: a row that waited folds away by itself. One
  /// the rail does not have stays away.
  final bool leaves;

  /// Builds what stands beside its drawing, over the whole width. Built only
  /// while the rail is open or on its way, or while the row waits.
  final WidgetBuilder body;
}

/// What a rail lies on when it is a block of its own.
typedef CloudyRailGround = ({Color fill, BorderRadius corners});

/// A head over rows that unfold under it.
///
/// The head stands as it is, [lead] with it, whether the rows are unfolded or
/// not. Without [headed] there are only the rows, which are unfolded then; the
/// head comes in the place of the first one.
class CloudyStepsRail extends StatefulWidget {
  /// Constructs the rail.
  const CloudyStepsRail({
    required this.head,
    required this.rows,
    required this.open,
    required this.iconY,
    super.key,
    this.press,
    this.end,
    this.lead,
    this.ground,
    this.leadStays = false,
    this.endStays = false,
    this.headed = true,
    this.waitsY = 0,
    this.foot,
    this.comesFrom = false,
    this.goesOn = false,
  }) : assert(headed || open, 'Rows without a head have nothing to fold into.');

  /// The head's words, beside its drawings.
  final Widget head;

  /// What stands at the head's end, on its first line.
  final Widget? end;

  /// What takes the finger over the whole head, under [head].
  final Widget? press;

  /// The rows, first to last. One that joins comes at its place while the room
  /// for it opens, one that leaves goes the same way.
  final List<CloudyRailRow> rows;

  /// Whether the rows are unfolded.
  final bool open;

  /// Whether there is a head.
  final bool headed;

  /// How far under a row's top, and the head's, the middle of a drawing lies.
  final double iconY;

  /// The same for a row that waits.
  final double waitsY;

  /// The block it is, whose ground a row that waits is cut off from; null for
  /// a rail that lies on something.
  final CloudyRailGround? ground;

  /// The head's drawing, in the place of a row's.
  final Widget? lead;

  /// Whether it is also that of the first row: it stays where it is while the
  /// head takes the place of that row. The head's words have to be those of the
  /// row until then, for they turn into their own by themselves.
  final bool leadStays;

  /// Whether the first row has what stands at the head's [end] too.
  final bool endStays;

  /// What stands under the last row that does not wait.
  final Widget? foot;

  /// Whether another rail stands right over this one: the line reaches up to
  /// it.
  final bool comesFrom;

  /// Whether another rail stands right under this one: the line reaches down
  /// to it.
  final bool goesOn;

  /// The edge of a drawing.
  static const double iconEdge = 16;

  /// Where a row's words start.
  static const double wordsAt = CloudySpace.inset + iconEdge + beside;

  /// The room over and under a row's words, and the head's.
  static const double over = 13;

  /// The room between a drawing and the words beside it.
  static const double beside = 10;

  @override
  State<CloudyStepsRail> createState() => _CloudyStepsRailState();
}

class _Entry {
  _Entry(this.row, this.there, this.shade, this.lit, this.waits);

  CloudyRailRow row;

  /// How much of its room it takes.
  final CloudyGlide there;

  /// How much of it is seen.
  final CloudyGlide shade;

  /// How much of the light the line after it has.
  final CloudyGlide lit;

  /// How far it stands by itself, waiting for somebody.
  final CloudyGlide waits;

  bool leaving = false;

  /// Whether it waited and folds away by itself.
  bool folds = false;

  /// Whether its body is built.
  bool built = false;

  bool get stands => waits.value > 0 || waits.goal > 0;

  /// Whether it is a card on its way in or out. It is one thing then, as large
  /// as the room it has.
  bool get cards => folds || waits.goal == 1 && there.value < 1;

  /// How much of its own size such a card has.
  double get sized =>
      there.value.clamp(0.0, 1.0) * (folds ? waits.value.clamp(0.0, 1.0) : 1);

  void dispose() {
    there.dispose();
    shade.dispose();
    lit.dispose();
    waits.dispose();
  }
}

class _CloudyStepsRailState extends State<CloudyStepsRail>
    with TickerProviderStateMixin {
  late final CloudyGlide _open = _glide(widget.open)..addListener(_settle);
  late final CloudyGlide _shade = _glide(widget.open)..addListener(_settle);
  late final CloudyGlide _headed = _glide(widget.headed);

  // The head takes the place of the only row there was, or gives it back.
  late final AnimationController _turn = AnimationController(
    vsync: this,
    value: 1,
    duration: CloudyTurning.later + CloudyTurning.time,
    animationBehavior: AnimationBehavior.preserve,
  )..addStatusListener(_turned);
  bool _swaps = false;

  // The rows take their places under the head that has come.
  void _turned(AnimationStatus status) {
    if (status == AnimationStatus.completed) setState(() {});
  }

  late List<_Entry> _entries = [
    for (final row in widget.rows)
      if (!row.leaves) _entry(row, 1),
  ];

  CloudyGlide _glide(bool on) => CloudyGlide(vsync: this, value: on ? 1 : 0);

  _Entry _entry(CloudyRailRow row, double at) => _Entry(
    row,
    CloudyGlide(vsync: this, value: at)..addListener(_settle),
    CloudyGlide(vsync: this, value: at)..addListener(_settle),
    _glide(row.running),
    _glide(row.waits)..addListener(_settle),
  );

  bool get _unfolded =>
      widget.open ||
      _open.moving ||
      _shade.moving ||
      _open.value > 0 ||
      _shade.value > 0;

  late bool _built = _unfolded;

  bool _gone(_Entry e) {
    final room = e.folds ? e.waits : e.there;
    return e.leaving && room.value <= 0 && !room.moving && !e.shade.moving;
  }

  // Folded, the rows are not built; a row that has left goes.
  void _settle() {
    final built = _unfolded;
    if (_built == built &&
        !_entries.any((e) => _gone(e) || e.built != (built || e.stands))) {
      return;
    }
    setState(() {
      _built = built;
      for (final e in _entries.where(_gone)) {
        // Its own listener may be running: freed once this frame is through.
        WidgetsBinding.instance.addPostFrameCallback((_) => e.dispose());
      }
      _entries = [
        for (final e in _entries)
          if (!_gone(e)) e,
      ];
    });
  }

  @override
  void didUpdateWidget(CloudyStepsRail oldWidget) {
    super.didUpdateWidget(oldWidget);
    _takeRows();
    if (oldWidget.open != widget.open) {
      _swaps = oldWidget.headed != widget.headed;
      _built = true;
      final to = widget.open ? 1.0 : 0.0;
      _open.go(context, to);
      _shade.go(context, to, moves: false);
    }
    if (oldWidget.headed != widget.headed) {
      _turn.forward(from: 0);
      _headed.go(context, widget.headed ? 1 : 0);
    }
  }

  void _takeRows() {
    final old = {for (final e in _entries) e.row.id: e};
    final next = <_Entry>[];
    for (final row in widget.rows) {
      if (row.leaves) {
        final e = old.remove(row.id);
        if (e == null) continue;
        next.add(e..row = row);
        if (e.folds) continue;
        e
          ..folds = true
          ..leaving = true
          ..shade.go(context, 0, moves: false)
          ..waits.go(context, 0);
        continue;
      }
      final e = (old.remove(row.id) ?? _entry(row, 0))
        ..row = row
        ..leaving = false
        ..folds = false;
      if (e.there.goal != 1 || e.shade.goal != 1) {
        e.there.go(context, 1);
        e.shade.go(context, 1, moves: false);
      }
      final lit = row.running ? 1.0 : 0.0;
      if (e.lit.goal != lit) e.lit.go(context, lit, moves: false);
      final waits = row.waits ? 1.0 : 0.0;
      if (e.waits.goal != waits) e.waits.go(context, waits);
      next.add(e);
    }
    // One that leaves keeps its place behind the one it stood behind.
    for (final e in old.values) {
      if (!e.leaving && e.row.waits) {
        e
          ..folds = true
          ..leaving = true
          ..shade.go(context, 0, moves: false)
          ..waits.go(context, 0);
      } else if (!e.leaving) {
        e.leaving = true;
        // First the fade: with nothing to travel the other ends at once, and
        // the row would be gone before it has left.
        e.shade.go(context, 0, moves: false);
        e.there.go(context, 0);
      }
      final before = _entries.indexOf(e) - 1;
      final at = before < 0 ? -1 : next.indexOf(_entries[before]);
      next.insert(at + 1, e);
    }
    _entries = next;
  }

  @override
  void dispose() {
    _open.dispose();
    _shade.dispose();
    _headed.dispose();
    _turn.dispose();
    for (final e in _entries) {
      e.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    for (final e in _entries) {
      e.built = _built || e.stands;
    }
    return _Rail(
      entries: _entries,
      open: _open,
      shade: _shade,
      headed: _headed,
      turn: _turn,
      swaps: _swaps,
      leadStays: widget.leadStays,
      endStays: widget.endStays,
      still: cloudyReduceMotion(context),
      iconY: widget.iconY,
      waitsY: widget.waitsY,
      ground: widget.ground,
      quiet: p.text4.withValues(alpha: 0.5),
      lit: p.accent,
      direction: Directionality.of(context),
      comesFrom: widget.comesFrom,
      goesOn: widget.goesOn,
      children: [
        if (widget.press case final press?) _Placed(_Part.press, child: press),
        _Placed(_Part.head, child: widget.head),
        if (widget.end case final end?) _Placed(_Part.end, child: end),
        if (widget.lead case final lead?) _Placed(_Part.lead, child: lead),
        for (final e in _entries) ...[
          if (e.built)
            _Placed(
              _RowSlot(e, icon: false),
              child: Builder(builder: (context) => e.row.body(context)),
            ),
          _Placed(_RowSlot(e, icon: true), child: e.row.icon),
        ],
        if (_built)
          _Placed(
            _Part.foot,
            child: CloudySwap(room: CloudySwapRoom.glides, child: widget.foot),
          ),
      ],
    );
  }
}

enum _Part { press, head, end, lead, foot }

/// The drawing, or the body, of the entry [of].
@immutable
class _RowSlot {
  const _RowSlot(this.of, {required this.icon});

  final _Entry of;
  final bool icon;

  @override
  bool operator ==(Object other) =>
      other is _RowSlot && identical(other.of, of) && other.icon == icon;

  @override
  int get hashCode => Object.hash(identityHashCode(of), icon);
}

class _RailData extends ContainerBoxParentData<RenderBox> {
  Object? slot;
}

/// Tells the rail what [child] is.
class _Placed extends ParentDataWidget<_RailData> {
  _Placed(this.slot, {required super.child}) : super(key: ValueKey(slot));

  final Object slot;

  @override
  void applyParentData(RenderObject renderObject) {
    final data = renderObject.parentData! as _RailData;
    if (data.slot == slot) return;
    data.slot = slot;
    renderObject.parent?.markNeedsLayout();
  }

  @override
  Type get debugTypicalAncestorWidgetClass => _Rail;
}

class _Rail extends MultiChildRenderObjectWidget {
  const _Rail({
    required this.entries,
    required this.open,
    required this.shade,
    required this.headed,
    required this.turn,
    required this.swaps,
    required this.leadStays,
    required this.endStays,
    required this.still,
    required this.iconY,
    required this.waitsY,
    required this.ground,
    required this.quiet,
    required this.lit,
    required this.direction,
    required this.comesFrom,
    required this.goesOn,
    required super.children,
  });

  final bool comesFrom;
  final bool goesOn;
  final List<_Entry> entries;
  final CloudyGlide open;
  final CloudyGlide shade;
  final CloudyGlide headed;
  final Animation<double> turn;
  final bool swaps;
  final bool leadStays;
  final bool endStays;
  final bool still;
  final double iconY;
  final double waitsY;
  final CloudyRailGround? ground;
  final Color quiet;
  final Color lit;
  final TextDirection direction;

  @override
  RenderCloudyRail createRenderObject(BuildContext context) =>
      RenderCloudyRail().._take(this);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyRail renderObject,
  ) => renderObject._take(this);
}

/// A line of the rail as it is drawn, and how much of it is seen.
typedef CloudyRailLine = ({Offset from, Offset to, double seen});

/// Where a row starts and ends as it stands now, how much of the ground over it
/// is cut away, and how much of its first line the edge of the block is past.
typedef _Stand = ({double top, double end, double cut, double seen});

/// The render object of the rail.
class RenderCloudyRail extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _RailData>
    implements CloudySeenVeil, CloudyShares {
  late _Rail _of;
  List<_Entry> _entries = const [];
  double _iconY = 0;
  TextDirection _direction = TextDirection.ltr;
  late CloudyGlide _open;
  late CloudyGlide _shade;
  late CloudyGlide _headed;
  Listenable? _moves;
  Listenable? _shades;

  void _take(_Rail rail) {
    if (attached) _unhear();
    _of = rail;
    _entries = rail.entries;
    _iconY = rail.iconY;
    _direction = rail.direction;
    _open = rail.open;
    _shade = rail.shade;
    _headed = rail.headed;
    _moves = Listenable.merge([
      _open,
      _headed,
      for (final e in _entries) ...[e.there, e.waits],
    ]);
    _shades = Listenable.merge([
      _shade,
      _of.turn,
      for (final e in _entries) ...[e.shade, e.lit],
    ]);
    if (attached) _hear();
    markNeedsLayout();
    // Whether a finger and a reader find a row follows where it is going.
    markNeedsSemanticsUpdate();
  }

  void _hear() {
    _moves?.addListener(markNeedsLayout);
    _shades?.addListener(markNeedsPaint);
  }

  void _unhear() {
    _moves?.removeListener(markNeedsLayout);
    _shades?.removeListener(markNeedsPaint);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _hear();
  }

  @override
  void detach() {
    _unhear();
    super.detach();
  }

  RenderBox? _icon(_Entry e) => _part(_RowSlot(e, icon: true));
  RenderBox? _body(_Entry e) => _part(_RowSlot(e, icon: false));

  @override
  void setupParentData(RenderObject child) {
    if (child.parentData is! _RailData) child.parentData = _RailData();
  }

  // Looked up once a layout, which every change of the children brings.
  final Map<Object, RenderBox> _bySlot = {};

  RenderBox? _part(Object slot) => _bySlot[slot];

  void _findChildren() {
    _bySlot.clear();
    for (var child = firstChild; child != null; child = childAfter(child)) {
      if ((child.parentData! as _RailData).slot case final slot?) {
        _bySlot[slot] = child;
      }
    }
  }

  static void _put(RenderBox child, Offset at) =>
      (child.parentData! as BoxParentData).offset = at;

  static Offset _at(RenderBox child) =>
      (child.parentData! as BoxParentData).offset;

  static double _share(CloudyGlide glide) => glide.value.clamp(0.0, 1.0);

  // The middles of the drawings, first to last, in reading direction.
  List<Offset> _middles = const [];
  List<_Stand> _stands = const [];
  double _footSeen = 0;

  /// Where the middle of each drawing stands, first to last.
  @visibleForTesting
  List<Offset> get debugIcons => List.unmodifiable(_middles);

  /// The lines as they are drawn now, one for each two drawings that stand far
  /// enough apart for one.
  @visibleForTesting
  List<CloudyRailLine> get debugLines => [
    for (var i = 0; i + 1 < _middles.length; i++) ?_line(i),
  ];

  // How far from the middle of a drawing a line ends.
  static const double _clear = CloudyStepsRail.iconEdge / 2 + 4;

  CloudyRailLine? _line(int i) {
    final from = _middles[i];
    final to = _middles[i + 1];
    final way = to - from;
    final long = way.distance;
    if (long <= 2 * _clear) return null;
    // One that waits has not been done: no line leads to it yet.
    double still(_Entry e) => e.folds ? 0 : 1 - _share(e.waits);
    final joined = still(_entries[i]) * still(_entries[i + 1]);
    final seen = math.min(_seenOf(i), _seenTo(i + 1)) * joined;
    if (seen == 0) return null;
    final end = way / long * _clear;
    return (from: from + end, to: to - end, seen: seen);
  }

  // How much of a line that leads to the drawing [i] is seen. Where that one
  // joins or leaves between two others, its line is the one between those.
  double _seenTo(int i) {
    var seen = _seenOf(i);
    for (var at = i; at + 1 < _entries.length; at++) {
      if (_entries[at].there.value >= 1 && !_entries[at].leaving) break;
      if (_entries[at + 1].stands) break;
      seen = math.max(seen, _seenOf(at + 1));
    }
    return seen;
  }

  // How much the rail shows of its rows where nothing may travel. The last of
  // the spring is a tail that takes as long as all the rest: words that wait
  // for it come late.
  double get _shaded => (_share(_shade) / 0.7).clamp(0.0, 1.0);

  // Whether the head and the only row there was still change places.
  bool get _swapping =>
      _of.turn.value < 1 || _of.swaps && (_headed.moving || _open.moving);

  // The same where the rows fold with that: the head and the row stand in one
  // place.
  bool get _swaps => _of.swaps && _swapping;

  // How much of what comes with the head is seen while its words turn, which
  // they do by themselves.
  double get _headSeen {
    final comes = _headed.goal == 1;
    if (!_swapping) return comes ? 1 : 0;
    final late = CloudyTurning.later.inMicroseconds;
    final whole = late + CloudyTurning.time.inMicroseconds;
    final share =
        (_of.turn.value * whole - late) / CloudyTurning.letter.inMicroseconds;
    final seen = Curves.easeInOut.transform(share.clamp(0, 1));
    return comes ? seen : 1 - seen;
  }

  // Rows that stay unfolded under the head that comes change nothing.
  double get _rowSeen => _swaps ? 1 - _headSeen : 1;

  // How far one that was just answered still stands where it waited. It folds
  // by itself there, and has all but done so before the rail takes it.
  static double _stays(double waits) => (waits * 4).clamp(0.0, 1.0);

  // How far the rail is open to [e]. The second row brings the head, and the
  // rail folds with it: the row goes there and never unfolds.
  double _openFor(_Entry e) =>
      _open.goal == 0 && _headed.value < 1 && e.there.value < 1
      ? 0
      : _share(_open);

  // How much of the body [i] is seen: one that waits whole, and what folds away
  // fades by itself.
  double _seenOf(int i) {
    final e = _entries[i];
    final waits = _stays(_share(e.waits));
    if (e.cards) {
      return cloudyFoldSeen(e.sized) * (e.folds ? 1 : _share(e.shade));
    }
    // Where nothing travels the room is there at once: the rows fade by
    // themselves.
    final shade = _of.still && !_swaps ? _shaded * _share(e.shade) : 1.0;
    return math.max(_stands[i].seen * shade * _rowSeen, waits);
  }

  // How much is seen of a row [height] high of which [visible] lies before the
  // edge. Its first line can be read once the edge is past it: no line of text
  // is ever cut by it. With [after] more to come under the row it takes its
  // time for that.
  double _passed(double visible, double height, [double after = 0]) {
    const over = CloudyStepsRail.over;
    final line = math.min(height, 2 * _iconY);
    // Two lines come as one.
    final whole = height - line <= 24 ? height : line;
    return ((visible - whole + over) / (over - 1 + math.min(after, _soft)))
        .clamp(0.0, 1.0);
  }

  static const double _soft = 48;

  @override
  void performLayout() {
    _findChildren();
    final width = constraints.maxWidth;
    final across = BoxConstraints.tightFor(width: width);
    final open = _share(_open);
    final headed = _share(_headed);
    final end = _part(_Part.end)
      ?..layout(const BoxConstraints(), parentUsesSize: true);
    final atEnd =
        CloudySpace.inset +
        4 +
        (end == null ? 0 : end.size.width + CloudySpace.between);
    const drawing = BoxConstraints.tightFor(
      width: CloudyStepsRail.iconEdge,
      height: CloudyStepsRail.iconEdge,
    );
    final lead = _part(_Part.lead)?..layout(drawing);
    final into = lead == null ? CloudySpace.inset : CloudyStepsRail.wordsAt;
    final head = _part(_Part.head)!
      ..layout(
        BoxConstraints.tightFor(width: math.max(0, width - into - atEnd)),
        parentUsesSize: true,
      );
    final high = head.size.height;
    _part(_Part.press)
        ?.layout(BoxConstraints.tightFor(width: width, height: high));
    final foot = _part(_Part.foot)?..layout(across, parentUsesSize: true);
    final footHigh = foot?.size.height ?? 0;
    final footRoom = footHigh * open;

    const first = CloudySpace.inset + CloudyStepsRail.iconEdge / 2;
    // A head that comes over the one row there was takes its place, and pushes
    // it down only where the rows stay open.
    final hang = _swaps
        ? 0.0
        : headed == 1
        ? high
        : high * math.max(0, open + headed - 1);
    var under = 0.0;
    // Where the next row would begin as things stand now.
    var stands = high * headed;
    // Where the rows that do not wait end, and where the foot under them would
    // be with all of them there.
    var edge = stands;
    var footAt = hang;
    var footSeen = 1.0;
    final middles = <Offset>[];
    final rows = <_Stand>[];
    final rtl = _direction == TextDirection.rtl;
    for (final e in _entries) {
      final there = _share(e.there);
      final waits = _share(e.waits);
      // One that folds away goes nowhere else.
      final pose = e.folds ? 1.0 : waits;
      final body = _body(e)?..layout(across, parentUsesSize: true);
      _icon(e)?.layout(drawing);
      final height = body?.size.height ?? 0;
      final room = height * there;
      final cards = e.cards;
      final sized = e.sized;
      final cut = math.min(CloudySpace.cut * waits * there, stands);
      under += cut;
      final rest = hang + under;
      // Under the row that leads to all of them, for as long as it waits.
      final top = stands + cut + footRoom * pose;
      middles.add(
        Offset(first, lerpDouble(rest + _iconY, top + _of.waitsY, pose)!),
      );
      final stays = _stays(waits);
      final shown = cards
          ? height * sized
          : room * lerpDouble(_openFor(e), 1, stays)!;
      if (body != null) {
        // A card on its way keeps to the side the line under it starts at.
        final aloof = cards && rtl ? width * (1 - sized) : 0.0;
        _put(body, Offset(aloof, cards ? top : lerpDouble(rest, top, stays)!));
      }
      under += room;
      stands += cut + shown;
      if (waits == 0 && !e.folds) edge = stands;
      rows.add((
        top: top,
        end: waits > 0 || e.folds ? top + shown : rest + room,
        cut: cut,
        seen: height,
      ));
      if (e.folds) continue;
      if (waits <= 0.5) footAt = hang + under;
      if (waits > 0) footSeen *= (2 * waits - 1).abs();
    }
    _middles = middles;
    // Nothing of a row is seen past the edge of the block, which is known now,
    // as is where it goes.
    final last = hang + under + footHigh;
    _stands = [
      for (final (i, (:top, :end, :cut, seen: height)) in rows.indexed)
        if (_entries[i].folds || _entries[i].waits.value > 0)
          (top: top, end: end, cut: cut, seen: 1)
        else
          (
            top: top,
            end: math.min(end, edge),
            cut: cut,
            seen: math.min(
              _passed(math.min(end, edge) - middles[i].dy + _iconY, height),
              _passed(
                edge + footRoom - middles[i].dy + _iconY,
                height,
                last - middles[i].dy + _iconY - height,
              ),
            ),
          ),
    ];
    _footSeen = footSeen * _passed(edge + footRoom - footAt, footHigh);
    if (foot != null) _put(foot, Offset(0, footAt));
    size = constraints.constrain(Size(width, stands + footRoom));

    _put(head, Offset(rtl ? width - into - head.size.width : into, 0));
    if (end != null) {
      const edge = CloudySpace.inset + 4;
      _put(
        end,
        Offset(
          rtl ? edge : width - edge - end.size.width,
          _iconY - end.size.height / 2,
        ),
      );
    }
    if (rtl) {
      _middles = [for (final at in middles) Offset(width - at.dx, at.dy)];
    }
    const half = Offset(
      CloudyStepsRail.iconEdge / 2,
      CloudyStepsRail.iconEdge / 2,
    );
    for (final (i, e) in _entries.indexed) {
      if (_icon(e) case final icon?) _put(icon, _middles[i] - half);
    }
    if (lead != null) {
      _put(
        lead,
        Offset(
          rtl
              ? width - CloudySpace.inset - CloudyStepsRail.iconEdge
              : CloudySpace.inset,
          _iconY - CloudyStepsRail.iconEdge / 2,
        ),
      );
    }
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _part(_Part.head)!.getMinIntrinsicHeight(width);

  // On its way it pushes opacity layers, which a clip above has to know of.
  @override
  bool get alwaysNeedsCompositing => true;

  final LayerHandle<ClipRectLayer> _clip = LayerHandle<ClipRectLayer>();
  final LayerHandle<ClipRRectLayer> _roundClip = LayerHandle<ClipRRectLayer>();

  @override
  void dispose() {
    _clip.layer = null;
    _roundClip.layer = null;
    super.dispose();
  }

  // Where the block ends: a card on its way at its foot is none of it, and its
  // corners close over the place that card leaves.
  RRect _block(CloudyRailGround ground) {
    var end = size.height;
    var round = 1.0;
    for (var i = _entries.length - 1; i >= 0; i--) {
      final e = _entries[i];
      if (!e.cards) break;
      end = _stands[i].top - _stands[i].cut;
      round = math.min(round, _parted(e));
    }
    return BorderRadius.vertical(
      top: ground.corners.topLeft,
      bottom: ground.corners.bottomLeft * round,
    ).toRRect(Rect.fromLTRB(0, 0, size.width, math.max(0, end)));
  }

  // A block that comes with its first row, or goes with its last, is seen once
  // it is more than a strip.
  double get _groundSeen => _headed.value > 0
      ? 1
      : _entries.fold(
          0,
          (seen, e) => e.cards
              ? seen
              : math.max(seen, ((_share(e.there) - 0.5) / 0.4).clamp(0.0, 1.0)),
        );

  // How far a card on its way has come away from the block.
  static double _parted(_Entry e) => (3 * (1 - e.sized)).clamp(0.0, 1.0);

  // One shape, and out of it what cuts a row that waits off from what is over
  // it, and the place of a card that is on its way: however thin the last of
  // such a row gets, the corners stay the block's.
  void _paintGround(Canvas canvas, Offset offset, CloudyRailGround ground) {
    final block = _block(ground).shift(offset);
    if (block.height <= 0) return;
    final fill = ground.fill;
    final paint = Paint()..color = fill.withValues(alpha: fill.a * _groundSeen);
    final cuts = Path();
    var whole = true;
    for (final (i, (:top, :end, :cut, seen: _)) in _stands.indexed) {
      final from = top - cut;
      final to = _entries[i].cards ? end : top;
      if (to <= from) continue;
      whole = false;
      cuts.addRect(Rect.fromLTRB(0, from, size.width, to).shift(offset));
    }
    if (whole) return canvas.drawRRect(block, paint);
    canvas.drawPath(
      Path.combine(PathOperation.difference, Path()..addRRect(block), cuts),
      paint,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final ground = _of.ground;
    if (ground != null) _paintGround(context.canvas, offset, ground);
    if (_part(_Part.press) case final press?) {
      _fade(context, offset, press, _headSeen);
    }
    // A row that waits has a ground of its own, which ends where the block
    // does.
    if (ground != null && _entries.any((e) => e.waits.value > 0)) {
      _clip.layer = null;
      _roundClip.layer = context.pushClipRRect(
        needsCompositing,
        offset,
        Offset.zero & size,
        _block(ground),
        _paintInside,
        oldLayer: _roundClip.layer,
      );
    } else {
      _roundClip.layer = null;
      _clip.layer = context.pushClipRect(
        needsCompositing,
        offset,
        Offset.zero & size,
        _paintInside,
        oldLayer: _clip.layer,
      );
    }
    for (final (i, e) in _entries.indexed) {
      final body = _body(e);
      if (body == null) continue;
      if (e.cards) _paintCard(context, offset, i, body);
    }
  }

  // Draws the card [i], its mark with it, at the size it has now.
  void _paintCard(
    PaintingContext context,
    Offset offset,
    int i,
    RenderBox body,
  ) {
    final e = _entries[i];
    final seen = _seenOf(i);
    final sized = e.sized;
    if (seen <= 0 || sized <= 0) return;
    final corners = _of.ground?.corners ?? BorderRadius.zero;
    final parted = _parted(e);
    final first = _stands[i].top - _stands[i].cut <= 0;
    final last = _entries.skip(i + 1).every((e) => e.cards);
    final whole = Offset.zero & body.size;
    final mark = Offset(
      _direction == TextDirection.rtl
          ? body.size.width - CloudySpace.inset - CloudyStepsRail.iconEdge
          : CloudySpace.inset,
      _of.waitsY - CloudyStepsRail.iconEdge / 2,
    );
    context.pushOpacity(offset, (seen * 255).round(), (context, offset) {
      context.pushTransform(
        true,
        offset + _at(body),
        Matrix4.diagonal3Values(sized, sized, 1),
        (context, offset) => context.pushClipRRect(
          true,
          offset,
          whole,
          BorderRadius.vertical(
            top: corners.topLeft * (first ? 1 : parted),
            bottom: corners.bottomLeft * (last ? 1 : parted),
          ).toRRect(whole),
          (context, offset) {
            context.paintChild(body, offset);
            if (_icon(e) case final icon?) {
              context.paintChild(icon, offset + mark);
            }
          },
        ),
      );
    });
  }

  // Draws [child] as strong as [seen], inside [window].
  void _fade(
    PaintingContext context,
    Offset offset,
    RenderBox? child,
    double seen, {
    Rect? window,
  }) {
    if (child == null || seen <= 0) return;
    // An opacity layer moves what is drawn in it: only the offset handed in
    // says where the rail stands.
    void whole(PaintingContext context, Offset offset) =>
        context.paintChild(child, offset + _at(child));
    void faint(PaintingContext context, Offset offset) => seen >= 1
        ? whole(context, offset)
        : context.pushOpacity(offset, (seen * 255).round(), whole);
    if (window == null) return faint(context, offset);
    if (window.height <= 0) return;
    // What a row holds under its line grows softer towards the edge.
    final ramp = cloudyEdgeRamp(
      window.size,
      0,
      math.min(CloudySpace.inset, window.height / 2),
    );
    context.pushClipRect(needsCompositing, offset, window, (context, offset) {
      context.pushLayer(
        ShaderMaskLayer()
          ..shader = ramp
          ..maskRect = window.shift(offset)
          ..blendMode = BlendMode.dstIn,
        faint,
        offset,
      );
    });
  }

  // What cuts the body [i], which is [body]; null while nothing does.
  Rect? _windowOf(int i, RenderBox body) {
    final (:top, :end, cut: _, seen: _) = _stands[i];
    final from = _at(body).dy;
    final waits = _entries[i].waits.value > 0;
    if (_entries[i].cards) return null;
    if (from + body.size.height <= end + 0.01) return null;
    return Rect.fromLTRB(
      0,
      waits ? math.min(top, from) : from,
      size.width,
      math.max(from, end),
    );
  }

  void _paintInside(PaintingContext context, Offset offset) {
    void rows({required bool waiting}) {
      for (final (i, e) in _entries.indexed) {
        if (e.cards) continue;
        if ((e.waits.value > 0) != waiting) continue;
        if (_body(e) case final body?) {
          _fade(context, offset, body, _seenOf(i), window: _windowOf(i, body));
        }
      }
    }

    rows(waiting: false);
    _fade(
      context,
      offset,
      _part(_Part.foot),
      _footSeen * (_of.still ? _shaded : 1),
    );
    rows(waiting: true);

    void draw(CloudyRailLine line, double lit) {
      final color = cloudyOklabLerp(_of.quiet, _of.lit, lit, const {});
      context.canvas.drawLine(
        offset + line.from,
        offset + line.to,
        Paint()
          ..color = color.withValues(alpha: color.a * line.seen)
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round,
      );
    }

    for (var i = 0; i + 1 < _entries.length; i++) {
      if (_line(i) case final line?) draw(line, _share(_entries[i].lit));
    }
    if (_middles.isNotEmpty) {
      final first = _middles.first;
      final last = _middles.last;
      const clear = Offset(0, _clear);
      if (_of.comesFrom) {
        draw((
          from: Offset(first.dx, 0),
          to: first - clear,
          seen: _seenOf(0),
        ), 0);
      }
      if (_of.goesOn) {
        draw((
          from: last + clear,
          to: Offset(last.dx, size.height),
          seen: _seenOf(_entries.length - 1),
        ), _share(_entries.last.lit));
      }
    }
    final stays = _swaps && _of.leadStays;
    for (final (i, e) in _entries.indexed) {
      // Its card draws it.
      if (e.cards) continue;
      _fade(context, offset, _icon(e), stays && i == 0 ? 1 : _seenOf(i));
    }
    final seen = _headSeen;
    if (!stays) _fade(context, offset, _part(_Part.lead), seen);
    // In the place of the only row its words are that row's at first; over rows
    // that stay unfolded it comes once the first of them has made room.
    _fade(context, offset, _part(_Part.head), _swaps ? 1 : seen);
    _fade(context, offset, _part(_Part.end), _swaps && _of.endStays ? 1 : seen);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final at = _at(child);
    transform.translateByDouble(at.dx, at.dy, 0, 1);
    if (_bodyAt(child) case final i? when _entries[i].cards) {
      final sized = _entries[i].sized;
      transform.scaleByDouble(sized, sized, 1, 1);
    }
  }

  // Which entry [child] is the body of; null for any other part.
  int? _bodyAt(RenderObject child) {
    final slot = (child.parentData! as _RailData).slot;
    if (slot is! _RowSlot || slot.icon) return null;
    final at = _entries.indexOf(slot.of);
    return at < 0 || at >= _stands.length ? null : at;
  }

  // What a person may allow is read off these: a row that is on its way in, or
  // out, or cut, is told apart from one that stands there whole.
  @override
  bool veils(RenderObject child) {
    final at = _bodyAt(child);
    if (at == null) return false;
    final e = _entries[at];
    return e.leaving || e.there.value < 1 || _seenOf(at) < 1;
  }

  @override
  bool paintsChild(RenderBox child) {
    final at = _bodyAt(child);
    return at == null || _seenOf(at) > 0;
  }

  @override
  Rect? describeApproximatePaintClip(RenderObject child) {
    final at = _bodyAt(child);
    return (at == null ? null : _windowOf(at, child as RenderBox)) ??
        Offset.zero & size;
  }

  @override
  double shareOf(RenderObject child) {
    final at = _bodyAt(child);
    if (at == null) return child == _part(_Part.foot) ? _share(_open) : 1;
    final e = _entries[at];
    if (e.cards) return e.sized;
    final stays = _stays(_share(e.waits));
    return _share(e.there) * lerpDouble(_share(_open), 1, stays)!;
  }

  @override
  double restsAt(double Function(RenderBox child) of) {
    var high = _headed.goal * of(_part(_Part.head)!);
    for (final e in _entries) {
      final body = _body(e);
      if (body == null || e.folds) continue;
      final waits = e.waits.goal;
      final there = e.there.goal;
      high +=
          math.min(CloudySpace.cut * waits * there, high) +
          of(body) * there * math.max(waits, _open.goal);
    }
    if (_part(_Part.foot) case final foot?) high += _open.goal * of(foot);
    return high;
  }

  // A row on its way in or out is not there for a finger or a reader yet.
  bool _live(_Entry e) => !e.leaving && (_open.goal == 1 || e.waits.goal == 1);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in [
      for (final e in _entries.reversed)
        if (_live(e) && e.waits.goal == 1) ?_body(e),
      if (_open.goal == 1) ...[
        ?_part(_Part.foot),
        for (final e in _entries.reversed)
          if (_live(e) && e.waits.goal == 0) ?_body(e),
      ],
      if (_headed.goal == 1) ?_part(_Part.press),
    ]) {
      final hit = result.addWithPaintOffset(
        offset: _at(child),
        position: position,
        hitTest: (result, at) => child.hitTest(result, position: at),
      );
      if (hit) return true;
    }
    return false;
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (_headed.goal == 1) {
      visitor(_part(_Part.press) ?? _part(_Part.head)!);
    }
    for (final e in _entries) {
      if (_body(e) case final body? when _live(e)) visitor(body);
    }
    if (_open.goal != 1) return;
    if (_part(_Part.foot) case final foot?) visitor(foot);
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DoubleProperty('open', _open.value));
  }
}
