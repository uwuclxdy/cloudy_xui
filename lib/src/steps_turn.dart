// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// One line of words that turns into the next where it stands, letter by
// letter: what goes leaves straight up from where it stood, what comes rises
// straight up in its last place, and what both lines share stays. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/words.dart';
import 'package:cloudy_xui/src/words_light.dart'
    show CloudyLit, CloudyTurnLight;
import 'package:cloudy_xui/src/words_turn.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Where something on its way is drawn, against where it stands, and how much
/// of it is seen.
typedef CloudyTurnPose = ({double dy, double seen});

/// How something turns that is drawn whole, a text of the size [em] in it: at
/// [share] of the time a letter takes. It [comes], or goes; with [still] it
/// only fades.
CloudyTurnPose cloudyTurnPose(
  double share, {
  required bool comes,
  required bool still,
  required double em,
}) {
  if (still) {
    final (goes: gone, comes: come) = CloudyTurning.stillAt(share);
    return (dy: 0, seen: comes ? come : gone);
  }
  final rise = em * CloudyTurning.rise;
  final way = CloudyTurning.way(share);
  return comes
      ? (dy: rise * (1 - way), seen: CloudyTurning.comes(share))
      : (dy: -rise * way, seen: CloudyTurning.goes(share));
}

/// One line of words that turns into the next. A change that comes while one is
/// on its way waits for its end, and of several only the last is shown: however
/// fast they follow each other, each line that is seen comes to stand first.
class CloudyTurningWords extends StatefulWidget {
  /// Says [words]; null for nothing.
  const CloudyTurningWords(
    this.words, {
    required this.style,
    super.key,
    this.state,
    this.light = false,
    this.before,
    this.beforeState,
    this.after,
    this.stood,
    this.late = Duration.zero,
  });

  /// The words now.
  final String? words;

  /// Their style.
  final TextStyle style;

  /// What tells one line from the next where that is not its [words]: with the
  /// same one a figure in them changes in its place.
  final Object? state;

  /// Whether a light runs through the words.
  final bool light;

  /// What stands before the words, as wide at once as it will be. It takes at
  /// the most the share [most] of the line.
  final Widget? before;

  /// See [before].
  static const double most = 0.4;

  /// What [before] shows. With another one the words change their place, which
  /// is a turn of its own.
  final Object? beforeState;

  /// What stands behind the words and comes and goes with them.
  final Widget? after;

  /// What something else said in this place while there were no [words]: the
  /// first ones come out of these.
  final String? stood;

  /// How long a change waits before it begins.
  final Duration late;

  @override
  State<CloudyTurningWords> createState() => _CloudyTurningWordsState();
}

