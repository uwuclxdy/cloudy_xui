// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyTypingBubble: three dots while somebody writes. And how it becomes the
// message once that is there: the chat says from where and how far, the message
// draws it.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/endless.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Three dots in a small bubble: somebody types.
///
/// It stands under the last message of a `CloudyChatView`, where the next one
/// of the other side will be:
///
/// ```dart
/// CloudyChatView(
///   itemCount: messages.length,
///   idAt: (i) => messages[i].id,
///   itemBuilder: (context, i) => MessageRow(messages[i]),
///   sentPlace: CloudySentPlace.end,
///   below: isTyping ? CloudyTypingBubble(label: 'Maya is typing') : null,
/// )
///
/// // Her message is there:
/// setState(() {
///   isTyping = false;
///   messages.add(message);
/// });
/// ```
///
/// That is all an app says. The bubble comes softly, and the messages over it
/// make room. When it is taken away as a message comes, or a moment before, it
/// grows into that message; taken away alone it goes, and the messages come
/// down again. A reader further up is not moved.
///
/// The dots move only while somebody can see them, and stand under reduced
/// motion.
class CloudyTypingBubble extends StatefulWidget {
  /// The bubble of somebody who types.
  const CloudyTypingBubble({
    required this.label,
    super.key,
    this.joinsAbove = false,
  });

  /// What a screen reader says once as it comes: 'Maya is typing'.
  final String label;

  /// Whether the message over it is by the same person, so that the next one
  /// will belong to it.
  final bool joinsAbove;

  @override
  State<CloudyTypingBubble> createState() => _CloudyTypingBubbleState();
}

