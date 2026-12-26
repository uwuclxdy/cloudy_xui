// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The row a thumb of ink slides over: a segmented pick's words. The words are
// painted twice, in their own ink and, inside the thumb, in the ink that lies
// on it, so a word changes colour exactly where the thumb covers it and nothing
// is built or laid out on the way. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/control_paint.dart';
import 'package:cloudy_xui/src/endless.dart' show CloudyTurn;
import 'package:cloudy_xui/src/foundations.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/letters.dart';
import 'package:cloudy_xui/src/own_way.dart';
import 'package:cloudy_xui/src/press.dart' show cloudyTakenPointer;
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/spinner.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart' show kPrimaryButton, kTouchSlop;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Where the thumb of a [CloudyThumbRow] stands. Whoever makes one disposes it.
class CloudyThumb {
  /// A thumb on the word [on].
  CloudyThumb({required TickerProvider vsync, required int on})
    : at = CloudyGlide(vsync: vsync, value: on.toDouble()),
      arrived = CloudyGlide(vsync: vsync, value: 1);

  /// Its place, counted in words from the first.
  final CloudyGlide at;

  /// Under reduced motion it fades from the word it [left] instead: how much
  /// of it is there.
  final CloudyGlide arrived;

  /// See [arrived].
  int get left => _left;
  int _left = 0;

  /// Sends it from the word [from] to the word [to].
  void pick(BuildContext context, {required int from, required int to}) {
    if (cloudyReduceMotion(context)) {
      // Back to the word it is still leaving, the fade turns round.
      arrived
        ..hold(to == _left ? 1 - arrived.value : 0)
        ..go(context, 1, moves: false);
      _left = from;
    }
    goHome(context, to);
  }

  /// Sends it to the word [home] unless it is on its way there.
  void goHome(BuildContext context, int home) {
    final to = home.toDouble();
    if (at.goal != to || !at.moving) at.go(context, to);
  }

  /// Frees its tickers.
  void dispose() {
    at.dispose();
    arrived.dispose();
  }
}

/// One word of a [CloudyThumbRow], in the button that picks it. Under a finger
/// or a mouse it takes the ink [lit]: a tile there would be a second thumb.
class CloudyThumbWord extends StatelessWidget {
  /// Constructs the word.
  const CloudyThumbWord(
    this.word, {
    required this.live,
    required this.rest,
    required this.lit,
    super.key,
  });

  /// The word.
  final String word;

  /// Whether it can be picked.
  final bool live;

  /// Its ink.
  final Color rest;

  /// Its ink under a finger or a mouse.
  final Color lit;