class _CloudyTurningWordsState extends State<CloudyTurningWords>
    with SingleTickerProviderStateMixin {
  // How long a line stands at the least before the next one comes.
  static const Duration _stands = Duration(milliseconds: 60);

  late final AnimationController _clock;
  bool _still = false;

  // Which line it is; the one before it, for as long as that is seen.
  int _turn = 0;
  Object? _state;
  String? _said;
  Widget? _before;
  Object? _beforeState;
  final _Starts _starts = _Starts();
  Widget? _after;
  bool _light = false;
  Widget? _gone;
  Widget? _goneAfter;

  @override
  void initState() {
    super.initState();
    _clock = AnimationController(
      vsync: this,
      animationBehavior: AnimationBehavior.preserve,
    )..addStatusListener(_heard);
    _show();
  }

  Object? get _stateNow =>
      widget.words == null ? null : widget.state ?? widget.words;

  void _show() {
    _state = _stateNow;
    _said = widget.words;
    _light = widget.light;
    _before = widget.before;
    _beforeState = widget.beforeState;
    _after = widget.after;
  }

  Widget? _line(String? said) => switch (said) {
    null => null,
    final said => KeyedSubtree(
      key: ValueKey(_turn),
      child: CloudyClock(
        builder: (context, vsync) => CloudyWords(
          said,
          vsync: vsync,
          glidesHeight: false,
          glidesWidth: true,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: widget.style,
        ),
      ),
    ),
  };

  Widget? get _behind => switch (_said == null ? null : _after) {
    null => null,
    final after => KeyedSubtree(key: ValueKey(_turn), child: after),
  };

  Duration get _whole => widget.late + CloudyTurning.time + _stands;

  // How long it has been turning, in milliseconds.
  double get _at =>
      (_clock.value * _whole.inMicroseconds - widget.late.inMicroseconds) /
      1000;

  bool _moving = false;

  void _heard(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    // Its clock is at its end within a frame, before that frame is built.
    setState(() {
      _moving = false;
      _gone = null;
      _goneAfter = null;
      _take();
    });
  }

  void _take() {
    if (_state == _stateNow && _beforeState == widget.beforeState) {
      // A figure in words that are on their way changes once they stand.
      if (_moving) {
        _after = widget.after;
      } else {
        _show();
      }
      return;
    }
    if (_moving) return;
    _moving = true;
    _still = cloudyReduceMotion(context);
    _gone = _line(_said ?? widget.stood);
    _goneAfter = _behind;
    _turn++;
    _show();
    _clock
      ..duration = _whole
      ..forward(from: 0);
  }

  @override
  void didUpdateWidget(CloudyTurningWords oldWidget) {
    super.didUpdateWidget(oldWidget);
    _take();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final em = MediaQuery.textScalerOf(context).scale(widget.style.fontSize!);
    final on = _moving ? _clock : null;
    return _TurnLine(
      on: on,
      at: () => _at,
      turn: _turn,
      em: em,
      still: _still,
      starts: _starts,
      before: _before,
      words: CloudyTurnLight(
        active: _light,
        child: _TurnWords(
          on: on,
          at: () => _at,
          turn: _turn,
          em: em,
          still: _still,
          starts: _starts,
          here: _line(_said),
          gone: _gone,
        ),
      ),
      after: _behind,
      goneAfter: _goneAfter,
    );
  }
}

enum _Place { gone, here, words, before }

/// How far from the start of the line its words begin, and those of the one
/// before it did: what lays the line out tells it to what paints the words.
class _Starts {
  double now = 0;
  double was = 0;
}

/// What the two render objects of a turn have in common: a clock that only
/// repaints them.
abstract class _TurnPart
    extends SlottedMultiChildRenderObjectWidget<_Place, RenderBox> {
  const _TurnPart({
    required this.on,
    required this.at,
    required this.turn,
    required this.em,
    required this.still,
    required this.starts,
  });

  /// Where the words begin.
  final _Starts starts;

  /// Tells that [at] says something else; null while nothing turns.
  final Listenable? on;

  /// How long it has been turning, in milliseconds.
  final ValueGetter<double> at;

  /// Which line it is.
  final int turn;

  /// The size of its text.
  final double em;

  /// Whether nothing may travel.
  final bool still;

  @override
  Iterable<_Place> get slots => _Place.values;

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderTurnPart renderObject,
  ) => renderObject.take(this, Directionality.of(context));
}

abstract class _RenderTurnPart extends RenderBox
    with SlottedContainerRenderObjectMixin<_Place, RenderBox> {
  _RenderTurnPart(this._of, this._direction);

  _TurnPart _of;
  TextDirection _direction;

  bool get _rtl => _direction == TextDirection.rtl;

  RenderBox? get _here => childForSlot(_Place.here);
  RenderBox? get _gone => childForSlot(_Place.gone);

  void take(_TurnPart turning, TextDirection direction) {
    final was = _of;
    _of = turning;
    if (!identical(was.on, turning.on) && attached) {
      was.on?.removeListener(markNeedsPaint);
      turning.on?.addListener(markNeedsPaint);
    }
    if (was.turn != turning.turn) turned();
    if (_direction != direction ||
        was.turn != turning.turn ||
        was.em != turning.em) {
      _direction = direction;
      markNeedsLayout();
    }
    markNeedsPaint();
  }

  /// Another line takes the place of the one laid out last.
  void turned();

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _of.on?.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _of.on?.removeListener(markNeedsPaint);
    super.detach();
  }

  static void _put(RenderBox child, Offset at) =>
      (child.parentData! as BoxParentData).offset = at;

  static Offset _at(RenderBox child) =>
      (child.parentData! as BoxParentData).offset;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final place in [_Place.here, _Place.words]) {
      final child = childForSlot(place);
      if (child == null) continue;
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
    if (childForSlot(_Place.words) case final words?) visitor(words);
    if (_here case final here?) visitor(here);
  }
}

