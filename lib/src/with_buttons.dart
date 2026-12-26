// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// Words and the buttons that belong to them. A button stands at the end edge,
// beside all of the words and in their middle where each of them leaves it
// room, or else on a line of its own under everything: never level with a part
// of what it belongs to. The words never break anew to make that room, and a
// button whose place changes goes there in one move, beside the room that
// grows.
// Internal: a notice and a card lay out their buttons by it.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/foundations.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/keeper.dart' show CloudyRests, CloudyShares;
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// What a [CloudyWordsPlace] marks in the words of a [CloudyWithButtons].
enum CloudyWordsSpot {
  /// Their upper end: room is made here for a button higher than the words it
  /// stands beside.
  top,

  /// The first line.
  first,

  /// What already stands at the end of that line, before which a button stops.
  ending,

  /// What stands under it, of the same words.
  second,

  /// The words the foot's buttons share a line with.
  hint,

  /// Their lower end, where the line for buttons alone opens.
  foot,
}

/// Marks [child] as one of the places a [CloudyWithButtons] above it reads and
/// makes room round. Without one above it is only its child.
class CloudyWordsPlace extends SingleChildRenderObjectWidget {
  /// Marks [child].
  const CloudyWordsPlace(this.spot, {super.child, super.key});

  /// What it is.
  final CloudyWordsSpot spot;

  @override
  RenderCloudyWordsPlace createRenderObject(BuildContext context) =>
      RenderCloudyWordsPlace(spot, Directionality.of(context));

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyWordsPlace renderObject,
  ) => renderObject
    ..spot = spot
    ..textDirection = Directionality.of(context);
}

/// The room a [RenderCloudyWithButtons] keeps round a place: over and under it,
/// and at its end.
typedef CloudyRoomRound = ({double over, double under, double end});

/// The render object of a [CloudyWordsPlace]. Internal.
class RenderCloudyWordsPlace extends RenderShiftedBox implements CloudyRests {
  /// A place with no room round it.
  RenderCloudyWordsPlace(this._spot, this._textDirection) : super(null);

  @override
  double restsAt(double Function(RenderBox child) of) =>
      size.height + (child == null ? 0 : of(child!) - child!.size.height);

  RenderCloudyWithButtons? _host;

  /// See [CloudyWordsPlace.spot].
  CloudyWordsSpot get spot => _spot;
  CloudyWordsSpot _spot;
  set spot(CloudyWordsSpot value) {
    if (value == _spot) return;
    _spot = value;
    markNeedsLayout();
  }

  /// Which side is the end.
  TextDirection get textDirection => _textDirection;
  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  static const CloudyRoomRound _none = (over: 0, under: 0, end: 0);

  /// The room round it; its host sets it before it lays out the words.
  CloudyRoomRound get room => _room;
  CloudyRoomRound _room = _none;
  set room(CloudyRoomRound value) {
    if (value == _room) return;
    final host = _host;
    if (host != null && hasSize && value.over != _room.over) {
      // The words go to their new place with the button that pushes them.
      final over = _over ??= CloudyGlide(vsync: host._owner)
        ..addListener(_moved);
      _laying = true;
      if (!over.moving) over.hold(_room.over / CloudySpot._line);
      over.go(host._owner.context, value.over / CloudySpot._line);
      _laying = false;
    }
    _room = value;
    markNeedsLayout();
  }

  CloudyGlide? _over;
  bool _laying = false;

  void _moved() {
    final child = this.child;
    if (_laying || child == null) return;
    (child.parentData! as BoxParentData).offset = _placed(child.size);
    markNeedsPaint();
  }

