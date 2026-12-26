// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The check of a message that was read, and which one of a chat wears it: the
// last. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/foundations.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Which message of a chat was read last, as far as its rows have been built:
/// each says so of itself.
class CloudyLastSeen extends ChangeNotifier {
  /// Constructs it for a chat whose rows' ids [newestFirst] gives.
  CloudyLastSeen(this.newestFirst);

  /// The ids of all rows, the last one first.
  final Iterable<Object> Function() newestFirst;

  final Set<Object> _seen = {};

  /// Whether no message is known to have been read.
  bool get isEmpty => _seen.isEmpty;

  /// The id of that message; null while none was read.
  Object? get last => _last;
  Object? _last;

  /// How many rows from the last [last] stands; null with no rows or no
  /// [last].
  int? get depth => _depth;
  int? _depth;

  /// The message [id] was read, or was not. Only one that turns read, or the
  /// one that wears the check is no longer read, sends a scan of the list.
  void tell(Object id, {required bool seen}) {
    if (seen) {
      if (!_seen.add(id)) return;
      look();
    } else if (_seen.remove(id) && id == _last) {
      look();
    }
  }

  bool _tells = false;

  /// Looks for it anew. Whoever is built after this knows it; the others hear
  /// of it once the frame is through.
  void look() {
    Object? last;
    int? depth;
    var at = 0;
    for (final id in newestFirst()) {
      if (_seen.contains(id)) {
        last = id;
        depth = at;
        break;
      }
      at++;
    }
    // Nothing that was read stands in the list any more.
    if (last == null) _seen.clear();
    _put(last, depth: depth);
  }

  void _put(Object? last, {int? depth}) {
    _depth = depth;
    if (last == _last) return;
    _last = last;
    if (_tells) return;
    _tells = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _tells = false;
      if (!_over) notifyListeners();
    });
  }

  bool _over = false;

  @override
  void dispose() {
    _over = true;
    super.dispose();
  }
}

/// Hands the messages of one chat what they share.
class CloudyLastSeenScope extends InheritedWidget {
  /// Shares [seen] in [child].
  const CloudyLastSeenScope({
    required this.seen,
    required super.child,
    super.key,
  });

  /// What they share.
  final CloudyLastSeen seen;

  /// What is shared at [context]; null outside a chat.
  static CloudyLastSeen? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CloudyLastSeenScope>()?.seen;

  @override
  bool updateShouldNotify(CloudyLastSeenScope oldWidget) =>
      !identical(seen, oldWidget.seen);
}

/// The line under a message: what the app puts there, a time, and before it the
/// check. The check takes no room of its own, unless [opens]: then what stands
/// under it is so close that it would lie on that.
class CloudyUnderMessage extends StatefulWidget {
  /// Constructs the line.
  const CloudyUnderMessage({
    required this.seen,
    required this.opens,
    required this.beside,
    super.key,
    this.line,
  });

  /// Whether the check is there.
  final bool seen;

  /// Whether it needs room.
  final bool opens;

  /// Whether something of the app stands in [line], which may still be on its
  /// way out.
  final bool beside;

  /// What the app has there, over the whole of it; null for nothing yet.
  final Widget? line;

  @override
  State<CloudyUnderMessage> createState() => _CloudyUnderMessageState();
}

