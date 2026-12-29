// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The room a page has left for a part that is alone in it: what is all there is
// in the scroll view of a page's body is as high as that view, less the padding
// round it and the notices beside it. What else is there is known once the view
// is laid out, so the body looks then, and has the part laid out once more in
// the same frame where the two do not agree. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The body of a page, which has room for a [CloudyPageRoom] in it. What lays
/// it out asks for its baseline each time, and is told of none.
class CloudyPageBody extends SingleChildRenderObjectWidget {
  /// Looks after the rooms in [child].
  const CloudyPageBody({required super.child, super.key});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderBody();
}

class _RenderBody extends RenderProxyBox {
  final Set<_RenderRoom> _rooms = {};
  final Set<_RenderBeside> _notices = {};

  double _topOf(RenderBox box) =>
      box.localToGlobal(Offset.zero, ancestor: this).dy;

  // Whether [notice] stands under a room that nobody can say the height of yet.
  bool _waits(RenderBox notice) =>
      _rooms.any((room) => room._waits && _topOf(room) < _topOf(notice));

  @override
  void performLayout() {
    super.performLayout();
    if (_rooms.isEmpty) return;
    invokeLayoutCallback<BoxConstraints>((_) {
      for (final room in _rooms) {
        room.look();
      }
    });
    super.performLayout();
  }

  // A scroll view is laid out again without a word to what is round it, unless
  // that has asked for its baseline: then every layout in it begins up here.
  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    for (final room in _rooms) {
      for (RenderObject? at = room._view; at != this; at = at.parent) {
        if (at == null) break;
        if (at is RenderBox) at.getDistanceToActualBaseline(baseline);
      }
    }
    return null;
  }
}

/// As high as [child], and in a page's body, where nothing but notices is
/// beside it in the scroll view, as high as there is room.
///
/// What comes beside it later, or goes, moves its lower edge.
class CloudyPageRoom extends StatefulWidget {
  /// Gives [child] the room.
  const CloudyPageRoom({required this.child, super.key});

  /// The part, with [CloudySpace.text] under all that is pressed in it.
  final Widget child;

  /// A notice, which is no content of a page: a room beside it takes what it
  /// leaves.
  static Widget beside({required EdgeInsets padding, required Widget child}) =>
      _Beside(
        child: Padding(padding: padding, child: child),
      );

  @override
  State<CloudyPageRoom> createState() => _CloudyPageRoomState();
}

class _CloudyPageRoomState extends State<CloudyPageRoom>
    with SingleTickerProviderStateMixin {
  late final CloudyGlide _alone = CloudyGlide(vsync: this);

  @override
  void dispose() {
    _alone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final list = Scrollable.maybeOf(context);
    // On no card and no block, in the outermost list, one that starts at its
    // top.
    final onPage =
        CloudyGround.maybeOf(context) == null &&
        list?.axisDirection == AxisDirection.down &&
        Scrollable.maybeOf(list!.context, axis: Axis.vertical) == null;
    return _Room(
      this,
      onPage ? context.findAncestorRenderObjectOfType<_RenderBody>() : null,
      widget.child,
    );
  }
}

class _Beside extends SingleChildRenderObjectWidget {
  const _Beside({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderBeside();
}

class _RenderBeside extends RenderProxyBox {
  _RenderBody? _body;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    var at = parent;
    while (at != null && at is! _RenderBody) {
      at = at.parent;
    }
    _body = (at as _RenderBody?)?.._notices.add(this);
  }

  @override
  void detach() {
    _body?._notices.remove(this);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!(_body?._waits(this) ?? false)) super.paint(context, offset);
  }
}

class _Room extends SingleChildRenderObjectWidget {
  const _Room(this.of, this.body, Widget child) : super(child: child);

  final _CloudyPageRoomState of;
  final _RenderBody? body;

  @override
  _RenderRoom createRenderObject(BuildContext context) =>
      _RenderRoom(of)..liesIn(body);

  @override
  void updateRenderObject(BuildContext context, _RenderRoom renderObject) =>
      renderObject.liesIn(body);
}

/// The room there is, how far what is in it hangs over its lower edge, and
/// whether it is all its own.
typedef _Has = ({double high, double over, bool alone});

class _RenderRoom extends RenderProxyBox {
  _RenderRoom(this._of);

  final _CloudyPageRoomState _of;

  /// How much of the room is its own.
  CloudyGlide get _alone => _of._alone;

  // The body that has room to give it; null where there is none.
  _RenderBody? _body;
  RenderBox? _view;
  _Has? _has;

  // Whether the body has looked at it, and whether a person has.
  bool _known = false;
  bool _seen = false;

  // A list lays out what it brings one after the other, and nothing above the
  // list may be laid out anew from in there: until the body has looked, a
  // picture later, a room with something after it has no place to be seen in.
  bool _waits = false;

  void liesIn(_RenderBody? body) {
    if (identical(body, _body)) return;
    _leave();
    _body = body;
    if (attached) _join();
    markNeedsLayout();
  }

