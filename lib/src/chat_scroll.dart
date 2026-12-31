// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The machine under the chat view: a lazy column that is laid out from the line
// that is read, not from its start. Whatever comes, grows or leaves elsewhere
// changes how far the column reaches, never where that line stands, so no
// scroll offset is ever corrected and a drag or a fling goes on through it.
// Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;
import 'dart:ui' show BoxHeightStyle;

import 'package:cloudy_xui/src/caret_act.dart' show CloudyCaretAct;
import 'package:cloudy_xui/src/flight.dart' show CloudyFlightChat;
import 'package:cloudy_xui/src/foundations.dart';
import 'package:cloudy_xui/src/keeper.dart';
import 'package:cloudy_xui/src/list_end.dart';
import 'package:cloudy_xui/src/moving.dart' show cloudyPaintSoft;
import 'package:cloudy_xui/src/typing_bubble.dart';
import 'package:cloudy_xui/src/words_ground.dart' show RenderCloudyWordsGround;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Where the chat is on its way to.
@immutable
sealed class CloudyChatGoal {
  const CloudyChatGoal();
}

/// The end; [taken] when the chat goes along with something that grows, and
/// then never past a line nobody has seen yet; [sent] when a message just sent
/// makes its room there, and the chat goes up as fast as that flies.
class CloudyChatEnd extends CloudyChatGoal {
  /// Constructs the goal.
  const CloudyChatEnd({this.taken = false, this.sent = false});

  /// Whether nobody asked for it.
  final bool taken;

  /// Whether it is for a message just sent.
  final bool sent;
}

/// The row [id] at the top; [sent] when it is a message just sent, which
/// leaves room under it for an answer.
class CloudyChatRow extends CloudyChatGoal {
  /// Constructs the goal.
  const CloudyChatRow(this.id, {this.sent = false});

  /// The row's id.
  final Object id;

  /// Whether it is a sent message.
  final bool sent;
}

/// What a hand has just opened in the row [id]: as much of it in sight as
/// there is room for under the line that was touched.
class CloudyChatOpened extends CloudyChatGoal {
  /// Constructs the goal.
  const CloudyChatOpened(this.id, {required this.line, required this.was});

  /// The row's id.
  final Object id;

  /// Where in the row the touched line begins.
  final double line;

  /// The row's height before.
  final double was;
}

/// Makes the chat's own scroll position.
class CloudyChatScrollController extends ScrollController {
  /// Constructs the controller.
  CloudyChatScrollController() : super(keepScrollOffset: false);

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => CloudyChatPosition(
    physics: physics,
    context: context,
    oldPosition: oldPosition,
  );
}

/// The chat's scroll position. Its pixels only say how far a hand or a run has
/// moved the column; they have no start they count from.
class CloudyChatPosition extends ScrollPositionWithSingleContext
    implements CloudyKeepsPlace {
  /// Constructs the position.
  CloudyChatPosition({
    required super.physics,
    required super.context,
    super.oldPosition,
  }) : super(keepScrollOffset: false);

  late final CloudyEnd _end = CloudyEnd.of(context);

  /// How far a pull has brought the chat past an end; less than 0 at its foot.
  double get out => _end.out;

  /// Whether the chat moves by itself now.
  CloudyChatGoal? get goal => switch (activity) {
    final _Run run => run.goal,
    _ => null,
  };

  // The column is laid out round the line that is read, so new extents never
  // call for another offset.
  @override
  bool correctForNewDimensions(
    ScrollMetrics oldPosition,
    ScrollMetrics newPosition,
  ) => true;

  @override
  double applyBoundaryConditions(double value) =>
      activity is _Run ? 0 : super.applyBoundaryConditions(value);

  // A tab came back: the time it was away is no step of the way.
  void _back() {
    if (activity case final _Run run) run.restart();
  }

  /// Sets out for [goal] on [spring], at the speed the column has; one with a
  /// [push] sets out no slower than at that, up, and with this very frame.
  void run(
    CloudyChatGoal goal,
    RenderCloudyChat chat,
    SpringDescription spring, {
    double push = 0,
  }) {
    final speed = activity?.velocity ?? 0;
    // It is no pull any more.
    _end.out = 0;
    beginActivity(
      push == 0
          ? _Run(this, goal, chat, spring, speed)
          : _Run(
              this,
              goal,
              chat,
              spring,
              math.min(speed, -push),
              since: SchedulerBinding.instance.currentFrameTimeStamp,
            ),
    );
  }

  // Takes the message just sent to the top as fast as it flies there.
  void _hurry(RenderCloudyChat chat) {
    if (activity case final _Run run) {
      final left = chat.leftTo(run.goal);
      if (run.goal case CloudyChatRow(sent: true) when left != null) {
        run._speed = math.min(run._speed, -CloudyMotion.followsSpeed * left);
      }
    }
  }

  /// Whether anything moves the chat now: a finger, its fling, or a run.
  bool get moving => activity?.isScrolling ?? false;

  void _arrived(_Run run) {
    if (!identical(activity, run)) return;
    run.chat._isThere(run.goal);
    goIdle();
  }
}

/// The chat on its way. In every frame it asks how far it still is, so its
/// goal may move while it runs: it goes on from its place at its speed.
class _Run extends ScrollActivity {
  _Run(
    // The base calls its own private.
    // ignore: matching_super_parameters
    CloudyChatPosition super.delegate,
    this.goal,
    this.chat,
    this.spring,
    this._speed, {
    this._since,
  }) {
    _ticker = delegate.context.vsync.createTicker(_tick)..start();
  }

  // The frame it set out with; null for one that does so with its first tick,
  // which is a frame later.
  Duration? _since;

  CloudyChatGoal goal;
  final RenderCloudyChat chat;
  SpringDescription spring;
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  // In the position's own direction, px a second.
  double _speed;

  @override
  CloudyChatPosition get delegate => super.delegate as CloudyChatPosition;

  // Going along it sees no further than this, in px, so its speed has a bound:
  // a table that comes whole goes by as calmly as a few lines. Whoever writes
  // faster than that is still kept up with.
  static const double _sees = 150;

  // So near to the end that somebody asked for, the chat goes along again.
  static const double _nearly = 24;
  bool _near = false;

  void _tick(Duration elapsed) {
    if (_since case final since?) {
      _last =
          elapsed - (SchedulerBinding.instance.currentFrameTimeStamp - since);
      _since = null;
    }
    final seconds = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    if (seconds <= 0) return;
    if (_taken && !chat._follows) return delegate._arrived(this);
    final left = chat.leftTo(goal);
    if (left == null) return chat._lost(goal);
    if (!_near && !_taken && left >= 0 && left < _nearly) {
      if (goal case CloudyChatEnd(:final sent)) {
        _near = true;
        // What waits under a message just sent rides up with that.
        if (!sent) goal = const CloudyChatEnd(taken: true);
        spring = CloudyMotion.follows;
        delegate.context.setIgnorePointer(shouldIgnorePointer);
      }
    }
    if (_taken) return _goAlong(left, seconds);
    final way = SpringSimulation(spring, left, 0, _speed);
    final still = way.x(seconds);
    _speed = way.dx(seconds);
    final there = still.abs() < 0.3 && _speed.abs() < 12;
    _go(left - still, there: there && !chat._restMoves(goal), left);
  }

  void _go(double by, double left, {required bool there}) {
    delegate.setPixels(delegate.pixels - (there ? left : by));
    if (there) delegate._arrived(this);
  }

  // From rest the chat takes to the speed of words that are written over this
  // time, in seconds: those come to the edge of the window at full speed.
  static const double _heeds = 0.12;
  late double _knows = _speed == 0 && chat._column.writes() ? 0 : 1;

  // The spring lies between the chat and the end, whatever speed that goes
  // away with. The chat only ever goes up.
  void _goAlong(double left, double seconds) {
    _knows = math.min(1, _knows + seconds / _heeds);
    final pace = chat._pace * _knows;
    final sees = math.min(left, math.max(_sees, left / 2));
    final way = SpringSimulation(spring, sees, 0, _speed + pace);
    final still = way.x(seconds);
    // Never past the end, but for what that is about to go by itself. Under
    // words the next ones take that room, and a stop would be seen. The room
    // of a sent message is there to be gone to.
    final room = chat._room ?? 0;
    final most = chat._column.writes()
        ? double.infinity
        : (room > chat._way ? left : left + math.min(0, chat._past)) +
              pace * seconds;
    final by = math.max<double>(
      0,
      math.min(sees - still + pace * seconds, most),
    );
    _speed = by == 0 ? 0 : math.min(0, way.dx(seconds) - pace);
    _go(by, left, there: still.abs() < 0.3 && _speed.abs() < 12 && pace == 0);
  }

  bool get _taken => switch (goal) {
    CloudyChatEnd(:final taken) => taken,
    _ => false,
  };

  // A row pressed while the chat is taken along is pressed; one that flies by
  // on a way somebody asked for is not.
  @override
  bool get shouldIgnorePointer => switch (goal) {
    CloudyChatEnd(:final taken) => !taken && !_near,
    CloudyChatRow() => true,
    CloudyChatOpened() => false,
  };

  @override
  bool get isScrolling => true;

  @override
  double get velocity => _speed;

  // A tab came back: the time it was away is no step of the way.
  void restart() {
    if (!_ticker.isActive) return;
    _ticker.stop();
    _last = Duration.zero;
    _since = null;
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    // A finger may stop it between two frames, and the chat is then not where
    // it said it was going.
    chat._left = goal;
    if (chat.attached) chat.markNeedsLayout();
    super.dispose();
  }
}

typedef _Down = ({double down, bool folds, bool atOnce});

enum _Edge { older, below }

/// The column of the chat inside its scrollable.
class CloudyChatColumn extends RenderObjectWidget {
  /// Constructs the column.
  const CloudyChatColumn({
    required this.position,
    required this.count,
    required this.heard,
    required this.idAt,
    required this.builder,
    required this.gapBefore,
    required this.padding,
    required this.still,
    required this.runs,
    required this.veil,
    required this.vsync,
    required this.onLaid,
    required this.onSight,
    required this.writtenIn,
    required this.writes,
    super.key,
    this.sentAtEnd = false,
    this.startAt,
    this.older,
    this.below,
    this.typing,
  });

  /// The bubble [below] is, while somebody types.
  final CloudyTypingBubble? typing;

  /// Whether a message just sent goes to the end like any other, and not to the
  /// top with room under it.
  final bool sentAtEnd;

  /// The scrollable's position.
  final CloudyChatPosition position;

  /// How many rows there are.
  final int count;

  /// How many of them were heard. The others wait under [below].
  final int heard;

  /// The id of the row at an index.
  final Object Function(int index) idAt;

  /// Builds the row at an index.
  final IndexedWidgetBuilder builder;

  /// The room over the row at an index; not asked for the first.
  final double Function(int index) gapBefore;

  /// The room round the rows.
  final EdgeInsets padding;

  /// Whether nothing may travel.
  final bool still;

  /// Whether its clocks run: a tab beside this one is not a step of their way.
  final bool runs;

  /// How much of the column is seen.
  final ValueListenable<double> veil;

  /// Ticks what glides in the column.
  final TickerProvider vsync;

  /// Runs in every layout, at its end.
  final VoidCallback onLaid;

  /// Runs when the drawn ends or the visibility of the whole layer may change.
  final VoidCallback onSight;

  /// The words in a row that are being written now; null for none.
  final RenderBox? Function(Element row) writtenIn;

  /// Whether words are still being written, though no more may come.
  final ValueGetter<bool> writes;

  /// The row the chat opens on; null opens at the end.
  final Object? startAt;

  /// What stands over the first row.
  final Widget? older;

  /// What stands under the last row that was heard.
  final Widget? below;

  /// Whether the column holds anything.
  bool get isEmpty => count == 0 && older == null && below == null;

  int get _first => older == null ? 0 : -1;
  int get _last => below == null ? count - 1 : count;

  // Places count [below] in, where the app's rows do not.
  int _item(int place) => below != null && place > heard ? place - 1 : place;

  Object _id(int place) => switch (place) {
    -1 => _Edge.older,
    final i when below != null && i == heard => _Edge.below,
    final i => idAt(_item(i)),
  };

  bool _waits(int place) => place >= 0 && _item(place) >= heard;

  double _gap(int index) {
    if (index == _first) return 0;
    if (below != null && index == heard) {
      return switch (typing?.joinsAbove) {
        null => CloudySpace.part,
        true => CloudySpace.joined,
        false => CloudySpace.speaker,
      };
    }
    final item = _item(index);
    // The first one, under older messages or under what stands [below].
    if (item == 0) {
      return index == 0 ? CloudySpace.speaker : CloudySpace.part;
    }
    return gapBefore(item);
  }

  // Never higher than the row it parts: one with nothing to show yet moves
  // nothing, and its gap grows in with it.
  double _over(_Row row) => math.min(_gap(row.index), row.height);