  Offset _placed(Size child) => Offset(
    _textDirection == TextDirection.rtl ? size.width - child.width : 0,
    switch (_over) {
      final over? when over.moving => over.value * CloudySpot._line,
      _ => _room.over,
    },
  );

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    for (var at = parent; at != null; at = at.parent) {
      if (at is! RenderCloudyWithButtons) continue;
      _host = at;
      at._places.add(this);
      return;
    }
  }

  @override
  void detach() {
    _host?._places.remove(this);
    _host = null;
    // It may come back under another host, on another clock.
    _over?.dispose();
    _over = null;
    super.detach();
  }

  BoxConstraints _inner(BoxConstraints constraints) => constraints
      .deflate(EdgeInsets.only(right: _room.end))
      .copyWith(minHeight: 0, maxHeight: double.infinity);

  Size _sized(Size child, BoxConstraints constraints, CloudyRoomRound room) =>
      constraints.constrain(
        Size(child.width + room.end, child.height + room.over + room.under),
      );

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      _laid = Size.zero;
      size = _sized(Size.zero, constraints, _room);
      return;
    }
    child.layout(_inner(constraints), parentUsesSize: true);
    _laid = child.size;
    size = _sized(child.size, constraints, _room);
    (child.parentData! as BoxParentData).offset = _placed(child.size);
  }

  // The child's size, for a host that is not its parent.
  Size _laid = Size.zero;

  // Asked for its size it leaves out the room its host makes: the host adds
  // what the width it is asked about needs.
  @override
  Size computeDryLayout(covariant BoxConstraints constraints) => _sized(
    child?.getDryLayout(_inner(constraints)) ?? Size.zero,
    constraints,
    _host == null ? _room : _none,
  );
}

/// What a [CloudyWithButtons] keeps clear, all of it in px.
@immutable
class CloudyButtonRoom {
  /// The spaces round the buttons of one kind of part.
  const CloudyButtonRoom({
    this.lead = 0,
    this.edge = 0,
    this.ending = 0,
    this.top = 0,
    this.between = 0,
    this.level = 0,
    this.under = 0,
    this.foot = 0,
    this.gap = CloudySpace.action,
    this.lineIsRow = false,
    this.beside = true,
  });

  /// From the start edge to the words of a line.
  final double lead;

  /// From a button to the end edge, and to the edges over and under it.
  final double edge;

  /// From what ends the first line to the end edge.
  final double ending;

  /// From the upper edge to the first line.
  final double top;

  /// From the first line to the second.
  final double between;

  /// From the first line to the [CloudyWordsSpot.foot] where there is no
  /// second one.
  final double level;

  /// From the last words to the [CloudyWordsSpot.foot], where they keep room of
  /// their own.
  final double under;

  /// From there to the lower edge, inside the [CloudyWordsSpot.foot].
  final double foot;

  /// From the last words to a line of buttons alone.
  final double gap;

  /// Whether the first line with a button on it is a row as high as the
  /// button; else the button reaches past the line, into room that is empty.
  final bool lineIsRow;

  /// Whether a button may stand beside the words. Off where the words are
  /// pressed: their ground would lie under it and swallow it.
  final bool beside;

  @override
  bool operator ==(Object other) =>
      other is CloudyButtonRoom &&
      other.lead == lead &&
      other.edge == edge &&
      other.ending == ending &&
      other.top == top &&
      other.between == between &&
      other.level == level &&
      other.under == under &&
      other.foot == foot &&
      other.gap == gap &&
      other.lineIsRow == lineIsRow &&
      other.beside == beside;

  @override
  int get hashCode => Object.hash(
    lead,
    edge,
    ending,
    top,
    between,
    level,
    under,
    foot,
    gap,
    lineIsRow,
    beside,
  );
}

/// Lays [buttons] at the end of a line of [words], and [footButtons] at their
/// foot.
///
/// The lines are what a [CloudyWordsPlace] in [words] marks. The [buttons] stay
/// together: all of them beside the words, or all at the foot, where they break
/// into lines that each end at the edge.
class CloudyWithButtons extends StatefulWidget {
  /// Lays out buttons beside or under [words].
  const CloudyWithButtons({
    required this.words,
    required this.room,
    super.key,
    this.buttons = const [],
    this.footButtons = const [],
    this.open = true,
    this.wrap,
  });

  /// The words, in a room of their own that takes its new height as a move.
  final Widget words;

  /// The buttons that belong to the first words.
  final List<Widget> buttons;

