// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// A finger on a control that has something to drag: the knob of a switch, the
// thumb of a pick, the knob of a slider. The three answer it alike. What it
// drags gives way in the frame it lands, stands at it from its first pixel
// sideways, goes on at its speed when it lets go, and goes home when the list
// takes the finger. What the app does not take leans toward where it was asked
// to go and comes back. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/press.dart' show cloudyTakenPointer;
import 'package:cloudy_xui/src/sideways.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// What a [CloudyFinger] drags, in px across the control.
abstract interface class CloudyDragged {
  /// Where its middle stands now.
  double get middle;

  /// Whether a finger that lands at [x] has it in its hand. Beside it, it
  /// comes over once the drag is the control's.
  bool covers(double x);

  /// Stands with its middle at [middle] in this frame. Nothing is decided yet:
  /// a list may still take the finger.
  void stand(double middle);

  /// The drag is the control's, and it stands at [middle] or is on its way
  /// there.
  void reach(double middle);

  /// The finger lets go of it at [middle], [speed] px a second.
  void letGo(double middle, double speed);

  /// Nothing came of it: it goes back to where the app has it.
  void goHome();
}

/// Leads one finger on a control. A drag up or down is the list's, and
/// so is a tap, unless [onTap] takes it.
class CloudyFinger extends StatefulWidget {
  /// Watches the finger on what [builder] builds.
  const CloudyFinger({
    required this.live,
    required this.dragged,
    required this.builder,
    super.key,
    this.onTap,
    this.onTaken,
    this.onDown,
    this.answersBeside = false,
    this.early = true,
  });

  /// Whether the control can act. Switched off under a finger, it holds nothing
  /// any more.
  final bool live;

  /// What it drags; read only while a finger is on it.
  final ValueGetter<CloudyDragged> dragged;

  /// Told where a tap was, for a control that has no press of its own.
  final ValueChanged<double>? onTap;

  /// Told once the drag is the control's.
  final VoidCallback? onTaken;

  /// Told true when what it drags gives way to a finger, false when it comes
  /// back up.
  final ValueChanged<bool>? onDown;

  /// Whether what it drags gives way to a finger beside it too, as nothing else
  /// there would.
  final bool answersBeside;

  /// Whether a few px sideways are a drag already. Off where a tap that slips
  /// must stay one.
  final bool early;

  /// Builds the control's look; the number says how far a finger has it down.
  final Widget Function(BuildContext context, ValueListenable<double> down)
  builder;

  @override
  State<CloudyFinger> createState() => CloudyFingerState();
}

