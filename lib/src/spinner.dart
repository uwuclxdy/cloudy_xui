// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// CloudySpinner: the mark of something under way, three dots of which one after
// the other lifts off the line and comes down again, all three once in
// CloudyMotion.turn. They stand where the clock says, so two marks go together,
// and only painting moves them. Under reduced motion they stay in line and one
// after the other pales instead. The knob of a busy control parts into the same
// dots. On iOS 26+ a spinner by itself is Apple's UIActivityIndicatorView
// (native_control.dart), turning as Apple's does under Reduce Motion too; the
// dots in a control stay drawn.
import 'dart:math' as math;

import 'package:cloudy_xui/src/callout.dart' show CloudyAnnouncementOwner;
import 'package:cloudy_xui/src/endless.dart';
import 'package:cloudy_xui/src/foundations.dart';
import 'package:cloudy_xui/src/native_control.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:material_ui/material_ui.dart';

/// Where a spinner stands.
enum CloudySpinnerVariant {
  /// On a page, in a row, over a list: the accent.
  standalone,

  /// In a busy control, in the ink of its words. It stays the package's own
  /// on iOS 26+.
  button,
}

/// One widget for the mark of something under way, 16px whatever room it is
/// given: in a larger one it stands at the start. By itself it comes with a
/// fade and grows with the text beside it; a control does both for its own.
/// Reach for a `CloudyProgress` once it is known how much is done, and for a
/// `CloudySkeleton` where content is coming.
///
/// ```dart
/// CloudySpinner(semanticLabel: 'Loading results')
/// ```
class CloudySpinner extends StatefulWidget {
  /// Constructs a [CloudySpinner].
  // ignore: unnecessary_type_name_in_constructor
  const CloudySpinner({
    super.key,
    this.variant = CloudySpinnerVariant.standalone,
    this.color,
    this.semanticLabel,
  });

  /// Where it stands.
  final CloudySpinnerVariant variant;

  /// The dots' colour where the host has one (a filled button's ink, a step
  /// mark's glyph colour). Null takes the variant's own. On iOS 26+ with
  /// Liquid Glass it tints Apple's spinner; null there takes the accent in
  /// dark and the light palette's `accentHover` in light.
  final Color? color;

  /// What the spinner announces, politely, as a status; on iOS 26+ with
  /// Liquid Glass Apple's spinner's own Flutter node announces it. Null
  /// leaves it decorative on every platform (inside a button that already
  /// carries the label), as a blank one does; a padded one is read trimmed.
  /// Inside a `CloudyDataTable` failure or a
  /// page-notice `CloudyCallout` a label built in the frame the failure or
  /// the notice arrives stays readable and posts nothing, the arrival being
  /// one post; one built or relabelled a frame or more later posts its own.
  final String? semanticLabel;

  @override
  State<CloudySpinner> createState() => _CloudySpinnerState();
}

class _CloudySpinnerState extends State<CloudySpinner> {
  // Whether the label came in the frame an announcement owner's own region
  // did: the owner's post says it then.
  late bool _cameWithOwner;

  static String? _said(CloudySpinner spinner) =>
      switch (spinner.semanticLabel?.trim()) {
        final label? when label.isNotEmpty => label,
        _ => null,
      };

  @override
  void initState() {
    super.initState();
    _cameWithOwner = CloudyAnnouncementOwner.arriving(context);
  }