  /// The buttons that belong to all of it.
  final List<Widget> footButtons;

  /// What is kept clear.
  final CloudyButtonRoom room;

  /// Whether the buttons are there. Shut, they go with the fold in [words] that
  /// holds the [CloudyWordsSpot.foot]: their room stays as long as it does.
  final bool open;

  /// Wraps each button, for the order a screen reader takes.
  final Widget Function(Widget button)? wrap;

  @override
  State<CloudyWithButtons> createState() => _CloudyWithButtonsState();
}

class _CloudyWithButtonsState extends State<CloudyWithButtons>
    with TickerProviderStateMixin {
  // How many there ever were at once: one that goes plays its way out in its
  // place.
  int _most = 0;
  int _mostFoot = 0;
  bool _stood = false;

  @override
  void didUpdateWidget(CloudyWithButtons oldWidget) {
    super.didUpdateWidget(oldWidget);
    _stood = true;
  }

  Widget _place(List<Widget> buttons, int i, {required bool foot}) {
    final button = widget.open && i < buttons.length ? buttons[i] : null;
    return CloudySwap(
      key: ValueKey((foot, i)),
      arrives: _stood,
      inTurn: true,
      alignment: Alignment.topLeft,
      child: button == null ? null : widget.wrap?.call(button) ?? button,
    );
  }

  @override
  Widget build(BuildContext context) {
    final CloudyWithButtons(:buttons, :footButtons) = widget;
    _most = math.max(_most, buttons.length);
    _mostFoot = math.max(_mostFoot, footButtons.length);
    return _WithButtons(
      owner: this,
      room: widget.room,
      textDirection: Directionality.of(context),
      open: widget.open,
      first: _most,
      there: [
        for (var i = 0; i < _most; i++) i < buttons.length,
        for (var i = 0; i < _mostFoot; i++) i < footButtons.length,
      ],
      children: [
        widget.words,
        for (var i = 0; i < _most; i++) _place(buttons, i, foot: false),
        for (var i = 0; i < _mostFoot; i++) _place(footButtons, i, foot: true),
      ],
    );
  }
}

class _WithButtons extends MultiChildRenderObjectWidget {
  const _WithButtons({
    required this.owner,
    required this.room,
    required this.textDirection,
    required this.open,
    required this.first,
    required this.there,
    required super.children,
  });

  final _CloudyWithButtonsState owner;
  final CloudyButtonRoom room;
  final TextDirection textDirection;
  final bool open;

  /// How many of the buttons belong to the first words.
  final int first;

  /// Which of them stand there; the others are on their way out.
  final List<bool> there;

  @override
  RenderCloudyWithButtons createRenderObject(BuildContext context) =>
      RenderCloudyWithButtons._(owner, this);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyWithButtons renderObject,
  ) => renderObject._take(this);
}

/// Where a line of buttons stands: beside the only line, beside both, on the
/// line of the hint, or under everything.
enum _On { first, both, hint, foot }

/// Where a thing stands, which glides after the place it is given: straight
/// along or straight up and down. One that would have to go across, or that is
/// not to travel at all, goes out where it stood and comes in where it goes.
/// Internal.
class CloudySpot {
  /// A thing with no place yet, on the clock of [vsync].
  CloudySpot(TickerProvider vsync, VoidCallback moved)
    : _x = CloudyGlide(vsync: vsync)..addListener(moved),
      _y = CloudyGlide(vsync: vsync)..addListener(moved),
      _turn = CloudyGlide(vsync: vsync, value: 1)..addListener(moved);

  // The glides count in lines of text, so they rest within a thousandth of
  // one.
  static final double _line =
      CloudyType.reading.fontSize! * CloudyType.reading.height!;

  final CloudyGlide _x;
  final CloudyGlide _y;

  // The way of one that goes out where it stood and comes in where it goes.
  final CloudyGlide _turn;

  // Where that one stood.
  Offset _from = Offset.zero;

  Offset _to = Offset.zero;
  Duration? _changed;

  // Three frames of a 60 Hz screen: what moves again within them moves by
  // itself.
  static const Duration _again = Duration(milliseconds: 50);