class _CloudyUnderMessageState extends State<CloudyUnderMessage>
    with TickerProviderStateMixin {
  // How much of the check shows, how much of it is drawn, how far its room is
  // open, and how far it stands beside the line of the app.
  late final CloudyGlide _here = _glide(on: widget.seen);
  late final CloudyGlide _drawn = _glide(on: widget.seen);
  late final CloudyGlide _room = _glide(on: widget.seen && widget.opens);
  late final CloudyGlide _aside = _glide(on: widget.beside);

  CloudyGlide _glide({required bool on}) =>
      CloudyGlide(vsync: this, value: on ? 1 : 0);

  @override
  void didUpdateWidget(CloudyUnderMessage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final CloudyUnderMessage(:seen, :opens, :beside) = widget;
    void go(CloudyGlide glide, {required bool on, bool moves = true}) {
      final to = on ? 1.0 : 0.0;
      if (glide.goal != to) glide.go(context, to, moves: moves);
    }

    go(_here, on: seen, moves: false);
    go(_room, on: seen && opens);
    // Nobody sees where it stands while it is not there.
    _here.value == 0 && _aside.goal != (beside ? 1 : 0)
        ? _aside.hold(beside ? 1 : 0)
        : go(_aside, on: beside);
    if (seen && !oldWidget.seen) {
      if (_here.value == 0) _drawn.hold(0);
      _drawn.go(context, 1, spring: _draws);
    }
  }

  // Slower than what only appears: it is written.
  static const SpringDescription _draws = CloudyMotion.follows;

  @override
  void dispose() {
    _here.dispose();
    _drawn.dispose();
    _room.dispose();
    _aside.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Under(
    here: _here,
    drawn: _drawn,
    room: _room,
    aside: _aside,
    ink: CloudyTokens.of(context).palette.accent,
    direction: Directionality.of(context),
    still: cloudyReduceMotion(context),
    child: widget.line,
  );
}

class _Under extends SingleChildRenderObjectWidget {
  const _Under({
    required this.here,
    required this.drawn,
    required this.room,
    required this.aside,
    required this.ink,
    required this.direction,
    required this.still,
    required super.child,
  });

  final CloudyGlide here;
  final CloudyGlide drawn;
  final CloudyGlide room;
  final CloudyGlide aside;
  final Color ink;
  final TextDirection direction;
  final bool still;

  @override
  _RenderUnder createRenderObject(BuildContext context) => _RenderUnder(this);

  @override
  void updateRenderObject(BuildContext context, _RenderUnder renderObject) =>
      renderObject._take(this);
}

class _RenderUnder extends RenderShiftedBox {
  _RenderUnder(this._shows) : super(null);

  _Under _shows;

  void _take(_Under shows) {
    final turned = shows.direction != _shows.direction;
    _shows = shows;
    turned ? markNeedsLayout() : markNeedsPaint();
  }

  // The check's box, its middle under the message without a line beside it, and
  // the room it opens there: as deep as its foot and stroke reach, so no gap
  // under the message can cut it.
  static const double _edge = 14;
  static const double _under = 10;
  static const double _opens = 15;
  static const double _gap = 4;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _shows.here.addListener(markNeedsPaint);
    _shows.drawn.addListener(markNeedsPaint);
    _shows.aside.addListener(markNeedsPaint);
    _shows.room.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _shows.here.removeListener(markNeedsPaint);
    _shows.drawn.removeListener(markNeedsPaint);
    _shows.aside.removeListener(markNeedsPaint);
    _shows.room.removeListener(markNeedsLayout);
    super.detach();
  }

  Size _sizeOf(BoxConstraints constraints, Size line) => constraints.constrain(
    Size(
      line.width,
      math.max(line.height, _opens * _shows.room.value.clamp(0.0, 1.0)),
    ),
  );

  // The place beside the line while there is one, from the side it stands at
  // and from its upper edge.
  Offset _beside = Offset.zero;

  @override
  void performLayout() {
    final line = child;
    line?.layout(constraints.loosen(), parentUsesSize: true);
    size = _sizeOf(constraints, line?.size ?? Size.zero);
    if (line == null) return;
    (line.parentData! as BoxParentData).offset = Offset(
      _shows.direction == TextDirection.rtl ? 0 : size.width - line.size.width,
      0,
    );
    if (_shows.aside.goal == 1 && !line.size.isEmpty) {
      _beside = Offset(
        line.size.width - CloudySpace.inset + _gap + _edge / 2,
        (line.size.height + CloudySpace.joined) / 2,
      );
    }
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => _sizeOf(
    constraints,
    child?.getDryLayout(constraints.loosen()) ?? Size.zero,
  );

  @override
  double computeMinIntrinsicWidth(double height) =>
      child?.getMinIntrinsicWidth(height) ?? 0;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      child?.getMaxIntrinsicWidth(height) ?? 0;

  @override
  double computeMinIntrinsicHeight(double width) =>
      getDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    final here = _shows.here.value.clamp(0.0, 1.0);
    if (here == 0) return;
    const alone = Offset(CloudySpace.inset + _edge / 2 - 2, _under);
    final at = Offset.lerp(alone, _beside, _shows.aside.value.clamp(0, 1))!;
    final middle =
        offset +
        Offset(
          _shows.direction == TextDirection.rtl ? at.dx : size.width - at.dx,
          at.dy,
        );
    _paintCheck(
      context.canvas,
      middle,
      _shows.ink.withValues(alpha: _shows.ink.a * here),
      _shows.still ? 1 : _shows.drawn.value.clamp(0.0, 1.0),
    );
  }

  // Written in one go, from its short end; the same way round in every script.
  static void _paintCheck(
    Canvas canvas,
    Offset middle,
    Color ink,
    double share,
  ) {
    const from = Offset(-5.4, 0);
    const foot = Offset(-1.2, 4);
    const to = Offset(5.6, -3.4);
    const down = 0.37;
    final line = Path()..moveTo(from.dx, from.dy);
    final first = Offset.lerp(from, foot, math.min(1, share / down))!;
    line.lineTo(first.dx, first.dy);
    if (share > down) {
      final last = Offset.lerp(foot, to, (share - down) / (1 - down))!;
      line.lineTo(last.dx, last.dy);
    }
    canvas.drawPath(
      line.shift(middle),
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }
}
