// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// What takes the place of something else: one state of a part for another,
// one note for the next. It crosses over by painting alone, and turns round
// from where it stands. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/fade.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/growing.dart';
import 'package:cloudy_xui/src/keeper.dart' show CloudyRests;
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/whole.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// The room a [CloudySwap] takes.
enum CloudySwapRoom {
  /// That of what stands in it, at once.
  still,

  /// Its height travels to that of what stands in it, also when that changes
  /// by itself. In a list what a finger holds stays under it.
  glides,

  /// Its width does, in a line whose other parts make room.
  widens,
}

/// A room that may be on its way to another width.
abstract interface class CloudyRoomAhead {
  /// How wide it is once it stands.
  double get widthAhead;

  /// How much wider it will be than it is now: what the boxes round it will
  /// take of that width too.
  double get widthGain;
}

/// How wide [at] will be once the rooms in it stand: a room that is on its way
/// to another width counts for the one it will have, so words beside it are
/// laid out once, for their width at the end. Internal.
double cloudyWidthAhead(RenderBox at) {
  var wide = at.size.width;
  void add(RenderObject node) {
    if (node case final CloudyRoomAhead room) {
      wide += room.widthGain;
      return;
    }
    node.visitChildren(add);
  }

  add(at);
  return wide;
}

/// Room for one thing at a time: [child] comes, gives way to the next one, and
/// goes when it is null. What leaves keeps the size it had, takes no touch and
/// says nothing. A frame of the way builds nothing, and lays out nothing but a
/// room that travels.
class CloudySwap extends StatefulWidget {
  /// The room for [child].
  const CloudySwap({
    required this.child,
    super.key,
    this.state,
    this.room = CloudySwapRoom.still,
    this.inTurn = false,
    this.alignment,
    this.arrives = false,
    this.grows = false,
    this.focus = true,
    this.late = true,
  });

  /// What [child] stands for. Two children are the same thing, which just
  /// changes, when this is equal in both; without it, when they have the same
  /// type and key.
  final Object? state;

  /// What stands in it now; null for nothing.
  final Widget? child;

  /// The room it takes.
  final CloudySwapRoom room;

  /// Whether one waits for the other, as two texts in one place have to: the
  /// old one is gone by half way. Else they cross.
  final bool inTurn;

  /// The spot of the room that stands still: where what leaves stands against
  /// what comes, and which edge a room that travels opens from. [child] is as
  /// large as it likes then. Null is the start, [child] filling the room.
  final AlignmentGeometry? alignment;

  /// Whether the first [child] comes too, as in a place that was empty until
  /// now.
  final bool arrives;

  /// Whether both also change their size, as one sign that turns into another
  /// does.
  final bool grows;

  /// Whether something in [child] can take the focus, which it must not on its
  /// way out. Words and drawings cannot, and cost less without the guard.
  final bool focus;

  /// Whether a line in a room that opens waits for a little space under it too.
  /// Off, it is there once it fits, and a last line that stood there before the
  /// room grew under it does not go pale on the way.
  final bool late;

  @override
  State<CloudySwap> createState() => _CloudySwapState();
}

/// The places of a part that are mostly empty: one that never held anything
/// costs nothing, and what comes to it later still comes. A part's state holds
/// one of these for as long as it lives.
class CloudyPlaces {
  final Set<Object> _empty = {};
  final Set<Object> _used = {};

  /// What stands in [place]; null while nothing ever did.
  Widget? call(
    Object place,
    Widget? child, {
    Object? state,
    CloudySwapRoom room = CloudySwapRoom.glides,
    AlignmentGeometry? alignment,
    bool inTurn = false,
    bool focus = true,
  }) {
    if (child == null && !_used.contains(place)) {
      _empty.add(place);
      return null;
    }
    _used.add(place);
    return CloudySwap(
      key: ValueKey(place),
      // What stands in one place is one thing, whatever is put round it.
      state: state ?? place,
      room: room,
      alignment: alignment,
      inTurn: inTurn,
      focus: focus,
      arrives: _empty.contains(place),
      child: child,
    );
  }
}

/// What tells one text from another: its words, not its figures. A figure that
/// changes changes where it stands. Null for anything but a [Text], which the
/// app moves by itself.
Object? cloudyWordsOf(Widget? child) => switch (child) {
  Text(:final data?) => cloudyWords(data),
  _ => null,
};

/// [words] with every figure as the same one.
String cloudyWords(String words) => words.replaceAll(RegExp(r'\d+'), '0');

class _Guest {
  _Guest(this.state, this.child);

