// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySwatch: the colour swatch (components.css "---- Color swatch ----").
// A 48px r1 chip of one colour with a 2px transparent border; a fine pointer's
// hover lifts it 2px (on Android on the fast spring; never under reduced
// motion) and takes the text-3 edge, the swatch's own 3:1 floor against a
// same-tone ground.
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/spring.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// One widget for the colour swatch.
///
/// ```dart
/// CloudySwatch(
///   color: CloudyTokens.of(context).palette.accent,
///   onTap: pick,
///   semanticLabel: 'pick --accent',
///   label: '--accent',
/// )
/// ```
class CloudySwatch extends StatefulWidget {
  /// Constructs a [CloudySwatch].
  // ignore: unnecessary_type_name_in_constructor
  const CloudySwatch({
    required this.color,
    super.key,
    this.onTap,
    this.semanticLabel,
    this.label,
  }) : assert(
         onTap == null || semanticLabel != null,
         'CloudySwatch: a tappable swatch needs a semanticLabel',
       );

  /// The chip's colour.
  final Color color;

  /// Invoked on tap. Null removes the button role and the click cursor; the
  /// hover still applies.
  final VoidCallback? onTap;

  /// The accessible name; required when [onTap] is set (the web's swatch
  /// `<button>` needs its `aria-label`). [label] never stands in for it.
  final String? semanticLabel;

  /// The optional mono name under the chip.
  final String? label;

  @override
  State<CloudySwatch> createState() => _CloudySwatchState();
}

class _CloudySwatchState extends State<CloudySwatch> {
  bool _hovered = false;

  void _setHovered(bool value) {
    if (_hovered != value) setState(() => _hovered = value);
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final reduce = cloudyReduceMotion(context);
    final lift = cloudyMove(
      Theme.of(context).platform,
      CloudyMotion.tint,
      CloudyMotion.standard,
    );
    final chip = TweenAnimationBuilderPreserved<double>(
      tween: Tween(end: _hovered && !reduce ? -2 : 0),
      duration: reduce ? Duration.zero : lift.duration,
      curve: reduce ? Curves.linear : lift.move,
      builder: (context, dy, child) =>
          Transform.translate(offset: Offset(0, dy), child: child),
      child: AnimatedContainerPreserved(
        key: const ValueKey('cloudySwatchBody'),
        width: 48,
        height: 48,
        // Reduced motion keeps the `border-color` transition; only the lift
        // drops.
        duration: CloudyMotion.tint,
        curve: CloudyMotion.standard,
        decoration: BoxDecoration(
          color: widget.color,
          borderRadius: BorderRadius.circular(CloudyRadii.r1),
          border: Border.all(
            color: _hovered ? p.text3 : const Color(0x00000000),
            width: 2,
          ),
        ),
      ),
    );
    final hoverChip = Semantics(
      container: true,
      button: widget.onTap != null,
      label: widget.semanticLabel,
      onTap: widget.onTap,
      child: MouseRegion(
        cursor: widget.onTap == null
            ? MouseCursor.defer
            : SystemMouseCursors.click,
        onEnter: (_) => _setHovered(true),
        onExit: (_) => _setHovered(false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: widget.onTap,
          child: chip,
        ),
      ),
    );
    return widget.label == null
        ? hoverChip
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              hoverChip,
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  widget.label!,
                  style: CloudyType.data.copyWith(
                    fontSize: 10,
                    height: 1.4,
                    color: p.text3,
                    fontFeatures: const [],
                  ),
                ),
              ),
            ],
          );
  }
}