  Widget _row(Object id, int index, _ChatElement chat) => AutomaticKeepAlive(
    key: PageStorageKey<Object>(id),
    child: RepaintBoundary(
      child: switch (id) {
        _Edge.older => older,
        _Edge.below => below,
        _ => _Item(chat, id: id, index: _item(index), builder: builder),
      },
    ),
  );

  @override
  RenderObjectElement createElement() => _ChatElement(this);

  @override
  RenderCloudyChat createRenderObject(BuildContext context) =>
      RenderCloudyChat._(context as _ChatElement).._take(this);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyChat renderObject,
  ) => renderObject._take(this);
}

/// The app's row. One that is on its way out has no index any more: whatever
/// makes it build again then, it shows what it showed last.
class _Item extends StatefulWidget {
  const _Item(
    this.chat, {
    required this.id,
    required this.index,
    required this.builder,
  });

  final _ChatElement chat;
  final Object id;
  final int index;
  final IndexedWidgetBuilder builder;

  @override
  State<_Item> createState() => _ItemState();
}

class _ItemState extends State<_Item> {
  Widget _shown = const SizedBox.shrink();

  @override
  Widget build(BuildContext context) {
    final _Item(:chat, :id, :index, :builder) = widget;
    final now = chat.widget;
    if (index >= now.count || now.idAt(index) != id) return _shown;
    return _shown = builder(context, index);
  }
}

class _ChatElement extends RenderObjectElement {
  _ChatElement(CloudyChatColumn super.widget);

  final Map<Object, Element> _rows = {};
  final Set<Object> _stale = {};

  @override
  CloudyChatColumn get widget => super.widget as CloudyChatColumn;

  @override
  RenderCloudyChat get renderObject => super.renderObject as RenderCloudyChat;

  // The rows are built anew in the layout that needs them, not here: one that
  // has left the screen by then is not.
  @override
  void update(CloudyChatColumn newWidget) {
    super.update(newWidget);
    _stale.addAll(_rows.keys);
    renderObject._changed();
  }

  @override
  void performRebuild() {
    super.performRebuild();
    _stale.addAll(_rows.keys);
    renderObject.markNeedsLayout();
  }

  void obtain(Object id, int index) {
    final old = _rows[id];
    if (!_stale.remove(id) && old != null) return;
    owner!.buildScope(this, () {
      final row = updateChild(old, widget._row(id, index, this), id);
      if (row != null) _rows[id] = row;
    });
  }

  void drop(List<Object> ids) {
    owner!.buildScope(this, () {
      for (final id in ids) {
        _stale.remove(id);
        updateChild(_rows.remove(id), null, null);
      }
    });
  }

  @override
  void visitChildren(ElementVisitor visitor) => _rows.values.forEach(visitor);

  @override
  void forgetChild(Element child) {
    _rows.remove(child.slot);
    super.forgetChild(child);
  }

  @override
  void insertRenderObjectChild(RenderBox child, Object slot) =>
      renderObject._insert(child, slot);

  @override
  void moveRenderObjectChild(RenderBox child, Object oldSlot, Object newSlot) {
    assert(false, 'a row keeps its id');
  }

  @override
  void removeRenderObjectChild(RenderBox child, Object slot) =>
      renderObject._remove(child, slot);
}

class _RowData extends BoxParentData with KeepAliveParentDataMixin {
  @override
  bool keptAlive = false;
}

/// One row as it was last laid out.
class _Row {
  _Row(this.id, this.index, this.box);

  final Object id;
  int index;
  final RenderBox box;

  /// Its top in the window, without [nudge].
  double y = 0;
  double height = 0;

  /// How far from its place it still is, and how fast that changes.
  double nudge = 0;
  double nudgeSpeed = 0;

  /// How far over its place it stands because the chat has yet to go up by that
  /// much, or under it because the chat has gone up for a line that is still to
  /// come: to the reader it stands still.
  double ahead = 0;

  /// How much of it is seen.
  double seen = 1;
  double seenSpeed = 0;

  /// Whether it came between others that were there, until it is all there;
  /// and whether it waits for what leaves the same place.
  bool came = false;
  bool waits = false;

  /// How far off its place it stood when another row changed sides with it: it
  /// goes there and comes here, and never runs through the other.
  double? passes;

  /// Whether it holds the bubble of somebody who types, and where that was
  /// painted last.
  bool types = false;
  Rect? bubble;

  /// Once it leaves: the rows it stood between.
  _Row? over;
  _Row? under;

  /// How strong it is drawn. What leaves is gone before what takes its place
  /// can be read.
  double strength({required bool leaving}) => passes != null
      ? (2 * seen - 1).abs().clamp(0.0, 1.0)
      : (leaving || waits ? 2 * seen - 1 : seen).clamp(0.0, 1.0);

  /// The frame its height last changed in.
  Duration grewAt = Duration.zero;

  /// How far behind the others it stays while the chat is pulled past an end.
  double part = 0;

  double get bottom => y + height;
  double get stoodAt => y + nudge - ahead + (seen < 0.5 ? passes ?? 0 : 0);
  double get drawnAt => stoodAt + part;
}

/// A line in a row: the smallest box it lies in, the boxes round that one, and
/// where each stood in the row.
class _Read {
  _Read(this.row, this.height, this.boxes);

  final Object row;

  /// The row's height.
  final double height;

  /// The smallest box last.
  final List<(RenderBox, double)> boxes;
}

