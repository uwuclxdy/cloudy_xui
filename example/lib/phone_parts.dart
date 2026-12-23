// The small parts the phone screens share: the mark of a session, its line of
// beads, its context ring, an icon button, and the controls of the settings.
// Each is drawn from the package's scales and moves on its glides.
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/phone_data.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The palette at [context].
CloudyPalette paletteOf(BuildContext context) =>
    CloudyTokens.of(context).palette;

/// An icon that stands alone in a 48px box.
class IconPress extends StatelessWidget {
  /// Constructs the button.
  const IconPress({
    required this.label,
    required this.onPressed,
    super.key,
    this.icon,
    this.glyph,
    this.id,
    this.size = CloudyControls.hit,
    this.iconSize = 18,
    this.fill,
    this.pressedFill,
    this.color,
  });

  /// What a screen reader calls it.
  final String label;

  /// Runs on a press; null switches it off.
  final VoidCallback? onPressed;

  /// The package's icon.
  final CloudyIcons? icon;

  /// A glyph the package's set lacks.
  final CustomPainter Function(Color color)? glyph;

  /// See [CloudyPressable.id].
  final Object? id;

  /// Its drawn edge.
  final double size;

  /// The icon's edge.
  final double iconSize;

  /// Its fill at rest.
  final Color? fill;

  /// Its fill under a finger.
  final Color? pressedFill;

  /// The icon's colour.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final ink = color ?? paletteOf(context).text3;
    return CloudyPressable(
      id: id,
      onPressed: onPressed,
      semanticLabel: label,
      fill: fill,
      pressedFill: pressedFill,
      child: SizedBox.square(
        dimension: size,
        child: Center(
          child: glyph == null
              ? IconTheme(
                  data: IconThemeData(color: ink, size: iconSize),
                  child: CloudyIcon(icon!),
                )
              : CustomPaint(size: const Size.square(18), painter: glyph!(ink)),
        ),
      ),
    );
  }
}

/// A glyph drawn from strokes on a 16 by 16 grid, as the package's icons are.
class _Strokes extends CustomPainter {
  const _Strokes(this.color, this.draw);

  final Color color;
  final void Function(Path path) draw;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    draw(path);
    canvas
      ..scale(size.width / 16)
      ..drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
  }

  @override
  bool shouldRepaint(_Strokes oldDelegate) => oldDelegate.color != color;
}

/// A microphone.
CustomPainter microphone(Color color) => _Strokes(
  color,
  (path) => path
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(5.75, 1.25, 10.25, 9.5),
        const Radius.circular(2.25),
      ),
    )
    ..moveTo(3, 7.5)
    ..arcTo(const Rect.fromLTRB(3, 2.5, 13, 12.5), math.pi, -math.pi, false)
    ..moveTo(8, 12.5)
    ..lineTo(8, 14.75),
);

/// A photo.
CustomPainter photo(Color color) => _Strokes(
  color,
  (path) => path
    ..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(1.5, 2.5, 14.5, 13.5),
        const Radius.circular(2),
      ),
    )
    ..addOval(Rect.fromCircle(center: const Offset(5.25, 6), radius: 0.9))
    ..moveTo(2, 12)
    ..lineTo(5.5, 9)
    ..lineTo(7.5, 10.75)
    ..lineTo(11, 7.5)
    ..lineTo(14.25, 10.5),
);

/// The mark of a session, in its 20px place.
class SessionMark extends StatelessWidget {
  /// Constructs the mark for [state].
  const SessionMark(this.state, {super.key});

  /// What it marks.
  final SessionState state;

  /// The place's edge.
  static const double place = 20;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    return SizedBox.square(
      dimension: place,
      child: Center(
        child: switch (state) {
          SessionState.runs => RunningDot(color: p.accent),
          SessionState.done => IconTheme(
            data: IconThemeData(color: p.text4, size: 16),
            child: const CloudyIcon(CloudyIcons.check),
          ),
          SessionState.asks => CustomPaint(
            size: const Size.square(18),
            painter: _Sign(p.warning, p.well, asks: true),
          ),
          SessionState.stopped => CustomPaint(
            size: const Size.square(18),
            painter: _Sign(p.danger, p.onDanger, asks: false),
          ),
        },
      ),
    );
  }
}

/// A question in a leaf, or a warning in a diamond.
class _Sign extends CustomPainter {
  const _Sign(this.fill, this.ink, {required this.asks});