  @override
  void didUpdateWidget(CloudySpinner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_said(oldWidget) == _said(widget)) return;
    _cameWithOwner = CloudyAnnouncementOwner.arriving(context);
  }

  @override
  Widget build(BuildContext context) {
    final label = _said(widget);
    final live = !CloudyAnnouncementOwner.owns(context) || !_cameWithOwner;
    if (widget.variant == CloudySpinnerVariant.button) {
      return _drawn(context, label, live: live);
    }
    return CloudyNativeSwitchover(
      builder: (context, {required native}) => native
          ? _placed(
              CloudyNativeControl<Never>(
                kind: CloudyNativeSpinner(
                  label: label,
                  live: live,
                  tint: widget.color ?? _appleTint(context),
                ),
                onChanged: null,
              ),
            )
          : _drawn(context, label, live: live),
    );
  }

  // A room larger than the mark (a stretched column, a full-width row) leaves
  // it its size, at the start of the room.
  static Widget _placed(Widget mark) => Align(
    alignment: AlignmentDirectional.centerStart,
    widthFactor: 1,
    heightFactor: 1,
    child: mark,
  );

  // Apple's spinner fades its spokes as it turns: light takes the palette's
  // deeper sapphire, so its lead spoke holds the 3:1 floor between frames,
  // dark the accent.
  static Color _appleTint(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return Theme.of(context).brightness == Brightness.light
        ? p.accentHover
        : p.accent;
  }

  Widget _drawn(BuildContext context, String? label, {required bool live}) {
    final p = CloudyTokens.of(context).palette;
    final inControl = widget.variant == CloudySpinnerVariant.button;
    final color = widget.color ?? (inControl ? p.accentText : p.accent);
    // A control grows its mark itself.
    final beside = CloudyType.row.fontSize!;
    final grown = inControl
        ? 1.0
        : MediaQuery.textScalerOf(context).scale(beside) / beside;
    Widget mark = CloudyTurning(
      turn: CloudyDots.new,
      builder: (context, dots) => CustomPaint(
        size: Size.square(cloudyDotsWide * grown),
        painter: CloudyDotsPainter(
          color,
          dots: dots,
          mirrored: Directionality.of(context) == TextDirection.rtl,
          fadeIn: !inControl,
        ),
      ),
    );
    // A busy control paints its dots into its own canvas.
    if (!inControl) mark = RepaintBoundary(child: mark);
    mark = _placed(mark);
    if (label == null) return mark;
    // A boundary, so the live flag stays off a host's node that holds other
    // text (a tappable card). An anchor that merges its whole subtree into
    // one node (a menu's) still takes the flag into that node.
    return Semantics(
      container: true,
      liveRegion: live,
      label: label,
      child: mark,
    );
  }
}

/// Keeps a round for what is drawn on it. Internal.
class CloudyTurning<T extends CloudyTurn> extends StatefulWidget {
  /// Hands [builder] the round that [turn] makes.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyTurning({
    required this.turn,
    required this.builder,
    super.key,
    this.turns = true,
  });

  /// Makes the round.
  final T Function() turn;

  /// Whether something is under way. What is painted only then need not say so.
  final bool turns;

  /// Builds what is painted on the round.
  final Widget Function(BuildContext context, T turn) builder;

  @override
  State<CloudyTurning<T>> createState() => _CloudyTurningState<T>();
}

class _CloudyTurningState<T extends CloudyTurn>
    extends State<CloudyTurning<T>> {
  late final T _turn = widget.turn();

  void _look() => _turn.go(
    on: widget.turns && TickerMode.valuesOf(context).enabled,
    still: cloudyReduceMotion(context),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _look();
  }

  @override
  void didUpdateWidget(CloudyTurning<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.turns != widget.turns) _look();
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _turn);
}

/// How wide the three dots are together. Internal.
const double cloudyDotsWide = 16;

/// The round of three dots: each has a third of it to lift in, and the next one
/// begins when it is down. Under reduced motion each pales instead, and takes
/// three times as long. Internal.
class CloudyDots extends CloudyTurn {
  static const double _dot = 4;
  static const double _apart = (cloudyDotsWide - _dot) / 2;
  static const double _lift = 3;

  // How much of its strength a dot gives up, and in how many steps of colour a
  // person sees it go.
  static const double _pales = 0.5;
  static const double _shades = 18;

  bool _still = false;

  // When it was painted for the first time.
  double? _from;

