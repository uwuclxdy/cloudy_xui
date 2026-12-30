// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// CloudyToggle: a switch by itself, named for a screen reader only. Off it is a
// line with a small knob of ink; on, the same shape is inked in, and the knob,
// a little larger, is the tone it lies on. On its way the ink comes up in the
// line as far as the knob has gone. A tap flips it, a finger drags or throws
// the knob, and while the app is at it the knob is parted into three dots. A
// switch with words is a CloudySettingRow, which holds the same track. On iOS
// 26+ it is Apple's (apple_toggle.dart).
import 'package:cloudy_xui/src/apple_toggle.dart';
import 'package:cloudy_xui/src/control_paint.dart';
import 'package:cloudy_xui/src/finger.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/native_control.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/spinner.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// The bare switch, named through [semanticLabel]. A tap flips it, and the
/// knob goes along with a finger that drags it. A switch with a visible label
/// is a `CloudySettingRow` (as its `value` or its `control`) or the end of a
/// `CloudyRow`, whose whole row is one target.
///
/// The app holds the state: a flip it does not take leans the knob a little and
/// brings it back.
class CloudyToggle extends StatefulWidget {
  /// Constructs a [CloudyToggle].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyToggle({
    required this.value,
    required this.onChanged,
    required this.semanticLabel,
    super.key,
    this.focusNode,
    this.autofocus = false,
    this.busy = false,
  });

  /// The switch state: true = on.
  final bool value;

  /// Invoked with the toggled value on a tap, a drag past the middle, Enter, or
  /// Space. Null means disabled, unless [busy].
  final ValueChanged<bool>? onChanged;

  /// Whether a request the switch started is still running, as a busy
  /// `CloudyButton(loading:)`: the knob is the same three dots, and a tap, a
  /// drag, Enter, Space and a screen reader's tap flip nothing and call no
  /// [onChanged], while the switch keeps its Tab stop, the focus it holds, its
  /// enabled colours, the click cursor and an enabled node reading its current
  /// [value]. A new [value] from the app still moves the knob. Outranks a null
  /// [onChanged].
  final bool busy;

  /// The name a screen reader reads.
  final String semanticLabel;

  /// The focus node the toggle wires keyboard activation onto. One is created
  /// and disposed when null.
  final FocusNode? focusNode;

  /// Whether the toggle requests focus on mount.
  final bool autofocus;

  @override
  State<CloudyToggle> createState() => _CloudyToggleState();
}

class _CloudyToggleState extends State<CloudyToggle> {
  final GlobalKey<CloudyToggleTrackState> _track = GlobalKey();
  FocusNode? _own;

  FocusNode get _focus => widget.focusNode ?? (_own ??= FocusNode());

  @override
  void didUpdateWidget(CloudyToggle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.focusNode == null || _own == null) return;
    _own!.dispose();
    _own = null;
  }

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CloudyNativeSwitchover(
    builder: (context, {required native}) => native
        ? CloudyAppleToggle(toggle: widget, focusNode: _focus)
        : _drawn(context),
  );

  Widget _drawn(BuildContext context) {
    final CloudyToggle(:onChanged, :busy) = widget;
    return CloudyPressable(
      onPressed: onChanged == null ? null : () => _track.currentState!.flip(),
      busy: busy,
      focusNode: _focus,
      autofocus: widget.autofocus,
      semanticLabel: widget.semanticLabel,
      toggled: widget.value,
      corners: CloudyRadii.allPill,
      groundInset: const EdgeInsets.all(-CloudySpace.loose),
      child: CloudyToggleTrack(
        key: _track,
        value: widget.value,
        enabled: onChanged != null || busy,
        // The press draws the ring.
        focused: false,
        busy: busy,
        onChanged: onChanged,
      ),
    );
  }
}

/// The switch a row draws for a [CloudyToggle] it owns: drawn or Apple's, with
/// no press, focus or reading of its own. Internal.
class CloudyRowToggle extends StatelessWidget {
  /// Draws [toggle]'s state for its row.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyRowToggle({
    required this.toggle,
    required this.enabled,
    required this.busy,
    required this.label,
    required this.track,
    super.key,
  });

  /// The switch whose state it draws.
  final CloudyToggle toggle;

  /// Whether the row lets the switch act.
  final bool enabled;

  /// Whether the app is still at the last flip.
  final bool busy;

  /// What a screen reader calls the row.
  final String label;

  /// The track the row flips.
  final GlobalKey<CloudyToggleTrackState> track;

  @override
  Widget build(BuildContext context) => CloudyNativeSwitchover(
    builder: (context, {required native}) => native
        ? IgnorePointer(
            child: CloudyNativeControl<bool>(
              kind: CloudyNativeSwitch(
                value: toggle.value,
                enabled: enabled,
                busy: busy,
                label: label,
              ),
              onChanged: null,
            ),
          )
        : CloudyToggleTrack(
            key: track,
            value: toggle.value,
            enabled: enabled,
            focused: false,
            busy: busy,
            onChanged: enabled ? toggle.onChanged : null,
          ),
  );
}

