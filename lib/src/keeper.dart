// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// What a part that changes its height in a list owes the list: what a finger
// holds stays under the finger, and what lies out of sight moves nothing in
// sight. Every part that opens, shuts or grows on its way asks here. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async' show scheduleMicrotask;
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The fingers on the screen, for the parts that listen. One route for all.
abstract final class CloudyFingers {
  static final Map<int, Offset> _down = {};
  static final List<VoidCallback> _heard = [];
  static ({int pointer, Offset at})? _last;

  /// Follows the fingers until as many [leave]; [heard] runs once one lands or
  /// goes.
  static void join(VoidCallback heard) {
    if (_heard.isEmpty) {
      GestureBinding.instance.pointerRouter.addGlobalRoute(_route);
    }
    _heard.add(heard);
  }

  /// Ends a [join] with the same callback.
  static void leave(VoidCallback heard) {
    _heard.remove(heard);
    if (_heard.isNotEmpty) return;
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_route);
    _down.clear();
    _last = null;
  }

  static void _route(PointerEvent event) {
    switch (event) {
      case PointerDownEvent():
        _down[event.pointer] = event.position;
        _last = (pointer: event.pointer, at: event.position);
      case PointerMoveEvent() when _down.containsKey(event.pointer):
        _down[event.pointer] = event.position;
        _last = (pointer: event.pointer, at: event.position);
        return;
      case PointerUpEvent() || PointerCancelEvent():
        if (_down.remove(event.pointer) == null) return;
      default:
        return;
    }
    for (final heard in [..._heard]) {
      heard();
    }
  }

  /// A finger inside [window], the one that has been there longest.
  static ({int pointer, Offset at})? on(Rect window) {
    for (final MapEntry(key: pointer, value: at) in _down.entries) {
      if (window.contains(at)) return (pointer: pointer, at: at);
    }
    return null;
  }

  /// Where the last finger was inside [window], for the fling it began.
  static ({int pointer, Offset at})? lastOn(Rect window) => switch (_last) {
    final last? when window.contains(last.at) => last,
    _ => null,
  };
}

/// A list, or the rows in one, that keeps the reader's place by itself. A part
/// in it leaves the list alone: two would do it twice.
abstract interface class CloudyKeepsPlace;

/// A box that knows how high it will be once nothing in it moves any more.
/// Every box of ours whose height is on its way somewhere is one, and every
/// column of ours that such a box may stand in.
abstract interface class CloudyRests {
  /// That height, each child as high as [of] says.
  double restsAt(double Function(RenderBox child) of);
}

/// A box that gives a child only a share of its height, so what changes in the
/// child moves the rows under the box by that share.
abstract interface class CloudyShares implements CloudyRests {
  /// How much it grows by for each pixel [child] grows.
  double shareOf(RenderObject child);
}

/// How high [box] will be once nothing in it moves any more. One whose height
/// follows a rule this does not know stays as high as it is. In a layout this
/// is only to be asked in a callback, because it reads sizes far down.
double cloudyRestsAt(RenderBox box) {
  final constraints = box.constraints;
  final now = box.size.height;
  if (constraints.hasTightHeight) return now;
  final fills = constraints.hasBoundedHeight;
  return constraints.constrainHeight(switch (box) {
    final CloudyRests rests => rests.restsAt(cloudyRestsAt),
    RenderAnimatedSize(:final child?) => cloudyRestsAt(child),
    RenderPositionedBox(:final child?, :final heightFactor)
        when heightFactor != null || !fills =>
      cloudyRestsAt(child) * (heightFactor ?? 1),
    RenderPadding(:final child?) =>
      now + cloudyRestsAt(child) - child.size.height,
    // One that shows its child in another size, or not at all, goes by more
    // than the child's height.
    RenderProxyBox(:final child?) when child.size.height == now =>
      cloudyRestsAt(child),
    final RenderAbstractLayoutBuilderMixin<Object?, RenderBox> built
        when built.child?.size.height == now =>
      cloudyRestsAt(built.child!),
    RenderFlex(direction: Axis.vertical, mainAxisSize: MainAxisSize.max)
        when fills =>
      now,
    RenderFlex(direction: Axis.horizontal) ||
    RenderStack() => _besideAtRest(box),
    RenderFlex() ||
    RenderTable() ||
    RenderWrap() ||
    RenderListBody() => cloudyStackedAtRest(box, cloudyRestsAt),
    _ => now,
  });
}