/// The render object of the chat's column.
class RenderCloudyChat extends RenderBox
    implements RenderAbstractViewport, CloudyFlightChat, CloudyTypingChat {
  RenderCloudyChat._(this._element);

  @override
  bool get landsOnBox => _column.sentAtEnd;

  @override
  double lowers(double by) {
    if (!_column.sentAtEnd || !_lastIn || !_follows) return 0;
    // With room left under it the page comes down as well.
    final goal = _position.goal;
    if (goal is CloudyChatEnd && goal.sent) {
      final left = leftTo(goal)!;
      if (left < 0) return by - left;
    }
    if (!_along) return 0;
    // A page that is hardly full comes down to its top and no further.
    return _firstIn
        ? math.min(by, math.max(0, math.max(0, _way) - _start))
        : by;
  }

  @override
  void setsOutOver() => _position._hurry(this);

  final _ChatElement _element;
  late CloudyChatColumn _column;
  final Map<Object, RenderBox> _boxes = {};

  // The rows of the last layout, by index, and those that are leaving.
  List<_Row> _rows = [];
  final List<_Row> _ghosts = [];

  // A jump too far to lay out the way shows two places of the chat at once,
  // cut from each other at a line that goes by with them: on one side the rows
  // it left, on the other those round its goal.
  List<_Row> _away = [];
  double? _seam;
  bool _seamDown = false;

  Iterable<_Row> get _all => _rows.followedBy(_ghosts).followedBy(_away);

  double _pixels = 0;
  double _view = 0;
  double _low = double.negativeInfinity;
  double _high = double.infinity;
  bool _placed = false;
  bool _itemsChanged = false;

  void _take(CloudyChatColumn column) {
    final old = _placedOnce ? _column : null;
    _placedOnce = true;
    _column = column;
    if (old != null && attached) {
      if (!identical(old.position, column.position)) {
        _leave(old.position);
        _join(column.position);
        _pixels += column.position.pixels - old.position.pixels;
      }
      if (!identical(old.veil, column.veil)) {
        old.veil.removeListener(markNeedsPaint);
        column.veil.addListener(markNeedsPaint);
      }
    }
    final was = _runs;
    _runs = column.runs;
    if (!was && _runs) _back();
    markNeedsLayout();
  }

  // Whether the clocks run; a tab beside this one stops them.
  bool _runs = true;

  // The clocks start again where they stood: the time away is not their way.
  void _back() {
    _position._back();
    final stir = _stir;
    if (stir != null && stir.isActive) {
      stir.stop();
      _stirred = Duration.zero;
      stir.start();
    }
  }

  bool _placedOnce = false;

  void _join(CloudyChatPosition position) => position
    ..addListener(markNeedsLayout)
    ..isScrollingNotifier.addListener(_rests);

  void _leave(CloudyChatPosition position) => position
    ..removeListener(markNeedsLayout)
    ..isScrollingNotifier.removeListener(_rests);

  // A hand that has come back to the end leaves the chat a little off it.
  void _rests() {
    if (_position.moving || !_follows) return;
    SchedulerBinding.instance.schedulerPhase ==
            SchedulerPhase.persistentCallbacks
        ? _again()
        : markNeedsLayout();
  }

  void _changed() {
    _itemsChanged = true;
    markNeedsLayout();
  }

  void _insert(RenderBox child, Object id) {
    adoptChild(child);
    _boxes[id] = child;
  }

  void _remove(RenderBox child, Object id) {
    if (identical(_boxes[id], child)) _boxes.remove(id);
    dropChild(child);
  }

  @override
  void setupParentData(RenderObject child) {
    if (child.parentData is! _RowData) child.parentData = _RowData();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    for (final box in _boxes.values) {
      box.attach(owner);
    }
    _join(_column.position);
    _column.veil.addListener(markNeedsPaint);
    _startStir();
  }

  @override
  void detach() {
    _leave(_column.position);
    _column.veil.removeListener(markNeedsPaint);
    _stir?.dispose();
    _stir = null;
    super.detach();
    for (final box in _boxes.values) {
      box.detach();
    }
  }

  @override
  void redepthChildren() => _boxes.values.forEach(redepthChild);

  @override
  void visitChildren(RenderObjectVisitor visitor) =>
      _boxes.values.forEach(visitor);

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    for (final row in _rows) {
      visitor(row.box);
    }
  }

  @override
  bool get isRepaintBoundary => true;

  // -- what the chat is asked -----------------------------------------------

  CloudyChatPosition get _position => _column.position;

  double get _top => _column.padding.top;

  // The rows stand where they were laid out; a move since then is not in yet.
  double get _pending => _position.pixels - _pixels;

  _Row? _rowOf(Object? id) {
    if (id == null) return null;
    for (final row in _rows) {
      if (row.id == id) return row;
    }
    return null;
  }

  bool get _firstIn => _rows.isNotEmpty && _rows.first.index == _column._first;
  bool get _lastIn => _rows.isNotEmpty && _rows.last.index == _column._last;

  double get _start => _rows.first.y - _top;
  double get _end => _rows.last.bottom + _column.padding.bottom;

  /// Whether the end of the chat is in sight, or the chat goes along with it or
  /// is on its way there.
  bool get atEnd =>
      _rows.isEmpty ||
      _follows ||
      _lastIn && _end <= _view + _near ||
      switch (_wanted ?? _position.goal) {
        CloudyChatEnd() || CloudyChatRow(sent: true) => true,
        _ => false,
      };

  // Less than half a line under the edge still counts as the end, and so does
  // whatever comes there while the chat is pulled past it.
  double get _near => _position.out < 0 ? double.infinity : 8;

  /// Whether something came under what was seen of the end.
  bool get newBelow {
    if (atEnd || _column.heard == 0) return false;
    final seen = _seenEnd;
    if (seen == null) return true;
    if (_column.idAt(_column.heard - 1) != seen.id) return true;
    final row = _rowOf(seen.id);
    return row != null && row.height > seen.height + 1;
  }

  /// Whether any of the row [id] is in sight.
  bool inSight(Object id) {
    final row = _rowOf(id);
    return row != null && row.drawnAt < _view && row.drawnAt + row.height > 0;
  }

  /// Whether the row [over] is the row [row] or stands over it.
  bool isOver(Object over, Object row) {
    final at = _indexOf(row, _column.count - 1);
    final its = at == null ? null : _indexOf(over, at);
    return its != null && its <= at!;
  }

  /// Whether a [place] in [box] lies behind what stands under the rows, and the
  /// chat is about to bring it out from there.
  bool hides(RenderBox box, Rect place) {
    if (_column.still || _whole || !_goesAlong || !_lastIn) return false;
    if (_way <= _hair) return false;
    final foot = _rowOf(_Edge.below);
    final end = foot == null
        ? _view - _column.padding.bottom
        : foot.drawnAt - _column._over(foot);
    final at = MatrixUtils.transformRect(box.getTransformTo(this), place);
    return at.bottom > end + _hair;
  }

  // So little under an edge is not seen to be cut.
  static const double _hair = 5;

  /// The ids of the first and the last row in sight.
  (Object?, Object?) get sight {
    Object? first;
    Object? last;
    for (final row in _rows) {
      if (row.y >= _view || row.bottom <= 0) continue;
      first ??= row.id;
      last = row.id;
    }
    return (first, last);
  }

  /// The last of the rows that were heard, [many] at the most, as far as they
  /// are built.
  Iterable<Element> lastHeard(int many) => [
    for (var i = _column.heard - 1; i >= 0 && i >= _column.heard - many; i--)
      ?_element._rows[_column.idAt(i)],
  ];

  /// The index of the first row laid out; null with none.
  int? get firstIndex => _rows.isEmpty ? null : _rows.first.index;

  // -- the goals --------------------------------------------------------------

  /// The message the reader sent last: it keeps the room for an answer.
  Object? get sent => _sent;
  Object? _sent;
  Object? _sentBefore;

  // Where a message that has just joined goes. Between people that is the end,
  // and none keeps any room. One that waits to be heard stands at the end too,
  // and the message before it keeps the room for its answer.
  void _placeSent() {
    if (_wanted case CloudyChatRow(:final id, sent: true)) {
      final at = _indexOf(id, _column.count - 1);
      if (at == null) return;
      if (_column.sentAtEnd) {
        _sent = null;
        // Its writer has read it, however long it is.
        _seenEnd = _seenNext = null;
        // Where nothing travels, and it stands there already, the page need not
        // be seen anew for it.
        _wanted = CloudyChatEnd(taken: _column.still && _along, sent: true);
      } else if (_column._waits(at)) {
        _sent = _sentBefore;
        _wanted = const CloudyChatEnd();
      }
    }
  }

  CloudyChatGoal? _wanted;
  ({Object id, double y, bool bottom, CloudyChatGoal goal, bool down})? _leap;

  /// Goes to [goal], once its row is there.
  void goTo(CloudyChatGoal goal) {
    if (goal case CloudyChatRow(:final id, sent: true) when id != _sent) {
      _sentBefore = _sent;
      _sent = id;
    }
    _wanted = goal;
    _sinks = false;
    switch (goal) {
      case CloudyChatEnd():
        _follows = true;
        // Whoever asks for the end knows that there is more.
        _seenEnd = _seenNext = null;
      case CloudyChatRow(sent: true):
        _follows = true;
      case _:
        _letsGo();
    }
    _whole = false;
    markNeedsLayout();
  }

  // Rows that came between have pushed the goal out of reach.
  void _lost(CloudyChatGoal goal) {
    if (_leap == null && _wanted == null) goTo(goal);
  }

  // A sent message rests at the top; of a long one only its end is seen, so
  // half the window stays free for the answer. While the keyboard and the box
  // still give room back that is half of the window as it is without them, or
  // the message would rise too far and sink again.
  double _restAt(double view, _Row row, {required bool sent}) {
    if (!sent) return _top;
    return _restIn(_opens ? _tallest : view, row);
  }

  double _restOf(_Row row, {required bool sent}) =>
      _restAt(_view, row, sent: sent);

  double _restIn(double view, _Row row) =>
      math.min(_top, view / 2 - row.height);

  // The frame's time while one runs; the last layout's between them, where a
  // pointer event may ask.
  Duration get _now =>
      SchedulerBinding.instance.schedulerPhase == SchedulerPhase.idle
      ? _reachedAt
      : SchedulerBinding.instance.currentFrameTimeStamp;

  bool get _opens => _now - _openedAt < _stillOpens;

  // Whether that rest is about to be another one: nobody has arrived there.
  bool _restMoves(CloudyChatGoal goal) {
    if (goal is! CloudyChatRow || !goal.sent || !_opens) return false;
    final row = _rowOf(goal.id);
    return row != null && _restIn(_tallest, row) != _restIn(_view, row);
  }

  double _tallest = 0;
  Duration _openedAt = const Duration(days: -1);
  static const Duration _stillOpens = Duration(milliseconds: 80);

  // Where the end will stand once [row] and those under it have the heights
  // they are heading for.
  double _endRest(_Row row) {
    var y = row.y + cloudyRestsAt(row.box);
    for (final under in _rows) {
      if (under.index <= row.index) continue;
      final rest = cloudyRestsAt(under.box);
      y += math.min(_column._gap(under.index), rest) + rest;
    }
    return y + _column.padding.bottom;
  }

  /// How far the column still has to go up for [goal]; null while its row is
  /// not laid out.
  double? leftTo(CloudyChatGoal goal) {
    if (_rows.isEmpty) return null;
    switch (goal) {
      case CloudyChatEnd(:final taken):
        if (taken) {
          return _way.isFinite ? math.max(_way, _room ?? 0) + _pending : null;
        }
        if (!_lastIn) return null;
        var left = _end - _view;
        if (_room case final room?) left = math.max(left, room);
        if (_firstIn) left = math.max(left, math.min(0, _start));
        return left + _pending;
      case CloudyChatRow(:final id, :final sent):
        final row = _rowOf(id);
        if (row == null) return null;
        var left = row.y - _restOf(row, sent: sent);
        if (!sent) {
          if (_lastIn) {
            final end = _endRest(row) - _view;
            final room = _room;
            left = math.min(left, room == null ? end : math.max(end, room));
          }
          if (_firstIn) left = math.max(left, math.min(0, _start));
        }
        return left + _pending;
      case CloudyChatOpened(:final id, :final line, :final was):
        final row = _rowOf(id);
        final foot = _handFoot;
        if (row == null || foot == null && row.height <= was) return 0;
        final top = row.y + line;
        final under =
            top + CloudyControls.row + (row.height - was) + CloudySpace.text;
        // Whoever stood at the end sees all of it, a button at its foot too.
        final to = foot == null ? under : row.bottom + foot;
        final left = math.min(to - _view, top - _top);
        return math.max(0, left + _pending);
    }
  }

  // How far the column may go up for the sent message to stand at its rest;
  // null without one in reach.
  double? get _toRest {
    final row = _rowOf(_sent);
    return row == null ? null : row.y - _restOf(row, sent: true);
  }

  // The same while there is room under it for its answer: null once that has
  // filled it, whatever gets lower later.
  double? get _room => _sent == _filled ? null : _toRest;

  // The sent message whose answer has filled its room.
  Object? _filled;

  // Where the first line begins that came after the end was last seen.
  double? get _newLine {
    final seen = _seenEnd;
    final row = _rowOf(seen?.id);
    if (row == null) return null;
    final next = _rows.where((next) => next.index == row.index + 1).firstOrNull;
    return row.height <= seen!.height && next != null && !_isFoot(next)
        ? next.y
        : row.y + seen.height;
  }

  ({Object id, double height})? _seenEnd;

  // The end as it is now; null while its row is not laid out.
  ({Object id, double height})? get _endNow {
    if (_column.heard == 0) return null;
    final last = _rowOf(_column.idAt(_column.heard - 1));
    return last == null ? null : (id: last.id, height: last.height);
  }

  // Whether the last step of a way the chat went by itself is still to be laid
  // out: what grows in that very frame finds the reader still going along.
  bool _arrived = false;

  // -- going along with an answer ---------------------------------------------

  // Whether the reader goes along with the end. Any scroll of theirs lets go of
  // it, and only their own way back there takes it up again.
  bool _follows = true;

  // Whether what came under the last line that was seen is higher than the room
  // for it: the chat goes no further than its first line, and lets go there.
  bool _whole = false;

  // Whether the window is full down to the end the reader goes along with. Not
  // over a sent message whose answer still has room: there the page stands.
  bool _along = false;

  // How far the chat still has to go up while it goes along.
  double _way = 0;

  // How far it goes past the end for the line that comes after the one being
  // written: as far as that one is full. So the words go up evenly while they
  // are written, and a new line finds its place already there.
  double _leads = 0;

  // How far under the box the end lies then, with that line; less than 0 for
  // room left over it.
  double get _past => _lastIn ? _end + _leads - _view : double.infinity;

  double _wayAlong() {
    _leads = _leadOf(_written);
    final way = math.max<double>(0, _past);
    if (!_whole) return math.max(0, way - _folds);
    // A message that was sent stands where it is, with the beginning of its
    // answer under it.
    final room = _toRest;
    if (room != null && room >= -0.5) return math.min(way, math.max(0, room));
    return math.min(way, math.max(0, _newLine! - _top));
  }

  // How fast the end goes away by itself, in px a second: a table or a code
  // block takes its room little by little, and the chat goes along as if it
  // were one with it. What comes in one picture has no speed.
  double get _pace {
    final now = SchedulerBinding.instance.currentFrameTimeStamp;
    if (now - _reachedAt > const Duration(milliseconds: 40)) return 0;
    return math.min(_grewBefore, _grew);
  }

  double _grew = 0;
  double _grewBefore = 0;
  double _reach = 0;
  Duration _reachedAt = Duration.zero;

  void _takePace(double scrolled) {
    final now = SchedulerBinding.instance.currentFrameTimeStamp;
    final reach = _lastIn ? _end - _view : double.infinity;
    final seconds = (now - _reachedAt).inMicroseconds / 1e6;
    _came = _reach.isFinite ? reach - _reach - scrolled : 0;
    if (seconds > 0) {
      _grewBefore = _grew;
      _grew = _came <= 0 || _came > _step ? 0 : _came / seconds;
    }
    _reach = reach;
    _reachedAt = now;
  }

  // How much came in this layout. More than a step is no part of a glide.
  double _came = 0;
  static const double _step = 16;

  // More than this is no line of text any more, in large letters either.
  static const double _mostOfLine = 48;

  // The words being written in the row heard last.
  RenderBox? get _written {
    if (_column.heard == 0) return null;
    final row = _element._rows[_column.idAt(_column.heard - 1)];
    return row == null ? null : _column.writtenIn(row);
  }

  double _leadOf(RenderBox? words) {
    final row = _rowOf(_endNow?.id);
    if (words == null || row == null) return 0;
    switch (_endOf(words)) {
      // The cursor waits under it for the next words.
      case RenderCloudyWordsGround():
        return _underBlock;
      // Where nothing glides there is nothing to make even.
      case final RenderParagraph last when !_column.still:
        final line = _lastLine(last)!;
        final wide = last.constraints.maxWidth;
        final at = _inRow(last, row.box);
        // Something else stands under it: the next line comes nowhere near.
        if (at == null ||
            !wide.isFinite ||
            wide <= 0 ||
            row.height - at - line.bottom > line.height) {
          return 0;
        }
        return line.height * (line.width / (wide * _breaks)).clamp(0, 1);
      case _:
        return 0;
    }
  }

  // A line is seldom full when a word breaks to the next one.
  static const double _breaks = 0.9;

  // The cursor stands on a line of its own there, a little off the block.
  static const double _underBlock = CloudyCaretAct.line + 4;

  // More letters than a line has.
  static const int _onLine = 400;

  // What the words in [box] end with: text, or a block that shows its own.
  static RenderObject? _endOf(RenderObject box) {
    if (box is RenderParagraph) return _lastLine(box) == null ? null : box;
    if (box is RenderCloudyWordsGround && box.ground == null) return box;
    final inside = <RenderObject>[];
    box.visitChildren(inside.add);
    for (final child in inside.reversed) {
      if (_endOf(child) case final end?) return end;
    }
    return null;
  }

  // Where the last line of [words] lies in them. The sizes of boxes so far down
  // are not to be asked for in a layout.
  static Rect? _lastLine(RenderParagraph words) {
    final end = words.text.toPlainText().length;
    final boxes = [
      for (final box in words.getBoxesForSelection(
        TextSelection(
          baseOffset: math.max(0, end - _onLine),
          extentOffset: end,
        ),
        boxHeightStyle: BoxHeightStyle.max,
      ))
        box.toRect(),
    ];
    if (boxes.isEmpty) return null;
    final middle = boxes.last.center.dy;
    return boxes
        .where((box) => box.bottom > middle)
        .reduce((a, b) => a.expandToInclude(b));
  }

  // What was in sight in a picture has been seen a moment later. That moment is
  // what tells an answer that comes line by line from one that comes whole, be
  // it in a few pieces.
  bool _painted = false;
  Duration _seenAt = Duration.zero;
  ({Object id, double height})? _seenNext;
  static const Duration _seenAfter = Duration(milliseconds: 250);

  void _see({required bool all}) {
    final now = SchedulerBinding.instance.currentFrameTimeStamp;
    final end = _endNow;
    if (end == null) return;
    if (all) {
      _seenEnd = _seenNext = end;
      _seenAt = now;
    } else if (_painted && now - _seenAt >= _seenAfter) {
      _seenEnd = _seenNext ?? end;
      _seenNext = end;
      _seenAt = now;
    }
    _painted = false;
  }

  // Whether what nobody has seen yet has no room in the window: its first line
  // would leave at the top before its last one is there.
  bool get _comesWhole {
    final line = _newLine;
    if (line == null || line < _top - 0.5) return false;
    final last = _rowOf(_endNow?.id);
    if (!_lastIn || last == null) return true;
    final under = _end - last.bottom;
    final room = math.max(_view / 2, _view - _top - under);
    // One that is written very fast fills it in no time too, but the chat keeps
    // up with that.
    return last.bottom - line > room + 0.5 &&
        (_came > room || _end - _view > room);
  }

  // Which way a hand has just moved the chat, in its position's own direction.
  double _byScroll = 0;

  void _letScroll(double by) {
    _lent = 0;
    _pressed = null;
    // One that was pulled past the end comes back by itself.
    if (by > 0 && _pixels - by < _low - 1e-6) return;
    _letsGo();
    _byScroll = by;
  }

  void _letsGo() {
    if (_follows) _seenEnd = _seenNext = _endNow;
    _follows = _whole = _peeks = false;
  }

  // Whether the reader went along with the end and has only opened something
  // since: once that is shut they do so again.
  bool _peeks = false;

  // The way that ended since the last layout.
  CloudyChatGoal? _left;

  // Whether the reader goes along from here on. A [fresh] chat opens [atEnd] or
  // on a row.
  void _heed(
    Map<Object, double> heights, {
    required bool fresh,
    required bool atEnd,
    required bool byHand,
  }) {
    final near = _lastIn && _end <= _view + _near;
    final all = _lastIn && _end <= _view + 1;
    if (fresh) _follows = atEnd || all;
    if (byHand) {
      final shut = _rowOf(_hand)!.height < _handWas;
      _peeks = _peeks || _follows;
      _follows = _peeks && shut;
      _whole = false;
      // What was shut or answered brings the end back.
      if (shut) _byScroll = -1;
    } else if (_peeks) {
      // So does a card that waited for its answer to get through.
      final now = _rowOf(_pressed)?.height ?? double.infinity;
      final was = heights[_pressed] ?? 0;
      _follows = _follows || now < math.min(_pressedWas, was);
    }
    if (_byScroll < 0 && near) _follows = true;
    _byScroll = 0;
    if (all || byHand || fresh && atEnd) {
      _see(all: true);
    } else if (_follows && !_whole) {
      _see(all: false);
    }
    final asked = switch (_wanted ?? _position.goal) {
      null || CloudyChatEnd(taken: true) => false,
      _ => true,
    };
    _whole = _follows && !asked && _newLine != null && (_whole || _comesWhole);
    _way = _follows ? _wayAlong() : 0;
    if (_whole && _way <= 0.5 && _fingers.isEmpty) _follows = _whole = false;
  }

  /// Makes the growth that now begins in the row round [part] the reader's own
  /// doing. One that [turns] shows something else from its beginning on, and
  /// nothing under the line that was touched.
  void openedByHand(RenderObject? part, {bool turns = false}) {
    var at = part;
    while (at != null && !identical(at.parent, this)) {
      at = at.parent;
    }
    for (final row in _rows) {
      if (!identical(row.box, at)) continue;
      // The finger that has just gone up knows the line better.
      final knows = !turns && _hand == row.id && _handUntil == null;
      _touch(row, knows ? _handLine : 0, said: true);
      // One that turns shows something else from its beginning on: the line
      // touched is gone, and the row keeps its top.
      if (turns) _read = null;
      _pressed = row.id;
      _pressedWas = row.height;
    }
  }

  void _touch(_Row row, double line, {required bool said}) {
    // A later touch on a row that is being opened leaves it be.
    if (!said && _hand == row.id && _handSaid && _handGrows) {
      _handLine = line;
      _handUntil = null;
      return;
    }
    _owedOpen = null;
    _hand = row.id;
    _handLine = line;
    _handWas = row.height;
    _handSaid = said;
    _handFoot = _stands && _lastIn ? _end - row.bottom : null;
    _handUntil = null;
    _handGrows = false;
  }

  double _handLine = 0;
  double _handWas = 0;

  // How far under the touched row the end lay, for a reader who stood there.
  double? _handFoot;

  // An open at the end that a finger held back, to take once it lifts.
  CloudyChatOpened? _owedOpen;

  Object? _hand;
  bool _handSaid = false;
  bool _handGrows = false;
  Duration? _handUntil;

  static const Duration _handStarts = Duration(milliseconds: 160);
  static const Duration _handGoesOn = Duration(milliseconds: 100);
  static const Duration _quiet = Duration(milliseconds: 300);

  // Whether a row grew in this layout because a hand has just opened something
  // in it: it was quiet, begins right after the touch and goes on without a
  // pause. Words that stream into a row someone happens to touch are not.
  bool _byHand(Map<Object, double> heights) {
    final now = SchedulerBinding.instance.currentFrameTimeStamp;
    final row = _rowOf(_hand);
    var mine = false;
    // Words that are written into a row grow by themselves.
    if (row == null || !_handSaid && _hand == _endNow?.id && _written != null) {
      _hand = null;
    } else {
      final until = _handUntil ??= now + _handStarts;
      final grew = row.height != (heights[row.id] ?? row.height);
      if (now > until ||
          grew && !_handGrows && !_handSaid && now - row.grewAt < _quiet) {
        _hand = null;
      } else if (grew) {
        _handGrows = mine = true;
        _handUntil = now + _handGoesOn;
      }
    }
    for (final row in _rows) {
      if (row.height != heights[row.id]) row.grewAt = now;
    }
    return mine;
  }

  // -- the line that is read ------------------------------------------------

  final Map<int, double> _fingers = {};
  double? _lastFinger;
  _Read? _read;

  /// Hears every finger on the chat. Whoever holds the scrollable passes them
  /// in: while the chat flies the scrollable lets no pointer through to here,
  /// and the finger that catches it counts most.
  void hearPointer(PointerEvent event) {
    switch (event) {
      case PointerDownEvent():
        if (_fingers.isEmpty) _heldSince = event.timeStamp;
        // Caught on a way somebody asked for: there it stays.
        if (_left case CloudyChatEnd(taken: false, sent: false)) _letsGo();
        _fingers[event.pointer] = event.localPosition.dy;
        _keepSide(event.localPosition.dy - _pending);
        _catch(event.localPosition.dy - _pending);
      case PointerMoveEvent() when _fingers.containsKey(event.pointer):
        _fingers[event.pointer] = event.localPosition.dy;
      case PointerUpEvent() || PointerCancelEvent():
        _fingers.remove(event.pointer);
        if (event is PointerUpEvent) {
          for (final row in _rows) {
            final at = event.localPosition.dy - _pending - row.drawnAt;
            if (at < 0 || at >= row.height) continue;
            final line = math.max<double>(0, at - CloudyControls.row / 2);
            _touch(row, line, said: false);
          }
        }
        if (_fingers.isEmpty) {
          // One that rested on the page held it, where a tap only pressed
          // something.
          if (event.timeStamp - _heldSince >= kLongPressTimeout &&
              _wanted == null &&
              !(_lastIn && _end <= _view + _near)) {
            _letsGo();
          }
          _letGo();
        }
        return;
      default:
        return;
    }
    _lastFinger = event.localPosition.dy;
    _read = _reading();
  }

  // A finger that lands on the rows a jump is leaving stays with them: the ones
  // round the goal go again.
  void _keepSide(double at) {
    final seam = _seam;
    if (seam == null || (_seamDown ? at >= seam : at <= seam)) return;
    if (!_away.any(_drawn)) return;
    _ghosts.addAll(_rows.where((row) => _drawn(row) && !_hidden(row, seam)));
    _rows = _away;
    _away = [];
    _seam = null;
    _low = double.negativeInfinity;
    _high = double.infinity;
    // The rows may have changed since the jump: each is looked up again, and
    // what stood outside the cut comes as a new one does.
    _itemsChanged = true;
    markNeedsLayout();
  }

  bool _hidden(_Row row, double seam) =>
      _seamDown ? row.y < seam : row.bottom > seam;

  // A finger that lands while rows still glide holds the one it is on: that
  // one stands where it is drawn, and the others glide to it.
  void _catch(double at) {
    final held = _rows
        .where((row) => at >= row.drawnAt && at < row.drawnAt + row.height)
        .firstOrNull;
    final off = held == null ? 0.0 : held.nudge - held.ahead;
    if (off == 0) return;
    // One that was coming down to the box goes on once the finger lifts.
    if (off < 0 && (leftTo(const CloudyChatEnd()) ?? -1) > -0.5) _owed = true;
    for (final row in _rows.followedBy(_ghosts)) {
      row
        ..y += off
        ..nudge -= off
        ..nudgeSpeed -= held!.nudgeSpeed;
    }
    held!.nudgeSpeed = 0;
    _startStir();
    markNeedsLayout();
  }

  // What had to wait for the finger: a way somebody asked for, or the end that
  // comes down because the keyboard left meanwhile or something got lower. One
  // that has scrolled the end down to the box or past it has done that itself.
  void _letGo() {
    if (_owed) {
      final left = leftTo(const CloudyChatEnd()) ?? 0;
      if (left < -0.5 || (left > 0.5 && _room != null && _follows)) {
        _wanted ??= const CloudyChatEnd();
      }
    }
    _owed = false;
    markNeedsLayout();
  }

  Duration _heldSince = Duration.zero;

  bool _owed = false;

  _Read? _reading() {
    if (_rows.isEmpty) return null;
    final scrolling = _position.moving;
    final finger = _fingers.isNotEmpty || (scrolling && _position.goal == null)
        ? _lastFinger
        : null;
    if (_fingers.isEmpty && !scrolling) _lastFinger = null;
    final line = (finger ?? 0).clamp(0.0, _view) - _pending;
    final row = _rows.firstWhere(
      (row) => row.bottom > line,
      orElse: () => _rows.last,
    );
    final boxes = <(RenderBox, double)>[];
    var box = row.box;
    var top = 0.0;
    while (true) {
      RenderBox? next;
      var nextTop = 0.0;
      box.visitChildren((child) {
        if (next != null || child is! RenderBox || !child.hasSize) return;
        final at = top + _offsetOf(child);
        if (row.y + at + child.size.height > line) {
          next = child;
          nextTop = at;
        }
      });
      final inner = next;
      if (inner == null) break;
      boxes.add((inner, nextTop));
      box = inner;
      top = nextTop;
    }
    return _Read(row.id, row.height, boxes);
  }

  // Where a box lies in its parent by layout alone: a press that sinks it or a
  // movement it is only drawn with does not count.
  static double _offsetOf(RenderBox box) => switch (box.parentData) {
    BoxParentData(:final offset) => offset.dy,
    _ => 0,
  };

  // How far the line that is read has moved inside its row since it was noted.
  double _movedInside(_Read read, RenderBox row, double height) {
    final grown = height - read.height;
    for (final (box, was) in read.boxes.reversed) {
      if (_inRow(box, row) case final at?) {
        // A line of text is what is read: one part over it may grow while
        // another shrinks, and the row's height says nothing of it. Anything
        // else may move in its row for its own reasons, as a thumb does.
        if (box is RenderParagraph) return at - was;
        return (at - was).clamp(math.min(0, grown), math.max(0, grown));
      }
    }
    return 0;
  }

  // Where [box] stands in [row] now; null once it has left it.
  static double? _inRow(RenderBox box, RenderBox row) {
    var at = 0.0;
    RenderObject? up = box;
    while (up is RenderBox && !identical(up, row)) {
      at += _offsetOf(up);
      up = up.parent;
    }
    return identical(up, row) ? at : null;
  }

  // The same line after a layout: a page out of sight is laid out again and
  // again without being drawn, which is where the line is noted.
  _Read? _readNow() {
    final read = _read;
    final row = _rowOf(read?.row);
    if (row == null) return null;
    return _Read(row.id, row.height, [
      for (final (box, _) in read!.boxes)
        if (_inRow(box, row.box) case final at?) (box, at),
    ]);
  }

  // -- layout -----------------------------------------------------------------

  static const double _ahead = 250;

  late BoxConstraints _across;

  int? _indexOf(Object id, int near) {
    final column = _column;
    final (first, last) = (column._first, column._last);
    if (id is _Edge) {
      return switch (id) {
        _Edge.older => column.older == null ? null : -1,
        _Edge.below => column.below == null ? null : column.heard,
      };
    }
    bool here(int i) =>
        i >= math.max(0, first) && i <= last && column._id(i) == id;
    for (var away = 0; away <= column.count; away++) {
      if (here(near + away)) return near + away;
      if (away > 0 && here(near - away)) return near - away;
    }
    return null;
  }

  _Row _obtain(int index, Map<Object, _Row> before) {
    final id = _column._id(index);
    invokeLayoutCallback<BoxConstraints>((_) => _element.obtain(id, index));
    final box = _boxes[id]!;
    final old = before[id];
    final row = old != null && identical(old.box, box)
        ? (old..index = index)
        : _Row(id, index, box);
    box.layout(_across, parentUsesSize: true);
    return row
      ..height = box.size.height
      ..types = id == _Edge.below && _column.typing != null;
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    assert(
      constraints.hasBoundedHeight && constraints.hasBoundedWidth,
      'A CloudyChatView scrolls by itself: give it a bounded height.',
    );
    final turned = hasSize && constraints.maxWidth != size.width;
    if (turned) _tallest = 0;
    size = constraints.biggest;
    final column = _column;
    final view = size.height;
    _tallest = math.max(_tallest, view);
    if (_placed && view > _view) {
      _openedAt = SchedulerBinding.instance.currentFrameTimeStamp;
    }
    _position.applyViewportDimension(view);
    _across = BoxConstraints.tightFor(
      width: math.max(0, size.width - column.padding.horizontal),
    );
    if (column.isEmpty) return _layNothing();
    _placeSent();

    final scrolled = _pending;
    _pixels = _position.pixels;
    // A hand moved it: it stands where that hand wants it.
    final byItself = _position.goal != null || _arrived;
    _arrived = false;
    _left = null;
    if (byItself) {
      _low = math.min(_low, _pixels);
    } else if (scrolled.abs() > 1e-6) {
      _letScroll(scrolled);
    }
    for (final row in _all) {
      row.y += scrolled;
      if (row.ahead != 0 && byItself) row.ahead += scrolled;
    }
    if (_seam case final seam?) _seam = seam + scrolled;
    final foot = _rowOf(_Edge.below);
    final stood = foot == null ? null : foot.y - foot.ahead;
    final along = _along;

    final before = {for (final row in _rows) row.id: row};
    _typedNow = column.typing == null && (foot?.types ?? false);
    final wasAt = {for (final row in _rows) row.id: row.stoodAt};
    final heights = {for (final row in _rows) row.id: row.height};
    final fresh = !_placed;
    final (endKnown, startKnown) = (_low.isFinite, _high.isFinite);

    final begins = _begins;
    if (column.count == 0 && !_bare) _had = {...before.keys};
    _bare = column.count == 0;
    // The first message is read from its first line, also where it is higher
    // than the page. Its writer has read it.
    final startAt =
        column.startAt ??
        (begins && column.count == 1 && column.heard == 1 && _wanted == null
            ? column.idAt(0)
            : null);
    final (anchor, y) = _anchor(
      before,
      opens: fresh || begins,
      startAt: startAt,
    );
    final read = _read;
    final leap = _leap;
    final anew = fresh || leap != null;
    // With nothing left to hold on to, or nothing read yet, the rows stand as
    // in a chat that is opened with them, and come there as rows do.
    final opens = !anew && (begins || y == null);
    final asOpened = anew || opens;
    final left = [
      if (leap != null && !fresh && !column.still)
        for (final row in before.values)
          if (_drawn(row)) row,
    ];
    if (leap != null) {
      _away = [];
      _seam = left.isEmpty ? null : (leap.down ? view : 0);
      _seamDown = leap.down;
    }
    _rows = [_obtain(anchor, before)];
    _rows.first.y = switch (y) {
      _ when leap != null && leap.bottom => leap.y - _rows.first.height,
      _ when leap != null => leap.y,
      null => view - column.padding.bottom - _rows.first.height,
      final y when read != null && read.row == _rows.first.id =>
        y - _movedInside(read, _rows.first.box, _rows.first.height),
      final y => y,
    };
    _leap = null;
    _placed = true;
    var whole = _fill(before);

    void move(double by) {
      if (by == 0) return;
      for (final row in _rows.followedBy(_ghosts)) {
        row.y += by;
      }
      whole = _fill(before) && whole;
    }

    if (leap != null && left.isNotEmpty) {
      if (left.where((row) => _rowOf(row.id) != null).firstOrNull
          case final both?) {
        // The way is short after all: it is laid out whole and glides by.
        _seam = null;
        move(wasAt[both.id]! - both.stoodAt);
      } else {
        // Exactly one window to go, so the cut leaves as the goal arrives.
        if (leftTo(leap.goal) case final way?) {
          move((leap.down ? view : -view) - way);
        }
        _away = left;
      }
    }
    // An edge that was not known yet is a stop: the place the chat opens on
    // may lie too near it, and a fling may have passed it. One that came into
    // sight in any other way pulls nothing.
    final passed = scrolled != 0;
    if ((asOpened || passed && !endKnown) &&
        _lastIn &&
        _end < view &&
        _room == null) {
      move(view - _end);
    }
    if ((asOpened || passed && !startKnown) && _firstIn && _start > 0) {
      move(-_start);
    }
    if (asOpened) {
      _low = double.negativeInfinity;
      _high = double.infinity;
    } else {
      move(_forWindow(view));
    }
    final taller = view - _view;
    _view = view;

    final byHand = _byHand(heights);
    // Whoever goes along keeps no room there but while words are written, for
    // their next line.
    final keeps =
        !_follows || _position.moving || _wanted != null || column.writes();
    final had = keeps ? math.max<double>(0, _under - scrolled) : 0.0;
    _takePace(scrolled);
    // Every line breaks anew at another width: whoever was at the end still is.
    if (turned && along && _lastIn) {
      final down = _view - _end;
      move(_firstIn ? math.min(down, math.max(0, -_start)) : down);
    }
    // One that is pulled past an end then stays as far past it, and is back at
    // it to the last digit.
    final out = _position.out;
    final past = out > 0 ? _start : math.max(_start, _end - _view);
    if (turned && out != 0 || (out - past).abs() < 1e-9) move(out - past);
    final down = asOpened || _seam != null
        ? _stays
        : _goDown(move, had: had, anchor: anchor, heights: heights);
    if (byHand) _goUp(move, anchor);
    _folds = _toFold(anchor, heights);
    _heed(
      heights,
      fresh: fresh || opens,
      atEnd: startAt == null,
      byHand: byHand,
    );
    if (column.still && _goesAlong && _way.isFinite) {
      move(-_way);
      _way = 0;
    }
    _glideRows(
      wasAt,
      opens ? null : _rows.firstWhere((row) => row.index == anchor).id,
      before,
      heights,
      anew: anew,
      page: down,
    );
    _under = _lastIn ? _view - _end : 0;
    _head = column.count == 0 ? null : column.idAt(0);
    _setExtents();
    _part();
    _settle(byHand: byHand);
    _stands =
        _follows ||
        (scrolled <= 0 && (_stands || scrolled < 0)) &&
            _lastIn &&
            _end <= _view + _near;
    // It stands on the box, and goes with that.
    final last = _endNow;
    _holdFoot(
      stood == null || asOpened || turned ? null : stood + (along ? taller : 0),
      line: last == null ? 0 : last.height - (heights[last.id] ?? 0),
    );
    for (final row in _away) {
      row.box.layout(_across, parentUsesSize: true);
    }
    if (leap == null) _mend();
    _read = _readNow();
    _collect();
    _itemsChanged = false;
    if (!whole) _again();
    column.onLaid();
  }

  // The cut has gone by; or a finger has caught the chat with it in sight, and
  // what lies on the far side of it makes way for the rows that belong there.
  void _mend() {
    final seam = _seam;
    if (seam == null) return;
    final gone = _seamDown ? seam <= 0.5 : seam >= size.height - 0.5;
    if (!gone && _position.goal != null) return;
    if (!gone) {
      for (final row in _rows) {
        if (!_hidden(row, seam)) continue;
        row
          ..seen = 0
          ..waits = true;
      }
      _ghosts.addAll(_away.where(_drawn));
      _startStir();
      // The rows on the far side were never laid out: they come as new ones do.
      _comesAnew = true;
      _again();
    }
    _away = [];
    _seam = null;
  }

  void _layNothing() {
    // What was in sight fades out; nothing is laid out for it any more.
    if (_rows.isNotEmpty) {
      _ghosts
        ..clear()
        ..addAll(_rows.where(_drawn));
    }
    _rows = [];
    _away = [];
    _seam = null;
    _placed = false;
    _read = null;
    _seenEnd = _seenNext = null;
    _follows = true;
    _whole = _goesDown = false;
    _under = 0;
    _sent = null;
    _wanted = null;
    _leap = null;
    _filled = null;
    _pressed = null;
    _pressedWas = 0;
    _peeks = false;
    _handFoot = null;
    _owedOpen = null;
    _bare = true;
    _had = const {};
    _view = size.height;
    _pixels = _position.pixels;
    for (final ghost in _ghosts) {
      ghost.box.layout(_across, parentUsesSize: true);
    }
    final kept = {for (final ghost in _ghosts) ghost.id};
    final gone = [
      for (final id in _boxes.keys)
        if (!kept.contains(id)) id,
    ];
    if (gone.isNotEmpty) {
      invokeLayoutCallback<BoxConstraints>((_) => _element.drop(gone));
    }
    _startStir();
    _low = _high = _pixels;
    _position.applyContentDimensions(_low, _high);
    _column.onLaid();
  }

  // Whether the last layout found none of the app's rows, and which ones were
  // laid out when there last were any.
  bool _bare = false;
  Set<Object> _had = const {};

  // Whether the first rows come into a chat that stood there without any.
  // Whoever has scrolled up in what stands under them, or in rows that come
  // back, keeps their place.
  bool get _begins {
    final column = _column;
    if (!_bare || column.count == 0) return false;
    if (_follows) return true;
    return _had.isNotEmpty &&
        !Iterable.generate(column.count, column.idAt).any(_had.contains);
  }

  // The row the column is laid out from, and where its top was; no place for
  // one that goes to the end. A chat that [opens] does so on [startAt], or at
  // its end.
  (int, double?) _anchor(
    Map<Object, _Row> before, {
    required bool opens,
    required Object? startAt,
  }) {
    final column = _column;
    int? find(Object? id) {
      if (id == null) return null;
      final row = before[id];
      if (row != null && !_itemsChanged) return row.index;
      return _indexOf(id, row?.index ?? column.count - 1);
    }

    if (_leap case final leap?) {
      if (find(leap.id) case final at?) return (at, null);
      _leap = null;
    }
    if (opens) {
      if (startAt != null) {
        if (_indexOf(startAt, column.count - 1) case final at?) {
          return (at, _top);
        }
      }
      return (column._last, null);
    }
    // What the chat is on its way to holds still by itself.
    if (_position.goal case CloudyChatRow(:final id)) {
      if (before[id] case final row?) {
        if (find(id) case final at?) return (at, row.y);
      }
    }
    if (_read case final read?) {
      if (before[read.row] case final row?) {
        if (find(read.row) case final at?) return (at, row.y);
      }
    }
    final line = (_fingers.isEmpty ? null : _lastFinger) ?? 0;
    final near = [...before.values]
      ..sort((a, b) => (a.y - line).abs().compareTo((b.y - line).abs()));
    for (final row in near) {
      if (find(row.id) case final at?) return (at, row.y);
    }
    return (column._last, null);
  }

  // Lays out what is in sight, and one row more on each side in every pass
  // until enough of them are ready. Whether nothing is left to do.
  bool _fill(Map<Object, _Row> before) {
    // Beyond the cut of a jump nothing of its goal's side is seen.
    final seam = _seam;
    final over = seam != null && _seamDown ? math.max<double>(0, seam) : 0.0;
    final view = seam != null && !_seamDown
        ? math.min(size.height, seam)
        : size.height;
    var whole = true;
    // Whether the row [index] is laid out in this pass, [off] px out of sight.
    bool takes(int index, double off, {required bool spent}) {
      if (off < 0) return true;
      // One that is there stays a little longer than it takes to come, and on
      // the way to a goal until it is reached.
      if (_boxes.containsKey(_column._id(index))) {
        return off < _ahead * 1.5 || _position.goal != null;
      }
      if (off >= _ahead || seam != null) return false;
      if (spent) whole = false;
      return !spent;
    }

    var spent = false;
    while (_rows.last.index < _column._last) {
      final next = _rows.last.index + 1;
      final from = _rows.last.bottom;
      final off = from - view;
      if (!takes(next, off, spent: spent)) break;
      spent = spent || off >= 0 && !_boxes.containsKey(_column._id(next));
      final row = _obtain(next, before);
      _rows.add(row..y = from + _column._over(row));
    }
    spent = false;
    while (_rows.first.index > _column._first) {
      final next = _rows.first.index - 1;
      final to = _rows.first.y - _column._over(_rows.first);
      final off = over - _rows.first.y;
      if (!takes(next, off, spent: spent)) break;
      spent = spent || off >= 0 && !_boxes.containsKey(_column._id(next));
      final row = _obtain(next, before);
      _rows.insert(0, row..y = to - row.height);
    }
    return whole;
  }

  bool _asked = false;
  bool _comesAnew = false;

  // Once this frame is through: the next one lays out one row more.
  void _again() {
    if (_asked) return;
    _asked = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _asked = false;
      if (_comesAnew) _itemsChanged = true;
      _comesAnew = false;
      if (attached) markNeedsLayout();
    });
  }

  // How much of the window the keyboard took that the column gave up for it.
  double _lent = 0;

  // The keyboard takes room and gives it back: whoever stands at the end keeps
  // it in sight, whoever reads further up keeps their line.
  double _forWindow(double view) {
    final taller = view - _view;
    if (taller == 0 || !_lastIn) return 0;
    if (_position.goal case CloudyChatRow(:final id, :final sent)) {
      _lent = 0;
      if (!sent || taller > 0) return 0;
      // A message just sent sets out from the box, and that rides on the
      // keyboard: the page goes with both while it would lie under the box, and
      // no farther than it was going anyway.
      final row = _rowOf(id);
      if (row == null) return 0;
      final left = row.y - _restOf(row, sent: true);
      final under = _end - view;
      return math.min(0, math.max(taller, -math.min(left, under)));
    }
    // A message sent, whose answer has not filled its room, rests where it
    // does now, under the keyboard as under the box: the room is kept.
    if (_room != null && _follows) {
      _lent = 0;
      if (_fingers.isNotEmpty) {
        _owed = true;
        return 0;
      }
      final row = _rowOf(_sent)!;
      var up = math.max(_end - view, row.y - _restAt(view, row, sent: true));
      if (_firstIn) up = math.max(up, _start);
      return -up;
    }
    if (taller < 0) {
      if (!_wasAtEnd || _fingers.isNotEmpty) return 0;
      final up = _along && _leads > 0
          ? -taller
          : math.min(-taller, math.max(0, _end - view)).toDouble();
      _lent += up;
      return -up;
    }
    var down = _along ? taller : math.min(taller, _lent);
    if (_firstIn) down = math.min(down, -_start);
    if (down <= 0) return 0;
    if (_fingers.isNotEmpty) {
      _owed = true;
      return 0;
    }
    _lent = math.max(0, _lent - down);
    return down;
  }

  bool _wasAtEnd = false;

  // -- going down with what gets lower ----------------------------------------

  // The room under the end after the last layout; less than none with more of
  // the chat there.
  double _under = 0;

  // Whether the chat goes down with what gets lower in it. It does until that
  // rests, also once there are lines in sight again.
  bool _goesDown = false;

  static const _Down _stays = (down: 0, folds: false, atOnce: false);

  // Whether the chat goes nowhere else: what it is on its way to comes into
  // sight by itself. A row that is still to come may never do so.
  bool get _goesNowhere => switch (_wanted ?? _position.goal) {
    CloudyChatRow(:final id) =>
      _rowOf(id) == null && _indexOf(id, _column.count - 1) == null,
    CloudyChatEnd(sent: true) => false,
    _ => true,
  };

  // Whether the reader stands at the end. One who reads further up does not,
  // though the end may come up to them as something folds.
  bool _stands = false;

  // The row in which the reader last pressed something, and its height then:
  // what gets lower there is their doing, however long it takes to begin.
  Object? _pressed;
  double _pressedWas = 0;

  // How much of what is laid out from the line that is read on still folds
  // away. The chat does not go up for what comes meanwhile and has room there.
  double _folds = 0;

  double _toFold(int anchor, Map<Object, double> heights) {
    bool folds(_Row row) => row.height < (heights[row.id] ?? 0);
    if (!_lastIn || _column.still) return 0;
    if (!_rows.any(folds) && (_position.goal != null || _end <= _view)) {
      return 0;
    }
    var by = 0.0;
    invokeLayoutCallback<BoxConstraints>((_) {
      for (final row in _rows.where((row) => row.index >= anchor)) {
        by += math.max(0, row.height - cloudyRestsAt(row.box));
      }
    });
    return by;
  }

  // Something gets lower, leaves or folds at the end where the reader stands,
  // or would leave less than a whole line in sight: the end stays where it is
  // on the box, and the rows over it come down by what was lost. How far they
  // came, whether what got lower folds on the way, and whether something was
  // lost at once. There were [had] px of room under the end before.
  _Down _goDown(
    void Function(double by) move, {
    required double had,
    required int anchor,
    required Map<Object, double> heights,
  }) {
    const end = CloudyChatEnd();
    final room = -(leftTo(end) ?? 0);
    if (room - had < 0.01 || !_goesNowhere) {
      if (_goesDown && (!_goesNowhere || _leaves(anchor).rests)) {
        _goesDown = false;
      }
      return _stays;
    }
    final began = !_goesDown;
    final pressed =
        _pressed != null &&
        (_rowOf(_pressed)?.height ?? double.infinity) <
            (heights[_pressed] ?? 0);
    var rests = false;
    if (began) {
      final left = _leaves(anchor);
      if (!left.nothing && (_typedNow || !_stands && !pressed)) return _stays;
      rests = left.rests;
      // Whoever was somewhere in it is at the end now.
      if (left.nothing || pressed) _byScroll = -1;
    }
    final gone =
        _itemsChanged &&
        heights.keys.any(
          (id) => _rowOf(id) == null && _indexOf(id, anchor) == null,
        );
    if (_fingers.isNotEmpty) {
      _owed = true;
      return _stays;
    }
    _goesDown = true;
    // The next picture shows whether it gets lower still.
    _again();
    var down = _column.still ? room : room - had;
    move(down);
    // The rows over them are known only now, and may be too few.
    final over = math.min(
      down,
      math.max<double>(_firstIn ? _start : 0, leftTo(end)!),
    );
    if (over > 0) {
      move(-over);
      down -= over;
    }
    _reach += down;
    _came += down;
    final folds = !began || !rests;
    return (down: down, folds: folds, atOnce: !folds || gone);
  }

  // What a hand opens at the end where the reader stands takes the rows over it
  // up, and its lower edge stays on the box. What is there at once has a way to
  // go.
  void _goUp(void Function(double by) move, int anchor) {
    if (_handFoot == null) return;
    if (_fingers.isNotEmpty) {
      _owedOpen = _opened;
      return;
    }
    if (_position.moving || _wanted != null) return;
    final up = leftTo(_opened)!;
    if (up <= 0) return;
    if (up > _step && !_column.still && _leaves(anchor).rests) return;
    move(-up);
    _reach -= up;
    _came -= up;
  }

  CloudyChatOpened get _opened =>
      CloudyChatOpened(_hand!, line: _handLine, was: _handWas);

  // How the app's rows are left once everything from the row [anchor] on moves
  // no more: whether less than a whole line of them is in sight then, and
  // whether they rest already.
  ({bool nothing, bool rests}) _leaves(int anchor) {
    var nothing = true;
    var rests = true;
    // The sizes of boxes so far down are only to be asked for in a callback.
    invokeLayoutCallback<BoxConstraints>((_) {
      var moved = 0.0;
      for (final row in _rows) {
        final stands = row.index < anchor;
        if (stands && row.bottom <= _top) continue;
        final height = cloudyRestsAt(row.box);
        final still = (height - row.height).abs() < 0.5;
        rests = rests && still;
        final top = stands ? row.bottom - height : row.y + moved;
        if (!stands) moved += height - row.height;
        if (row.id is _Edge || height < 1) continue;
        final seen = top + height - math.max(top, _top);
        final line = still ? _lastOf(row) : math.min(height, _mostOfLine);
        if (seen >= line - 0.5) nothing = false;
      }
    });
    return (nothing: nothing, rests: rests);
  }

  // How much of [row] has to show, from its lower edge up, for its last line to
  // be whole.
  double _lastOf(_Row row) {
    final most = math.min(row.height, _mostOfLine);
    if (_endOf(row.box) case final RenderParagraph words) {
      final at = _inRow(words, row.box);
      final line = _lastLine(words)!;
      if (at == null) return most;
      final under = row.height - at - line.top;
      if (under > line.height - 0.5) return math.min(under, most);
    }
    return most;
  }

  // How far a hand can go. Room that comes under the end while somebody reads
  // further up stays until a hand has scrolled out of it: nothing pulls their
  // line down. An end the chat is pulled past stays where it is until the chat
  // is back at it, whatever comes meanwhile.
  void _setExtents() {
    var low = double.negativeInfinity;
    var high = double.infinity;
    if (_firstIn) high = _pixels - _start;
    if (_lastIn) {
      low = _pixels - (_end - _view);
      if (high.isFinite) low = math.min(low, high);
    }
    if (_room case final room?) low = math.min(low, _pixels - room);
    final out = _position.out;
    if (out > 0) high = _pixels - out;
    if (out < 0) low = math.min(high, _pixels - out);
    if (low.isFinite) low = math.min(low, math.max(_pixels, _low));
    if (high.isFinite) high = math.max(high, math.min(_pixels, _high));
    _low = low;
    _high = math.max(low, high);
    _position.applyContentDimensions(_low, _high);
  }

  final CloudyGaps _gaps = CloudyGaps();

  // The rows part at an end the chat is pulled past. One that sets out from
  // there by itself takes them home as it goes.
  void _part() {
    final out = _position.out;
    _gaps.open(
      cloudyFirstGap(out.abs()),
      (out > 0 ? _rows : _rows.reversed)
          .where((row) => row.height > 0)
          .map((row) => row.id),
      _column._last - _column._first + 1,
      atTop: out > 0,
    );
    var moved = false;
    for (final row in _all) {
      final part = _gaps.of(row.id) - (out > 0 ? _gaps.most : 0);
      if (_position.goal != null) row.nudge += row.part - part;
      moved |= row.part != part;
      row.part = part;
    }
    if (moved) {
      for (final row in _rows) {
        if (row.box.attached) row.box.markNeedsPaint();
      }
    }
  }

  // Whether the chat goes by itself as far as the end goes, and nothing else
  // moves it or holds it now.
  bool get _goesAlong => _fingers.isEmpty && _wouldGoAlong;

  // The same with a finger on the chat that has not moved it: the scrollable
  // may count that as a drag already.
  bool get _wouldGoAlong =>
      _follows &&
      switch (_wanted ?? _position.goal) {
        null => !_position.moving || _fingers.isNotEmpty,
        CloudyChatEnd(:final taken) => taken,
        _ => false,
      };

  // Whether the chat sets out.
  void _settle({required bool byHand}) {
    final goal = _position.goal;
    final column = _column;
    if (_sent case final sent? when _itemsChanged && goal == null) {
      final gone = _rowOf(sent) == null && _wanted == null;
      if (gone && _indexOf(sent, column.count - 1) == null) {
        // Its room goes with it.
        _sent = null;
        _wanted = const CloudyChatEnd();
      }
    }
    if (_goesAlong && _way > 0.5 && !_position.moving) {
      // What was pressed may be about to open: then nobody goes along.
      _hand != null && _handSaid
          ? _again()
          : _wanted ??= const CloudyChatEnd(taken: true);
    }
    // The rows come down again when somebody types no more: nobody waits for an
    // answer in the room that is left. Under a finger they do so once it lifts.
    if (_typedNow &&
        _came < -0.5 &&
        _wouldGoAlong &&
        _wanted == null &&
        !byHand &&
        leftTo(const CloudyChatEnd())! < -0.5) {
      _fingers.isEmpty ? _wanted = const CloudyChatEnd() : _owed = true;
      _sinks = true;
    }
    // The room that was under the end before the chat went down goes as well.
    if (_goesDown &&
        !_column.writes() &&
        _fingers.isEmpty &&
        _wanted == null &&
        goal == null &&
        (leftTo(const CloudyChatEnd()) ?? 0) < -0.5) {
      _wanted = const CloudyChatEnd();
    }
    if (_wanted == null && !_position.moving && _fingers.isEmpty) {
      if (_owedOpen case final open?) {
        _owedOpen = null;
        if (leftTo(open)! > 0.5) _wanted = open;
      } else if (byHand && leftTo(_opened)! > 0.5) {
        _wanted = _opened;
      }
    }
    final room = _room;
    final stands = room != null && _end - _view < room;
    // The keyboard gives back what it took of the window.
    if (_rowOf(_sent) case final row?
        when _lastIn && _end - _tallest >= row.y - _restIn(_tallest, row)) {
      _filled = _sent;
    }
    _along = _follows && _lastIn && !stands;
    _wasAtEnd = _along || _lastIn && _end <= _view + _near;
    if (_wanted != null) _setOut();
  }

  bool _leaving = false;

  void _setOut() {
    if (_leaving) return;
    _leaving = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _leaving = false;
      if (attached) _goNow();
    });
  }

  /// Called when the column has to be seen anew at another place.
  VoidCallback? onLeap;

  void _goNow() {
    final goal = _wanted;
    if (goal == null || _rows.isEmpty) return;
    final column = _column;
    final (id, at) = switch (goal) {
      CloudyChatEnd() => (column._id(column._last), column._last),
      CloudyChatRow(:final id) => (
        id,
        _rowOf(id)?.index ?? _indexOf(id, column.count - 1),
      ),
      CloudyChatOpened(:final id) => (id, _rowOf(id)?.index),
    };
    if (at == null && goal is CloudyChatOpened) _wanted = null;
    // Not among the rows yet: it waits for them.
    if (at == null) return;
    final taken = goal is CloudyChatEnd && goal.taken;
    // Nothing takes the page from under a finger.
    if (_fingers.isNotEmpty) {
      if (taken || goal is CloudyChatOpened) {
        _wanted = null;
        // What waited over its place for the chat to go comes down to it.
        markNeedsLayout();
      }
      return;
    }
    _wanted = null;
    // A hand has scrolled since.
    if (taken && !_follows) return;
    final left = leftTo(goal);
    if (column.still) _isThere(goal);
    if (column.still && left != null) {
      if (left == 0) return;
      if (!taken && !_sinks) onLeap?.call();
      _sinks = false;
      _position.jumpTo(_position.pixels - left);
      return;
    }
    // The page goes up as one with the message that needs the room, which is
    // laid out by then.
    final sent = goal is CloudyChatEnd && goal.sent;
    if (sent && left != null && left > 0) {
      return _position.run(
        const CloudyChatEnd(sent: true),
        this,
        CloudyMotion.follows,
        push: CloudyMotion.followsSpeed * left,
      );
    }
    if (goal is CloudyChatEnd &&
        _way.isFinite &&
        left != null &&
        left >= 0 &&
        left < _view / 2) {
      // From so near it is the same as going along.
      return _position.run(
        const CloudyChatEnd(taken: true),
        this,
        CloudyMotion.follows,
      );
    }
    if (left == null || left.abs() > 3 * _view) {
      // Too far to lay out the way: the last window before the goal follows
      // right on what is in sight.
      final down = left == null ? at > _rows.first.index : left > 0;
      final off = column.still ? 0.0 : (down ? _view : -_view);
      final end = goal is CloudyChatEnd;
      _leap = (
        id: id,
        y: off + (end ? _view - column.padding.bottom : _top),
        bottom: end,
        goal: goal,
        down: down,
      );
      markNeedsLayout();
      if (column.still) {
        onLeap?.call();
        return;
      }
    }
    _position.run(goal, this, switch (goal) {
      CloudyChatRow(sent: true) => CloudyMotion.follows,
      CloudyChatEnd(taken: true) => CloudyMotion.follows,
      _ => CloudyMotion.travel,
    });
  }

  // The next layout finds the chat at [goal]. Whoever was shown one of the last
  // messages is back at the end with it.
  void _isThere(CloudyChatGoal goal) {
    _arrived = true;
    if (goal case CloudyChatRow(sent: false)) _byScroll = -1;
    markNeedsLayout();
  }

  // Rows out of reach go, but for one that asks to stay: a field being typed
  // in.
  void _collect() {
    final kept = {for (final row in _all) row.id};
    final gone = <Object>[];
    for (final MapEntry(key: id, value: box) in _boxes.entries) {
      final data = box.parentData! as _RowData;
      final out = !kept.contains(id);
      data.keptAlive = out;
      if (!out) continue;
      if (data.keepAlive && (!_itemsChanged || _indexOf(id, 0) != null)) {
        continue;
      }
      gone.add(id);
    }
    if (gone.isEmpty) return;
    invokeLayoutCallback<BoxConstraints>((_) => _element.drop(gone));
  }

  // -- rows that glide ------------------------------------------------------

  Ticker? _stir;
  Duration _stirred = Duration.zero;

  // A row that comes fades in where it stands, one that leaves fades out, and
  // the rows between them glide to their places. The [anchor] stands still, and
  // the page with it; null where the [page] itself does. One that went down did
  // so round its end.
  void _glideRows(
    Map<Object, double> wasAt,
    Object? anchor,
    Map<Object, _Row> before,
    Map<Object, double> heights, {
    required bool anew,
    required _Down page,
  }) {
    final (:down, :folds, :atOnce) = page;
    // One that comes back on its way out goes on from there.
    final seen = {for (final ghost in _ghosts) ghost.id: ghost.seen};
    _ghosts.removeWhere((ghost) => anew || _rowOf(ghost.id) != null);
    if (anew) _turn = _turnsIn = null;
    if ((_itemsChanged || atOnce) && !anew && wasAt.isNotEmpty) {
      double at(_Row row) => row.y;
      final base = switch (wasAt[anchor]) {
        final was? => was - at(_rowOf(anchor)!),
        null => 0.0,
      };
      // What folds on the way takes the rows over it along.
      double along(_Row over) {
        var by = 0.0;
        for (final row in _rows) {
          if (!folds || row.index <= over.index) continue;
          by += (heights[row.id] ?? row.height) - row.height;
        }
        return by.clamp(0, down);
      }

      // How far a row is from where it was. Round its end, one that is lower
      // now has not moved.
      double offOf(_Row row, double was) => down == 0
          ? was - at(row) - base
          : was + heights[row.id]! - row.bottom + along(row);
      final had = [...before.values];
      final went = <_Row>[];
      for (final (i, row) in had.indexed) {
        if (_rowOf(row.id) != null || !_drawn(row)) continue;
        if (_boxes[row.id] == null) continue;
        // One that is only out of reach now goes with the page. Where the page
        // stands still it goes by itself.
        if (anchor != null && _indexOf(row.id, row.index) != null) continue;
        bool stays(_Row other) => _rowOf(other.id) != null;
        went.add(
          row
            ..over = had.take(i).where(stays).lastOrNull
            ..under = had.skip(i + 1).where(stays).firstOrNull,
        );
      }
      final sheet = _sheet(
        {
          for (final row in _rows)
            if (wasAt[row.id] case final was?) row: offOf(row, was),
        },
        heights,
        went.where((row) => down != 0 || row.id is! _Edge).lastOrNull ??
            _rows
                .where((row) => !folds && row.height < (heights[row.id] ?? 0))
                .firstOrNull,
        pageStands: down == 0,
      );
      for (final MapEntry(key: row, value: nudge) in sheet.entries) {
        row
          ..nudge = _column.still ? 0 : nudge
          ..nudgeSpeed = 0
          ..ahead = 0
          ..seen = 1
          ..came = false
          ..waits = false;
        _moved.add(row);
      }
      if (sheet.keys.where((row) => sheet[row]! < 0).lastOrNull
          case final last?) {
        for (final ghost in went) {
          if (last.index >= (ghost.over?.index ?? -1)) ghost.over = last;
        }
      }
      // Where nothing travels, what comes in its place is there at once.
      if (sheet.isEmpty || !_column.still) _ghosts.addAll(went);
      final came = _rows
          .where((row) => wasAt[row.id] == null && !sheet.containsKey(row))
          .toList();
      final passed = _passed(had);
      final structure =
          passed ||
          came.isNotEmpty ||
          sheet.isNotEmpty ||
          wasAt.keys.any((id) => _rowOf(id) == null);
      if (structure || atOnce) {
        for (final row in _rows) {
          final was = wasAt[row.id];
          if (was == null || _column.still || sheet.containsKey(row)) continue;
          final off = offOf(row, was);
          if (passed && row.id == _Edge.below) {
            row
              ..passes = off
              ..nudge = 0
              ..nudgeSpeed = 0
              ..ahead = 0
              ..seen = 0;
            _moved.add(row);
            continue;
          }
          // Out of sight on both ends of its way it need not travel.
          final by = off - row.nudge + row.ahead;
          if (by.abs() < 0.5) continue;
          if (anchor == null || off.abs() < _view) {
            row
              ..nudge = off
              ..ahead = 0;
            _moved.add(row);
          }
        }
        final said = _column.still ? null : _saidOf(came, wasAt);
        for (final row in came) {
          if (row == said) continue;
          row
            ..seen = seen[row.id] ?? 0
            ..came = true
            ..waits = _ghosts.isNotEmpty;
        }
      }
    }
    for (final ghost in _ghosts) {
      ghost.box.layout(_across, parentUsesSize: true);
    }
    _startStir();
  }

  // The first row of the chat after the last layout.
  Object? _head;

  // The rows that come into sight as one sheet once the row [cut] has left or
  // got lower at once, and how far each is from its place. Those over it come
  // down with what took its place, those under it come up. They set out from
  // where they stood, by [off], but from no farther than where a line of them
  // can be read at once. None where the [pageStands] and a line of what stays
  // was in sight, or where it is another chat now.
  Map<_Row, double> _sheet(
    Map<_Row, double> off,
    Map<Object, double> heights,
    _Row? cut, {
    required bool pageStands,
  }) {
    if (cut == null || !_goesNowhere || _typedNow) return const {};
    final knew = off.keys.where((row) => row.id is! _Edge);
    if (knew.isEmpty && (_column.count == 0 || _column.idAt(0) != _head)) {
      return const {};
    }
    bool read(_Row row) {
      final height = heights[row.id]!;
      final top = row.y + off[row]!;
      final line = math.min(height, _lastOf(row));
      return off[row]!.abs() < _view &&
          math.min(top + height, _view) - math.max(top, _top) >= line - 0.5;
    }

    if (pageStands && knew.any(read)) return const {};
    final gone = _rowOf(cut.id) == null;
    final under = off.keys
        .where((row) => row.id == _Edge.below || row.index >= cut.index)
        .firstOrNull;
    final over = [
      ..._rows.takeWhile((row) => under == null || row.index < under.index),
    ];
    var up = 0.0;
    if (over.lastOrNull case final last?) {
      up = last.bottom - _top - _lastOf(last);
      if (over.where(off.containsKey).lastOrNull case final known?) {
        up = math.min(up, -off[known]!);
      }
    }
    var from = 0.0;
    if (under != null && gone) {
      final line = math.min(under.height, _mostOfLine);
      from = math.min(off[under]!, _view - under.y - line);
    }
    return {
      if (up > 0.5)
        for (final row in over) row: -up,
      if (from > 0.5)
        for (final row in _rows)
          if (row.index >= under!.index) row: from,
    };
  }

  // -- somebody types -------------------------------------------------------

  // Whether somebody typed until this layout.
  bool _typedNow = false;

  // Whether the rows come down by so little that, where nothing travels, the
  // page need not be seen anew for it: a bubble or a check has gone.
  bool _sinks = false;

  // The bubble on its way into a message, the box that draws both, and the row
  // of that.
  CloudyTypingTurn? _turn;
  RenderBox? _turns;
  _Row? _turnsIn;

  @override
  CloudyTypingTurn? turnOf(RenderBox box) =>
      identical(box, _turns) ? (_turn?..left = _stillUp) : null;

  @override
  CloudyTypingTurn? turnRound(RenderBox box) {
    if (_turn == null) return null;
    RenderObject rowOf(RenderObject at) {
      var row = at;
      while (row.parent != null && !identical(row.parent, this)) {
        row = row.parent!;
      }
      return row;
    }

    return identical(rowOf(box), rowOf(_turns!)) ? _turn : null;
  }

  // How much further the end still goes up, or down when that is less.
  double get _stillUp {
    if (!_follows || !_lastIn) return 0;
    if (_way > 0) return _way.isFinite ? _way : 0;
    return switch (_wanted ?? _position.goal) {
      CloudyChatEnd(taken: false) => leftTo(const CloudyChatEnd())!,
      _ => 0,
    };
  }

  // The first of the messages that just [came] at the end, when it takes the
  // place of a bubble: it is there at once and grows out of that.
  _Row? _saidOf(List<_Row> came, Map<Object, double> wasAt) {
    final bubble = _ghosts.where((ghost) => ghost.types).lastOrNull;
    final said = came.where((row) => !_isFoot(row)).firstOrNull;
    if (bubble == null || said == null) return null;
    final isLast = _rows
        .skipWhile((row) => row != said)
        .every((row) => _isFoot(row) || !wasAt.containsKey(row.id));
    final from = bubble.bubble;
    final to = _find<RenderCloudyOutOfTyping>(said.box);
    if (!isLast || from == null || to == null) return null;
    _turn = CloudyTypingTurn(
      from.shift(_at(bubble)),
      strength: bubble.strength(leaving: bubble.seen < 1),
    );
    _turns = to;
    _turnsIn = said;
    _ghosts.remove(bubble);
    return said;
  }

  static T? _find<T extends RenderBox>(RenderObject under) {
    if (under is T) return under;
    T? found;
    under.visitChildren((child) => found ??= _find<T>(child));
    return found;
  }

  // Where in its row a bubble is seen. That is looked up as it is painted: the
  // sizes of boxes so far down are not to be asked for in a layout.
  static Rect? _bubbleIn(_Row row) {
    final box = CloudyTypingChat.bubbleIn(row.box);
    if (box == null) return null;
    return MatrixUtils.transformRect(
      box.getTransformTo(row.box),
      Offset.zero & box.size,
    );
  }

  void _goOnTurning(double seconds) {
    final turn = _turn;
    final box = _turns;
    if (turn == null || box == null) return;
    if (box.attached) box.markNeedsPaint();
    final way = SpringSimulation(
      CloudyMotion.follows,
      turn.share,
      1,
      turn.speed,
    );
    turn
      ..share = way.x(seconds)
      ..speed = way.dx(seconds);
    if (1 - turn.share > 0.004 || _stillUp.abs() > 0.5 && box.attached) return;
    _turn = _turns = _turnsIn = null;
  }

  // A bubble that leaves alone shrinks as it goes.
  void _shrink(
    _Row row,
    PaintingContext context,
    Offset offset,
    PaintingContextCallback painter,
  ) {
    final bubble = row.bubble;
    if (bubble == null || _column.still) return painter(context, offset);
    context.pushTransform(
      needsCompositing,
      offset,
      CloudyTypingChat.shrunk(
        bubble.shift(_at(row)),
        row.seen,
        fromRight: bubble.left > 0.5,
      ),
      painter,
    );
  }

  // What stands under the rows that were heard. While the chat goes along with
  // what grows over it, it stands where it stood: the way still to go is taken
  // off its place, and what grew comes up from behind it.
  bool _isFoot(_Row row) => row.index >= _column.heard && row.index >= 0;

  // How far over its place it is held; null while nothing holds it. [stood] is
  // where it stood on the screen until now.
  double? _heldFoot(double? stood) {
    final foot = _rowOf(_Edge.below);
    // A bubble stays on the box also while one's own message comes over it.
    final stays =
        (foot?.types ?? false) &&
        switch (_wanted ?? _position.goal) {
          CloudyChatEnd(:final sent) => sent,
          _ => false,
        };
    if (!_goesAlong && !stays || !_lastIn) return null;
    final past = _whole ? _way : _end - _view;
    if (past > 0) {
      if (_column.still) return null;
      // A bubble that has just come goes up with the lines over it.
      if (stood == null && (foot?.types ?? false)) return null;
      // Something came under it: it goes up with the rows as far as its place
      // on the box, and never down.
      return foot == null || stood == null
          ? past
          : math.min(past, math.max(0, foot.y - stood));
    }
    // Under it is the room for the next line.
    final written = _leads > 0 || _column.writes();
    if (!written || foot == null || stood == null) return null;
    return (foot.y - stood).clamp(past, 0);
  }

  // [line] is what has just come over it.
  void _holdFoot(double? stood, {required double line}) {
    final held = _heldFoot(stood);
    final foot = _rowOf(_Edge.below);
    // A message that a new line pushes on glides there. What stands over it
    // makes way for the cursor at once.
    final pushed =
        foot == null ||
            stood == null ||
            line <= _step ||
            line > _mostOfLine ||
            _written == null
        ? 0.0
        : (foot.y - (held ?? foot.ahead) - stood).clamp(0.0, line);
    for (final row in _rows) {
      final holds = held != null && _isFoot(row);
      final ahead = holds ? held : 0.0;
      // Where the chat goes no further it glides the rest, as one does that
      // was heard meanwhile; and one whose own move has just begun begins it
      // where it stood.
      final by = ahead - row.ahead;
      if (_moved.contains(row) && row.passes != null) {
        row.passes = row.passes! + by;
      } else if (!_column.still) {
        final moved = _moved.contains(row);
        if (moved || !holds) row.nudge += by;
        if (!moved && _isFoot(row) && row.id != _Edge.below) {
          row.nudge -= pushed;
        }
      }
      row.ahead = ahead;
    }
    _moved.clear();
    _startStir();
  }

  // The rows whose way to their place began in this layout.
  final Set<_Row> _moved = {};

  // Whether what stands under the rows has changed sides with one of them.
  bool _passed(List<_Row> had) {
    final line = had.indexWhere((row) => row.id == _Edge.below);
    final now = _rowOf(_Edge.below);
    if (line < 0 || now == null) return false;
    return had.skip(line + 1).any((row) {
      final its = _rowOf(row.id);
      return its != null && its.index < now.index;
    });
  }

  void _startStir() {
    if (_turn == null && !_rows.followedBy(_ghosts).any(_stirs)) return;
    final stir = _stir ??= _column.vsync.createTicker(_onStir);
    if (stir.isActive) return;
    _stirred = Duration.zero;
    stir.start();
  }

  bool _isGhost(_Row row) => _ghosts.contains(row);

  bool _stirs(_Row row) =>
      row.nudge != 0 || row.seen != (_isGhost(row) ? 0 : 1);

  void _onStir(Duration elapsed) {
    final seconds = (elapsed - _stirred).inMicroseconds / 1e6;
    _stirred = elapsed;
    if (seconds <= 0) return;
    (double, double) step(double from, double to, double speed, double near) {
      final way = SpringSimulation(CloudyMotion.travel, from, to, speed);
      final at = way.x(seconds);
      final dx = way.dx(seconds);
      return (at - to).abs() < near && dx.abs() < near * 20
          ? (to, 0)
          : (at, dx);
    }

    for (final row in _rows.followedBy(_ghosts)) {
      if (row.nudge != 0) {
        final (at, speed) = step(row.nudge, 0, row.nudgeSpeed, 0.3);
        row
          ..nudge = at
          ..nudgeSpeed = speed;
      }
      final to = _isGhost(row) ? 0.0 : 1.0;
      if (row.seen != to) {
        final (seen, speed) = step(row.seen, to, row.seenSpeed, 0.004);
        row
          ..seen = seen
          ..seenSpeed = speed;
        if (seen == 1) {
          row
            ..came = false
            ..waits = false
            ..passes = null;
        }
      }
    }
    _goOnTurning(seconds);
    final spent = _ghosts.where((row) => row.seen == 0).toList();
    if (spent.isNotEmpty) {
      _ghosts.removeWhere(spent.contains);
      markNeedsLayout();
    }
    if (_turn == null && !_rows.followedBy(_ghosts).any(_stirs)) {
      _stir!.stop();
      markNeedsSemanticsUpdate();
    }
    markNeedsPaint();
  }

  // -- drawing ----------------------------------------------------------------

  Offset _at(_Row row) => Offset(_column.padding.left, row.drawnAt);

  bool _drawn(_Row row) =>
      row.drawnAt < size.height && row.drawnAt + row.height > 0;

  // Layout alone cannot tell whether this layer made it onto the screen.
  // Even a retained layer can leave and return without another paint.
  VoidCallback? _stopWatching;
  bool _onScreen = false;
  final Set<Object> _visibleEnds = {};

  /// Whether the last paint showed the lower edge of [id].
  bool showsEnd(Object id) =>
      attached && _onScreen && _visibleEnds.contains(id);

  void _composed(Layer layer) {
    if (_onScreen == layer.attached) return;
    _onScreen = layer.attached;
    _column.onSight();
  }

  final LayerHandle<ClipRectLayer> _clip = LayerHandle<ClipRectLayer>();

  @override
  void dispose() {
    _stopWatching?.call();
    _clip.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    _stopWatching ??= context.addCompositionCallback(_composed);
    _visibleEnds.clear();
    _column.onSight();
    _read = _reading();
    _painted = true;
    final veil = _column.veil.value.clamp(0.0, 1.0);
    if (_rows.isEmpty && _ghosts.isEmpty) {
      _clip.layer = null;
      return;
    }
    // What stands under the rows shows at once, whatever holds the rows back
    // for a placeholder to leave.
    bool stands(_Row row) => identical(row.id, _Edge.below);
    // So does the message a bubble grows into.
    bool shows(_Row row) => stands(row) || identical(row, _turnsIn);
    if (veil == 0 && !_all.any(shows)) {
      _clip.layer = null;
      return;
    }
    final foot = _rows.where((row) => row.ahead > 0).firstOrNull;
    // What has just come is not cut by the edge of what still makes way for it.
    final leads = _rows
        .where((row) => stands(row) && row.nudge < 0)
        .firstOrNull;
    void rows(PaintingContext context, Offset offset) {
      void draw(
        PaintingContext context,
        Offset offset,
        Iterable<_Row> some, {
        bool leaving = false,
      }) {
        for (final (i, row) in some.indexed) {
          if (!_drawn(row)) continue;
          if (row.types) row.bubble = _bubbleIn(row);
          final own = row.strength(leaving: leaving);
          final seen = shows(row) ? own : own * veil;
          if ((seen * 255).round() == 0) continue;
          final cover = foot ?? (row.came ? leads : null);
          final gap = leaving
              ? _between(row.over, row.under)
              : row.came
              ? _between(
                  _rows.take(i).where((row) => !row.came).lastOrNull,
                  _rows.skip(i + 1).where((row) => !row.came).firstOrNull,
                )
              : null;
          final end = row.drawnAt + row.height;
          if (!leaving &&
              row.height > 0 &&
              end <= _view + 0.5 &&
              (gap == null || end > gap.top && end <= gap.bottom + 0.5) &&
              (cover == null ||
                  row.index >= cover.index ||
                  end <= cover.drawnAt) &&
              (_seam == null || (_seamDown ? end > _seam! : end <= _seam!))) {
            _visibleEnds.add(row.id);
          }
          void plain(PaintingContext context, Offset offset) =>
              _paintBehind(row, cover, context, offset);
          void whole(PaintingContext context, Offset offset) =>
              leaving && row.types
              ? _shrink(row, context, offset, plain)
              : plain(context, offset);
          void faint(PaintingContext context, Offset offset) => seen == 1
              ? whole(context, offset)
              : context.pushOpacity(offset, (seen * 255).round(), whole);
          if (gap == null) {
            faint(context, offset);
            continue;
          }
          if (gap.height <= 0) continue;
          context.pushClipRect(needsCompositing, offset, gap, faint);
        }
      }

      void there(PaintingContext context, Offset offset) {
        draw(context, offset, _ghosts, leaving: true);
        draw(context, offset, _rows);
      }

      final seam = _seam;
      if (seam == null) return there(context, offset);
      final cut = seam.clamp(0.0, size.height);
      final above = Rect.fromLTRB(0, 0, size.width, cut);
      final under = Rect.fromLTRB(0, cut, size.width, size.height);
      context
        ..pushClipRect(
          needsCompositing,
          offset,
          _seamDown ? above : under,
          (context, offset) => _away
              .where(_drawn)
              .forEach((row) => context.paintChild(row.box, offset + _at(row))),
        )
        ..pushClipRect(
          needsCompositing,
          offset,
          _seamDown ? under : above,
          there,
        );
    }

    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      rows,
      oldLayer: _clip.layer,
    );
  }

  // Draws [row]; what of it lies where [foot] still stands goes out in the room
  // between the two.
  void _paintBehind(
    _Row row,
    _Row? foot,
    PaintingContext context,
    Offset offset,
  ) {
    void plain(PaintingContext context, Offset offset) =>
        context.paintChild(row.box, offset + _at(row));
    if (foot == null || row.index >= foot.index) return plain(context, offset);
    final end = foot.drawnAt;
    final room = math.max<double>(1, _column._over(foot));
    if (row.drawnAt + row.height <= end - room + 0.5) {
      return plain(context, offset);
    }
    if (row.drawnAt >= end) return;
    cloudyPaintSoft(
      context,
      offset,
      this,
      Rect.fromLTRB(0, 0, size.width, end),
      soft: room,
      side: AxisDirection.down,
      painter: plain,
    );
  }

  // The room between two rows as they are drawn now.
  Rect _between(_Row? over, _Row? under) => Rect.fromLTRB(
    0,
    over == null ? 0 : over.drawnAt + over.height,
    size.width,
    under?.drawnAt ?? size.height,
  );

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    for (final row in _all) {
      if (!identical(row.box, child)) continue;
      final at = _at(row);
      transform.translateByDouble(at.dx, at.dy, 0, 1);
      return;
    }
    // Kept alive out of reach: it lies nowhere.
    transform.setZero();
  }

  @override
  (double, double) openedAt(RenderObject node) {
    RenderObject? at = node;
    for (; at != null && at.parent != this; at = at.parent) {}
    final row = at == null
        ? null
        : _rows.where((r) => identical(r.box, at)).firstOrNull;
    if (row == null) return (0, 0);
    final i = _rows.indexOf(row);
    final over = i > 0 ? row.part - _rows[i - 1].part : 0.0;
    final under = i + 1 < _rows.length ? _rows[i + 1].part - row.part : 0.0;
    return (math.max(0, over), math.max(0, under));
  }

  @override
  bool paintsChild(RenderBox child) =>
      !(child.parentData! as _RowData).keptAlive;

  @override
  Rect? describeApproximatePaintClip(RenderObject child) => Offset.zero & size;

  @override
  Rect describeSemanticsClip(RenderObject? child) =>
      Rect.fromLTRB(0, -_ahead, size.width, size.height + _ahead);

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position)) return false;
    for (final row in _rows.reversed) {
      if (!_drawn(row)) continue;
      final hit = result.addWithPaintOffset(
        offset: _at(row),
        position: position,
        hitTest: (result, at) => row.box.hitTest(result, position: at),
      );
      if (hit) return true;
    }
    return false;
  }

  @override
  RevealedOffset getOffsetToReveal(
    RenderObject target,
    double alignment, {
    Rect? rect,
    Axis? axis,
  }) {
    final bounds = MatrixUtils.transformRect(
      target.getTransformTo(this),
      rect ?? target.paintBounds,
    );
    // The position counts upward, so its leading edge is the lower one.
    final free = size.height - bounds.height;
    final down = free * (1 - alignment) - bounds.top;
    return RevealedOffset(
      offset: _position.pixels + down,
      rect: bounds.shift(Offset(0, down)),
    );
  }

  @override
  void showOnScreen({
    RenderObject? descendant,
    Rect? rect,
    Duration duration = Duration.zero,
    Curve curve = Curves.ease,
  }) {
    final shown = RenderViewportBase.showInViewport(
      descendant: descendant,
      viewport: this,
      offset: _position,
      rect: rect,
      duration: duration,
      curve: curve,
    );
    super.showOnScreen(rect: shown, duration: duration, curve: curve);
  }
}