/// The switch as drawn, for a control that owns the press: the bare toggle, or
/// a setting row that is one target. It has the drag, and takes the press
/// through [CloudyToggleTrackState.flip]. Internal: the package exports the
/// families, never this piece.
class CloudyToggleTrack extends StatefulWidget {
  /// Constructs a [CloudyToggleTrack].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyToggleTrack({
    required this.value,
    required this.enabled,
    required this.focused,
    super.key,
    this.busy = false,
    this.onChanged,
  });

  /// The switch state: true = on.
  final bool value;

  /// Whether the owning control can act; off quiets its ink.
  final bool enabled;

  /// Whether the owning control holds keyboard focus: the ring and keyline.
  final bool focused;

  /// Whether the app is still at the last flip: see [CloudyToggle.busy].
  final bool busy;

  /// Hears what the switch is asked to be; null for one that only shows a
  /// state, which no finger drags.
  final ValueChanged<bool>? onChanged;

  @override
  State<CloudyToggleTrack> createState() => CloudyToggleTrackState();
}

/// Holds the knob, for a finger that drags it and a press that flips it.
/// Internal.
class CloudyToggleTrackState extends State<CloudyToggleTrack>
    with SingleTickerProviderStateMixin
    implements CloudyDragged {
  static final double _edge = CloudyControls.toggle.height / 2;
  static final double _way = CloudyControls.toggle.width - 2 * _edge;

  final GlobalKey<CloudyFingerState> _finger = GlobalKey();
  late final CloudyGlide _knob = CloudyGlide(vsync: this, value: _home);

  double get _home => widget.value ? 1 : 0;

  // On lies at the end of the line.
  bool get _mirrored => Directionality.of(context) == TextDirection.rtl;

  /// Asks the app for the other state; one [felt] already is not felt again.
  void flip({bool felt = false}) => _ask(!widget.value, felt: felt);

  void _ask(bool on, {bool felt = false}) {
    if (!felt) cloudySelectionTick(context);
    widget.onChanged!(on);
    cloudyOnceAnswered(this, () {
      if (widget.value == on || (_finger.currentState?.holds ?? false)) return;
      if (_knob.goal != _home) return goHome();
      if (widget.busy) return;
      cloudyLean(context, _knob, home: _home, by: on ? _leans : -_leans);
    });
  }

  // How far a refused tap brings the knob, in shares of its way.
  static const double _leans = 0.3;

  double _shareAt(double middle) {
    final share = (middle - _edge) / _way;
    return (_mirrored ? 1 - share : share).clamp(0.0, 1.0);
  }

  @override
  double get middle =>
      _edge + _way * (_mirrored ? 1 - _knob.value : _knob.value);

  // So short a way: the knob is in the hand wherever the finger lands.
  @override
  bool covers(double x) => true;

  @override
  void stand(double middle) => _knob.hold(_shareAt(middle));

  @override
  void reach(double middle) {}

  @override
  void letGo(double middle, double speed) {
    final share = speed / (_mirrored ? -_way : _way);
    final on = _shareAt(middle) + cloudyCarries(share) > 0.5;
    _knob.go(context, on ? 1 : 0, speed: share, moves: false);
    if (on != widget.value) _ask(on);
  }

  @override
  void goHome() => _knob.go(context, _home, moves: false);

  @override
  void didUpdateWidget(CloudyToggleTrack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value == widget.value) return;
    if (!(_finger.currentState?.holds ?? false)) goHome();
  }

  @override
  void dispose() {
    _knob.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final CloudyToggleTrack(:busy, :enabled, :onChanged) = widget;
    return _Reach(
      child: cloudyFocusRing(
        focused: widget.focused,
        color: p.focusRing,
        radius: CloudyRadii.pill,
        keyline: p.bg,
        child: CloudyFinger(
          key: _finger,
          live: onChanged != null && !busy,
          dragged: () => this,
          early: false,
          // What gives way under it is the press round the switch.
          builder: (context, _) => CloudyFollow(
            to: enabled ? 1 : 0,
            moves: false,
            builder: (context, live) => CloudyFollow(
              to: busy ? 1 : 0,
              moves: false,
              builder: (context, opens) => CloudyTurning(
                turn: CloudyDots.new,
                builder: (context, dots) => CustomPaint(
                  key: const ValueKey('cloudyToggleTrack'),
                  size: CloudyControls.toggle,
                  painter: CloudyTogglePainter(
                    on: _knob,
                    live: live,
                    opens: opens,
                    dots: dots,
                    ink: p.ink,
                    onInk: p.onInk,
                    off: p.textDisabled,
                    mirrored: _mirrored,
                    still: cloudyReduceMotion(context),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Finds a finger that lands a little beside [child], where whatever holds it
/// has the room.
class _Reach extends SingleChildRenderObjectWidget {
  /// Reaches round [child].
  // ignore: unnecessary_type_name_in_constructor
  const _Reach({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderCloudyToggleTrack();
}

/// The box of a [CloudyToggleTrack]. Internal.
class RenderCloudyToggleTrack extends RenderProxyBox {
  static final double _beside =
      (CloudyControls.hit - CloudyControls.toggle.height) / 2;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final box = Offset.zero & size;
    if (!box.inflate(_beside).contains(position)) return false;
    return super.hitTest(
      result,
      position: Offset(
        position.dx.clamp(0, size.width - 0.01),
        position.dy.clamp(0, size.height - 0.01),
      ),
    );
  }
}

/// Draws a switch from how far it is [on] and how [live] it is. Internal:
/// tests read it.
class CloudyTogglePainter extends CustomPainter {
  /// Constructs the painter.
  // ignore: unnecessary_type_name_in_constructor
  CloudyTogglePainter({
    required this.on,
    required this.live,
    required this.opens,
    required this.dots,
    required this.ink,
    required this.onInk,
    required this.off,
    required this.mirrored,
    required this.still,
  }) : super(repaint: Listenable.merge([on, live, opens, dots]));

  /// How far the knob has gone from off to on.
  final ValueListenable<double> on;

  /// 1 while the switch can act, 0 while it cannot.
  final ValueListenable<double> live;

  /// How far the knob has parted into the dots of something under way.
  final ValueListenable<double> opens;

  /// Those dots.
  final CloudyDots dots;

  /// The outline, the filled track, and the knob while off.
  final Color ink;

  /// The knob on the filled track.
  final Color onInk;

  /// [ink] of a switch that cannot act.
  final Color off;

  /// Whether on lies at the left.
  final bool mirrored;

  /// Whether the knob fades from one end to the other instead of going there.
  final bool still;

  static const double _line = 1.5;
  static const double _small = 7;
  static const double _grown = 9;

  @override
  void paint(Canvas canvas, Size size) {
    final share = on.value.clamp(0.0, 1.0);
    final opened = opens.value.clamp(0.0, 1.0);
    final ink = Color.lerp(off, this.ink, live.value.clamp(0.0, 1.0))!;
    final half = size.height / 2;
    Color faded(Color color, double alpha) =>
        color.withValues(alpha: color.a * alpha);
    // The outline stays; the ink comes up inside it.
    final track = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(half),
    );
    canvas
      ..drawRRect(track, Paint()..color = faded(ink, share))
      ..drawRRect(
        track.deflate(_line / 2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _line
          ..color = ink,
      );
    // The knob, parted by as much as something is under way.
    void knob(double share, double radius, Color color) => dots.paint(
      canvas,
      Offset(
        half + (size.width - size.height) * (mirrored ? 1 - share : share),
        half,
      ),
      color: color,
      mirrored: mirrored,
      disc: radius,
      parted: opened,
    );
    if (still) {
      knob(0, _small, faded(ink, 1 - share));
      knob(1, _grown, faded(onInk, share));
      return;
    }
    knob(
      share,
      _small + (_grown - _small) * share,
      Color.lerp(ink, onInk, share)!,
    );
  }

  @override
  bool shouldRepaint(CloudyTogglePainter oldDelegate) =>
      oldDelegate.on != on ||
      oldDelegate.live != live ||
      oldDelegate.opens != opens ||
      oldDelegate.dots != dots ||
      oldDelegate.ink != ink ||
      oldDelegate.onInk != onInk ||
      oldDelegate.off != off ||
      oldDelegate.mirrored != mirrored ||
      oldDelegate.still != still;
}
