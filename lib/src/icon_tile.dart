// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyIconTile: an icon on a quiet square of its own colour, at the head of a
// card or a row.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/moving.dart';
import 'package:cloudy_xui/src/pose.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/thin_ground.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/widgets.dart';

/// The tile's level: the colour of its ground and its icon.
enum CloudyIconTileVariant {
  /// The accent.
  accent,

  /// The second accent.
  accent2,

  /// All is well.
  success,

  /// Something to look at.
  warning,

  /// Something is broken.
  danger,
}

/// The tile's ground and its icon for [variant]: every colour lies as thin on
/// what is under it as that of a pill does. Internal.
({Color fill, Color glyph}) cloudyIconTileColors(
  CloudyPalette p,
  CloudyIconTileVariant variant,
) {
  final (colour, glyph) = switch (variant) {
    CloudyIconTileVariant.accent => (p.accent, CloudyMix.accentLabel(p)),
    CloudyIconTileVariant.accent2 => (p.accent2, p.accent2),
    CloudyIconTileVariant.success => (p.success, p.success),
    CloudyIconTileVariant.warning => (p.warning, p.warning),
    CloudyIconTileVariant.danger => (p.danger, p.danger),
  };
  return (fill: cloudyThinGround(colour, p), glyph: glyph);
}

/// An icon on a quiet square, [CloudyControls.button] wide and high.
///
/// ```dart
/// CloudyIconTile(
///   CloudyIcons.terminal,
///   variant: CloudyIconTileVariant.success,
/// )
/// ```
///
/// Decorative, like the icon it holds: the title beside it names it.
class CloudyIconTile extends StatefulWidget {
  /// Constructs a [CloudyIconTile].
  const CloudyIconTile(
    this.icon, {
    super.key,
    this.variant = CloudyIconTileVariant.accent,
  });

  /// The icon the tile holds.
  final CloudyIcons icon;

  /// The tile's level.
  final CloudyIconTileVariant variant;

  @override
  State<CloudyIconTile> createState() => _CloudyIconTileState();
}

class _CloudyIconTileState extends State<CloudyIconTile>
    with TickerProviderStateMixin {
  @override
  Widget build(BuildContext context) {
    final colors = cloudyIconTileColors(
      CloudyTokens.of(context).palette,
      widget.variant,
    );
    return CloudyTintedGround(
      key: const ValueKey('cloudyIconTileBody'),
      vsync: this,
      colour: colors.fill,
      corners: CloudyRadii.allNested,
      child: SizedBox.square(
        dimension: CloudyControls.button,
        child: Center(
          child: CloudyTinted(
            vsync: this,
            groundTurns: true,
            colour: colors.glyph,
            child: CloudySwap(
              inTurn: true,
              alignment: Alignment.center,
              state: widget.icon,
              grows: true,
              focus: false,
              child: IconTheme(
                data: IconThemeData(
                  color: colors.glyph,
                  size: CloudyControls.glyph,
                ),
                child: CloudyIcon(widget.icon),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
