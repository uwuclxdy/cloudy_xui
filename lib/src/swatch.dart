// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySwatch: one colour to look at or to pick.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/glued_text.dart' show cloudyQuietInk;
import 'package:cloudy_xui/src/letters.dart';
import 'package:cloudy_xui/src/pose.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/words.dart';
import 'package:flutter/widgets.dart';

/// One colour, in a disc a finger can press.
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

  /// Whether the colour wears the selection ring. Null for a sample.
  final bool? selected;

  /// The optional name beside the chip, sentence case.
  final String? label;

  static const double _rim = (CloudyControls.hit - CloudyControls.inRow) / 2;

  static CloudyStand _ring(double t) =>
      (opacity: t, scale: 0.85 + 0.15 * t, turn: 0);

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final chip = SizedBox.square(
      key: const ValueKey('cloudySwatchBody'),
      dimension: CloudyControls.hit,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: CloudyPosed(
              to: (selected ?? false) ? 1 : 0,
              at: _ring,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: p.text, width: 3),
                ),
              ),
            ),
          ),
          Container(
            width: CloudyControls.inRow,
            height: CloudyControls.inRow,
            foregroundDecoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: cloudyQuietInk(p)),
            ),
            child: CloudyClock(
              builder: (context, vsync) => CloudyTintedGround(
                vsync: vsync,
                colour: color,
                corners: CloudyRadii.pillAll,
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ],
      ),
    );
    final label = this.label;
    final face = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        chip,
        if (label != null && label.isNotEmpty)
          Flexible(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(
                start: CloudySpace.beside - _rim,
                end: CloudySpace.point,
              ),
              child: Semantics(
                container: true,
                child: CloudyLetters(
                  style: CloudyType.note,
                  child: Text(
                    label,
                    style: CloudyType.note.copyWith(color: p.text),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
    if (onTap == null) {
      return Semantics(
        container: true,
        label: semanticLabel,
        selected: selected,
        child: face,
      );
    }
    return CloudyPressable(
      onPressed: onTap,
      semanticLabel: null,
      selected: selected,
      corners: CloudyRadii.pillAll,
      pressedFill: cloudyQuietInk(p),
      child: Semantics(label: semanticLabel, child: face),
    );
  }
}