  final Color fill;
  final Color ink;
  final bool asks;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    final paint = Paint()..color = fill;
    final line = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    if (asks) {
      const round = Radius.circular(7);
      canvas
        ..drawRRect(
          RRect.fromRectAndCorners(
            box,
            topLeft: round,
            topRight: round,
            bottomRight: round,
            bottomLeft: const Radius.circular(2),
          ),
          paint,
        )
        ..drawPath(
          Path()
            ..moveTo(6.6, 6.9)
            ..arcToPoint(
              const Offset(9.6, 9.1),
              radius: const Radius.circular(2.45),
              largeArc: true,
            )
            ..quadraticBezierTo(9, 9.5, 9, 10.4),
          line,
        );
    } else {
      canvas
        ..save()
        ..translate(9, 9)
        ..rotate(math.pi / 4)
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: 15, height: 15),
            const Radius.circular(3.5),
          ),
          paint,
        )
        ..restore()
        ..drawLine(const Offset(9, 5.2), const Offset(9, 10), line);
    }
    canvas.drawCircle(const Offset(9, 13), 1.1, Paint()..color = ink);
  }

  @override
  bool shouldRepaint(_Sign oldDelegate) =>
      oldDelegate.fill != fill || oldDelegate.ink != ink;
}

/// The mark of something running: it turns, a square rounding to a dot and
/// back. Its phase is the clock's, so two of them turn together and one that
/// travels from a row to a page never skips.
class RunningDot extends StatefulWidget {
  /// Constructs the dot.
  const RunningDot({required this.color, super.key, this.size = 14});

  /// Its colour.
  final Color color;

  /// Its edge.
  final double size;

  @override
  State<RunningDot> createState() => _RunningDotState();
}

class _RunningDotState extends State<RunningDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _turn = AnimationController(
    vsync: this,
    duration: CloudyMotion.turn,
    animationBehavior: AnimationBehavior.preserve,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (cloudyReduceMotion(context)) {
      _turn
        ..stop()
        ..value = 0;
      return;
    }
    if (_turn.isAnimating) return;
    final now = SchedulerBinding.instance.currentSystemFrameTimeStamp;
    final turn = CloudyMotion.turn.inMicroseconds;
    _turn
      ..value = now.inMicroseconds % turn / turn
      ..repeat();
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.square(widget.size),
      painter: _DotPainter(_turn, widget.color),
    ),
  );
}

class _DotPainter extends CustomPainter {
  _DotPainter(this.turn, this.color) : super(repaint: turn);

  final Animation<double> turn;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // A quarter turn a round: the square lands on itself.
    final round = (1 - math.cos(turn.value * 2 * math.pi)) / 2;
    final edge = size.width;
    canvas
      ..translate(edge / 2, edge / 2)
      ..rotate(turn.value * math.pi / 2)
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: edge, height: edge),
          Radius.circular(edge * (0.25 + 0.25 * round)),
        ),
        Paint()..color = color,
      );
  }

  @override
  bool shouldRepaint(_DotPainter oldDelegate) => oldDelegate.color != color;
}

/// The steps of a session as beads.
class Beads extends StatelessWidget {
  /// Constructs the beads.
  const Beads({
    required this.count,
    required this.done,
    required this.color,
    super.key,
  });

  /// How many there are.
  final int count;

  /// How many are filled.
  final int done;

  /// Their colour.
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(count * 10 - 3, 4),
    painter: _BeadPainter(count, done, color),
  );
}

class _BeadPainter extends CustomPainter {
  const _BeadPainter(this.count, this.done, this.color);

  final int count;
  final int done;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < count; i++) {
      canvas.drawRRect(
        RRect.fromLTRBR(i * 10, 0, i * 10 + 7, 4, const Radius.circular(2)),
        Paint()..color = i < done ? color : color.withValues(alpha: 0.25),
      );
    }
  }

  @override
  bool shouldRepaint(_BeadPainter oldDelegate) =>
      oldDelegate.count != count ||
      oldDelegate.done != done ||
      oldDelegate.color != color;
}

/// How full a session's context is.
class ContextRing extends StatelessWidget {
  /// Constructs the ring.
  const ContextRing(this.used, {super.key, this.size = 14});

  /// 0 to 1.
  final double used;

  /// Its edge.
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    return CustomPaint(
      size: Size.square(size),
      painter: _RingPainter(used, used >= 0.8 ? p.warning : p.text4, p.text4),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.used, this.color, this.free);