  @override
  void go({required bool on, required bool still}) {
    if (_still != still) {
      _still = still;
      notifyListeners();
    }
    runs = on;
  }

  @override
  double painted() {
    // Dots that stand from the start are all there.
    _from ??= runs ? CloudyEndlessClock.now : double.negativeInfinity;
    return super.painted();
  }

  /// How much of the dots is there since they were painted first, 0 to 1.
  double get here {
    final since = shown - (_from ?? shown);
    return (since / CloudyMotion.tint.inMilliseconds).clamp(0.0, 1.0);
  }

  // How far dot [i] is off its rest at [ms], 0 to 1, soft at both ends.
  double _upAt(double ms, int i) {
    final at = 3 * CloudyTurn.at(_still ? ms / 3 : ms) - i;
    if (at <= 0 || at >= 1) return 0;
    final wave = math.sin(math.pi * at);
    return wave * wave;
  }

  @override
  bool get isQuick => here < 1;

  @override
  double wayTo(double at) {
    var way = 0.0;
    for (var i = 0; i < 3; i++) {
      way = math.max(way, (_upAt(at, i) - _upAt(shown, i)).abs());
    }
    return way * (_still ? _shades : _lift / cloudyUnseenWay);
  }

  /// Paints them [grown] times as large as they are beside usual text, their
  /// line on [middle], from the right when [mirrored]. Those that come by
  /// themselves [fadeIn].
  ///
  /// A [disc] of a control has [parted] into them, all of it at 1. Under
  /// reduced motion it fades into them where it stands.
  void paint(
    Canvas canvas,
    Offset middle, {
    required Color color,
    required bool mirrored,
    double grown = 1,
    bool fadeIn = false,
    double disc = _dot / 2,
    double parted = 1,
  }) {
    Color pale(double strength) => color.withValues(alpha: color.a * strength);
    final fades = _still && parted < 1;
    if (fades || parted <= 0) {
      canvas.drawCircle(
        middle,
        disc * grown,
        Paint()..color = pale(1 - parted),
      );
    }
    if (parted <= 0) return;
    painted();
    final open = fades ? 1.0 : parted;
    final radius = disc + (_dot / 2 - disc) * open;
    // While they still hang together none leaves the line: the disc would tilt.
    final lift = _still ? 0.0 : _lift * ((open - 0.6) / 0.4).clamp(0.0, 1.0);
    // Later than the disc goes: those outside it would look like ears on it.
    final strength = (fadeIn ? here : 1.0) * (fades ? parted * parted : 1);
    for (var i = 0; i < 3; i++) {
      final up = _upAt(shown, i);
      canvas.drawCircle(
        middle +
            Offset((mirrored ? 1 - i : i - 1) * _apart * open, -lift * up) *
                grown,
        radius * grown,
        Paint()..color = pale(strength * (_still ? 1 - _pales * up : 1)),
      );
    }
  }
}

/// Draws a spinner's dots. Internal: tests read it.
class CloudyDotsPainter extends CustomPainter {
  /// Constructs the painter of [dots] in [color].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyDotsPainter(
    this.color, {
    required this.dots,
    required this.mirrored,
    required this.fadeIn,
  }) : super(repaint: dots);

  /// The dots' colour.
  final Color color;

  /// The round they are in.
  final CloudyDots dots;

  /// Whether the first one stands at the right.
  final bool mirrored;

  /// Whether they fade in by themselves.
  final bool fadeIn;

  @override
  void paint(Canvas canvas, Size size) => dots.paint(
    canvas,
    size.center(Offset.zero),
    color: color,
    mirrored: mirrored,
    grown: size.width / cloudyDotsWide,
    fadeIn: fadeIn,
  );

  @override
  bool shouldRepaint(CloudyDotsPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.dots != dots ||
      oldDelegate.mirrored != mirrored ||
      oldDelegate.fadeIn != fadeIn;
}
