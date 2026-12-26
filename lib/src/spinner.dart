// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// CloudySpinner: the mark of something under way, a drop that runs round once
// in CloudyMotion.turn and draws a trail that gets thinner. Every drop stands
// where the clock says, so two of them run together, and only painting moves
// it. Under reduced motion it rests: the trail still says which way it goes.
// The controls open a knob of theirs into the same drop while the app is at
// what they asked for. On iOS 26+ a spinner by itself is Apple's
// UIActivityIndicatorView (native_control.dart), turning as Apple's does under
// Reduce Motion too; the drop in a control stays drawn.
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
/// given: in a larger one it stands at the start. By itself it grows with the
/// text beside it; a control grows its own. Reach for a
/// `CloudyProgress` once it is known how much is done, and for a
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

  /// The drop's colour where the host has one (a filled button's ink, a step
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
    Widget ring = CloudyTurning(
      turns: true,
      builder: (context, turn) => CustomPaint(
        size: Size.square(2 * cloudyTurningRadius * grown),
        painter: CloudyRingPainter(color, turn: turn),
      ),
    );
    // A busy control paints its ring into its own canvas.
    if (!inControl) ring = RepaintBoundary(child: ring);
    ring = _placed(ring);
    if (label == null) return ring;
    // A boundary, so the live flag stays off a host's node that holds other
    // text (a tappable card). An anchor that merges its whole subtree into
    // one node (a menu's) still takes the flag into that node.
    return Semantics(
      container: true,
      liveRegion: live,
      label: label,
      child: ring,
    );
  }
}

/// Keeps a turn for what is drawn on it. It goes round while [turns], and rests
/// under reduced motion. Internal.
class CloudyTurning extends StatefulWidget {
  /// Hands [builder] a turn.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyTurning({required this.turns, required this.builder, super.key});

  /// Whether something is under way.
  final bool turns;

  /// Builds what is painted on the turn.
  final Widget Function(BuildContext context, CloudyTurn turn) builder;

  @override
  State<CloudyTurning> createState() => _CloudyTurningState();
}

class _CloudyTurningState extends State<CloudyTurning> {
  final CloudyTurn _turn = CloudyTurn();

  void _look() {
    if (cloudyReduceMotion(context)) return _turn.rest();
    _turn.runs = widget.turns && TickerMode.valuesOf(context).enabled;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _look();
  }

  @override
  void didUpdateWidget(CloudyTurning oldWidget) {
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

/// How far the drop runs from the middle, and how thick it is where it is
/// thickest. Internal.
const double cloudyTurningRadius = 8;

/// See [cloudyTurningRadius].
const double cloudyTurningLine = 3.4;

/// Paints a disc of [radius] round [middle] that has [opened] into the drop of
/// something under way, all of it at 1. Internal.
void cloudyPaintOpening(
  Canvas canvas,
  Offset middle, {
  required double radius,
  required Color color,
  required double opened,
  required CloudyTurn turn,
}) {
  if (opened <= 0) {
    canvas.drawCircle(middle, radius, Paint()..color = color);
    return;
  }
  double toward(double from, double to, double share) =>
      from + (to - from) * share;
  final outer = toward(radius, cloudyTurningRadius, opened);
  // First it becomes a ring, and only a ring that is thin enough opens: a disc
  // with a crack in it would look broken. A hole of a pixel is no hole either:
  // it shuts before the disc stands.
  final hole = ((opened - 0.1) / 0.55).clamp(0.0, 1.0);
  cloudyPaintTurning(
    canvas,
    Rect.fromCircle(center: middle, radius: outer),
    color: color,
    line: toward(outer, cloudyTurningLine, hole),
    opened: ((opened - 0.45) / 0.55).clamp(0.0, 1.0),
    turn: turn,
  );
}

/// Paints the drop that runs round in [box]: [line] thick at its head, and
/// thinner all the way along the trail it draws. Before it has [opened] it is
/// a whole ring, equally thick. Its head stands just before the top when a
/// round begins; it is slowest there and fastest at the bottom. Internal.
void cloudyPaintTurning(
  Canvas canvas,
  Rect box, {
  required Color color,
  required CloudyTurn turn,
  double line = cloudyTurningLine,
  double opened = 1,
}) {
  turn.painted();
  final round = 2 * math.pi * turn.value;
  final head = round - _swing * math.sin(round) - math.pi / 2 - _gap / 2;
  final trail = 2 * math.pi - _gap * opened;
  final radius = (box.shortestSide - line) / 2;
  // Its outer and its inner edge, from the trail's end to the head.
  final outer = <Offset>[];
  final inner = <Offset>[];
  for (var i = 0; i <= _steps; i++) {
    final along = i / _steps;
    final half = line / 2 * (1 - (1 - _thin) * (1 - along) * opened);
    final to = Offset.fromDirection(head - trail * (1 - along));
    outer.add(box.center + to * (radius + half));
    inner.add(box.center + to * (radius - half));
  }
  canvas.drawPath(
    Path()
      ..addPolygon([...outer, ...inner.reversed], true)
      ..addOval(
        Rect.fromCircle(
          center: box.center + Offset.fromDirection(head, radius),
          radius: line / 2,
        ),
      ),
    Paint()..color = color,
  );
}

// How much of the round lies between the head and the end of its trail, how
// thin that end is beside the head, and how far the head runs ahead of an even
// turn.
const double _gap = math.pi * 0.6;
const double _thin = 0.12;
const double _swing = 0.35;

// So many straight lines nobody tells from a round one.
const int _steps = 40;

/// Draws a spinner's drop. Internal: tests read it.
class CloudyRingPainter extends CustomPainter {
  /// Constructs the painter of a drop of [color], turned by [turn].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyRingPainter(this.color, {required this.turn})
    : super(repaint: turn);

  /// The drop's colour.
  final Color color;

  /// How much of a round it stands turned.
  final CloudyTurn turn;

  @override
  void paint(Canvas canvas, Size size) => cloudyPaintTurning(
    canvas,
    Offset.zero & size,
    color: color,
    turn: turn,
    line: cloudyTurningLine * size.width / (2 * cloudyTurningRadius),
  );

  @override
  bool shouldRepaint(CloudyRingPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.turn != turn;
}