  final double used;
  final Color color;
  final Color free;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width * 0.2;
    final arc = (Offset.zero & size).deflate(width / 2);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawOval(arc, line..color = free.withValues(alpha: 0.22))
      ..drawArc(
        arc,
        -math.pi / 2,
        used * 2 * math.pi,
        false,
        line..color = color,
      );
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.used != used ||
      oldDelegate.color != color ||
      oldDelegate.free != free;
}

/// The drawing of a switch; its row is what is pressed.
class SwitchLook extends StatelessWidget {
  /// Constructs the drawing.
  const SwitchLook({required this.on, super.key});

  /// Whether it is on.
  final bool on;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    return CloudyGlideBuilder(
      to: on ? 1 : 0,
      builder: (context, t, _) => CustomPaint(
        size: CloudyControls.toggle,
        painter: _SwitchPainter(t, p.ink, p.onInk),
      ),
    );
  }
}

class _SwitchPainter extends CustomPainter {
  const _SwitchPainter(this.t, this.ink, this.onInk);

  final double t;
  final Color ink;
  final Color onInk;

  @override
  void paint(Canvas canvas, Size size) {
    final share = t.clamp(0.0, 1.0);
    final track = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.height / 2),
    );
    final half = size.height / 2;
    canvas
      ..drawRRect(track, Paint()..color = ink.withValues(alpha: ink.a * share))
      ..drawDRRect(track, track.deflate(1.5), Paint()..color = ink)
      ..drawCircle(
        Offset(half + (size.width - size.height) * t, half),
        7 + 2 * share,
        Paint()..color = Color.lerp(ink, onInk, share)!,
      );
  }

  @override
  bool shouldRepaint(_SwitchPainter oldDelegate) =>
      oldDelegate.t != t ||
      oldDelegate.ink != ink ||
      oldDelegate.onInk != onInk;
}

/// A pick of a few words, the picked one under a thumb of ink. The thumb
/// follows a finger and goes home when it lets go.
class WordPick extends StatefulWidget {
  /// Constructs the pick.
  const WordPick({
    required this.words,
    required this.picked,
    required this.onPicked,
    super.key,
  });

  /// The words.
  final List<String> words;

  /// Which one is picked.
  final int picked;

  /// Hears another pick.
  final ValueChanged<int> onPicked;

  @override
  State<WordPick> createState() => _WordPickState();
}

