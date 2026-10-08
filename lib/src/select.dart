// CloudySelectTrigger: the select trigger (components.css "---- Select (custom
// dropdown) ----" `.select-trigger` and `.select-caret`). The closed costume is
// the input's (well fill, 1px line, the focus halo); the open costume lifts the
// fill to surface1, outlines three sides in the accent and flattens the bottom
// corners into the panel seam, and the caret rotates 180 degrees. The panel
// (`.select-menu`) is a later task; this exposes the closed/open costumes
// through `expanded` and the `onPressed` callback it wires to.
//
// The costume is driven by one fold value (0 open, 1 closed), like the web's
// `--fold`: `--seal` (corners, border colours, halo) completes in the first
// 28.6% of the open and returns in the last 28.6% of the close, and `--lift`
// (the fill) in the first/last half. Reduced motion follows the web's
// `.select` rule in "---- Reduced motion: replaces, never removes ----": the
// fold runs linear and the costume tracks it with no window, the caret's
// turn snaps and its colour still fades.
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/setting_row.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The fold's seal window (components.css `--fade`/`--seal`): 0 open, 1 closed.
double cloudyFoldSeal(double fold) => 1 - ((1 - fold) * 3.5).clamp(0.0, 1.0);

/// The fold's lift window (components.css `--lift`): 0 open, 1 closed.
double cloudyFoldLift(double fold) => ((1 - fold) * 2).clamp(0.0, 1.0);

/// The caret chevron: icons.svg `i-chevron-down` (viewBox 16, path
/// `M3 5.5L8 10.5L13 5.5`, stroke 1.5, round caps and joins), scaled into
/// [size].
Path cloudyCaretPath(Size size) {
  final s = size.width / 16;
  return Path()
    ..moveTo(3 * s, 5.5 * s)
    ..lineTo(8 * s, 10.5 * s)
    ..lineTo(13 * s, 5.5 * s);
}

/// The caret's stroke: the sprite's 1.5 of its 16 viewBox, scaled into [size].
double cloudyCaretStroke(Size size) => 1.5 * size.width / 16;

/// The closed costume's edge, value and caret (the fold's closed target).
({Color edge, Color value, Color caret}) cloudySelectTriggerClosed(
  CloudyPalette p, {
  required bool focused,
  required bool hovered,
  required bool invalid,
  required bool disabled,
}) {
  if (disabled) {
    return (edge: p.line, value: p.textDisabled, caret: p.textDisabled);
  }
  final Color edge;
  if (focused) {
    edge = invalid ? p.danger : p.accent;
  } else if (invalid) {
    edge = p.danger;
  } else if (hovered) {
    edge = p.surface3;
  } else {
    edge = p.line;
  }
  return (edge: edge, value: p.text, caret: hovered ? p.text3 : p.text4);
}

/// The resolved trigger costume for one static state, with the CSS cascade
/// precedence: disabled outranks everything, open is the focus state (three
/// accent sides over a line seam, flat bottom corners), focus rings the closed
/// trigger, invalid turns the edge danger, hover steps the edge to surface3.
typedef CloudySelectTriggerColors = ({
  Color fill,
  Color edge,
  Color seam,
  Color? halo,
  Color value,
  Color caret,
  BorderRadius radius,
});

/// Resolves a trigger's static costume. The caret is `text3` whenever the
/// trigger is hovered and enabled (the web's `.select-trigger:hover
/// .select-caret`), independent of focus, invalid or open.
CloudySelectTriggerColors cloudySelectTriggerColors(
  CloudyPalette p, {
  required bool expanded,
  required bool focused,
  required bool hovered,
  required bool invalid,
  required bool disabled,
}) {
  final closed = cloudySelectTriggerClosed(
    p,
    focused: focused,
    hovered: hovered,
    invalid: invalid,
    disabled: disabled,
  );
  if (disabled) {
    return (
      fill: p.well,
      edge: p.line,
      seam: p.line,
      halo: null,
      value: p.textDisabled,
      caret: p.textDisabled,
      radius: CloudyRadii.all,
    );
  }
  if (expanded) {
    return (
      fill: p.surface1,
      edge: invalid ? p.danger : p.accent,
      seam: p.line,
      halo: null,
      value: p.text,
      caret: closed.caret,
      radius: const BorderRadius.vertical(top: Radius.circular(CloudyRadii.r1)),
    );
  }
  return (
    fill: p.well,
    edge: closed.edge,
    seam: closed.edge,
    halo: focused
        ? (invalid ? p.danger.withValues(alpha: 0.30) : p.accentLine)
        : null,
    value: closed.value,
    caret: closed.caret,
    radius: CloudyRadii.all,
  );
}

