// CloudyClose: the one remove control (components.css "The one remove
// control"): a bare square carrying the `i-x` glyph, the banner's and the
// toast's dismiss and the filter chip's × alike. Internal: each host passes
// its own rest and hover colours, since the hover fill depends on the ground
// the control sits on.
import 'dart:math' as math;

import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// A host's (glyph, fill) for the close at rest and hovered.
typedef CloudyCloseColors = ({Color glyph, Color fill}) Function(
  CloudyPalette p, {
  required bool hovered,
});

/// The `.close` control: a bare square, r1, the `i-x` glyph at 14px; the
/// colours ride the tint duration. The web's press block does not name it, so
/// it does not squash. The focus ring paints outside the box without taking
/// layout, like the web's outline. A chip-scale host (`.filter-chip .close`)
/// passes its own [side], [radius] and [glyphSize].
class CloudyClose extends StatefulWidget {
  /// Constructs a [CloudyClose].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyClose({
    required this.label,
    required this.onPressed,
    required this.colors,
    super.key,
    this.side,
    this.radius = CloudyRadii.r1,
    this.glyphSize,
    this.keyline = false,
    this.frame,
    this.boxKey,
  });

  /// The accessible name.
  final String label;

  /// Called on a tap, Enter or Space.
  final VoidCallback onPressed;

  /// The host's rest and hover colours.
  final CloudyCloseColors colors;

  /// The box edge. Null takes `.close`'s own: `--ctl-sm` (30px) on a fine
  /// pointer, `--ctl-lg` (44px) on a coarse one.
  final double? side;

  /// The box's corner radius; the focus ring follows it, held to half the
  /// side as the web's used radius is.
  final double radius;

  /// The glyph's box edge. Null takes `.close svg`'s 14px.
  final double? glyphSize;

  /// Whether focus paints the 1px bg keyline under the ring.
  final bool keyline;

  /// Wraps the drawn close in the host's own content inside the press
  /// target: the coarse filter chip, whose whole pill removes while the ×
  /// keeps its own box. Null makes the box itself the target.
  final Widget Function(Widget close)? frame;

  /// A key for the painted box, so a host's tests can find it.
  final Key? boxKey;

  @override
  State<CloudyClose> createState() => _CloudyCloseState();
}

class _CloudyCloseState extends State<CloudyClose> {
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final platform = Theme.of(context).platform;
    final coarse =
        platform == TargetPlatform.iOS || platform == TargetPlatform.android;
    final side =
        widget.side ?? (coarse ? CloudyControls.minTarget : CloudyControls.sm);
    final corners = BorderRadius.circular(widget.radius);
    return CloudyPress(
      onPressed: widget.onPressed,
      focusNode: _focusNode,
      semanticLabel: widget.label,
      squash: false,
      builder:
          (context, {required hovered, required pressed, required focused}) {
            final colors = widget.colors(p, hovered: hovered);
            final close = cloudyFocusRing(
              focused: focused,
              accent: p.accent,
              radius: math.min(widget.radius, side / 2),
              // The box is the platform's; only the colours ride the
              // tint clock.
              child: SizedBox.square(
                dimension: side,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: corners,
                    boxShadow: widget.keyline && focused
                        ? [BoxShadow(color: p.bg, spreadRadius: 1)]
                        : null,
                  ),
                  child: AnimatedContainer(
                    key: widget.boxKey,
                    duration: CloudyMotion.tint,
                    curve: CloudyMotion.standard,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: colors.fill,
                      borderRadius: corners,
                    ),
                    child: TweenAnimationBuilder<Color?>(
                      tween: ColorTween(end: colors.glyph),
                      duration: CloudyMotion.tint,
                      curve: CloudyMotion.standard,
                      builder: (context, color, _) => IconTheme(
                        data: IconThemeData(
                          color: color,
                          size: widget.glyphSize ?? CloudyIconSize.sm.px,
                        ),
                        child: const CloudyIcon(CloudyIcons.x),
                      ),
                    ),
                  ),
                ),
              ),
            );
            return widget.frame?.call(close) ?? close;
          },
    );
  }
}