  final Object? state;
  Widget child;

  /// Null while it never came or went.
  CloudyGlide? shown;

  bool isAlso(Object? state, Widget child) =>
      this.state == state &&
      (state != null || Widget.canUpdate(this.child, child));
}

class _CloudySwapState extends State<CloudySwap> with TickerProviderStateMixin {
  late final CloudyGrowth? _growth = switch (widget.room) {
    CloudySwapRoom.still => null,
    CloudySwapRoom.glides => CloudyGrowth(context: context, vsync: this),
    CloudySwapRoom.widens => CloudyGrowth(
      context: context,
      vsync: this,
      axis: Axis.horizontal,
    ),
  };

  // Nothing travels: a room that gets smaller waits until what leaves it is
  // gone.
  bool _waits = false;

  // The one that stands here is the last; the others are leaving.
  final List<_Guest> _guests = [];
  _Guest? _here;

  CloudyGlide _shown(_Guest guest, double at) =>
      guest.shown ??= CloudyGlide(vsync: this, value: at)..addListener(_sweep);

  @override
  void initState() {
    super.initState();
    if (widget.child case final child?) {
      _guests.add(_here = _Guest(widget.state, child));
    }
    if (widget.arrives) _shownFirst = _here;
  }

  _Guest? _shownFirst;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_shownFirst case final first?) {
      _shownFirst = null;
      _shown(first, 0).go(context, 1, moves: false);
    }
  }

  @override
  void didUpdateWidget(CloudySwap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = _here;
    final child = widget.child;
    if (child == null) {
      _here = null;
    } else {
      final same = _guests.indexWhere((g) => g.isAlso(widget.state, child));
      final guest = same < 0
          ? _Guest(widget.state, child)
          : (_guests.removeAt(same)..child = child);
      _guests.add(guest);
      _here = guest;
    }
    if (identical(before, _here)) return;
    _waits = _growth != null && cloudyReduceMotion(context);
    if (before != null) _shown(before, 1).go(context, 0, moves: false);
    if (_here case final here?) {
      _shown(here, 0).go(context, 1, moves: false);
    }
    // One that was called back before it had a frame does not move again.
    _sweep();
  }

  bool _gone(_Guest guest) => !identical(guest, _here) && !guest.shown!.moving;

  void _sweep() {
    if (!_guests.any(_gone)) return;
    cloudyOutOfBuild(() {
      if (!mounted) return;
      final gone = [..._guests.where(_gone)];
      if (gone.isEmpty) return;
      setState(() => _guests.removeWhere(gone.contains));
      // Its fade lets go of it in this build, and it is still telling.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final guest in gone) {
          guest.shown!.dispose();
        }
      });
    });
  }

  @override
  void dispose() {
    for (final guest in _guests) {
      guest.shown?.dispose();
    }
    _growth?.dispose();
    super.dispose();
  }

  double Function()? _size(_Guest guest) =>
      !widget.grows || guest.shown == null || cloudyReduceMotion(context)
      ? null
      : () => cloudyGrown(guest.shown!.value);

  @override
  Widget build(BuildContext context) => _Room(
    growth: _growth,
    room: widget.room,
    taken: _here != null,
    waits: _waits,
    arrives: widget.arrives,
    late: widget.late,
    alignment:
        (widget.alignment ??
                (widget.room == CloudySwapRoom.widens
                    ? AlignmentDirectional.centerStart
                    : null))
            ?.resolve(Directionality.maybeOf(context) ?? TextDirection.ltr),
    children: [
      for (final guest in _guests)
        CloudyFade(
          key: ObjectKey(guest),
          on: guest.shown,
          shows: () => switch (guest.shown?.value) {
            null => 1,
            final at => widget.inTurn ? 2 * at - 1 : at,
          },
          scale: _size(guest),
          there: () => identical(guest, _here),
          child: widget.focus
              ? ExcludeFocus(
                  excluding: !identical(guest, _here),
                  child: guest.child,
                )
              : guest.child,
        ),
    ],
  );
}

class _Room extends MultiChildRenderObjectWidget {
  const _Room({
    required this.growth,
    required this.room,
    required this.taken,
    required this.waits,
    required this.arrives,
    required this.late,
    required this.alignment,
    required super.children,
  });

  final CloudyGrowth? growth;
  final CloudySwapRoom room;
  final bool taken;
  final bool waits;
  final bool arrives;
  final bool late;
  final Alignment? alignment;

  @override
  _RenderRoom createRenderObject(BuildContext context) => _RenderRoom(
    growth,
    room,
    alignment,
    taken: taken,
    waits: waits,
    arrives: arrives,
    late: late,
  );

