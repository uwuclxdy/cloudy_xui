// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// CloudySlider: how much of something, by a knob on a meter's line. A
// finger starts anywhere on the line. The knob stands at it in the frame it
// moves and rests on a step when it lets go, further on where the hand was
// fast; the value beside it counts along (slider_value.dart). On iOS 26+ the
// line and its knob are Apple's UISlider (native_control.dart), its drags
// landed on the same steps and moved by the same keys.
import 'dart:math' as math;

import 'package:cloudy_xui/src/control_paint.dart';
import 'package:cloudy_xui/src/endless.dart' show CloudyTurn;
import 'package:cloudy_xui/src/finger.dart';
import 'package:cloudy_xui/src/gauge.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/native_control.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/setting_row.dart' show CloudySettingControlScope;
import 'package:cloudy_xui/src/slider_value.dart';
import 'package:cloudy_xui/src/spinner.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// One widget for the range slider: a value between [min] and [max], its knob
/// at the finger from the finger's first pixel, its value drawn at the line's
/// trailing end. [onChanged] hears each step the finger passes; a touch that
/// turns out to scroll the list changes nothing.
///
/// The value sits on a step grid: a drag, a tap or a keyboard step lands on
/// [step]. A finger that lets go fast carries the knob a little further. The
/// app holds the value: one it does not take leans the knob a little and brings
/// it back. Under right-to-left text the line runs from the right, and so do
/// the arrow keys. The line swells while a finger holds the slider, and until
/// the knob is where the finger or a key sent it.
///
/// Inside a `CloudySettingRow`'s slider slot the row draws the value on its
/// label line, so the value draws once.
class CloudySlider extends StatefulWidget {
  /// Constructs a [CloudySlider].
  // ignore: unnecessary_type_name_in_constructor
  const CloudySlider({
    required this.value,
    required this.onChanged,
    super.key,
    this.min = 0.0,
    this.max = 100.0,
    this.step = 1.0,
    this.showValue = true,
    this.format,
    this.semanticLabel,
    this.enabled = true,
    this.focusNode,
    this.autofocus = false,
    this.busy = false,
  }) : assert(min < max, 'CloudySlider: min must be below max'),
       assert(step > 0, 'CloudySlider: step must be above zero');

  /// The current value, clamped to [min]..[max] for painting and snapped to
  /// the [step] grid, as a drag, a tap or a key lands it.
  final double value;

  /// Invoked with the new value on a drag, a tap, or a keyboard step, on the
  /// [step] grid ([min] and [max] keep their own places).
  final ValueChanged<double> onChanged;

  /// The lower bound.
  final double min;

  /// The upper bound.
  final double max;

  /// The value's grid: every change lands on `min + n * step`, and the
  /// default readout shows as many decimals as the finer of [step] and [min]
  /// has. 0.1 and 0.5 split a whole, 5 coarsen it.
  final double step;

  /// Whether the value is drawn at the track's trailing end, in tabular
  /// figures. Off, the track takes the whole width.
  final bool showValue;

  /// The text for a value ("6 instances", "75%"), drawn and announced alike.
  /// Null writes the plain number at the finer of [step]'s and [min]'s
  /// decimals ("50", "37.3").
  final String Function(double value)? format;

  /// Whether the user can move the slider. Off, it takes no drag, tap or key,
  /// quiets the ink of its line and knob, draws the value
  /// in `textDisabled` and drops the screen reader's adjust actions. A
  /// `CloudySettingRow` hosting it turns it off with the row.
  final bool enabled;

  /// The slider's screen-reader name when no row hosts it. Inside a
  /// `CloudySettingRow` the row's label and description name it, and this
  /// does nothing.
  final String? semanticLabel;

  /// The focus node the slider wires keyboard stepping onto. One is created
  /// and disposed when null.
  final FocusNode? focusNode;

  /// Whether the slider requests focus on mount.
  final bool autofocus;

