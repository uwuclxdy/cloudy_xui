// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySwatch: one colour to look at or to pick.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/glued_text.dart' show cloudyQuietInk;
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/pose.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/widgets.dart';

/// One colour, in a square a finger can press.
///
/// ```dart
/// CloudySwatch(
///   color: CloudyTokens.of(context).palette.accent,
///   onTap: pick,
///   semanticLabel: 'Pick blue',
///   selected: picked == 'blue',
///   label: 'Blue',
/// )
/// ```
class CloudySwatch extends StatelessWidget {
  /// Constructs a [CloudySwatch].
  const CloudySwatch({
    required this.color,
    super.key,
    this.onTap,
    this.semanticLabel,
    this.selected,
    this.label,
  }) : assert(
         onTap == null || semanticLabel != null,
         'CloudySwatch: a tappable swatch needs a semanticLabel',
       );

  /// The chip's colour.
  final Color color;

  /// Runs on a tap, on Enter and on Space. Null draws a colour that is only
  /// looked at.
  final VoidCallback? onTap;

  /// The accessible name; required when [onTap] is set. [label] never stands
  /// in for it.
  final String? semanticLabel;

  /// Whether it is the picked one of several, which wears a check; null where
  /// nothing is picked.
  final bool? selected;

  /// The optional name under the chip, sentence case.
  final String? label;

  static CloudyStand _check(double t) =>
      (opacity: t, scale: 0.6 + 0.4 * t, turn: 0);

  // How well [ink] is seen on the colour, as a contrast ratio.
  double _reads(Color ink) {
    final a = ink.computeLuminance() + 0.05;
    final b = color.computeLuminance() + 0.05;
    return a > b ? a / b : b / a;
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    // The rim keeps a colour that equals its ground in sight.
    final chip = Container(
      key: const ValueKey('cloudySwatchBody'),
      width: CloudyControls.hit,
      height: CloudyControls.hit,
      decoration: BoxDecoration(
        color: color,
        borderRadius: CloudyRadii.allNested,
        border: Border.all(color: cloudyQuietInk(p)),
      ),
      child: selected == null
          ? null
          : Center(
              child: CloudyPosed(
                to: selected! ? 1 : 0,
                at: _check,
                child: IconTheme(
                  data: IconThemeData(
                    color: _reads(p.bg) >= _reads(p.text) ? p.bg : p.text,
                    size: CloudyControls.glyph,
                  ),
                  child: const CloudyIcon(CloudyIcons.check),
                ),
              ),
            ),
    );
    final onTap = this.onTap;
    final swatch = onTap == null
        ? Semantics(
            container: true,
            label: semanticLabel,
            selected: selected,
            child: chip,
          )
        : CloudyPressable(
            onPressed: onTap,
            semanticLabel: semanticLabel,
            selected: selected,
            childCovers: true,
            child: chip,
          );
    final label = this.label;
    if (label == null) return swatch;
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: CloudySpace.point,
      children: [
        swatch,
        Text(label, style: CloudyType.note.copyWith(color: p.text3)),
      ],
    );
  }
}
