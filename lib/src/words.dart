// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Words that change in their place: a count, a value, a line that comes and
// goes. Internal: the families of rows and menus say what the app hands them
// through these, so nothing beside them hops.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/code_selection.dart' show cloudyCopiesDrawn;
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/keeper.dart' show CloudyRests;
import 'package:cloudy_xui/src/moving.dart';
import 'package:cloudy_xui/src/own_way.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/swap.dart' show CloudyRoomAhead;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

// Words that go are out of the way before others come where they stood; a
// figure turns into the next one with no gap between the two.
const double _hidden = 0.5;
const double _hiddenFigure = 0.15;
double _seen(double share, [double hidden = _hidden]) =>
    ((share - hidden) / (1 - hidden)).clamp(0.0, 1.0);

/// A text that can change while it is looked at. The figures that differ change
/// in their place, the words beside them glide, and what stays the same stays;
/// text over more than one line crosses over whole. It takes its height on
/// the package's spring, from nothing when it comes and to nothing when it
/// goes, and another colour as [CloudyTinted] does. A still one costs one
/// layout.
///
/// Give it a key of the thing it speaks of: another thing in the same place is
/// no change.
class CloudyWords extends SingleChildRenderObjectWidget {
  /// Says [text]; null says nothing and takes no room.
  CloudyWords(
    this.text, {
    required this.vsync,
    required TextStyle style,
    super.key,
    this.keeps = AlignmentDirectional.centerStart,
    this.glidesWidth = false,
    this.glidesHeight = true,
    this.tints = true,
    this.balances = false,
    this.unseen = false,
    Key? textKey,
    TextAlign? textAlign,
    int? maxLines,
    bool? softWrap,
    TextOverflow? overflow,
  }) : _style = style,
       super(
         child: text == null
             ? null
             : cloudyCopiesDrawn(
                 text,
                 CloudyOwnWay(
                   text,
                   textKey: textKey,
                   textAlign: textAlign,
                   maxLines: maxLines,
                   softWrap: softWrap,
                   overflow: overflow,
                   style: style,
                 ),
               ),
       );

  /// What it says.
  final String? text;

  final TextStyle _style;

  /// Whose clock it runs on, while it runs.
  final TickerProvider vsync;

  /// The side that holds its place: the end for a value at the end of a line.
  final AlignmentDirectional keeps;

  /// Whether its width glides too, where something stands after it.
  final bool glidesWidth;

  /// Whether its height glides; false where the box round it moves what stands
  /// under it.
  final bool glidesHeight;

  /// Whether it goes over into another colour; false where what is round it
  /// does that for more than the words.
  final bool tints;

  /// Whether more than one line are made as long as each other.
  final bool balances;

  /// Whether what it said until now was hidden, so that it does not turn up to
  /// leave.
  final bool unseen;

  @override
  RenderCloudyWords createRenderObject(BuildContext context) =>
      RenderCloudyWords(vsync, text, _style)
        ..tint.take(context, _style.color!)
        ..say(context, this);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyWords renderObject,
  ) => renderObject
    ..tint.take(context, _style.color!, at: !tints)
    ..say(context, this);
}

/// What was said before, as it was set, and the room it had when it began to
/// leave.
class _Was {
  _Was(this.words, this.set, this.room, this.strength, this.side);

  /// See [RenderCloudyWords._side].
  final double side;

  final String? words;
  final TextPainter? set;
  final Size room;

  /// How strongly it was seen by then.
  final double strength;
}