  // Less than this up or down is no way of its own beside one along.
  static const double _level = 8;

  /// Whether it has a place; one without takes the next one at once.
  bool stands = false;

  /// Whether it is on its way.
  bool get moving => _x.moving || _y.moving || _turn.moving;

  /// Where it is now.
  Offset get at => _turn.moving
      ? _turn.value < 0.5
            ? _from
            : _to
      : Offset(_x.value, _y.value) * _line + _carried;

  // How far its place has moved by itself since it last stood: taken at once,
  // beside whatever way of its own it is on.
  Offset _carried = Offset.zero;

  /// How much of it is there now.
  double get seen =>
      _turn.moving ? (2 * (_turn.value - 0.5).abs()).clamp(0.0, 1.0) : 1;

  /// Stands at [place] in this frame.
  void stand(Offset place) {
    _to = place;
    _carried = Offset.zero;
    stands = true;
    _turn.hold(1);
    _x.hold(place.dx / _line);
    _y.hold(place.dy / _line);
  }

  /// Goes to [next]. A place that changes again at once moves by itself, and
  /// takes it along, unless this is another place altogether, [leaps].
  void go(BuildContext context, Offset next, {required bool leaps}) {
    final way = next - _to;
    if (way.distance <= precisionErrorTolerance) return;
    final now = SchedulerBinding.instance.currentFrameTimeStamp;
    final last = _changed;
    _changed = now;
    if (!leaps && last != null && now - last < _again) {
      _from += way;
      _to = next;
      _carried += way;
      return;
    }
    final here = at;
    final across =
        (next.dx - here.dx).abs() > 0.5 && (next.dy - here.dy).abs() > _level;
    if (across || cloudyReduceMotion(context)) {
      final before = seen;
      stand(next);
      _from = here;
      _turn
        ..hold((1 - before) / 2)
        ..go(context, 1, moves: false);
      return;
    }
    if (_turn.moving) stand(here);
    _to = next;
    final Offset(:dx, :dy) = next - _carried;
    _x.go(context, dx / _line);
    _y.go(context, dy / _line);
  }

  /// Frees its tickers.
  void dispose() {
    _x.dispose();
    _y.dispose();
    _turn.dispose();
  }
}

class _ButtonData extends ContainerBoxParentData<RenderBox> {
  CloudySpot? spot;

  /// Its size while it last stood there.
  Size had = Size.zero;

  /// Where it stands in its line, from the line's start and upper edge.
  Offset inLine = Offset.zero;
}

/// The buttons of one place, set in lines that end at the edge.
class _Set {
  _Set(this.buttons);

  final List<RenderBox> buttons;

  Size size = Size.zero;

  bool oneLine = true;
}

/// How the words and their buttons stand together at one width.
class _Plan {
  final Map<CloudyWordsSpot, CloudyRoomRound> rooms = {};
  final Map<_On, _Set> sets = {};

  double get added =>
      rooms.values.fold(0, (sum, room) => sum + room.over + room.under);
}