// Of things that stand beside or on each other the highest counts. What takes
// its size from the box says nothing about that.
double _besideAtRest(RenderBox box) {
  var now = 0.0;
  var rests = 0.0;
  box.visitChildren((child) {
    if (child.parentData case StackParentData(isPositioned: true)) return;
    if (child is! RenderBox) return;
    now = math.max(now, child.size.height);
    rests = math.max(rests, cloudyRestsAt(child));
  });
  return box.size.height + rests - now;
}

/// [cloudyRestsAt] for a [box] whose children stand under each other, some of
/// them side by side: what gets lower takes along what begins under it.
double cloudyStackedAtRest(RenderBox box, double Function(RenderBox child) of) {
  // The lowest edge so far, as it is and as it will be, and how far that moves
  // what begins under it.
  var now = 0.0;
  var rests = 0.0;
  var by = 0.0;
  box.visitChildren((child) {
    if (child is! RenderBox) return;
    final top = switch (child.parentData) {
      BoxParentData(:final offset) => offset.dy,
      _ => 0.0,
    };
    if (top >= now - 0.5) by = rests - now;
    rests = math.max(rests, top + by + of(child));
    now = math.max(now, top + child.size.height);
  });
  return box.size.height + rests - now;
}

/// Told by a part that changes its size because a person asked it to: a chat
/// is not taken along by it.
class CloudyOpenedByHand extends Notification {
  const CloudyOpenedByHand._(this.part, this.widget);

  /// The part that changes its size.
  final RenderObject? part;

  /// What it is.
  final Widget widget;

  /// Tells the chat round [context], if there is one.
  static void tell(BuildContext context) => CloudyOpenedByHand._(
    context.findRenderObject(),
    context.widget,
  ).dispatch(context);
}

/// Keeps the list round one part while the part changes its height.
class CloudyKeeper {
  /// Keeps the list round the part at `_context`. With [headed], what stands
  /// over the part is its heading and keeps its place while nobody holds the
  /// list, also in a list that grows upward; else the part grows upward there.
  /// `_onHand` runs once a finger lands or goes.
  CloudyKeeper(this._context, {this.headed = false, this._onHand});

  final BuildContext Function() _context;

  /// See the constructor.
  final bool headed;

  final VoidCallback? _onHand;
  bool _watches = false;

  void _heard() => _onHand?.call();

  /// Knows from now on where the fingers are. One that has landed before is not
  /// seen: a part that can move while it is held watches as long as it is
  /// there.
  void watch() {
    if (_watches) return;
    _watches = true;
    CloudyFingers.join(_heard);
  }

  /// Ends [watch].
  void rest() {
    if (!_watches) return;
    _watches = false;
    CloudyFingers.leave(_heard);
  }

  ScrollPosition? _position;

  /// The list whose length the part is a share of, looked up anew; null where
  /// the part stands in none. A list that is only as long as its rows scrolls
  /// nothing: the one round it does.
  ScrollPosition? find() {
    _position = null;
    var at = _context();
    while (at.mounted) {
      final list = at.findAncestorStateOfType<ScrollableState>();
      if (list == null) return null;
      if (axisDirectionToAxis(list.axisDirection) == Axis.vertical &&
          list.widget.physics is! NeverScrollableScrollPhysics) {
        return _position = list.position;
      }
      at = list.context;
    }
    return null;
  }

  /// The list [find] found last.
  ScrollPosition? get list => _position;