/// The render object of [CloudyWords]. Internal.
class RenderCloudyWords extends RenderCloudyTinted
    implements CloudyRests, CloudyRoomAhead {
  /// Says a text, on the clock of its owner.
  RenderCloudyWords(super.vsync, this._words, this._style);

  String? _words;
  TextStyle _style;
  // How much of the room it does not fill lies left of it.
  double _left = 0;
  bool _rtl = false;
  bool _glidesWidth = false;
  bool _glidesHeight = true;
  bool _balances = false;
  bool _still = false;
  CloudyGlide? _turn;
  _Was? _was;

  double get _share => _was == null ? 1 : (_turn?.value ?? 1).clamp(0.0, 1.0);

  RenderParagraph? get _text {
    RenderObject? at = child;
    while (at != null && at is! RenderParagraph) {
      RenderObject? below;
      at.visitChildren((child) => below ??= child);
      at = below;
    }
    return at as RenderParagraph?;
  }

  /// Takes what [now] says. It runs before the child takes its new words, so
  /// what that still says is what leaves.
  void say(BuildContext context, CloudyWords now) {
    final direction = Directionality.of(context);
    _rtl = direction == TextDirection.rtl;
    final left = (now.keeps.resolve(direction).x + 1) / 2;
    if (left != _left) {
      _left = left;
      markNeedsLayout();
    }
    _glidesWidth = now.glidesWidth;
    _glidesHeight = now.glidesHeight;
    _balances = now.balances;
    _still = cloudyReduceMotion(context);
    final words = now.text;
    // Another colour is the tint's to cross; other letters are other words.
    final set = now._style.copyWith(color: _style.color);
    if (words == _words && set == _style) return;
    final before = _words;
    _words = words;
    _style = now._style;
    if (!hasSize) return;
    final turn = _turn ??= CloudyGlide(vsync: vsync, value: 1)
      ..addListener(_moved);
    final back = turn.moving && words == _was?.words;
    final was = _Was(
      before,
      before == null ? null : _setAs(_text),
      back ? child?.size ?? Size.zero : size,
      now.unseen
          ? 0
          : back
          ? 1
          : _seen(_share),
      _side,
    );
    _drop();
    _was = was;
    final CloudyGlide(:value, :speed) = turn;
    turn
      ..hold(back ? 1 - value : 0)
      ..go(context, 1, speed: back ? -speed : 0, moves: false);
    markNeedsLayout();
  }

  static TextPainter? _setAs(RenderParagraph? text) => text == null
      ? null
      : (TextPainter(
          text: text.text,
          textAlign: text.textAlign,
          textDirection: text.textDirection,
          textScaler: text.textScaler,
          maxLines: text.maxLines,
          ellipsis: text.overflow == TextOverflow.ellipsis ? '\u2026' : null,
          strutStyle: text.strutStyle,
          textWidthBasis: text.textWidthBasis,
          textHeightBehavior: text.textHeightBehavior,
        )..layout(
          minWidth: text.constraints.minWidth,
          maxWidth: text.softWrap || text.overflow == TextOverflow.ellipsis
              ? text.constraints.maxWidth
              : double.infinity,
        ));

  void _drop() {
    _was?.set?.dispose();
    _was = null;
  }

  void _moved() {
    final was = _was;
    if (was == null) return;
    final to = child?.size ?? Size.zero;
    if ((_glidesHeight && to.height != was.room.height) ||
        (_glidesWidth && to.width != was.room.width)) {
      markNeedsLayout();
    }
    markNeedsPaint();
    if (_turn!.value >= 1) _drop();
  }

  @override
  void dispose() {
    _turn?.dispose();
    _drop();
    super.dispose();
  }

  @override
  void performLayout() {
    final child = this.child;
    final room = _given(constraints);
    child?.layout(room, parentUsesSize: true);
    _evens = room.maxWidth < constraints.maxWidth;
    final laid = _taken(child?.size ?? Size.zero, room, constraints);
    _ahead = constraints.constrainWidth(laid.width);
    size = constraints.constrain(_sized(laid));
    _gain = _glidesWidth && _was != null ? _ahead - size.width : 0;
  }

  double _ahead = 0;
  double _gain = 0;

  // Where the words will stand once a turn of theirs is over, kept from the
  // last layout so a box round them may ask while it lays itself out.
  @override
  double get widthAhead => _ahead;

  @override
  double get widthGain => _gain;

  BoxConstraints _given(BoxConstraints constraints) {
    final whole = constraints.loosen();
    final text = _text;
    return _balances && text != null && whole.hasBoundedWidth
        ? whole.copyWith(maxWidth: _even(text, whole.maxWidth))
        : whole;
  }

  // The last balance found: a room that glides asks for it in every frame.
  ({InlineSpan text, TextScaler scaler, double most, double even})? _evened;

  // The narrowest width that sets [text] in as many lines as [most] does;
  // [most] itself for one line, and for more than are shown.
  double _even(RenderParagraph text, double most) {
    if (_evened case final last?
        when last.text == text.text &&
            last.scaler == text.textScaler &&
            last.most == most) {
      return last.even;
    }
    final painter = TextPainter(
      text: text.text,
      textDirection: text.textDirection,
      textScaler: text.textScaler,
      strutStyle: text.strutStyle,
    );
    int lines(double width) =>
        (painter..layout(maxWidth: width)).computeLineMetrics().length;
    final count = lines(most);
    var even = most;
    if (count > 1 && count <= (text.maxLines ?? count)) {
      var least = painter.minIntrinsicWidth;
      while (even - least > 0.25) {
        final middle = (even + least) / 2;
        lines(middle) == count ? even = middle : least = middle;
      }
    }
    painter.dispose();
    _evened = (
      text: text.text,
      scaler: text.textScaler,
      most: most,
      even: even,
    );
    return even;
  }

  // Lines set in less than the width there is take all of it nevertheless, as
  // unbalanced ones do.
  static Size _taken(Size child, BoxConstraints room, BoxConstraints whole) =>
      room.maxWidth < whole.maxWidth
      ? Size(whole.maxWidth, child.height)
      : child;

  // Whether it stands in lines set in less than the width there is.
  bool _evens = false;

  // How much of the width it leaves lies left of it.
  double get _side => _evens ? 0.5 : _left;

  // Where the child stands in a room wider than it is.
  Offset _placed(Size child) => Offset((size.width - child.width) * _side, 0);

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) {
    final offset = _placed((child as RenderBox).size);
    transform.translateByDouble(offset.dx, offset.dy, 0, 1);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final child = this.child;
    if (child == null) return false;
    final offset = _placed(child.size);
    return result.addWithPaintOffset(
      offset: offset,
      position: position,
      hitTest: (result, position) => child.hitTest(result, position: position),
    );
  }

  Size _sized(Size to) {
    final was = _was;
    if (was == null) return to;
    return Size(
      _glidesWidth ? _room(was.room.width, to.width) : to.width,
      _glidesHeight ? _room(was.room.height, to.height) : to.height,
    );
  }

  // The longer of the two never hangs out while it can be read: the room grows
  // ahead of what comes, and shrinks behind what goes. Under reduced motion it
  // changes once, when neither shows.
  double _room(double from, double to) {
    final t = _share;
    if (_still) return t < 0.5 ? from : to;
    return from + (to - from) * (to > from ? 1 - (1 - t) * (1 - t) : t * t);
  }

  @override
  double restsAt(double Function(RenderBox child) of) => switch (child) {
    final child? => of(child),
    null => 0,
  };

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final room = _given(constraints);
    final laid = child?.getDryLayout(room) ?? Size.zero;
    return constraints.constrain(_sized(_taken(laid, room, constraints)));
  }

  @override
  double? computeDryBaseline(
    covariant BoxConstraints constraints,
    TextBaseline baseline,
  ) => child?.getDryBaseline(_given(constraints), baseline);

  // What was said before can be the longer one.
  Rect get _inked {
    final was = _was?.set?.size ?? Size.zero;
    final now = child?.size ?? Size.zero;
    final wide = math.max(size.width, math.max(was.width, now.width));
    return Rect.fromLTRB(
      (size.width - wide) * math.max(_side, _was?.side ?? 0),
      0,
      wide,
      math.max(size.height, math.max(was.height, now.height)),
    ).inflate(_over);
  }

  @override
  void paint(PaintingContext context, Offset offset) => tint.paint(
    context,
    _inked.shift(offset),
    () => _paintWords(context, offset),
  );

  void _now(PaintingContext context, Offset offset) {
    if (child case final child?) context.paintChild(child, offset);
  }

  void _paintWords(PaintingContext context, Offset offset) {
    final was = _was;
    final share = _share;
    if (was == null || share >= 1) {
      final child = this.child;
      if (child == null) return;
      context.paintChild(child, offset + _placed(child.size));
      return;
    }
    final text = _text;
    final now = text?.size ?? Size.zero;
    final before = was.set?.size ?? Size.zero;
    final nowLeft = (size.width - now.width) * _side;
    final wasLeft = (size.width - before.width) * was.side;
    final oneLine = text != null && was.set != null && _oneLine(text, was.set!);
    // A line read from the right is held by its right edge: the letters both
    // lines have at their end stand still there, while those at its start
    // move with its width.
    final mirrored = oneLine && _rtl && _side == 1 && was.side == 1;
    final fromLeft = oneLine && (!_rtl || (_side == 0 && was.side == 0));
    if (!fromLeft && !mirrored) {
      _crossFade(
        context,
        offset,
        was,
        text,
        now,
        before,
        nowLeft,
        wasLeft,
        share,
      );
      return;
    }
    // Where the part that changed begins and ends, in each of the two.
    final (:lead, :tail) = _same(was.words!, _words!);
    final from = _edges(was.words!, lead, tail, was.set!.getBoxesForSelection);
    final to = _edges(_words!, lead, tail, text.getBoxesForSelection);
    Rect piece(double? from, double? to, Size whole) => Rect.fromLTRB(
      from ?? -_over,
      0,
      to ?? whole.width + _over,
      whole.height,
    );
    if (mirrored) {
      final right = to.right;
      final wasRight = from.right;
      if (right == null || wasRight == null) {
        _crossFade(
          context,
          offset,
          was,
          text,
          now,
          before,
          nowLeft,
          wasLeft,
          share,
        );
        return;
      }
      final foot = nowLeft + right;
      _draw(context, offset, piece(right, null, now), foot - right, 1);
      _draw(
        context,
        offset,
        piece(null, wasRight, before),
        wasLeft,
        _seen(1 - share, _hiddenFigure) * was.strength,
        was.set,
      );
      _draw(
        context,
        offset,
        piece(null, right, now),
        nowLeft,
        _seen(share, _hiddenFigure),
      );
      return;
    }
    final wasTo = from.right ?? before.width;
    final nowTo = to.right ?? now.width;
    final hidden = lead == 0 && tail == 0 ? _hidden : _hiddenFigure;
    double between(double from, double to) => from + (to - from) * share;
    final head = between(wasLeft, nowLeft);
    final foot = between(wasLeft + wasTo, nowLeft + nowTo);
    if (to.left case final left?) {
      _draw(context, offset, piece(null, left, now), head, 1);
    }
    if (to.right case final right?) {
      _draw(context, offset, piece(right, null, now), foot - right, 1);
    }
    _draw(
      context,
      offset,
      piece(from.left, from.right, before),
      head + (foot - wasTo - head) * _left,
      _seen(1 - share, hidden) * was.strength,
      was.set,
    );
    _draw(
      context,
      offset,
      piece(to.left, to.right, now),
      head + (foot - nowTo - head) * _left,
      _seen(share, hidden),
    );
  }

  // One line out as the next one comes in, with no letter held in place.
  void _crossFade(
    PaintingContext context,
    Offset offset,
    _Was was,
    RenderParagraph? text,
    Size now,
    Size before,
    double nowLeft,
    double wasLeft,
    double share,
  ) {
    if (was.set != null) {
      _draw(
        context,
        offset,
        (Offset.zero & before).inflate(_over),
        wasLeft,
        _seen(1 - share) * was.strength,
        was.set,
      );
    }
    if (text != null) {
      _draw(
        context,
        offset,
        (Offset.zero & now).inflate(_over),
        nowLeft,
        _seen(share),
      );
    }
  }

  bool _oneLine(RenderParagraph now, TextPainter was) =>
      !_still &&
      now.textDirection == TextDirection.ltr &&
      now.text.style?.fontFamily == was.text!.style?.fontFamily &&
      // One that ends in dots has no back to keep.
      !now.didExceedMaxLines &&
      !was.didExceedMaxLines &&
      was.computeLineMetrics().length == 1 &&
      now.size.height <= was.height + 0.5;

  // Where the first [lead] letters end and the last [tail] begin; null for
  // none of them.
  static ({double? left, double? right}) _edges(
    String words,
    int lead,
    int tail,
    List<TextBox> Function(TextSelection selection) boxes,
  ) {
    List<TextBox> of(int from, int to) =>
        boxes(TextSelection(baseOffset: from, extentOffset: to));
    return (
      left: lead == 0 ? null : of(0, lead).lastOrNull?.right,
      right: tail == 0
          ? null
          : of(words.length - tail, words.length).firstOrNull?.left,
    );
  }

  // A letter can stand out of its line's box by a little.
  static const double _over = 2;

  // Draws a piece of what is said now, or of [was], moved [across] from where
  // this box starts.
  void _draw(
    PaintingContext context,
    Offset offset,
    Rect piece,
    double across,
    double strength, [
    TextPainter? was,
  ]) {
    if (strength <= 0 || piece.width <= 0) return;
    final at = offset + Offset(across, 0);
    final place = piece.shift(at);
    final canvas = context.canvas..save();
    if (strength < 1) {
      canvas.saveLayer(
        place,
        Paint()..color = Color.fromRGBO(0, 0, 0, strength),
      );
    }
    canvas.clipRect(place);
    was == null ? _now(context, at) : was.paint(canvas, at);
    if (strength < 1) canvas.restore();
    canvas.restore();
  }
}