class _WordPickState extends State<WordPick>
    with SingleTickerProviderStateMixin {
  // Where the thumb stands, in words from the first.
  late final CloudyGlide _thumb = CloudyGlide(
    vsync: this,
    value: widget.picked.toDouble(),
  );
  late List<GlobalKey> _keys = [for (final _ in widget.words) GlobalKey()];

  static const double _inset = 3;

  @override
  void didUpdateWidget(WordPick oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.words.length != widget.words.length) {
      _keys = [for (final _ in widget.words) GlobalKey()];
    }
    if (oldWidget.picked != widget.picked && _thumb.goal != widget.picked) {
      _thumb.go(context, widget.picked.toDouble());
    }
  }

  @override
  void dispose() {
    _thumb.dispose();
    super.dispose();
  }

  Rect _word(int i) {
    final box = _keys[i].currentContext!.findRenderObject()! as RenderBox;
    final row = context.findRenderObject()! as RenderBox;
    return box.localToGlobal(Offset.zero, ancestor: row) & box.size;
  }

  void _drag(double dx) {
    final last = widget.words.length - 1;
    final width = _word(last).right - _word(0).left;
    _thumb.hold(
      (_thumb.value + dx / width * widget.words.length).clamp(0, last * 1.0),
    );
  }

  void _letGo(double speed) {
    final width = _word(widget.words.length - 1).right - _word(0).left;
    final to = _thumb.value.round();
    _thumb.go(
      context,
      to.toDouble(),
      speed: speed / width * widget.words.length,
    );
    _pick(to);
  }

  void _pick(int i) {
    if (i == widget.picked) return;
    HapticFeedback.selectionClick();
    widget.onPicked(i);
  }

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final style = CloudyType.note.copyWith(fontWeight: CloudyType.w500);
    return GestureDetector(
      excludeFromSemantics: true,
      onHorizontalDragUpdate: (d) => _drag(d.primaryDelta!),
      onHorizontalDragEnd: (d) => _letGo(d.primaryVelocity!),
      onHorizontalDragCancel: () => _letGo(0),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: CloudyControls.inRow),
        child: CustomPaint(
          painter: _ThumbPainter(_thumb, _word, p.track, p.ink),
          child: Padding(
            padding: const EdgeInsets.all(_inset),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (i, word) in widget.words.indexed)
                  CloudyPressable(
                    key: _keys[i],
                    onPressed: () => _pick(i),
                    semanticLabel: word,
                    selected: i == widget.picked,
                    inMutuallyExclusiveGroup: true,
                    pressedFill: const Color(0x00000000),
                    corners: CloudyRadii.pillAll,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 15,
                        vertical: 6,
                      ),
                      child: ValueListenableBuilder(
                        valueListenable: _thumb,
                        builder: (context, at, _) => Text(
                          word,
                          maxLines: 1,
                          softWrap: false,
                          style: style.copyWith(
                            color: Color.lerp(
                              p.onInk,
                              p.text4,
                              (at - i).abs().clamp(0.0, 1.0),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ThumbPainter extends CustomPainter {
  _ThumbPainter(this.thumb, this.word, this.track, this.ink)
    : super(repaint: thumb);

  final CloudyGlide thumb;
  final Rect Function(int i) word;
  final Color track;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final from = thumb.value.floor();
    final to = thumb.value.ceil();
    final at = Rect.lerp(word(from), word(to), thumb.value - from)!;
    RRect pill(Rect r) =>
        RRect.fromRectAndRadius(r, Radius.circular(r.height / 2));
    canvas
      ..drawRRect(pill(Offset.zero & size), Paint()..color = track)
      ..drawRRect(
        pill(Rect.fromLTRB(at.left, 3, at.right, size.height - 3)),
        Paint()..color = ink,
      );
  }

  @override
  bool shouldRepaint(_ThumbPainter oldDelegate) =>
      oldDelegate.track != track || oldDelegate.ink != ink;
}

/// A slider whose knob and line stand at the finger. The value steps; the knob
/// moves freely and settles on the step when it is let go.
class ShareSlider extends StatefulWidget {
  /// Constructs the slider.
  const ShareSlider({
    required this.value,
    required this.steps,
    required this.label,
    required this.spoken,
    required this.onChanged,
    super.key,
  });

  /// 0 to 1, on a step.
  final double value;

  /// How many steps there are.
  final int steps;

  /// What a screen reader calls it.
  final String label;

  /// What a screen reader says for a value.
  final String Function(double value) spoken;

  /// Hears every step the finger passes.
  final ValueChanged<double> onChanged;

  @override
  State<ShareSlider> createState() => _ShareSliderState();
}

class _ShareSliderState extends State<ShareSlider>
    with SingleTickerProviderStateMixin {
  late final CloudyGlide _knob = CloudyGlide(vsync: this, value: widget.value);
  final FocusNode _focus = FocusNode(debugLabel: 'ShareSlider');

  static const double _radius = 11;

  // The line lies a little over the middle of the box a finger reaches, close
  // to the words above it.
  static const double _lift = 3;

  double get _travel => context.size!.width - 2 * _radius;

  double _step(double at) =>
      (at * widget.steps).round().clamp(0, widget.steps) / widget.steps;

  void _tell(double at) {
    final step = _step(at);
    if (step == widget.value) return;
    HapticFeedback.selectionClick();
    widget.onChanged(step);
  }

  // Where the finger landed, and how far off the knob's centre: a finger that
  // takes the knob by its edge does not move it.
  Offset _landed = Offset.zero;
  double _grip = 0;
  bool _taken = false;

  void _land(PointerDownEvent event) {
    _landed = event.localPosition;
    _taken = false;
    final off = _landed.dx - _radius - _knob.value * _travel;
    _grip = off.abs() <= CloudyControls.hit / 2 ? off : 0;
  }

  void _stand(double x) =>
      _knob.hold(((x - _grip - _radius) / _travel).clamp(0.0, 1.0));

  // The knob moves with the finger's first pixel sideways, before the gesture
  // is decided; the value waits for the decision, as the list may take it.
  void _follow(PointerMoveEvent event) {
    final way = event.localPosition - _landed;
    if (_taken || way.dx.abs() <= way.dy.abs()) return;
    _stand(event.localPosition.dx);
  }

  void _hold(double x) {
    _taken = true;
    _stand(x);
    _tell(_knob.value);
  }

  void _letGo(double speed) =>
      _knob.go(context, _step(_knob.value), speed: speed / _travel);

  void _giveUp() => _knob.go(context, widget.value);

  void _nudge(int by) {
    final to = _step(widget.value + by / widget.steps);
    _knob.go(context, to);
    _tell(to);
  }

  @override
  void dispose() {
    _knob.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final up = _step(widget.value + 1 / widget.steps);
    final down = _step(widget.value - 1 / widget.steps);
    return FocusableActionDetector(
      focusNode: _focus,
      onShowFocusHighlight: (_) => setState(() {}),
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.arrowRight): _Nudge(1),
        SingleActivator(LogicalKeyboardKey.arrowUp): _Nudge(1),
        SingleActivator(LogicalKeyboardKey.arrowLeft): _Nudge(-1),
        SingleActivator(LogicalKeyboardKey.arrowDown): _Nudge(-1),
      },
      actions: {
        _Nudge: CallbackAction<_Nudge>(
          onInvoke: (intent) {
            _nudge(intent.by);
            return null;
          },
        ),
      },
      child: Semantics(
        slider: true,
        label: widget.label,
        value: widget.spoken(widget.value),
        increasedValue: widget.spoken(up),
        decreasedValue: widget.spoken(down),
        onIncrease: () => _nudge(1),
        onDecrease: () => _nudge(-1),
        child: Listener(
          onPointerDown: _land,
          onPointerMove: _follow,
          child: GestureDetector(
            excludeFromSemantics: true,
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) {
              _hold(d.localPosition.dx);
              _letGo(0);
            },
            onHorizontalDragStart: (d) => _hold(d.localPosition.dx),
            onHorizontalDragUpdate: (d) => _hold(d.localPosition.dx),
            onHorizontalDragEnd: (d) => _letGo(d.primaryVelocity!),
            onHorizontalDragCancel: _giveUp,
            child: CustomPaint(
              size: const Size.fromHeight(CloudyControls.hit),
              painter: _SliderPainter(
                _knob,
                ink: p.ink,
                free: p.text4.withValues(alpha: 0.65),
                hole: p.onInk,
                ring: _focus.hasFocus ? p.accent : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Nudge extends Intent {
  const _Nudge(this.by);

  final int by;
}

class _SliderPainter extends CustomPainter {
  _SliderPainter(
    this.knob, {
    required this.ink,
    required this.free,
    required this.hole,
    required this.ring,
  }) : super(repaint: knob);

  final CloudyGlide knob;
  final Color ink;
  final Color free;
  final Color hole;
  final Color? ring;

  @override
  void paint(Canvas canvas, Size size) {
    const radius = _ShareSliderState._radius;
    final y = size.height / 2 - _ShareSliderState._lift;
    final x = radius + knob.value * (size.width - 2 * radius);
    canvas
      ..drawRRect(
        RRect.fromLTRBR(
          x,
          y - 0.75,
          size.width,
          y + 0.75,
          const Radius.circular(0.75),
        ),
        Paint()..color = free,
      )
      ..drawRRect(
        RRect.fromLTRBR(0, y - 2, x, y + 2, const Radius.circular(2)),
        Paint()..color = ink,
      )
      ..drawCircle(Offset(x, y), radius, Paint()..color = ink)
      ..drawCircle(Offset(x, y), radius - 1.5, Paint()..color = hole);
    if (ring case final ring?) {
      canvas.drawCircle(
        Offset(x, y),
        radius + 4,
        Paint()
          ..color = ring
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(_SliderPainter oldDelegate) =>
      oldDelegate.ink != ink ||
      oldDelegate.free != free ||
      oldDelegate.hole != hole ||
      oldDelegate.ring != ring;
}

/// A text field with no box of its own.
class BareField extends StatelessWidget {
  /// Constructs the field.
  const BareField({
    required this.controller,
    required this.label,
    super.key,
    this.hint,
    this.onSubmitted,
    this.focusNode,
  });

  /// Its text.
  final TextEditingController controller;

  /// What a screen reader calls it.
  final String label;

  /// What stands in it while it is empty.
  final String? hint;

  /// Runs on the keyboard's own button.
  final ValueChanged<String>? onSubmitted;

  /// Its focus node.
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final style = CloudyType.reading.copyWith(color: p.text);
    return Semantics(
      label: label,
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        onSubmitted: onSubmitted,
        style: style,
        cursorColor: p.accent,
        decoration:
            InputDecoration.collapsed(
              hintText: hint,
              hintStyle: style.copyWith(color: p.textDisabled),
              border: InputBorder.none,
            ).copyWith(
              filled: false,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
            ),
      ),
    );
  }
}