  @override
  Widget build(BuildContext context) => CloudyPickFeedback(
    builder: (context, touch) {
      final bright = live && (touch.down || touch.over);
      final ink = bright ? lit : rest;
      return CloudyToneFade(
        state: (bright, live),
        tone: (fill: const Color(0x00000000), ink: ink),
        corners: BorderRadius.zero,
        spring: touch.down ? CloudyMotion.fingerDown : CloudyMotion.travel,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: CloudyLetters(
              style: CloudyType.word,
              child: CloudyOwnWay(
                word,
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: CloudyType.word.copyWith(color: ink),
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// The ink beside a moving tile answers a hold without a second ground.
class CloudyPickFeedback extends StatefulWidget {
  /// Leaves the tap, focus and semantics to the surrounding pressable.
  const CloudyPickFeedback({required this.builder, super.key, this.onDown});

  /// Builds the contents under a mouse or a finger.
  final Widget Function(BuildContext context, ({bool over, bool down}) touch)
  builder;

  /// Told as a finger comes to hold it and as it no longer does, which is
  /// before a tap runs.
  final ValueChanged<bool>? onDown;

  @override
  State<CloudyPickFeedback> createState() => _CloudyPickFeedbackState();
}

class _CloudyPickFeedbackState extends State<CloudyPickFeedback> {
  PointerDownEvent? _landed;
  bool _over = false;

  void _lift(PointerEvent event) {
    if (mounted && event.pointer == _landed?.pointer) {
      setState(() => _landed = null);
      widget.onDown?.call(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final slop =
        MediaQuery.maybeGestureSettingsOf(context)?.touchSlop ?? kTouchSlop;
    return MouseRegion(
      opaque: false,
      onEnter: (_) => setState(() => _over = true),
      onExit: (_) => setState(() => _over = false),
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) {
          if (_landed != null || event.pointer == cloudyTakenPointer) return;
          if (event.buttons != kPrimaryButton) return;
          setState(() => _landed = event);
          widget.onDown?.call(true);
        },
        onPointerMove: (event) {
          if (_landed case final from?
              when (event.position - from.position).distance > slop) {
            _lift(event);
          }
        },
        onPointerUp: _lift,
        onPointerCancel: _lift,
        child: widget.builder(context, (over: _over, down: _landed != null)),
      ),
    );
  }
}

/// The colours of a [CloudyThumbRow]: the groove, the thumb, one that is off,
/// and a word on the thumb.
typedef CloudyThumbLook = ({Color track, Color ink, Color off, Color onInk});

/// Lays the words out from the start (the right under right-to-left text) and
/// paints the groove, the words and the thumb over them. The thumb's place is
/// read off the words' own rects in every paint, so a text scale, a new word
/// or another width has it where its word is in the same frame.
class CloudyThumbRow extends MultiChildRenderObjectWidget {
  /// Constructs the layout.
  const CloudyThumbRow({
    required this.thumb,
    required this.look,
    required this.down,
    required this.live,
    required this.opens,
    required this.turn,
    required this.inset,
    required this.least,
    required super.children,
    super.key,
  });

  /// Where the thumb stands.
  final CloudyThumb thumb;

  /// Its colours.
  final CloudyThumbLook look;

  /// How far a finger has the thumb down.
  final ValueListenable<double> down;

  /// 1 while a word can be picked, 0 while none can.
  final ValueListenable<double> live;

  /// How far the word on the thumb has made way for the ring of something
  /// under way.
  final ValueListenable<double> opens;

  /// How far that ring has turned.
  final CloudyTurn turn;

  /// The groove's edge to a word.
  final double inset;

  /// A word's least height.
  final double least;

  @override
  RenderObject createRenderObject(BuildContext context) => RenderCloudyThumbRow(
    this,
    Directionality.of(context),
    still: cloudyReduceMotion(context),
  );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyThumbRow renderObject,
  ) => renderObject.take(
    this,
    Directionality.of(context),
    still: cloudyReduceMotion(context),
  );
}

class _ThumbRowParentData extends ContainerBoxParentData<RenderBox>;

/// The box behind a [CloudyThumbRow]: it knows where the thumb stands, for a
/// finger that drags it.
class RenderCloudyThumbRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _ThumbRowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _ThumbRowParentData> {
  /// Constructs the render box.
  RenderCloudyThumbRow(this._row, this._direction, {required this._still})
    : _left = _row.thumb.left;

  CloudyThumbRow _row;
  TextDirection _direction;
  int _left;
  bool _still;

  // How round the thumb is: half as high as a word on one line.
  double _corner = 0;

  Listenable get _moves => Listenable.merge([
    _row.thumb.at,
    _row.thumb.arrived,
    _row.down,
    _row.live,
    _row.opens,
    _row.turn,
  ]);

  late Listenable _heard = _moves;

  /// Takes a new look.
  void take(
    CloudyThumbRow row,
    TextDirection direction, {
    required bool still,
  }) {
    final old = _row;
    _row = row;
    if (direction != _direction ||
        old.least != row.least ||
        old.inset != row.inset) {
      _direction = direction;
      markNeedsLayout();
    }
    if (_left != row.thumb.left || _still != still || old.look != row.look) {
      _left = row.thumb.left;
      _still = still;
      markNeedsPaint();
    }
    if (old.thumb == row.thumb &&
        old.down == row.down &&
        old.live == row.live &&
        old.opens == row.opens &&
        old.turn == row.turn) {
      return;
    }
    if (attached) _heard.removeListener(markNeedsPaint);
    _heard = _moves;
    if (attached) _heard.addListener(markNeedsPaint);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _heard.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _heard.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ThumbRowParentData) {
      child.parentData = _ThumbRowParentData();
    }
  }

  List<Rect> get _words => [
    for (final child in getChildrenAsList())
      (child.parentData! as _ThumbRowParentData).offset & child.size,
  ];

  /// The thumb's box when it stands [at], counted in words.
  Rect wordRect(double at) {
    final words = _words;
    final last = words.length - 1;
    final place = at.clamp(0.0, last.toDouble());
    final from = place.floor();
    return Rect.lerp(
      words[from],
      words[math.min(from + 1, last)],
      place - from,
    )!;
  }

  /// The way from one word to the next on average, signed by the direction
  /// the words run in.
  double get wordWay {
    final words = _words;
    if (words.length < 2) return size.width;
    return (words.last.center.dx - words.first.center.dx) / (words.length - 1);
  }

  /// Where the thumb stands, counted in words, with its centre at [x].
  double wordAt(double x) {
    final centres = [for (final word in _words) word.center.dx];
    final sign = wordWay < 0 ? -1 : 1;
    if ((x - centres.first) * sign <= 0) return 0;
    for (var i = 1; i < centres.length; i++) {
      if ((x - centres[i]) * sign > 0) continue;
      return i - 1 + (x - centres[i - 1]) / (centres[i] - centres[i - 1]);
    }
    return centres.length - 1;
  }

  // What stands at each side of a word on top of its own space, where there is
  // room for it.
  static const double _air = 9;

  // Each word as wide as it is. Room left over goes to all alike. Where there
  // is too little the air goes first; then the widest words give way, down to
  // the longest of their parts and so onto more lines; then all of them.
  List<double> _widths(double least, double most) {
    final children = getChildrenAsList();
    final count = children.length;
    final words = [
      for (final child in children) child.getMaxIntrinsicWidth(double.infinity),
    ];
    double sum(Iterable<double> widths) => widths.fold(0, (a, b) => a + b);
    final whole = sum(words);
    if (whole <= most) {
      final wanted = math.max(whole + 2 * _air * count, least);
      final air = (math.min(wanted, most) - whole) / count;
      return [for (final word in words) word + air];
    }
    final parts = [
      for (final child in children) child.getMinIntrinsicWidth(double.infinity),
    ];
    final (from, down) = sum(parts) <= most
        ? (words, parts)
        : (parts, List<double>.filled(count, 0));
    List<double> under(double limit) => [
      for (var i = 0; i < count; i++)
        math.max(down[i], math.min(from[i], limit)),
    ];
    var (low, high) = (0.0, from.reduce(math.max));
    for (var i = 0; i < 24; i++) {
      final limit = (low + high) / 2;
      sum(under(limit)) <= most ? low = limit : high = limit;
    }
    return under(low);
  }

  List<double> _widthsIn(BoxConstraints constraints) => _widths(
    constraints.minWidth - 2 * _row.inset,
    math.max(0, constraints.maxWidth - 2 * _row.inset),
  );

  double _tallest(List<double> widths) {
    var tallest = _row.least;
    for (final (i, child) in getChildrenAsList().indexed) {
      tallest = math.max(tallest, child.getMinIntrinsicHeight(widths[i]));
    }
    return tallest;
  }

  Size _sized(List<double> widths, double height) => Size(
    widths.fold(2 * _row.inset, (sum, width) => sum + width),
    height + 2 * _row.inset,
  );

  @override
  void performLayout() {
    final widths = _widthsIn(constraints);
    final children = getChildrenAsList();
    final height = math.max(
      _tallest(widths),
      constraints.minHeight - 2 * _row.inset,
    );
    _corner = _tallest(List.filled(children.length, double.infinity)) / 2;
    for (final (i, child) in children.indexed) {
      child.layout(BoxConstraints.tightFor(width: widths[i], height: height));
    }
    size = constraints.constrain(_sized(widths, height));
    var x = _row.inset;
    for (final (i, child) in children.indexed) {
      (child.parentData! as _ThumbRowParentData).offset = Offset(
        _direction == TextDirection.ltr ? x : size.width - x - widths[i],
        (size.height - height) / 2,
      );
      x += widths[i];
    }
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      computeMaxIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _sized(_widths(0, double.infinity), 0).width;

  @override
  double computeMinIntrinsicHeight(double width) => _sized(
    const [],
    _tallest(_widths(0, math.max(0, width - 2 * _row.inset))),
  ).height;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final widths = _widthsIn(constraints);
    return constraints.constrain(_sized(widths, _tallest(widths)));
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToFirstActualBaseline(baseline);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  static RenderParagraph? _paragraphIn(RenderObject box) {
    if (box is RenderParagraph) return box;
    RenderParagraph? found;
    box.visitChildren((child) => found ??= _paragraphIn(child));
    return found;
  }

  // The words under [thumb] alone, each where its press has it now.
  void _paintWords(PaintingContext context, Offset offset, Rect thumb) {
    for (final (i, child) in getChildrenAsList().indexed) {
      if (!_words[i].overlaps(thumb)) continue;
      final word = _paragraphIn(child);
      if (word == null) continue;
      context.canvas
        ..save()
        ..translate(offset.dx, offset.dy)
        ..transform(word.getTransformTo(this).storage);
      word.paint(context, Offset.zero);
      context.canvas.restore();
    }
  }

  // Sunk by as much as a finger has it down.
  Rect _thumbAt(double at) {
    final word = wordRect(at);
    return _still ? word : word.deflate(_sinks * _row.down.value);
  }

  // Each side of it. More would let go of the word it lies on.
  static const double _sinks = 1;

  @override
  void paint(PaintingContext context, Offset offset) {
    final look = _row.look;
    context.canvas.drawRRect(
      RRect.fromRectAndRadius(
        offset & size,
        Radius.circular(_corner + _row.inset),
      ),
      Paint()..color = look.track,
    );
    defaultPaint(context, offset);
    final live = _row.live.value.clamp(0.0, 1.0);
    final ink = Color.lerp(look.off, look.ink, live)!;
    final opened = _row.opens.value.clamp(0.0, 1.0);
    void thumb(double at, double share) {
      if (share <= 0) return;
      final place = _thumbAt(at);
      final box = RRect.fromRectAndRadius(
        place.shift(offset),
        Radius.circular(_corner),
      );
      final canvas = context.canvas;
      if (share < 1) {
        canvas.saveLayer(
          box.outerRect,
          Paint()..color = Color.fromRGBO(0, 0, 0, share),
        );
      } else {
        canvas.save();
      }
      canvas
        ..drawRRect(box, Paint()..color = ink)
        ..clipRRect(box);
      Color lies(double strength) =>
          look.onInk.withValues(alpha: look.onInk.a * strength);
      final word = cloudyApart(1 - opened);
      if (word > 0) {
        cloudyPaintInked(
          context,
          box.outerRect,
          lies(word),
          () => _paintWords(context, offset, place),
        );
      }
      final ring = cloudyApart(opened);
      if (ring > 0) {
        // As much larger as the text is.
        final grown = 2 * _corner / _row.least;
        cloudyPaintTurning(
          canvas,
          Rect.fromCircle(
            center: box.center,
            radius: cloudyTurningRadius * grown,
          ),
          color: lies(ring),
          line: cloudyTurningLine * grown,
          turn: _row.turn,
        );
      }
      canvas.restore();
    }

    final arrived = _row.thumb.arrived.value.clamp(0.0, 1.0);
    thumb(_left.toDouble(), 1 - arrived);
    thumb(_row.thumb.at.value, arrived);
  }
}