/// The words, and what stands behind them: that of the old line goes from where
/// it stood.
class _TurnLine extends _TurnPart {
  const _TurnLine({
    required super.on,
    required super.at,
    required super.turn,
    required super.em,
    required super.still,
    required super.starts,
    required this.before,
    required this.words,
    required this.after,
    required this.goneAfter,
  });

  final Widget? before;
  final Widget words;
  final Widget? after;
  final Widget? goneAfter;

  @override
  Widget? childForSlot(_Place slot) => switch (slot) {
    _Place.before => before,
    _Place.words => words,
    _Place.here => after,
    _Place.gone => goneAfter,
  };

  @override
  _RenderTurnLine createRenderObject(BuildContext context) =>
      _RenderTurnLine(this, Directionality.of(context));
}

class _RenderTurnLine extends _RenderTurnPart {
  _RenderTurnLine(super._of, super._direction);

  // Where the words end, and where those of the old line did.
  double _ends = 0;
  double _goneEnds = 0;

  @override
  void turned() {
    _goneEnds = _ends;
    _of.starts.was = _of.starts.now;
  }

  @override
  void performLayout() {
    final words = childForSlot(_Place.words)!;
    final here = _here;
    final gone = _gone?..layout(const BoxConstraints(), parentUsesSize: true);
    here?.layout(const BoxConstraints(), parentUsesSize: true);
    final behind = here?.size ?? Size.zero;
    final before = childForSlot(_Place.before)
      ?..layout(
        BoxConstraints(
          maxWidth: constraints.maxWidth * CloudyTurningWords.most,
        ),
        parentUsesSize: true,
      );
    final starts = _of.starts.now = before?.size.width ?? 0;
    words.layout(
      BoxConstraints(
        maxWidth: math.max(0, constraints.maxWidth - starts - behind.width),
      ),
      parentUsesSize: true,
    );
    _ends = starts + words.size.width;
    final high = [
      words.size.height,
      behind.height,
      before?.size.height ?? 0,
    ].reduce(math.max);
    size = constraints.constrain(Size(_ends + behind.width, high));
    void put(RenderBox child, double start) => _RenderTurnPart._put(
      child,
      Offset(
        _rtl ? size.width - start - child.size.width : start,
        (size.height - child.size.height) / 2,
      ),
    );
    if (before != null) put(before, 0);
    put(words, starts);
    if (here != null) put(here, _ends);
    if (gone != null) put(gone, _goneEnds);
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      computeMaxIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) => math.max(
    childForSlot(_Place.words)!.getMaxIntrinsicHeight(double.infinity),
    _here?.getMaxIntrinsicHeight(double.infinity) ?? 0,
  );

  @override
  double computeMaxIntrinsicWidth(double height) => [
    ?childForSlot(_Place.before),
    childForSlot(_Place.words)!,
    ?_here,
  ].fold(0, (sum, child) => sum + child.getMaxIntrinsicWidth(double.infinity));

  @override
  bool get alwaysNeedsCompositing => true;

  void _posed(
    PaintingContext context,
    Offset offset,
    RenderBox? child, {
    required bool comes,
  }) {
    if (child == null || child.size.isEmpty) return;
    var pose = (dy: 0.0, seen: 1.0);
    if (_of.on != null) {
      pose = cloudyTurnPose(
        // It is the last of its line.
        (_of.at() - (_of.still ? 0 : CloudyTurning.spread.inMilliseconds)) /
            (_of.still ? CloudyTurning.time : CloudyTurning.letter)
                .inMilliseconds,
        comes: comes,
        still: _of.still,
        em: _of.em,
      );
    }
    final (:dy, :seen) = pose;
    if (seen <= 0) return;
    final at = offset + _RenderTurnPart._at(child) + Offset(0, dy);
    if (seen >= 1) return context.paintChild(child, at);
    context.pushOpacity(
      at,
      (seen * 255).round(),
      (context, offset) => context.paintChild(child, offset),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final place in [_Place.before, _Place.words]) {
      final child = childForSlot(place);
      if (child == null) continue;
      context.paintChild(child, offset + _RenderTurnPart._at(child));
    }
    _posed(context, offset, _gone, comes: false);
    _posed(context, offset, _here, comes: true);
  }
}