/// The render object of a [CloudyWithButtons]. Internal.
class RenderCloudyWithButtons extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _ButtonData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _ButtonData>
    implements CloudyRests {
  RenderCloudyWithButtons._(this._owner, this._widget);

  @override
  double restsAt(double Function(RenderBox child) of) => of(_words);

  final _CloudyWithButtonsState _owner;
  _WithButtons _widget;

  final Set<RenderCloudyWordsPlace> _places = {};

  void _take(_WithButtons value) {
    final before = _widget;
    _widget = value;
    if (before.room == value.room &&
        before.textDirection == value.textDirection &&
        before.open == value.open &&
        before.first == value.first &&
        listEquals(before.there, value.there)) {
      return;
    }
    markNeedsLayout();
  }

  CloudyButtonRoom get _room => _widget.room;
  bool get _rtl => _widget.textDirection == TextDirection.rtl;
  RenderBox get _words => firstChild!;

  static _ButtonData _of(RenderBox button) => button.parentData! as _ButtonData;

  Iterable<RenderBox> get _buttons => getChildrenAsList().skip(1);

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ButtonData) child.parentData = _ButtonData();
  }

  @override
  void dropChild(RenderObject child) {
    (child.parentData as _ButtonData?)?.spot?.dispose();
    super.dropChild(child);
  }

  @override
  void dispose() {
    for (final button in _buttons) {
      _of(button).spot?.dispose();
    }
    super.dispose();
  }

  RenderBox? _at(CloudyWordsSpot spot) =>
      _places.where((place) => place.spot == spot).firstOrNull?.child;

  // How wide the text in [spot] is on one line; null when there is none.
  double? _wide(CloudyWordsSpot spot) =>
      _at(spot)?.getMaxIntrinsicWidth(double.infinity);

  double _high(CloudyWordsSpot spot) =>
      _at(spot)?.getMinIntrinsicHeight(double.infinity) ?? 0;

  // Between two buttons, and between the words and a button beside them.
  static const double _gap = CloudySpace.between;
  static const double _air = CloudySpace.nested;

  // From the last words to a line of buttons alone.
  double get _footGap => _at(CloudyWordsSpot.hint) != null
      ? _gap
      : _at(CloudyWordsSpot.second) != null
      ? _room.gap - _room.under
      : _room.gap - _room.level - _room.under;

  // Sets [buttons] in lines [width] wide.
  _Set _setIn(
    double width,
    List<RenderBox> buttons,
    Size Function(RenderBox) sizeOf, {
    bool places = false,
  }) {
    final set = _Set(buttons);
    final lines = <(List<RenderBox>, double)>[];
    var line = <RenderBox>[];
    var wide = 0.0;
    for (final button in buttons) {
      final own = sizeOf(button).width;
      if (line.isNotEmpty && wide + _gap + own > width + 0.01) {
        lines.add((line, wide));
        line = [];
        wide = 0;
      }
      wide += (line.isEmpty ? 0 : _gap) + own;
      line.add(button);
    }
    if (line.isNotEmpty) lines.add((line, wide));
    final broadest = lines.fold<double>(
      0,
      (most, line) => math.max(most, line.$2),
    );
    var top = 0.0;
    for (final (i, (line, wide)) in lines.indexed) {
      if (i > 0) top += _gap;
      final high = line.fold<double>(
        0,
        (most, button) => math.max(most, sizeOf(button).height),
      );
      var from = broadest - wide;
      for (final button in line) {
        final own = sizeOf(button);
        if (places) {
          _of(button).inLine = Offset(from, top + (high - own.height) / 2);
        }
        from += own.width + _gap;
      }
      top += high;
    }
    return set
      ..size = Size(broadest, top)
      ..oneLine = lines.length < 2;
  }

  /// Where everything goes in [width], told by nothing but the words' own
  /// widths and the size of each button.
  _Plan _planFor(
    double width,
    Size Function(RenderBox) sizeOf, {
    bool places = false,
  }) {
    final plan = _Plan();
    // What the buttons belong to is folded away.
    if (!_places.any((place) => place.spot == CloudyWordsSpot.foot)) {
      return plan;
    }
    final own = <RenderBox>[];
    final foots = <RenderBox>[];
    for (final (i, button) in _buttons.indexed) {
      if (!_widget.there[i]) continue;
      (i < _widget.first ? own : foots).add(button);
    }
    final CloudyButtonRoom(:edge, :top, :between, :under, :foot, :gap) = _room;
    final within = width - 2 * edge;
    if (own.isNotEmpty) {
      final set = _setIn(within, own, sizeOf, places: places);
      final on = set.oneLine ? _lineFor(width, set.size.width) : null;
      final reach = set.size.height / 2;
      switch (on) {
        case _On.first:
          final line = _high(CloudyWordsSpot.first);
          final past = math.max<double>(0, reach - line / 2);
          plan.sets[_On.first] = set;
          if (_room.lineIsRow) {
            plan.rooms[CloudyWordsSpot.first] = (
              over: past,
              under: past,
              end: set.size.width + _gap,
            );
          } else {
            final rest = _room.level + under + foot;
            plan.rooms[CloudyWordsSpot.top] = (
              over: math.max(0, past + edge - top),
              under: 0,
              end: 0,
            );
            plan.rooms[CloudyWordsSpot.foot] = (
              over: math.max(0, past + edge - rest),
              under: 0,
              end: 0,
            );
          }
        case _On.both:
          final lines =
              _high(CloudyWordsSpot.first) +
              between +
              _high(CloudyWordsSpot.second);
          final past = reach + edge - lines / 2;
          plan.sets[_On.both] = set;
          plan.rooms[CloudyWordsSpot.top] = (
            over: math.max(0, past - top),
            under: 0,
            end: 0,
          );
          plan.rooms[CloudyWordsSpot.foot] = (
            over: math.max(0, past - under - foot),
            under: 0,
            end: 0,
          );
        case _:
          foots.insertAll(0, own);
      }
    }
    final hint = _wide(CloudyWordsSpot.hint);
    if (foots.isEmpty) {
      if (hint != null) {
        plan.rooms[CloudyWordsSpot.hint] = (over: gap, under: 0, end: 0);
      }
      return plan;
    }
    final set = _setIn(within, foots, sizeOf, places: places);
    if (hint != null &&
        set.oneLine &&
        hint + _gap + set.size.width <= width + 0.01) {
      final past = math.max<double>(
        0,
        (set.size.height - _high(CloudyWordsSpot.hint)) / 2,
      );
      plan.sets[_On.hint] = set;
      plan.rooms[CloudyWordsSpot.hint] = (
        over: gap + past,
        under: past,
        end: set.size.width + _gap,
      );
      return plan;
    }
    if (hint != null) {
      plan.rooms[CloudyWordsSpot.hint] = (over: gap, under: 0, end: 0);
    }
    plan.sets[_On.foot] = set;
    plan.rooms[CloudyWordsSpot.foot] = (
      over: math.max(0, _footGap + set.size.height + edge - foot),
      under: 0,
      end: 0,
    );
    return plan;
  }

  // Where [wide] is free beside all of the words; null where it is not.
  _On? _lineFor(double width, double wide) {
    final first = _wide(CloudyWordsSpot.first);
    if (first == null || !_room.beside) return null;
    bool fits(double words, double kept) =>
        _room.lead + words + _air + wide + kept <= width + 0.01;
    final second = _wide(CloudyWordsSpot.second);
    if (second == null || _room.lineIsRow) {
      return fits(first, _kept) ? _On.first : null;
    }
    // What ends the first line has the corner a button would stand under.
    final free = _kept == _room.edge && fits(math.max(first, second), _kept);
    return free ? _On.both : null;
  }

  // From a button on the first line to the end edge.
  double get _kept {
    final ending = _at(CloudyWordsSpot.ending);
    // One that changes is as wide as it will be: a line it leaves no room on is
    // none to go to.
    final end = ending == null
        ? 0.0
        : _ahead(ending) ?? ending.getMaxIntrinsicWidth(double.infinity);
    return end > 0 ? end + _room.ending : _room.edge;
  }

  static double? _ahead(RenderObject at) {
    if (at case final CloudyRoomAhead room) return room.widthAhead;
    double? most;
    at.visitChildren((child) {
      if (_ahead(child) case final wide?) most = math.max(most ?? 0, wide);
    });
    return most;
  }

  double _widthIn(BoxConstraints constraints) => constraints.hasBoundedWidth
      ? constraints.maxWidth
      : computeMaxIntrinsicWidth(double.infinity);

  // Where [place] lies in this box by layout alone, whatever a finger does to
  // the part it is in.
  Offset _offsetOf(RenderObject place) {
    var offset = Offset.zero;
    for (var at = place; at != this; at = at.parent!) {
      if (at.parentData case final BoxParentData data) offset += data.offset;
    }
    return offset;
  }

  double? _within;
  _On? _was;

  @override
  void performLayout() {
    final width = _widthIn(constraints);
    final inner = BoxConstraints(maxWidth: math.max(0, width - 2 * _room.edge));
    for (final (i, button) in _buttons.indexed) {
      button.layout(inner, parentUsesSize: true);
      if (_widget.there[i] && _widget.open) _of(button).had = button.size;
    }
    final plan = _planFor(width, (button) => _of(button).had, places: true);
    invokeLayoutCallback<BoxConstraints>((_) {
      for (final place in _places) {
        place.room = plan.rooms[place.spot] ?? RenderCloudyWordsPlace._none;
      }
    });
    _words.layout(
      constraints.hasBoundedWidth
          ? BoxConstraints(
              minWidth: constraints.minWidth,
              maxWidth: constraints.maxWidth,
            )
          : BoxConstraints.tightFor(width: width),
      parentUsesSize: true,
    );
    _of(_words).offset = Offset.zero;
    size = constraints.constrain(_words.size);
    _laying = true;
    _stand(plan);
    _laying = false;
  }

  bool _laying = false;

  void _stand(_Plan plan) {
    final turned = _within != size.width;
    _within = size.width;
    final own = [_On.first, _On.both].where(plan.sets.containsKey).firstOrNull;
    final leaps = own != _was;
    _was = own;
    final standing = <RenderBox>{};
    for (final MapEntry(key: on, value: set) in plan.sets.entries) {
      final (end, top) = _cornerOf(on, set);
      for (final button in set.buttons) {
        standing.add(button);
        final data = _of(button);
        // Its end edge holds its place while its words change.
        final to = Offset(
          end + set.size.width - data.inLine.dx - data.had.width,
          top + data.inLine.dy,
        );
        final spot = data.spot ??= CloudySpot(_owner, _moved);
        if (!spot.stands || turned) {
          spot.stand(to);
        } else {
          spot.go(_owner.context, to, leaps: leaps);
        }
      }
    }
    for (final button in _buttons) {
      if (!standing.contains(button)) _of(button).spot?.stands = false;
    }
    _put();
  }

  // How far it keeps ahead: the way it takes to get up to speed, and the bit by
  // which a thing shows before all of it fits.
  static const double _lead = 24;

  // How far the end of [set] is from the end edge, and its upper edge.
  (double, double) _cornerOf(_On on, _Set set) {
    final edge = _room.edge;
    RenderCloudyWordsPlace place(CloudyWordsSpot spot) =>
        _places.firstWhere((place) => place.spot == spot);
    double middle(CloudyWordsSpot spot) {
      final line = place(spot);
      return _offsetOf(line).dy + line.room.over + line._laid.height / 2;
    }

    double on_(CloudyWordsSpot spot) => middle(spot) - set.size.height / 2;
    switch (on) {
      case _On.first:
        // What ends the line can be on its way: the button keeps beside it,
        // and ahead of what comes there.
        final ending = _places
            .where((place) => place.spot == CloudyWordsSpot.ending)
            .firstOrNull;
        final now = ending?._laid.width ?? 0;
        final ahead = ending == null ? null : _ahead(ending);
        final wide = ahead != null && ahead > now
            ? math.min(ahead, now + _lead)
            : now;
        return (
          wide > 0 ? math.max(edge, wide + _room.ending) : edge,
          on_(CloudyWordsSpot.first),
        );
      case _On.both:
        double half(CloudyWordsSpot spot) => place(spot)._laid.height / 2;
        const over = CloudyWordsSpot.first;
        const under = CloudyWordsSpot.second;
        final from = middle(over) - half(over);
        final to = middle(under) + half(under);
        return (edge, (from + to - set.size.height) / 2);
      case _On.hint:
        return (edge, on_(CloudyWordsSpot.hint));
      case _On.foot:
        return (edge, _offsetOf(place(CloudyWordsSpot.foot)).dy + _footGap);
    }
  }

  void _put() {
    for (final button in _buttons) {
      final data = _of(button);
      final spot = data.spot;
      if (spot == null) continue;
      final Offset(dx: aside, dy: top) = spot.at;
      data.offset = Offset(
        _rtl ? aside : size.width - aside - data.had.width,
        top,
      );
    }
  }

  void _moved() {
    // A layout that moves one paints it anyway.
    if (_laying) return;
    _put();
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  // How much of a button shows in a room that is still too low for it.
  double _seen(RenderBox button) {
    final data = _of(button);
    final spot = data.spot;
    if (spot == null) return 0;
    final low = data.offset.dy + data.had.height;
    final open = ((size.height - low + _late) / _late).clamp(0.0, 1.0);
    return open * spot.seen * _shareOf;
  }

  // The last px of the room's way in which a button comes.
  static const double _late = 10;

  // The share of its height the room round the words' foot has now.
  double get _shareOf {
    final foot = _places
        .where((place) => place.spot == CloudyWordsSpot.foot)
        .firstOrNull;
    if (foot == null) return 1;
    var share = 1.0;
    for (RenderObject at = foot; at != this;) {
      final above = at.parent!;
      if (above is CloudyShares) {
        share *= (above as CloudyShares).shareOf(at).clamp(0.0, 1.0);
      }
      at = above;
    }
    return share;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    context.paintChild(_words, offset);
    for (final button in _buttons) {
      final data = _of(button);
      final at = offset + data.offset;
      final alpha = (_seen(button) * 255).round();
      if (alpha == 0) continue;
      if (alpha == 255) {
        context.paintChild(button, at);
      } else if (button.needsCompositing) {
        context.pushOpacity(
          at,
          alpha,
          (context, at) => context.paintChild(button, at),
        );
      } else {
        // One on its way out takes no room by now, and has its size still.
        context.canvas.saveLayer(
          (at & data.had).inflate(_ring),
          Paint()..color = Color.fromARGB(alpha, 0, 0, 0),
        );
        context.paintChild(button, at);
        context.canvas.restore();
      }
    }
  }

  // How far a focus ring stands out of its button.
  static const double _ring = 6;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  double computeMinIntrinsicWidth(double height) => _buttons.fold(
    _words.getMinIntrinsicWidth(height),
    (most, button) => math.max(
      most,
      button.getMinIntrinsicWidth(double.infinity) + 2 * _room.edge,
    ),
  );

  // Everything on its first line.
  @override
  double computeMaxIntrinsicWidth(double height) {
    var own = 0.0;
    var foot = 0.0;
    for (final (i, button) in _buttons.indexed) {
      if (!_widget.there[i]) continue;
      final wide = button.getMaxIntrinsicWidth(double.infinity) + _gap;
      i < _widget.first ? own += wide : foot += wide;
    }
    final words = _words.getMaxIntrinsicWidth(height);
    return [
      words,
      if (own > 0)
        _room.lead +
            math.max(
              _wide(CloudyWordsSpot.first) ?? 0,
              _wide(CloudyWordsSpot.second) ?? 0,
            ) +
            own +
            _kept -
            _gap +
            _air,
      if (foot > 0) (_wide(CloudyWordsSpot.hint) ?? -_gap) + foot + _room.edge,
    ].fold(0, math.max);
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final width = _widthIn(constraints);
    final inner = BoxConstraints(maxWidth: math.max(0, width - 2 * _room.edge));
    final plan = _planFor(width, (button) => button.getDryLayout(inner));
    final words = _words.getDryLayout(BoxConstraints(maxWidth: width));
    return constraints.constrain(
      Size(math.max(words.width, constraints.minWidth), words.height) +
          Offset(0, plan.added),
    );
  }

  double _tall(double width) {
    final within = math.max<double>(0, width - 2 * _room.edge);
    Size sizeOf(RenderBox button) {
      final wide = math.min(
        button.getMaxIntrinsicWidth(double.infinity),
        within,
      );
      return Size(wide, button.getMinIntrinsicHeight(wide));
    }

    return _words.getMinIntrinsicHeight(width) + _planFor(width, sizeOf).added;
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _tall(width.isFinite ? width : computeMaxIntrinsicWidth(double.infinity));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      _words.getDistanceToActualBaseline(baseline);
}