  /// Whether the app is still at the last change, as a busy
  /// `CloudyButton(loading:)`: the knob is the same turning ring, and a drag,
  /// a tap, a key and a screen reader change nothing, while the slider keeps
  /// its focus and its enabled look. Apple's slider on iOS 26+ shows no ring.
  final bool busy;

  @override
  State<CloudySlider> createState() => _CloudySliderState();
}

class _CloudySliderState extends State<CloudySlider>
    with TickerProviderStateMixin
    implements CloudyDragged {
  final GlobalKey _line = GlobalKey();
  final GlobalKey<CloudyFingerState> _finger = GlobalKey();
  FocusNode? _own;

  // Where the knob stands, 0 to 1 of its way: free under a finger, on the
  // value's step at rest.
  late final CloudyGlide _knob = CloudyGlide(vsync: this, value: _home)
    ..addListener(_knobMoved);

  // How far the line has swollen: up while a finger has the slider, and while
  // the knob is on its way to where the user sent it.
  late final CloudyGlide _swell;
  bool _pressed = false;
  bool _sent = false;

  void _press(bool down) {
    _pressed = down;
    _swells();
  }

  // The user sends the knob somewhere. It sets out once the app has taken the
  // value, and one the app does not take goes nowhere.
  void _send() {
    _sent = true;
    _swells();
    cloudyOnceAnswered(this, () {
      _sent = _knob.moving && !_landed;
      _swells();
    });
  }

  // As near to its place as the eye still sees the knob move, in px.
  static const double _near = 2;

  // A step by a key is short: the line swells whole before it goes back.
  bool get _landed {
    if (_swell.value < 0.99) return false;
    final left = (_knob.goal - _knob.value).abs();
    return left == 0 || left * _way < _near;
  }

  void _land() {
    if (!_sent || !_landed) return;
    _sent = false;
    _swells();
  }

  void _swells() {
    final to = _pressed || _sent ? 1.0 : 0.0;
    if (to == _swell.goal) return;
    _swell.go(
      context,
      to,
      spring: to == 1 ? CloudyMotion.fingerDown : CloudyMotion.fingerUp,
      moves: false,
    );
  }

  FocusNode get _focus => widget.focusNode ?? (_own ??= FocusNode());

  bool get _held => _finger.currentState?.holds ?? false;

  // The value as it draws: on the step grid, except that a bound keeps its
  // own place (an app may end a range off the grid).
  double get _value => cloudySliderShown(widget);

  double get _home => _shareOf(_value);

  double _shareOf(double value) {
    final share = (value - widget.min) / (widget.max - widget.min);
    // An open range has no place for its value.
    return share.isNaN ? 0 : share.clamp(0.0, 1.0);
  }

  // What the number beside the knob reads; a row that draws it brings its own.
  late final CloudySliderPlace _ownPlace = CloudySliderPlace();
  late CloudySliderPlace _place = _ownPlace;
  bool _native = false;
  double? _read;

  // The value the knob stands at, on its way too, for a slider that is about to
  // be [next].
  double _reads(CloudySlider next) {
    final shown = cloudySliderShown(next);
    if (_native || cloudyReduceMotion(context)) return shown;
    final range = next.max - next.min;
    final share = (shown - next.min) / range;
    if (!share.isFinite) return shown;
    final at = _knob.value.clamp(0.0, 1.0);
    if (!_held && (at - share.clamp(0.0, 1.0)).abs() < 1e-6) return shown;
    return cloudySliderSnap(next, switch (at) {
      <= 0.0 => next.min,
      >= 1.0 => next.max,
      _ => next.min + at * range,
    });
  }

  void _knobMoved() {
    _land();
    final now = _reads(widget);
    if (now == _read) return;
    _read = now;
    // Where nothing travels the number is the app's own, and is there already.
    if (!cloudyReduceMotion(context)) _place.moved();
  }

  @override
  void initState() {
    super.initState();
    _swell = CloudyGlide(vsync: this)..addListener(_land);
    _focus.addListener(_rebuild);
    FocusManager.instance.addHighlightModeListener(_highlightChanged);
  }

  @override
  void didUpdateWidget(CloudySlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _own)?.removeListener(_rebuild);
      if (oldWidget.focusNode == null) {
        _own?.dispose();
        _own = null;
      }
      _focus.addListener(_rebuild);
    }
    if (!_held) goHome();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final place = CloudySliderRowScope.maybeOf(context)?.place ?? _ownPlace;
    if (!identical(place, _place)) _place.leave(_reads);
    _place = place..join(_reads);
    if (!_held) goHome();
  }

  @override
  void dispose() {
    _place.leave(_reads);
    _ownPlace.dispose();
    _knob.dispose();
    _swell.dispose();
    _focus.removeListener(_rebuild);
    FocusManager.instance.removeHighlightModeListener(_highlightChanged);
    _own?.dispose();
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  void _highlightChanged(FocusHighlightMode mode) => _rebuild();

  // The least comes first in the line.
  bool get _mirrored => Directionality.of(context) == TextDirection.rtl;

  double get _way =>
      (_line.currentContext?.size?.width ?? 0) - 2 * _SliderPainter.radius;

  double _shareAt(double x) {
    final way = _way;
    if (way <= 0) return _home;
    final share = ((x - _SliderPainter.radius) / way).clamp(0.0, 1.0);
    return _mirrored ? 1 - share : share;
  }

  @override
  double get middle =>
      _SliderPainter.radius +
      _way * (_mirrored ? 1 - _knob.value : _knob.value);

  @override
  bool covers(double x) => (x - middle).abs() <= CloudyControls.hit / 2;

  @override
  void stand(double middle) => _knob.hold(_shareAt(middle));

  @override
  void reach(double middle) => _commit(_valueAt(_shareAt(middle)));

  // A finger that lets go slower than this, in px a second, means the place it
  // is at; a faster one carries the knob on by what it is faster.
  static const double _throws = 600;

  @override
  void letGo(double middle, double speed) {
    final beyond = math.max<double>(0, speed.abs() - _throws) * speed.sign;
    final value = _valueAt(_shareAt(middle + cloudyCarries(beyond)));
    final to = _shareOf(value);
    final share = speed / (_mirrored ? -_way : _way);
    _knob.go(context, to, speed: cloudyEasedInto(to - _knob.value, share));
    _send();
    _commit(value);
    cloudyOnceAnswered(this, () {
      if (!_held) goHome();
    });
  }

  @override
  void goHome() {
    if (_knob.goal != _home || !_knob.moving) _knob.go(context, _home);
  }

  // How far a refused tap brings the knob at the most, in px.
  static const double _leans = 14;

  void _tap(double x) {
    _focus.requestFocus();
    final value = _valueAt(_shareAt(x));
    if (value == _value) return;
    _send();
    widget.onChanged(value);
    cloudyOnceAnswered(this, () {
      if (_held || widget.busy || _value == value || _knob.moving) return;
      final way = _shareOf(value) - _home;
      cloudyLean(
        context,
        _knob,
        home: _home,
        by: way.sign * math.min(0.3 * way.abs(), _leans / _way),
      );
    });
  }

  // The ends are the app's own bounds, whatever the step grid says.
  double _valueAt(double share) => cloudySliderSnap(widget, switch (share) {
    >= 1 => widget.max,
    <= 0 => widget.min,
    _ => widget.min + share * (widget.max - widget.min),
  });

  // The one way a drawn slider's change reaches the app: clamped, on the step
  // grid, and only when it moves.
  void _commit(double next) {
    final snapped = cloudySliderSnap(widget, next);
    if (snapped == _value) return;
    if (!_pressed) _send();
    widget.onChanged(snapped);
  }

  // Native's reports reach the app even when it holds the value they snap to:
  // a drag to a bound reports that bound's float32 rounding, which reads back
  // as the app's own bound.
  void _commitNative(double next) =>
      widget.onChanged(cloudySliderSnap(widget, next));

  // One grid value in [direction]: the first past the value, so a bound off
  // the grid steps to the grid value beside it (max 10, step 3: 9).
  void _step(int direction) {
    final next = cloudySliderStep(widget, _value, direction);
    if (next != null) _commit(next);
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    // Apple's slider follows the phone's own direction.
    final right = _mirrored && !_native ? -1 : 1;
    void to(double value) => widget.busy ? null : _commit(value);
    switch (event.logicalKey) {
      case LogicalKeyboardKey.home:
        to(widget.min);
      case LogicalKeyboardKey.end:
        to(widget.max);
      // A page jumps ten steps at once, landed on the nearest grid point.
      case LogicalKeyboardKey.pageUp:
        to(_value + 10 * widget.step);
      case LogicalKeyboardKey.pageDown:
        to(_value - 10 * widget.step);
      // An arrow steps the grid from wherever the value sits, a bound included.
      case LogicalKeyboardKey.arrowUp:
        if (!widget.busy) _step(1);
      case LogicalKeyboardKey.arrowDown:
        if (!widget.busy) _step(-1);
      case LogicalKeyboardKey.arrowRight:
        if (!widget.busy) _step(right);
      case LogicalKeyboardKey.arrowLeft:
        if (!widget.busy) _step(-right);
      case _:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  // The value stands at the end of [control], unless a row draws it on its
  // label line.
  Widget _withValue(Widget control, {required bool enabled}) {
    final row = CloudySliderRowScope.maybeOf(context);
    if (!widget.showValue || (row?.drawsValue ?? false)) return control;
    final p = CloudyTokens.of(context).palette;
    final style = CloudyType.note.copyWith(
      color: enabled ? p.text4 : p.textDisabled,
      fontFeatures: CloudyType.tnum,
    );
    final reserve = cloudySliderReserve(context, widget, style);
    return CloudySliderLine(
      reserve: reserve,
      control: control,
      value: CloudyToneFade(
        state: enabled,
        tone: (fill: const Color(0x00000000), ink: style.color!),
        corners: BorderRadius.zero,
        child: CloudySliderValue(
          slider: widget,
          place: _place,
          textKey: const ValueKey('cloudySliderValue'),
          style: style,
          reserve: reserve,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final row = CloudySliderRowScope.maybeOf(context);
    // A slider in a row's control slot misses the row's slider slot, which
    // names it, draws its value and sizes its track: refuse it with the fix.
    if (CloudySettingControlScope.inSlot(context) && row == null) {
      throw FlutterError(
        'CloudySettingRow: a slider goes in its slider slot, never control: '
        '(a wrapper around it included): the row names the slider, draws its '
        'value and sizes its track.',
      );
    }
    final enabled = widget.enabled && (row?.enabled ?? true);
    // A slider that is off paints no ring: it leaves the focus order.
    final focused =
        enabled &&
        _focus.hasFocus &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    final name = row?.name ?? widget.semanticLabel;
    return CloudyNativeSwitchover(
      builder: (context, {required native}) {
        _native = native;
        return native
            ? _apple(name, enabled: enabled, focused: focused)
            : _drawn(name, enabled: enabled, focused: focused);
      },
    );
  }

  // Apple's slider takes its own drag, and its own Flutter node reads and
  // steps it as UIKit's element did; the slider keeps its place in the focus
  // order and its keys, and a touch
  // focuses it as on the drawn one (the listener joins no gesture, so the
  // drag stays Apple's). The readout beside it is ours: UISlider draws none.
  // Native's drag is continuous, so its report is snapped before the app
  // hears it and native is sent back the value the app holds.
  Widget _apple(String? name, {required bool enabled, required bool focused}) =>
      Focus(
        focusNode: _focus,
        autofocus: widget.autofocus,
        canRequestFocus: enabled,
        onKeyEvent: enabled ? _onKeyEvent : null,
        includeSemantics: false,
        child: Listener(
          onPointerDown: enabled ? (_) => _focus.requestFocus() : null,
          child: _withValue(
            CloudyNativeControl<double>(
              kind: CloudyNativeSlider(
                value: _value,
                min: widget.min,
                max: widget.max,
                enabled: enabled,
                label: name,
                text: (value) => cloudySliderText(widget, value),
                snap: (value) => cloudySliderSnap(widget, value),
                nextStep: (value, direction) =>
                    cloudySliderStep(widget, value, direction),
              ),
              onChanged: enabled && !widget.busy ? _commitNative : null,
              focused: focused,
            ),
            enabled: enabled,
          ),
        ),
      );

  Widget _drawn(String? name, {required bool enabled, required bool focused}) {
    final live = enabled && !widget.busy;
    final up = live ? cloudySliderStep(widget, _value, 1) : null;
    final down = live ? cloudySliderStep(widget, _value, -1) : null;
    return CloudyHitArea(
      child: Focus(
        focusNode: _focus,
        autofocus: widget.autofocus,
        canRequestFocus: enabled,
        onKeyEvent: enabled ? _onKeyEvent : null,
        child: Semantics(
          slider: true,
          enabled: enabled,
          label: name,
          value: cloudySliderText(widget, _value),
          increasedValue: up == null ? null : cloudySliderText(widget, up),
          decreasedValue: down == null ? null : cloudySliderText(widget, down),
          // The step action and its announced value are a pair: both, or
          // neither.
          onIncrease: up == null ? null : () => _step(1),
          onDecrease: down == null ? null : () => _step(-1),
          // The tap action: screen readers activate the slider through it, and
          // the tap-target guideline only measures nodes that expose one.
          onTap: enabled ? _focus.requestFocus : null,
          child: _withValue(
            MouseRegion(
              cursor: enabled
                  ? SystemMouseCursors.click
                  : SystemMouseCursors.basic,
              child: CloudyFinger(
                key: _finger,
                live: live,
                dragged: () => this,
                answersBeside: true,
                onTap: _tap,
                onTaken: _focus.requestFocus,
                onDown: _press,
                builder: (context, down) =>
                    _look(down, enabled: enabled, focused: focused),
              ),
            ),
            enabled: enabled,
          ),
        ),
      ),
    );
  }

  Widget _look(
    ValueListenable<double> down, {
    required bool enabled,
    required bool focused,
  }) {
    final p = CloudyTokens.of(context).palette;
    return SizedBox(
      key: _line,
      height: CloudyControls.hit,
      width: double.infinity,
      child: CloudyFollow(
        to: enabled ? 1 : 0,
        moves: false,
        builder: (context, live) => CloudyFollow(
          to: widget.busy ? 1 : 0,
          moves: false,
          builder: (context, opens) => CloudyTurning(
            turns: widget.busy,
            builder: (context, turn) => CustomPaint(
              key: const ValueKey('cloudySliderTrack'),
              painter: _SliderPainter(
                knob: _knob,
                down: down,
                swell: _swell,
                live: live,
                opens: opens,
                turn: turn,
                look: (
                  ink: p.ink,
                  off: p.textDisabled,
                  fill: cloudyBarAccent(p, CloudyGround.maybeOf(context)),
                  free: cloudyGaugeFree(p),
                  hole: CloudyGround.under(context, p),
                  ring: focused ? p.focusRing : null,
                ),
                mirrored: _mirrored,
                still: cloudyReduceMotion(context),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

typedef _SliderLook = ({
  Color ink,
  Color off,
  Color fill,
  Color free,
  Color hole,
  Color? ring,
});

/// The gap around the knob grows with it, even as the ring fills with ink.
class _SliderPainter extends CustomPainter {
  /// Constructs the painter.
  // ignore: unnecessary_type_name_in_constructor
  _SliderPainter({
    required this.knob,
    required this.down,
    required this.swell,
    required this.live,
    required this.opens,
    required this.turn,
    required this.look,
    required this.mirrored,
    required this.still,
  }) : super(repaint: Listenable.merge([knob, down, swell, live, opens, turn]));

  final ValueListenable<double> knob;
  final ValueListenable<double> down;
  final ValueListenable<double> swell;
  final ValueListenable<double> live;
  final ValueListenable<double> opens;
  final CloudyTurn turn;
  final _SliderLook look;
  final bool mirrored;

  /// Whether the knob takes the tone alone under a finger, and the line fades
  /// between its two heights.
  final bool still;

  /// The knob's. Its centre keeps this far from both ends, so it never hangs
  /// out of the slider.
  static const double radius = 11;

  static const double _rim = 1.5;
  static const double _grows = 2;

  /// The line's height, and how much higher it swells.
  static const double _line = CloudyControls.levelInRow;
  static const double _swells = 8;

  @override
  void paint(Canvas canvas, Size size) {
    final enabled = live.value.clamp(0.0, 1.0);
    final ink = Color.lerp(look.off, look.ink, enabled)!;
    final fill = Color.lerp(look.off, look.fill, enabled)!;
    final way = math.max(0, size.width - 2 * radius);
    final along = radius + knob.value.clamp(0.0, 1.0) * way;
    final at = Offset(mirrored ? size.width - along : along, size.height / 2);
    final wide = still ? radius : radius + _grows * down.value;
    void line(
      double swell, {
      double shown = 1,
      BlendMode blend = BlendMode.srcOver,
    }) {
      final half = (_line + _swells * swell) / 2;
      void part(double left, double right, Color color) {
        if (right <= left) return;
        canvas.drawRRect(
          RRect.fromLTRBR(
            left,
            at.dy - half,
            right,
            at.dy + half,
            Radius.circular(half),
          ),
          Paint()
            ..color = color.withValues(alpha: color.a * shown)
            ..blendMode = blend,
        );
      }

      part(0, at.dx, mirrored ? look.free : fill);
      part(at.dx, size.width, mirrored ? fill : look.free);
    }

    final swollen = swell.value;
    if (!still || swollen <= 0 || swollen >= 1) {
      line(still ? swollen.clamp(0.0, 1.0) : swollen);
    } else {
      // What both heights cover keeps its colour while the rest fades.
      canvas.saveLayer(Offset.zero & size, Paint());
      line(1, shown: swollen);
      line(0, blend: BlendMode.src);
      canvas.restore();
    }
    canvas
      ..drawCircle(at, wide + CloudySpace.cut, Paint()..color = look.hole)
      ..drawCircle(at, wide, Paint()..color = ink)
      ..drawCircle(
        at,
        wide - _rim,
        Paint()
          ..color = Color.lerp(look.hole, ink, down.value.clamp(0.0, 1.0))!,
      );
    final opened = opens.value.clamp(0.0, 1.0);
    if (opened > 0) {
      // The rim pales into the ground of a ring that turns.
      canvas.drawCircle(
        at,
        wide,
        Paint()..color = look.hole.withValues(alpha: opened),
      );
      cloudyPaintTurning(
        canvas,
        Rect.fromCircle(center: at, radius: wide),
        color: ink,
        line: _rim + (cloudyTurningLine - _rim) * opened,
        opened: opened,
        turn: turn,
      );
    }
    if (look.ring case final ring?) {
      canvas.drawCircle(
        at,
        radius + 4,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = ring,
      );
    }
  }

  @override
  bool shouldRepaint(_SliderPainter oldDelegate) =>
      oldDelegate.knob != knob ||
      oldDelegate.down != down ||
      oldDelegate.swell != swell ||
      oldDelegate.live != live ||
      oldDelegate.opens != opens ||
      oldDelegate.turn != turn ||
      oldDelegate.look != look ||
      oldDelegate.mirrored != mirrored ||
      oldDelegate.still != still;
}