/// Tells whether a finger holds what the control drags. Internal.
class CloudyFingerState extends State<CloudyFinger>
    with TickerProviderStateMixin {
  late final CloudyGlide _down = CloudyGlide(vsync: this);

  // How far the finger stands off the middle of what it drags: the distance it
  // landed at, or none in the end for what has to come over.
  late final CloudyGlide _off = CloudyGlide(vsync: this)..addListener(_closing);

  int? _pointer;
  Offset _landed = Offset.zero;
  double _x = 0;
  bool _inHand = false;
  bool _taken = false;

  // Whether what it drags has been told where the finger goes. The app hears of
  // it, and a finger that only slipped may still be the list's.
  bool _told = false;

  /// Whether a finger has moved it and not let go.
  bool get holds => _holds;
  bool _holds = false;

  @override
  void didUpdateWidget(CloudyFinger oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.live && !widget.live && _pointer != null) {
      _leave();
      widget.dragged().goHome();
    }
  }

  @override
  void dispose() {
    // The original hit path still receives moves and the final up or cancel.
    _pointer = null;
    _down.dispose();
    _off.dispose();
    super.dispose();
  }

  void _land(PointerDownEvent event) {
    if (_pointer != null ||
        event.pointer == cloudyTakenPointer ||
        event.buttons != kPrimaryButton) {
      return;
    }
    _pointer = event.pointer;
    _landed = event.localPosition;
    _x = _landed.dx;
    final dragged = widget.dragged();
    _inHand = dragged.covers(_x);
    _off.hold(_x - dragged.middle);
    if (!_inHand && !widget.answersBeside) return;
    _press();
  }

  void _move(PointerMoveEvent event) {
    if (event.pointer != _pointer) return;
    final way = event.localPosition - _landed;
    if (!_taken) {
      // As a press does, it lets go of a finger that is on its way elsewhere.
      if (way.dy.abs() > math.max(kTouchSlop, way.dx.abs())) _lift();
      if (!_inHand || way.dx.abs() <= way.dy.abs()) return;
    }
    _x = event.localPosition.dx;
    _holds = true;
    final dragged = widget.dragged()..stand(_x - _off.value);
    if (_told) dragged.reach(_heading);
  }

  double get _heading => _x - _off.goal;

  void _closing() {
    if (_taken) widget.dragged().stand(_x - _off.value);
  }

  void _take(DragStartDetails details, {required bool sure}) {
    if (_pointer == null) return;
    _x = details.localPosition.dx;
    _taken = _holds = true;
    final dragged = widget.dragged();
    // What the finger landed beside comes over to it at once.
    if (!_inHand) {
      _off
        ..hold(_x - dragged.middle)
        ..go(context, 0, spring: CloudyMotion.fingerDown);
    }
    _press();
    dragged.stand(_x - _off.value);
    if (sure) _tell();
  }

  void _tell() {
    if (!_taken || _told) return;
    _told = true;
    widget.onTaken?.call();
    widget.dragged().reach(_heading);
  }

  void _letGo(DragEndDetails details, {required bool cancelled}) {
    if (!_taken) return;
    if (cancelled) return _giveUp();
    _tell();
    final at = _heading;
    _leave();
    widget.dragged().letGo(at, details.primaryVelocity ?? 0);
  }

  // The finger is up, or somebody else has it.
  void _end(PointerEvent event) {
    if (event.pointer != _pointer) return;
    // A drag of the control's tells its speed after this.
    if (_taken && event is PointerUpEvent) return;
    _giveUp();
  }

  void _giveUp() {
    if (_pointer == null) return;
    final moved = _holds;
    _leave();
    if (moved) widget.dragged().goHome();
  }

  void _leave() {
    _pointer = null;
    _taken = _told = _holds = _inHand = false;
    _off.hold(_off.value);
    _lift();
  }

  void _press() {
    _down.go(context, 1, spring: CloudyMotion.fingerDown, moves: false);
    widget.onDown?.call(true);
  }

  void _lift() {
    if (_down.goal == 0) return;
    _down.go(context, 0, spring: CloudyMotion.fingerUp, moves: false);
    widget.onDown?.call(false);
  }

  @override
  Widget build(BuildContext context) {
    final live = widget.live;
    final onTap = widget.onTap;
    return Listener(
      onPointerDown: live ? _land : null,
      onPointerMove: _move,
      onPointerUp: _end,
      onPointerCancel: _end,
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        gestures: {
          if (live)
            _AlongTheLine: GestureRecognizerFactoryWithHandlers<_AlongTheLine>(
              () => _AlongTheLine(this),
              (drag) => drag
                ..early = widget.early
                ..gestureSettings = MediaQuery.maybeGestureSettingsOf(context)
                ..onStart = ((at) => _take(at, sure: drag.isSure))
                ..onSure = _tell
                ..onEnd = ((at) => _letGo(at, cancelled: drag.cancelled))
                ..onCancel = _giveUp,
            ),
          if (live && onTap != null)
            TapGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                  () => TapGestureRecognizer(debugOwner: this),
                  (tap) => tap
                    ..gestureSettings = MediaQuery.maybeGestureSettingsOf(
                      context,
                    )
                    ..onTapUp = (details) => onTap(details.localPosition.dx),
                ),
        },
        child: widget.builder(context, _down),
      ),
    );
  }
}

/// A drag sideways that, where it may be [early], is one well before a list
/// would begin to scroll, if the finger clearly goes that way.
class _AlongTheLine extends HorizontalDragGestureRecognizer
    with CloudySideways {
  _AlongTheLine(this.finger) : super(debugOwner: finger);

  final CloudyFingerState finger;
  bool early = false;

  // So far it goes to be one, whatever the phone asks of a list.
  static const double _sure = 8;

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) => begins(
    pointerDeviceKind,
    takes:
        early && way.dx.abs() > _sure && way.dx.abs() > 2 * way.dy.abs() ||
        sideways &&
            super.hasSufficientGlobalDistanceToAccept(
              pointerDeviceKind,
              deviceTouchSlop,
            ),
  );

  @override
  ScrollPosition? listAt(Offset place) => cloudyListAt(finger.context, place);
}

// How soon the package's spring stops something, per second.
final double _braking = math.sqrt(
  CloudyMotion.travel.stiffness / CloudyMotion.travel.mass,
);

/// How much further something goes that a finger lets go of at [speed], when it
/// only brakes: on the package's spring it gets there without turning back.
double cloudyCarries(double speed) => speed / _braking;

/// The [speed] something is let go at that has [way] to go: it arrives without
/// passing its place, and turns round at once where that lies behind it.
double cloudyEasedInto(double way, double speed) => way * speed <= 0
    ? 0
    : way.sign * math.min(speed.abs(), way.abs() * _braking);

/// Leans [thumb] by [by] at the most, toward where the app would not let it go,
/// and brings it back [home].
void cloudyLean(
  BuildContext context,
  CloudyGlide thumb, {
  required double home,
  required double by,
}) => thumb.go(context, home, speed: by * math.e * _braking);

/// Runs [then] once the app has had a frame to take what [state]'s control has
/// just asked of it.
void cloudyOnceAnswered(State state, VoidCallback then) =>
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (state.mounted) then();
      })
      ..ensureVisualUpdate();