/// One widget for the select trigger family.
class CloudySelectTrigger extends StatefulWidget {
  /// Constructs a [CloudySelectTrigger].
  // ignore: unnecessary_type_name_in_constructor
  const CloudySelectTrigger({
    required this.value,
    required this.onPressed,
    super.key,
    this.expanded = false,
    this.invalid = false,
    this.focusNode,
    this.autofocus = false,
    this.semanticLabel,
  });

  /// The selected value shown in the trigger.
  final String value;

  /// Invoked on a tap release, Enter, or Space. Null means disabled.
  final VoidCallback? onPressed;

  /// Whether the panel is open (the open costume and the caret's 180 turn).
  final bool expanded;

  /// Whether the field is invalid: the danger edge, open or shut.
  final bool invalid;

  /// The focus node. One is created and disposed when null.
  final FocusNode? focusNode;

  /// Whether the trigger requests focus on mount.
  final bool autofocus;

  /// The accessible name (the field label). Defaults to [value].
  final String? semanticLabel;

  @override
  State<CloudySelectTrigger> createState() => _CloudySelectTriggerState();
}

class _CloudySelectTriggerState extends State<CloudySelectTrigger>
    with SingleTickerProviderStateMixin {
  late FocusNode _focusNode;
  late final AnimationController _fold;

  // The web's close curve, written inline beside `.select`'s base
  // `transition: --fold var(--dur-out-near) cubic-bezier(0.55, 0, 1, 0.45)`.
  static const Cubic _foldCloseCurve = Cubic(0.55, 0, 1, 0.45);

  @override
  void initState() {
    super.initState();
    _focusNode = widget.focusNode ?? FocusNode();
    _fold = AnimationController(
      vsync: this,
      value: widget.expanded ? 0.0 : 1.0,
    );
  }

  @override
  void didUpdateWidget(covariant CloudySelectTrigger oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      if (oldWidget.focusNode == null) _focusNode.dispose();
      _focusNode = widget.focusNode ?? FocusNode();
    }
    if (oldWidget.expanded != widget.expanded) _driveFold();
  }

  void _driveFold() {
    final target = widget.expanded ? 0.0 : 1.0;
    // Reduced motion: the panel fades instead of folding, so the fold runs
    // linear over the fade's own clock (`--dur-near` open, `--dur-out`
    // close) and the costume tracks it with no window.
    if (MediaQuery.disableAnimationsOf(context)) {
      _fold.animateTo(
        target,
        duration: widget.expanded ? CloudyMotion.near : CloudyMotion.outTint,
      );
      return;
    }
    final duration = widget.expanded ? CloudyMotion.near : CloudyMotion.outNear;
    final curve = widget.expanded ? CloudyMotion.easeOut : _foldCloseCurve;
    _fold.animateTo(target, duration: duration, curve: curve);
  }

  @override
  void dispose() {
    if (widget.focusNode == null) _focusNode.dispose();
    _fold.dispose();
    super.dispose();
  }

  bool _coarsePointer(BuildContext context) {
    final platform = Theme.of(context).platform;
    return platform == TargetPlatform.iOS || platform == TargetPlatform.android;
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final coarse = _coarsePointer(context);
    final height = coarse ? CloudyControls.minTarget : CloudyControls.md;
    // No jelly press: the web's press block names `.btn` and `.tab-box`, not
    // the trigger. Hover, focus, keyboard and semantics all stay.
    final trigger = CloudyPress(
      onPressed: widget.onPressed,
      focusNode: _focusNode,
      squash: false,
      expanded: widget.expanded,
      autofocus: widget.autofocus,
      semanticLabel: widget.semanticLabel ?? widget.value,
      builder:
          (context, {required hovered, required pressed, required focused}) {
            final disabled = widget.onPressed == null;
            final closed = cloudySelectTriggerClosed(
              p,
              // The trigger's focus is the web's `:focus` (any focus), not the
              // `:focus-visible` outline the builder's `focused` tracks.
              focused: _focusNode.hasFocus,
              hovered: hovered,
              invalid: widget.invalid,
              disabled: disabled,
            );
            final openEdge = widget.invalid ? p.danger : p.accent;
            final ringColor = widget.invalid
                ? p.danger.withValues(alpha: 0.30)
                : p.accentLine;
            return AnimatedBuilder(
              animation: _fold,
              builder: (context, child) {
                final reduce = MediaQuery.disableAnimationsOf(context);
                final seal = reduce ? _fold.value : cloudyFoldSeal(_fold.value);
                final lift = reduce
                    ? 1 - _fold.value
                    : cloudyFoldLift(_fold.value);
                return _body(
                  fill: Color.lerp(p.well, p.surface1, lift)!,
                  edge: Color.lerp(openEdge, closed.edge, seal)!,
                  seam: Color.lerp(p.line, closed.edge, seal)!,
                  value: closed.value,
                  caret: closed.caret,
                  radius: BorderRadius.vertical(
                    top: const Radius.circular(CloudyRadii.r1),
                    bottom: Radius.circular(CloudyRadii.r1 * seal),
                  ),
                  halo: _focusNode.hasFocus
                      ? BoxShadow(color: ringColor, spreadRadius: 3 * seal)
                      : null,
                  height: height,
                );
              },
            );
          },
    );
    // In a setting row the select takes the web's 200px beside the text.
    final slot = CloudySettingControlScope.widthOf(context, 200);
    return slot == null ? trigger : SizedBox(width: slot, child: trigger);
  }

  Widget _body({
    required Color fill,
    required Color edge,
    required Color seam,
    required Color value,
    required Color caret,
    required BorderRadius radius,
    required BoxShadow? halo,
    required double height,
  }) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final caretDuration = reduce
        ? Duration.zero
        : (widget.expanded ? CloudyMotion.near : CloudyMotion.outNear);
    return Container(
      key: const ValueKey('cloudySelectTriggerBox'),
      height: height,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: radius,
        boxShadow: halo == null ? null : [halo],
      ),
      child: CustomPaint(
        key: const ValueKey('cloudySelectTriggerBorder'),
        foregroundPainter: CloudySelectBorderPainter(
          edge: edge,
          seam: seam,
          radius: radius,
        ),
        child: Padding(
          // The web `.input`'s 12px text inset and the trigger's 10px right
          // inset.
          padding: const EdgeInsets.only(left: CloudySpace.s3, right: 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  widget.value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CloudyType.base.copyWith(height: 1.4, color: value),
                ),
              ),
              const SizedBox(width: CloudySpace.s2),
              AnimatedRotation(
                turns: widget.expanded ? 0.5 : 0,
                duration: caretDuration,
                curve: CloudyMotion.standard,
                child: TweenAnimationBuilder<Color?>(
                  tween: ColorTween(end: caret),
                  duration: CloudyMotion.tint,
                  curve: CloudyMotion.standard,
                  builder: (context, color, child) => IconTheme(
                    data: IconThemeData(color: color, size: 14),
                    child: child!,
                  ),
                  child: const _SelectCaret(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The `.select-caret`: the web's `i-chevron-down` sprite in a 14px box.
class _SelectCaret extends StatelessWidget {
  /// Constructs the caret glyph.
  // ignore: unnecessary_type_name_in_constructor
  const _SelectCaret();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size.square(14),
      painter: _CaretPainter(IconTheme.of(context).color ?? Colors.black),
    );
  }
}

class _CaretPainter extends CustomPainter {
  /// Constructs the caret painter with its [color].
  // ignore: unnecessary_type_name_in_constructor
  const _CaretPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = cloudyCaretStroke(size)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(cloudyCaretPath(size), paint);
  }

  @override
  bool shouldRepaint(covariant _CaretPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Strokes the trigger's 1px outline on the box's own rounded rect, so the
/// corners carry the line: the edge colour all round, then the seam colour
/// along the bottom run between the corners (the web's `border-bottom-color`
/// while the fold opens).
class CloudySelectBorderPainter extends CustomPainter {
  /// Constructs the outline painter.
  // ignore: unnecessary_type_name_in_constructor
  const CloudySelectBorderPainter({
    required this.edge,
    required this.seam,
    required this.radius,
  });

  /// The top, left and right edge colour.
  final Color edge;

  /// The bottom run's colour.
  final Color seam;

  /// The box's corner radii, shared with the fill.
  final BorderRadius radius;

  /// The outline as per-side colours, for reading the costume.
  Border get sides => Border(
    top: BorderSide(color: edge),
    left: BorderSide(color: edge),
    right: BorderSide(color: edge),
    bottom: BorderSide(color: seam),
  );

  @override
  void paint(Canvas canvas, Size size) {
    // The stroke centres half a pixel inside the box, as a 1px CSS border
    // sits inside its border box.
    final rrect = radius.toRRect(Offset.zero & size).deflate(0.5);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = edge;
    canvas.drawRRect(rrect, paint);
    if (seam == edge) return;
    canvas.drawLine(
      Offset(rrect.left + rrect.blRadiusX, rrect.bottom),
      Offset(rrect.right - rrect.brRadiusX, rrect.bottom),
      paint..color = seam,
    );
  }

  @override
  bool shouldRepaint(covariant CloudySelectBorderPainter oldDelegate) =>
      oldDelegate.edge != edge ||
      oldDelegate.seam != seam ||
      oldDelegate.radius != radius;
}