  @override
  void updateRenderObject(BuildContext context, _RenderRoom renderObject) =>
      renderObject
        ..taken = taken
        ..waits = waits
        ..alignment = alignment;
}

class _RoomParentData extends ContainerBoxParentData<RenderBox> {
  // What it was laid out in while it stood here.
  BoxConstraints? kept;

  // The things in it, looked up once for a way.
  CloudyWholes? wholes;
  Size? had;
}

/// The last child is the one that stands here; it alone decides the room.
class _RenderRoom extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _RoomParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _RoomParentData>
    implements CloudyRoomAhead, CloudyRests {
  _RenderRoom(
    this._growth,
    this._room,
    this._alignment, {
    required this._taken,
    required this._waits,
    required this._arrives,
    required this._late,
  });

  final CloudyGrowth? _growth;
  final CloudySwapRoom _room;
  final bool _arrives;
  final bool _late;

  /// The spot of the room that stands still.
  Alignment? get alignment => _alignment;
  Alignment? _alignment;
  set alignment(Alignment? value) {
    if (value == _alignment) return;
    _alignment = value;
    markNeedsLayout();
  }

  /// Whether the last child stands here; else all of them are leaving.
  bool get taken => _taken;
  bool _taken;
  set taken(bool value) {
    if (value == _taken) return;
    _taken = value;
    markNeedsLayout();
  }

  /// Whether a room that gets smaller waits until what leaves it is gone.
  bool get waits => _waits;
  bool _waits;
  set waits(bool value) {
    if (value == _waits) return;
    _waits = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _RoomParentData) {
      child.parentData = _RoomParentData();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _growth?.join(this);
  }

  @override
  void detach() {
    _growth?.leave(this);
    super.detach();
  }

  RenderBox? get _here => _taken ? lastChild : null;

  bool get _wide => _room == CloudySwapRoom.widens;
  double _along(Size size) => _wide ? size.width : size.height;
  double _beside(Size size) => _wide ? size.height : size.width;
  Size _sized(double along, double beside) =>
      _wide ? Size(along, beside) : Size(beside, along);

  BoxConstraints _inner(BoxConstraints constraints) => switch (_room) {
    CloudySwapRoom.still =>
      _alignment == null ? constraints : constraints.loosen(),
    CloudySwapRoom.glides =>
      constraints
          .copyWith(minHeight: 0, maxHeight: double.infinity)
          .copyWith(minWidth: constraints.hasTightWidth ? null : 0),
    CloudySwapRoom.widens => constraints.copyWith(minWidth: 0),
  };

  RenderBox? _stood;
  double? _had;
  bool _placed = false;
  Duration? _changed;

  // Three frames of a 60 Hz screen: what changes its size again within them
  // moves by itself, and is not made to trail behind its own movement.
  static const Duration _again = Duration(milliseconds: 50);

  // Tells the room how long what stands in it is now.
  void _follow(CloudyGrowth growth, RenderBox? here, double full) {
    final same = identical(here, _stood);
    final had = _had;
    _stood = here;
    _had = full;
    if (!_placed) {
      _placed = true;
      if (_arrives && had == null) {
        growth
          ..land(0)
          ..send(full);
      } else {
        growth.land(full);
      }
      return;
    }
    if (had == null || (full - had).abs() <= precisionErrorTolerance) return;
    final now = SchedulerBinding.instance.currentFrameTimeStamp;
    final last = _changed;
    final moves = same && last != null && now - last < _again;
    if (same) _changed = now;
    moves ? growth.carry(full - had) : growth.send(full);
  }

  @override
  void performLayout() {
    final inner = _inner(constraints);
    final here = _here;
    var longest = 0.0;
    var broadest = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final data = child.parentData! as _RoomParentData;
      if (child == here) data.kept = inner;
      child.layout(data.kept ??= inner, parentUsesSize: true);
      if (!_cut || data.had != child.size) data.wholes = null;
      data.had = child.size;
      longest = math.max(longest, _along(child.size));
      broadest = math.max(broadest, _beside(child.size));
    }
    final growth = _growth;
    if (growth == null) {
      size = constraints.constrain(here?.size ?? Size.zero);
    } else {
      final needs = here == null ? 0.0 : _along(here.size);
      final full = _waits && childCount > 0 ? math.max(needs, longest) : needs;
      _follow(growth, here, full);
      size = constraints.constrain(
        _sized(
          growth.moving ? math.max(0, growth.extent) : full,
          here == null ? broadest : _beside(here.size),
        ),
      );
    }
    if (_alignment case final alignment?) {
      for (var child = firstChild; child != null; child = childAfter(child)) {
        (child.parentData! as _RoomParentData).offset = alignment.alongOffset(
          size - child.size as Offset,
        );
      }
    } else {
      for (var child = firstChild; child != null; child = childAfter(child)) {
        (child.parentData! as _RoomParentData).offset = Offset.zero;
      }
    }
    _noteAhead();
    final cut = growth != null && longest > _along(size) + 0.01;
    if (cut == _cut) return;
    _cut = cut;
    markNeedsCompositingBitsUpdate();
  }

  double _aheadNow = 0;
  double _gainNow = 0;

  // How wide the room will stand once what is on its way has arrived, kept
  // from the last layout so a box round it may ask while it lays itself out.
  @override
  double get widthAhead => _aheadNow;

  @override
  double get widthGain => _gainNow;

  void _noteAhead() {
    _aheadNow = _wide
        ? _here?.getMaxIntrinsicWidth(double.infinity) ?? 0
        : _here?.size.width ?? 0;
    _gainNow = _aheadNow - size.width;
  }

  // Whether the room is smaller than what stands in it now. The fade at its
  // edge is a layer then.
  bool _cut = false;

  @override
  bool get alwaysNeedsCompositing => _cut;

  double _long(double full) => switch (_growth) {
    final growth? when growth.moving => math.max(0, growth.extent),
    _ => full,
  };

  Size _told(Size full) =>
      _growth == null ? full : _sized(_long(_along(full)), _beside(full));

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(
    _told(_here?.getDryLayout(_inner(constraints)) ?? Size.zero),
  );

  @override
  double restsAt(double Function(RenderBox child) of) => switch (_here) {
    final here? => of(here),
    null => 0,
  };

  double _wideNow(double full) => _wide ? _long(full) : full;
  double _highNow(double full) => _wide ? full : _long(full);

  @override
  double computeMinIntrinsicWidth(double height) =>
      _wideNow(_here?.getMinIntrinsicWidth(height) ?? 0);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _wideNow(_here?.getMaxIntrinsicWidth(height) ?? 0);

  @override
  double computeMinIntrinsicHeight(double width) =>
      _highNow(_here?.getMinIntrinsicHeight(width) ?? 0);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _highNow(_here?.getMaxIntrinsicHeight(width) ?? 0);

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final child = _here ?? firstChild;
    final line = child?.getDistanceToActualBaseline(baseline);
    if (child == null || line == null) return null;
    return line + (child.parentData! as _RoomParentData).offset.dy;
  }

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final here = _here;
    final inner = _inner(constraints);
    final line = here?.getDryBaseline(inner, baseline);
    final alignment = _alignment;
    if (here == null || line == null || alignment == null) return line;
    final own = here.getDryLayout(inner);
    final whole = constraints.constrain(_told(own));
    return line + alignment.alongOffset(whole - own as Offset).dy;
  }

  // It cuts only the way it opens: a picture higher than its line stays whole.
  static const double _over = 40;

  Rect get _window => _wide
      ? Rect.fromLTRB(0, -_over, size.width, size.height + _over)
      : Rect.fromLTRB(-_over, 0, size.width + _over, size.height);

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_cut) return defaultPaint(context, offset);
    if (_along(size) > 0) _paintCut(context, offset);
  }

  // What the room is too small for shows line by line and thing by thing, each
  // once there is room for all of it.
  void _paintCut(PaintingContext context, Offset offset) {
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final guest = child;
      final data = guest.parentData! as _RoomParentData;
      final along = _wide ? data.offset.dx : data.offset.dy;
      final full = _along(guest.size);
      final from = math.max<double>(0, -along);
      final to = math.min(full, _along(size) - along);
      if (from <= 0.01 && to >= full - 0.01) {
        context.paintChild(guest, offset + data.offset);
        continue;
      }
      // One that comes in is not seen in its first frames, and has nothing to
      // be read yet.
      if (data.wholes?.isEmpty ?? true) {
        data.wholes = CloudyWholes.of(
          guest,
          axis: _wide ? Axis.horizontal : Axis.vertical,
        );
      }
      data.wholes!.paint(
        context,
        offset + data.offset,
        guest,
        (context, offset) => context.paintChild(guest, offset),
        from: from,
        to: to,
        slow: _late,
      );
    }
  }

  @override
  Rect? describeApproximatePaintClip(RenderObject child) =>
      _cut ? _window : null;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