/// The words of the line, and those of the one before it while they go.
class _TurnWords extends _TurnPart {
  const _TurnWords({
    required super.on,
    required super.at,
    required super.turn,
    required super.em,
    required super.still,
    required super.starts,
    required this.here,
    required this.gone,
  });

  final Widget? here;
  final Widget? gone;

  @override
  Widget? childForSlot(_Place slot) => switch (slot) {
    _Place.here => here,
    _Place.gone => gone,
    _Place.words || _Place.before => null,
  };

  @override
  _RenderTurnWords createRenderObject(BuildContext context) =>
      _RenderTurnWords(this, Directionality.of(context));
}

class _RenderTurnWords extends _RenderTurnPart implements CloudyLit {
  _RenderTurnWords(super._of, super._direction);

  CloudyTurnPlan? _plan;

  // The room of the line, and that which the one before it had: with the same
  // again it is not laid out anew.
  BoxConstraints? _room;
  BoxConstraints? _goneRoom;

  // What the plan was made of.
  Object? _made;

  @override
  void turned() {
    _goneRoom = _room;
    _room = null;
    _plan = null;
  }

  @override
  void performLayout() {
    final here = _here;
    final gone = _gone;
    final room = constraints.loosen();
    gone?.layout(_goneRoom ?? room, parentUsesSize: true);
    // What stands behind the words takes its room bit by bit: as long as they
    // fit into what is left they need no other layout.
    here?.layout(_room ??= room, parentUsesSize: true);
    if (here != null && _room != room) {
      final cut = _paragraph(here)?.didExceedMaxLines ?? false;
      if (cut || here.size.width > room.maxWidth) {
        here.layout(_room = room, parentUsesSize: true);
      }
    }
    size = constraints.constrain(here?.size ?? Size(0, gone?.size.height ?? 0));
    if (gone != null) {
      // Where it stood, wherever the words begin now.
      final moved = _of.starts.was - _of.starts.now;
      _RenderTurnPart._put(
        gone,
        Offset(_rtl ? size.width - gone.size.width - moved : moved, 0),
      );
    }
    // Made with the next picture: only then every line has its place.
    final made = (
      here?.size,
      gone == null ? null : _RenderTurnPart._at(gone),
      _room,
      _of.em,
      _rtl,
    );
    if (made != _made) _plan = null;
    _made = made;
  }

  CloudyTurnPlan _planned() {
    CloudyTurnLine? line(RenderBox? words) =>
        switch (words == null ? null : _paragraph(words)) {
          null => null,
          final text => CloudyTurnLine(text),
        };
    return CloudyTurnPlan(
      line(_gone),
      line(_here),
      em: _of.em,
      shift: _gone == null ? 0 : _RenderTurnPart._at(_gone!).dx,
      rtl: _rtl,
    );
  }