class _CloudyTypingBubbleState extends State<CloudyTypingBubble>
    with SingleTickerProviderStateMixin {
  late final CloudyGlide _here = CloudyGlide(vsync: this);
  final _Dots _dots = _Dots();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_here.goal == 0) _here.go(context, 1);
    _dots.runs =
        !cloudyReduceMotion(context) && TickerMode.valuesOf(context).enabled;
  }

  @override
  void dispose() {
    _here.dispose();
    _dots.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final scale =
        MediaQuery.textScalerOf(context).scale(CloudyType.reading.fontSize!) /
        CloudyType.reading.fontSize!;
    // As high as a message of one line.
    final high =
        CloudyType.reading.fontSize! * CloudyType.reading.height! * scale +
        2 * CloudySpace.between;
    return Semantics(
      container: true,
      liveRegion: true,
      label: widget.label,
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        heightFactor: 1,
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size(
              2 * (CloudySpace.inset + 1) + CloudyTypingLook.wide * scale,
              high,
            ),
            painter: _BubblePainter(
              here: _here,
              dots: _dots,
              look: CloudyTypingLook(
                p,
                scale,
                joined: widget.joinsAbove,
                direction: Directionality.of(context),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// How the bubble looks, for itself and for the message it becomes. Internal.
@immutable
class CloudyTypingLook {
  /// The look in the colours of [palette], the dots [scale] times as large as
  /// usual.
  const CloudyTypingLook(
    this.palette,
    this.scale, {
    required this.joined,
    required this.direction,
  });

  /// The colours.
  final CloudyPalette palette;

  /// With the text beside it.
  final double scale;

  /// Whether it belongs to the message over it.
  final bool joined;

  /// The way the text runs.
  final TextDirection direction;

  static const double _dot = 6;
  static const double _apart = 10;
  static const double _lift = 3;

  // One after the other, and then all of them rest.
  static const double _wave = 1200;
  static const double _long = 460;
  static const double _later = 150;
  static const double _over = _long + 2 * _later;

  /// From the first dot to the last.
  static const double wide = 2 * _apart + _dot;

  /// How far dot [i] is up at [ms], 0 to 1.
  static double upAt(double ms, int i) {
    final at = (ms % _wave - i * _later) / _long;
    if (at <= 0 || at >= 1) return 0;
    final wave = math.sin(math.pi * at);
    return wave * wave;
  }

  /// When a dot moves next, seen from [ms].
  static double movesFrom(double ms) {
    final at = ms % _wave;
    return at < _over ? ms : ms - at + _wave;
  }

  /// The ground's corners, [joined] of the way to those under another one.
  static BorderRadius cornersOf(double joined, TextDirection direction) {
    const round = Radius.circular(CloudyRadii.message);
    return BorderRadiusDirectional.only(
      topStart: Radius.circular(CloudyRadii.message * (1 - joined)),
      topEnd: round,
      bottomEnd: round,
    ).resolve(direction);
  }

  /// Draws the ground.
  void paintGround(Canvas canvas, Rect rect, double shows) => canvas.drawRRect(
    cornersOf(joined ? 1 : 0, direction).toRRect(rect),
    Paint()..color = _pale(palette.surface1, shows),
  );

  /// Draws the dots round [middle] as they stand at [ms]; null is at rest.
  void paintDots(Canvas canvas, Offset middle, double? ms, double shows) {
    for (var i = 0; i < 3; i++) {
      final up = ms == null ? 0.0 : upAt(ms, i);
      final x = (i - 1) * _apart * scale;
      canvas.drawCircle(
        middle +
            Offset(
              direction == TextDirection.rtl ? -x : x,
              (0.5 - up) * _lift * scale,
            ),
        _dot / 2 * scale,
        Paint()
          ..color = _pale(
            cloudyOklabLerp(palette.text4, palette.text, up, palette.declared),
            shows,
          ),
      );
    }
  }

  static Color _pale(Color color, double shows) =>
      color.withValues(alpha: color.a * shows.clamp(0.0, 1.0));

  @override
  bool operator ==(Object other) =>
      other is CloudyTypingLook &&
      other.palette == palette &&
      other.scale == scale &&
      other.joined == joined &&
      other.direction == direction;

  @override
  int get hashCode => Object.hash(palette, scale, joined, direction);
}

class _Dots extends CloudyEndlessPicture {
  @override
  bool get isQuick => false;

  @override
  double movesAgain(double now) => CloudyTypingLook.movesFrom(now);

  // Its colour goes along with its place, so that is all to look at.
  @override
  double wayTo(double at) {
    var way = 0.0;
    for (var i = 0; i < 3; i++) {
      way = math.max(
        way,
        (CloudyTypingLook.upAt(at, i) - CloudyTypingLook.upAt(shown, i)).abs(),
      );
    }
    return way * CloudyTypingLook._lift / cloudyUnseenWay;
  }
}

class _BubblePainter extends CustomPainter {
  _BubblePainter({required this.here, required this.dots, required this.look})
    : super(repaint: Listenable.merge([here, dots]));

  final CloudyGlide here;
  final _Dots dots;
  final CloudyTypingLook look;

  @override
  void paint(Canvas canvas, Size size) {
    final ms = dots.painted();
    canvas
      ..save()
      ..transform(
        CloudyTypingChat.shrunk(
          Offset.zero & size,
          here.value,
          fromRight: look.direction == TextDirection.rtl,
        ).storage,
      );
    look
      ..paintGround(canvas, Offset.zero & size, 1)
      ..paintDots(canvas, size.center(Offset.zero), dots.runs ? ms : null, 1);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BubblePainter oldDelegate) =>
      oldDelegate.look != look ||
      oldDelegate.here != here ||
      oldDelegate.dots != dots;
}

/// The bubble on its way into a message, in the places of the chat.
class CloudyTypingTurn {
  /// It begins at [from].
  CloudyTypingTurn(this.from, {required this.strength});

  /// Where the bubble stood.
  final Rect from;

  /// How much of it showed: less than all when it was about to go.
  final double strength;

  /// How far it has come, 0 to 1.
  double share = 0;

  /// How fast.
  double speed = 0;

  /// How much further the message still goes up with the chat.
  double left = 0;

  /// How far its edges still are from those the message rests at, and how far
  /// the page has taken it along since.
  double get over => _over;
  double _over = 0;

  /// See [over].
  double get under => _under;
  double _under = 0;

  /// See [over].
  double get along => _along;
  double _along = 0;

  // The message as it was drawn last.
  ({double bottom, double left, double share})? _drawn;

  /// It is drawn as it is now, with the message at [here].
  void draws(Rect here) {
    final last = _drawn;
    _drawn = (bottom: here.bottom, left: left, share: share);
    if (last == null) {
      _over = from.top - here.top;
      _under = from.bottom - (here.bottom - left);
      return;
    }
    final still = last.share >= 1 ? 0.0 : (1 - share) / (1 - last.share);
    _over *= still;
    _under *= still;
    final moved = here.bottom - last.bottom;
    final rests = moved - (left - last.left);
    // The page may go by itself, with a keyboard, and takes all of it along.
    // Where only the place of rest is another one, for a row that came under
    // it, the edge goes there from where it is.
    if (moved.abs() < rests.abs() / 2) {
      _under -= rests;
    } else {
      _along += rests;
    }
  }
}

/// A chat in which a bubble becomes a message. Internal.
abstract interface class CloudyTypingChat {
  /// The bubble that becomes what [box] draws; null for none.
  CloudyTypingTurn? turnOf(RenderBox box);

  /// The same for what stands in one row with [box].
  CloudyTypingTurn? turnRound(RenderBox box);

  /// The bubble in the row [under]; null without one.
  static RenderBox? bubbleIn(RenderObject under) {
    if (under is RenderCustomPaint && under.painter is _BubblePainter) {
      return under;
    }
    RenderBox? found;
    under.visitChildren((child) => found ??= bubbleIn(child));
    return found;
  }

  /// How large a bubble that stands at [place] is once it has come [here] of
  /// its way out of its lower corner.
  static Matrix4 shrunk(Rect place, double here, {required bool fromRight}) {
    final large = 0.78 + 0.22 * here;
    final corner = fromRight ? place.bottomRight : place.bottomLeft;
    return Matrix4.translationValues(corner.dx, corner.dy, 0)
      ..scaleByDouble(large, large, 1, 1)
      ..translateByDouble(-corner.dx, -corner.dy, 0, 1);
  }
}

/// What somebody else wrote, which grows out of the bubble when that stood
/// there. Internal.
class CloudyOutOfTyping extends SingleChildRenderObjectWidget {
  /// Draws [child], a message with all that belongs to it.
  const CloudyOutOfTyping({
    required this.joined,
    required super.child,
    super.key,
  });

  /// Whether it belongs to the message over it.
  final bool joined;

  CloudyTypingLook _lookOf(BuildContext context) => CloudyTypingLook(
    CloudyTokens.of(context).palette,
    MediaQuery.textScalerOf(context).scale(CloudyType.reading.fontSize!) /
        CloudyType.reading.fontSize!,
    joined: joined,
    direction: Directionality.of(context),
  );

  @override
  RenderCloudyOutOfTyping createRenderObject(BuildContext context) =>
      RenderCloudyOutOfTyping(_lookOf(context));

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyOutOfTyping renderObject,
  ) => renderObject.look = _lookOf(context);
}

/// The line over or under such a message, a name, a time: it comes once the
/// bubble has made room for it. Internal.
class CloudyBesideTyping extends SingleChildRenderObjectWidget {
  /// Draws [child].
  const CloudyBesideTyping({required super.child, super.key});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderBesideTyping();
}

class _RenderBesideTyping extends _RenderInTurn {
  @override
  void paint(PaintingContext context, Offset offset) {
    final turn = (_chat as CloudyTypingChat?)?.turnRound(this);
    final shows = turn == null ? 1.0 : _part(turn.share, 0.5, 1);
    if (shows == 0) return;
    if (shows == 1) return super.paint(context, offset);
    context.pushOpacity(offset, (shows * 255).round(), super.paint);
  }
}

abstract class _RenderInTurn extends RenderProxyBox {
  // The chat it is in.
  RenderBox? _chat;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    var at = parent;
    while (at != null && at is! CloudyTypingChat) {
      at = at.parent;
    }
    _chat = at as RenderBox?;
  }

  @override
  void detach() {
    _chat = null;
    super.detach();
  }

  // How far something is that begins at [from] of the way and ends at [to].
  double _part(double share, double from, double to) {
    final at = ((share - from) / (to - from)).clamp(0.0, 1.0);
    return at * at * (3 - 2 * at);
  }
}

/// The box behind [CloudyOutOfTyping]. Internal.
class RenderCloudyOutOfTyping extends _RenderInTurn {
  /// Constructs the box.
  RenderCloudyOutOfTyping(this._look);

  CloudyTypingLook _look;

  /// How the bubble looks.
  CloudyTypingLook get look => _look;
  set look(CloudyTypingLook value) {
    if (value == _look) return;
    _look = value;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final chat = _chat;
    final turn = (chat as CloudyTypingChat?)?.turnOf(this);
    if (turn == null) return super.paint(context, offset);
    final here = MatrixUtils.transformRect(
      getTransformTo(chat),
      Offset.zero & size,
    );
    final CloudyTypingTurn(:from, :share, :left) = turn..draws(here);
    // Its upper edge goes along with the chat, its lower one stands where that
    // of the bubble did for as long as the chat still goes up.
    final top = here.top + turn.over;
    final low = here.bottom - left + turn.under;
    // One that had just begun to come, or to go, is all there soon.
    final strength = turn.strength + (1 - turn.strength) * _part(share, 0, 0.4);
    // Wide before it is high: the ends of its lines are read last.
    final wide =
        here.width + (from.width - here.width) * math.pow(1 - share, 2);
    final rtl = _look.direction == TextDirection.rtl;
    final drawn = Rect.fromLTRB(
      rtl ? here.right - wide : here.left,
      top,
      rtl ? here.right : here.left + wide,
      math.max(top, left > 0 ? math.min(low, here.bottom) : low),
    ).shift(offset - here.topLeft);
    // First its ground alone, then the message on it, and the ground goes: what
    // a message holds need not fill it.
    _look.paintGround(
      context.canvas,
      drawn,
      strength * (1 - _part(share, 0.8, 1)),
    );
    // A message that rests higher up than the bubble stood goes there with what
    // is on it: its ground alone would come by its words.
    final rides = math.max<double>(0, turn.over);
    final dots = 1 - _part(share, 0, 0.35);
    if (dots > 0) {
      final middle = rides > 0
          ? Offset(
              from.center.dx + offset.dx - here.left,
              drawn.top + from.height / 2,
            )
          : from.center + Offset(0, turn.along) + offset - here.topLeft;
      context.canvas
        ..save()
        ..clipRect(drawn);
      _look.paintDots(
        context.canvas,
        middle,
        CloudyEndlessClock.now,
        dots * turn.strength,
      );
      context.canvas.restore();
    }
    final shows = _part(share, 0.25, 0.8);
    if (shows == 0) return;
    context.pushClipRRect(
      // Half shown it is a layer of its own, which only a layer cuts.
      needsCompositing || shows < 1,
      Offset.zero,
      drawn,
      CloudyTypingLook.cornersOf(
        _look.joined ? 1 : 0,
        _look.direction,
      ).toRRect(drawn),
      (context, _) {
        final at = offset + Offset(0, rides);
        if (shows == 1) return super.paint(context, at);
        context.pushOpacity(at, (shows * 255).round(), super.paint);
      },
    );
  }
}