/// How many letters two readings share at their start and at their end, by
/// whole words and whole figures.
({int lead, int tail}) _same(String was, String now) {
  final short = math.min(was.length, now.length);
  var lead = 0;
  while (lead < short && was[lead] == now[lead]) {
    lead++;
  }
  while (lead > 0 && !(_seam(was, lead) && _seam(now, lead))) {
    lead--;
  }
  var tail = 0;
  while (tail < short - lead &&
      was[was.length - 1 - tail] == now[now.length - 1 - tail]) {
    tail++;
  }
  while (tail > 0 &&
      !(_seam(was, was.length - tail) && _seam(now, now.length - tail))) {
    tail--;
  }
  return (lead: lead, tail: tail);
}

final RegExp _figureOrSpace = RegExp(r'[\s\d]');

// Whether a text can be parted before its letter [at].
bool _seam(String text, int at) =>
    at == 0 ||
    at == text.length ||
    _figureOrSpace.hasMatch(text[at - 1]) ||
    _figureOrSpace.hasMatch(text[at]);

/// A clock for a [CloudyWords] or a [CloudyTinted] whose family keeps no state
/// of its own. Internal.
class CloudyClock extends StatefulWidget {
  /// Hands [builder] a clock.
  const CloudyClock({required this.builder, super.key});

  /// Builds what runs on it.
  final Widget Function(BuildContext context, TickerProvider vsync) builder;

  @override
  State<CloudyClock> createState() => _CloudyClockState();
}

class _CloudyClockState extends State<CloudyClock>
    with TickerProviderStateMixin {
  @override
  Widget build(BuildContext context) => widget.builder(context, this);
}