  void _join() {
    _body?._rooms.add(this);
    // One that a list brings in a layout of its own has looked by itself.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_known && _body != null && attached) _layAnew();
    });
  }

  // With all that is round it in the body, which would else not be asked.
  void _layAnew() {
    markNeedsLayout();
    for (var at = parent; at != null; at = at.parent) {
      at.markNeedsLayout();
      if (identical(at, _body)) return;
    }
  }

  void _leave() {
    _body?._rooms.remove(this);
    _view = _has = null;
    _known = false;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _alone.addListener(markNeedsLayout);
    _join();
  }

  @override
  void detach() {
    _alone.removeListener(markNeedsLayout);
    _leave();
    super.detach();
  }

  /// Looks at what is beside it, now that all of that is laid out.
  void look() {
    if (!hasSize) return;
    _known = true;
    final had = _has;
    _take();
    if (had != _has) _layAnew();
  }

  void _take() {
    final waited = _waits;
    final to = (_has = _around()).alone ? 1.0 : 0.0;
    if (waited != _waits) {
      for (final notice in _body?._notices ?? const <_RenderBeside>{}) {
        notice.markNeedsPaint();
      }
    }
    if (_alone.goal == to) return;
    if (!_seen) {
      _alone.hold(to);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_of.mounted) _alone.go(_of.context, to);
      });
    }
  }

  static double? _heightOf(RenderObject at) => switch (at) {
    RenderBox(hasSize: true, :final size) => size.height,
    RenderSliver(:final geometry?) => geometry.scrollExtent,
    _ => null,
  };

  /// Whether [list] has more than it has built.
  static bool _hasMore(RenderSliverMultiBoxAdaptor list) {
    // No public member of the box says how many there are.
    // ignore: invalid_use_of_protected_member
    final count = switch (list.childManager) {
      SliverMultiBoxAdaptorElement(
        widget: SliverMultiBoxAdaptorWidget(:final delegate),
      ) =>
        delegate.estimatedChildCount,
      _ => null,
    };
    if (count != null) return count > list.childCount;
    final last = list.lastChild!;
    return list.childScrollOffset(last)! + (_heightOf(last) ?? 0) <
        (_heightOf(list) ?? double.infinity) - 0.5;
  }

  /// Whether [at] shows anything but notices. What it does not know does.
  static bool _shows(RenderObject at) {
    if (_heightOf(at) == 0) return false;
    if (at is _RenderBeside) return false;
    var shows = switch (at) {
      RenderSliverMultiBoxAdaptor() => _hasMore(at),
      RenderPadding() ||
      RenderPositionedBox() ||
      RenderConstrainedBox() ||
      RenderFlex() ||
      RenderRepaintBoundary() ||
      RenderIndexedSemantics() ||
      RenderSemanticsAnnotations() ||
      RenderSliver() => false,
      _ => true,
    };
    at.visitChildren((child) => shows = shows || _shows(child));
    return shows;
  }

  /// What the scroll view leaves it. Nothing where its height is somebody
  /// else's: an app's least one, a fill of an app's own, a scroll view that is
  /// only as high as what it shows.
  _Has _around() {
    const none = (high: 0.0, over: 0.0, alone: false);
    _waits = false;
    if (_body == null || constraints.minHeight > 0) return none;
    var (rest, bare, alone, last) = (0.0, 0.0, true, true);
    RenderObject at = this;
    while (at is! RenderAbstractViewport) {
      final round = at.parent!;
      switch (round) {
        case _RenderBody() ||
            RenderDecoratedBox() ||
            RenderPhysicalModel() ||
            RenderPhysicalShape():
        case RenderBox(:final constraints)
            when round is! RenderAbstractViewport && constraints.minHeight > 0:
          return none;
        case RenderPadding(:final padding):
          rest += padding.resolve(TextDirection.ltr).vertical;
        case RenderSliverEdgeInsetsPadding(:final resolvedPadding):
          rest += resolvedPadding?.vertical ?? 0;
        case RenderFlex(direction: Axis.vertical, :final spacing):
          rest += spacing * (round.childCount - 1);
        case RenderSliverMultiBoxAdaptor() when _hasMore(round):
          alone = last = false;
      }
      final flex = round is RenderFlex ? round : null;
      var passed = false;
      round.visitChildren((child) {
        if (identical(child, at)) passed = true;
        // In a box that is no row and no column one lies over or behind it: it
        // is on its way out, or a drawing.
        final over = flex == null && round is RenderBox && child is RenderBox;
        if (over || identical(child, at)) return;
        last = last && !passed;
        final high = _heightOf(child) ?? 0;
        if (passed &&
            child is RenderSliverEdgeInsetsPadding &&
            (child.child?.geometry?.scrollExtent ?? 0) == 0) {
          bare += high;
        } else if (flex?.direction != Axis.horizontal) {
          rest += high;
        }
        alone = alone && !_shows(child);
      });
      at = round;
    }
    final view = _view = at as RenderBox;
    if (view is! RenderViewport && !view.constraints.hasTightHeight) {
      return none;
    }
    if (_waits = !last && !_known && !_seen) return none;
    return (
      high: view.constraints.maxHeight - rest - bare,
      // The padding of a list without a row takes room under it and shows
      // nothing: what is pressed stands no higher for it.
      over: math.min(bare, CloudySpace.text),
      alone: alone,
    );
  }

  @override
  void performLayout() {
    if (_has == null) invokeLayoutCallback<BoxConstraints>((_) => _take());
    final (:high, :over, alone: _) = _has!;
    final share = _alone.value.clamp(0.0, 1.0);
    // By a hair less, or the sum of all heights could be one more than the
    // scroll view and it would scroll.
    var least = high + over - precisionErrorTolerance;
    if (share < 1) {
      super.performLayout();
      least = lerpDouble(size.height, math.max(size.height, least), share)!;
    }
    if (share == 0 || least <= 0) return;
    child!.layout(
      BoxConstraints(minHeight: least).enforce(constraints),
      parentUsesSize: true,
    );
    size = Size(child!.size.width, child!.size.height - over * share);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_waits) return;
    _seen = true;
    super.paint(context, offset);
  }
}
