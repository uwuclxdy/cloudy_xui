// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// CloudySpinner: the mark of something under way, an open ring that goes round
// once in CloudyMotion.turn. Every ring stands where the clock says, so two of
// them turn together, and only painting turns it. Under reduced motion it
// rests: an open ring still reads as under way. The controls open a knob of
// theirs into the same ring while the app is at what they asked for. On iOS 26+
// a spinner by itself is Apple's UIActivityIndicatorView (native_control.dart),
// turning as Apple's does under Reduce Motion too; the ring in a control stays
// drawn.
import 'dart:math' as math;

import 'package:cloudy_xui/src/callout.dart' show CloudyAnnouncementOwner;
import 'package:cloudy_xui/src/endless.dart';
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
/// given: in a larger one it stands at the start. Reach for a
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

  /// The ring's colour where the host has one (a filled button's ink, a step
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
    Widget ring = CloudyTurning(
      turns: true,
      builder: (context, turn) => CustomPaint(
        size: const Size.square(2 * cloudyTurningRadius),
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

/// The ring's outer radius, and the width of its line. Internal.
const double cloudyTurningRadius = 8;

/// See [cloudyTurningRadius].
const double cloudyTurningLine = 2;

/// Paints a disc of [radius] round [middle] that has [opened] into the ring of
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
  // A hole of a pixel is no hole: it shuts before the disc stands.
  final hole = ((opened - 0.2) / 0.8).clamp(0.0, 1.0);
  final line = toward(outer, cloudyTurningLine, hole);
  cloudyPaintTurning(
    canvas,
    Rect.fromCircle(center: middle, radius: outer),
    color: color,
    line: line,
    opened: opened,
    turn: turn,
  );
}

/// Paints the ring that fills [box], open by a quarter where it has [opened]
/// all the way. Its gap stands at the top when a round begins. Internal.
void cloudyPaintTurning(
  Canvas canvas,
  Rect box, {
  required Color color,
  required CloudyTurn turn,
  double line = cloudyTurningLine,
  double opened = 1,
}) {
  turn.painted();
  final gap = math.pi / 2 * opened;
  canvas.drawArc(
    box.deflate(line / 2),
    (gap - math.pi) / 2 + turn.value * 2 * math.pi,
    2 * math.pi - gap,
    false,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = line
      ..strokeCap = StrokeCap.round
      ..color = color,
  );
}

/// Draws a spinner's ring. Internal: tests read it.
class CloudyRingPainter extends CustomPainter {
  /// Constructs the ring painter with its [color], turned by [turn].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyRingPainter(this.color, {required this.turn})
    : super(repaint: turn);

  /// The ring colour.
  final Color color;

  /// How much of a round it stands turned.
  final CloudyTurn turn;

  @override
  void paint(Canvas canvas, Size size) =>
      cloudyPaintTurning(canvas, Offset.zero & size, color: color, turn: turn);

  @override
  bool shouldRepaint(CloudyRingPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.turn != turn;
}