  /// The window the list is seen through, when a change of [box]'s height is a
  /// change of the list's length that nobody else answers for.
  RenderBox? windowOf(RenderBox box) {
    final list = _position;
    if (list == null || list is CloudyKeepsPlace || !box.attached) return null;
    for (var above = box.parent; above != null; above = above.parent) {
      if (above is CloudyKeepsPlace) return null;
      if (above is! RenderBox) continue;
      // Moved under it in this very frame: it has no height to speak of yet.
      if (!above.hasSize) return null;
      // A list that is as long as its rows has no window of its own.
      if (above is RenderAbstractViewport &&
          above.constraints.hasBoundedHeight) {
        return above.hasSize && list.hasContentDimensions ? above : null;
      }
      if (above.constraints.hasTightHeight) return null;
    }
    return null;
  }

  /// Whether a finger drags the list, or has flung it.
  bool get held {
    final list = _position;
    return list != null &&
        list.isScrollingNotifier.value &&
        list.userScrollDirection != ScrollDirection.idle;
  }

  // Decided when a finger lands and kept until the list has come to rest.
  bool? _keepsUnder;
  int? _hand;

  /// Whether a finger is on the list as [keepsUnder] last saw it.
  bool get inHand => _hand != null;

  /// Whether what lies under [box], rather than what lies over it, has to keep
  /// its place in [window].
  bool keepsUnder(RenderBox box, RenderBox window) {
    final list = _position!;
    final seen = window.localToGlobal(Offset.zero) & window.size;
    var top = box.localToGlobal(Offset.zero).dy;
    var end = top + box.size.height;
    // It reaches no lower than what it is folded into.
    for (var at = box.parent; at != null && at != window; at = at.parent) {
      if (at case final RenderBox around when at is CloudyShares) {
        final edge = around.localToGlobal(Offset(0, around.size.height)).dy;
        top = math.min(top, edge);
        end = math.min(end, edge);
      }
    }
    // In a list that grows upward the rows over the part move, not those under
    // it, so the same correction holds what is over it.
    final up = list.axisDirection == AxisDirection.up;
    final moving = list.isScrollingNotifier.value;
    var hand = CloudyFingers.on(seen);
    if (hand == null) {
      _hand = null;
      if (!moving) {
        _keepsUnder = null;
      } else if (_keepsUnder == null && held) {
        // Flung before the part began to move.
        hand = CloudyFingers.lastOn(seen);
        if (hand != null) {
          _keepsUnder = up ? end > hand.at.dy : end <= hand.at.dy;
        }
      }
    } else if (_hand != hand.pointer || _keepsUnder == null) {
      _hand = hand.pointer;
      _keepsUnder = up ? end > hand.at.dy : end <= hand.at.dy;
    }
    if (_keepsUnder case final keeps?) return keeps;
    if (!up) return end <= seen.top;
    return headed ? top >= seen.top : top >= seen.bottom;
  }

  double _owed = 0;
  bool _due = false;

  /// [box] is about to be [by] taller than its last layout made it. To be told
  /// from a clock's tick: the last word before the layout counts.
  void grow(RenderBox box, double by) {
    _owed = by;
    if (_due || by == 0) return;
    // A fling puts the list at its own place in this same round of ticks,
    // before this one or after it. The microtasks run once all have ticked and
    // before the layout, so the list moves by both in the frame of the new
    // height.
    _due = true;
    scheduleMicrotask(() {
      _due = false;
      if (_owed == 0 || !box.attached || !box.hasSize || !_context().mounted) {
        return;
      }
      find();
      final window = windowOf(box);
      if (window == null || !keepsUnder(box, window)) return;
      final list = _position!;
      var to = list.pixels + _owed * shareOf(box, window);
      // At its start the list stands past it as long as a finger rests on it,
      // and goes home by itself when that lets go.
      if (!inHand || !list.physics.shouldAcceptUserOffset(list)) {
        to = math.max(list.minScrollExtent, to);
      }
      if (to != list.pixels) list.correctBy(to - list.pixels);
    });
  }

  /// How much of a change of [box]'s height reaches the rows in [window].
  static double shareOf(RenderBox box, RenderBox window) {
    var share = 1.0;
    RenderObject at = box;
    for (var up = at.parent; up != null && up != window; up = up.parent) {
      if (up case final CloudyShares shares) share *= shares.shareOf(at);
      at = up;
    }
    return share;
  }
}