  static RenderParagraph? _paragraph(RenderObject at) {
    if (at is RenderParagraph) return at;
    RenderParagraph? found;
    at.visitChildren((child) => found ??= _paragraph(child));
    return found;
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _here?.getMinIntrinsicHeight(width) ?? 0;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _here?.getMaxIntrinsicHeight(width) ?? 0;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _here?.getMaxIntrinsicWidth(height) ?? 0;

  // The light goes over from the length of the old line to that of the new one.
  @override
  Rect get litSpan {
    final gone = _gone;
    if (_of.on == null || gone == null) return Offset.zero & size;
    final share = Curves.easeInOut.transform(
      (_of.at() / CloudyTurning.time.inMilliseconds).clamp(0.0, 1.0),
    );
    final was = _RenderTurnPart._at(gone) & gone.size;
    return Rect.lerp(was, Offset.zero & size, share)!;
  }

  @override
  Rect get litRect {
    final gone = _gone;
    if (_of.on == null) return Offset.zero & size;
    return (Offset.zero & size)
        .expandToInclude(
          gone == null ? Rect.zero : _RenderTurnPart._at(gone) & gone.size,
        )
        .inflate(_of.em * CloudyTurning.rise);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final here = _here;
    final gone = _gone;
    if (_of.on == null) {
      if (here != null) context.paintChild(here, offset);
      return;
    }
    final at = _of.at();
    if (_of.still) {
      final pose = CloudyTurning.stillAt(
        at / CloudyTurning.time.inMilliseconds,
      );
      _faded(context, offset, gone, [
        if (gone != null) (_all(gone), Offset.zero, pose.goes),
      ]);
      _faded(context, offset, here, [
        if (here != null) (_all(here), Offset.zero, pose.comes),
      ]);
      return;
    }
    final plan = _plan ??= _planned();
    if (at >= plan.ends) {
      if (here != null) context.paintChild(here, offset);
      return;
    }
    final rise = _of.em * CloudyTurning.rise;
    if (here != null) {
      for (final stay in plan.stays) {
        _piece(
          context,
          offset + _RenderTurnPart._at(here),
          here,
          _box(here, stay),
          Offset(stay.offAt(at), 0),
        );
      }
    }
    _faded(context, offset, gone, [
      for (final piece in plan.goes)
        if (piece.shareAt(at) case final share)
          (
            _box(gone!, piece),
            Offset(0, -rise * CloudyTurning.way(share)),
            CloudyTurning.goes(share),
          ),
    ]);
    _faded(context, offset, here, [
      for (final piece in plan.comes)
        if (piece.shareAt(at) case final share)
          (
            _box(here!, piece),
            Offset(0, rise * (1 - CloudyTurning.way(share))),
            CloudyTurning.comes(share),
          ),
    ]);
  }

  static Rect _all(RenderBox child) => (Offset.zero & child.size).inflate(2);

  static Rect _box(RenderBox child, CloudyTurnPiece piece) =>
      Rect.fromLTRB(piece.left, -2, piece.right, child.size.height + 2);

  static void _piece(
    PaintingContext context,
    Offset offset,
    RenderBox child,
    Rect piece,
    Offset off,
  ) {
    final canvas = context.canvas
      ..save()
      ..clipRect(piece.shift(offset + off));
    context.paintChild(child, offset + off);
    canvas.restore();
  }

  // Draws those pieces of [child], each moved and as strong as it says, on one
  // layer: no two of them stand in one place.
  void _faded(
    PaintingContext context,
    Offset offset,
    RenderBox? child,
    List<(Rect, Offset, double)> pieces,
  ) {
    if (child == null) return;
    // Those that stand alike side by side are one.
    final drawn = <(Rect, Offset, double)>[];
    for (final piece in pieces) {
      final (box, off, seen) = piece;
      if (seen <= 0) continue;
      if (drawn.lastOrNull case (final last, final its, final much)
          when its == off &&
              much == seen &&
              (box.left - last.right).abs() < 0.1) {
        drawn.last = (last.expandToInclude(box), off, seen);
      } else {
        drawn.add(piece);
      }
    }
    if (drawn.isEmpty) return;
    final at = offset + _RenderTurnPart._at(child);
    final faint = drawn.any((piece) => piece.$3 < 1);
    final canvas = context.canvas;
    if (faint) {
      canvas.saveLayer(
        drawn
            .map((piece) => piece.$1.shift(piece.$2))
            .reduce((all, one) => all.expandToInclude(one))
            .shift(at)
            .inflate(1),
        Paint(),
      );
    }
    for (final (box, off, seen) in drawn) {
      _piece(context, at, child, box, off);
      if (seen == 1) continue;
      canvas.drawRect(
        box.shift(at + off),
        Paint()
          ..blendMode = BlendMode.dstOut
          ..color = Color.fromRGBO(0, 0, 0, 1 - seen),
      );
    }
    if (faint) canvas.restore();
  }
}
