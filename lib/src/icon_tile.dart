// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyIconTile: the icon tile (components.css "---- Icon tile ----",
// references/icons.md "`.icon-tile`"). The 32px soft-level square that heads
// a card: one level colour drives the fill, the 1px hairline and the 16px
// glyph. The fill and the hairline mix OPAQUE into surface1, so the tile holds
// one tone wherever it sits (a translucent fill would take a glass panel's
// backdrop a second time).
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The tile's level: which colour drives the fill, the hairline and the glyph.
enum CloudyIconTileVariant {
  /// `.icon-tile`: the accent.
  accent,

  /// `.icon-tile-accent-2`.
  accent2,

  /// `.icon-tile-success`.
  success,

  /// `.icon-tile-warning`.
  warning,

  /// `.icon-tile-danger`.
  danger,
}

/// The tile's (fill, hairline, glyph) for [variant]: `--tile` mixed 16 and 38
/// percent into surface1 dark, 12 and 34 light (`--tile-fill`, `--tile-line`),
/// and the level colour itself for the glyph.
({Color fill, Color line, Color glyph}) cloudyIconTileColors(
  CloudyPalette p,
  CloudyIconTileVariant variant, {
  required Brightness brightness,
}) {
  final tile = switch (variant) {
    CloudyIconTileVariant.accent => p.accent,
    CloudyIconTileVariant.accent2 => p.accent2,
    CloudyIconTileVariant.success => p.success,
    CloudyIconTileVariant.warning => p.warning,
    CloudyIconTileVariant.danger => p.danger,
  };
  final dark = brightness == Brightness.dark;
  return (
    fill: CloudyMix.tint(tile, dark ? 0.16 : 0.12, p.surface1, p),
    line: CloudyMix.tint(tile, dark ? 0.38 : 0.34, p.surface1, p),
    glyph: tile,
  );
}

/// One widget for the icon tile.
///
/// ```dart
/// CloudyIconTile(
///   CloudyIcons.terminal,
///   variant: CloudyIconTileVariant.success,
/// )
/// ```
///
/// Decorative, like the glyph it holds: the card's own title names it. One
/// tile of each level per row.
class CloudyIconTile extends StatelessWidget {
  /// Constructs a [CloudyIconTile].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyIconTile(
    this.icon, {
    super.key,
    this.variant = CloudyIconTileVariant.accent,
  });

  /// The sprite glyph the tile holds, at 16px.
  final CloudyIcons icon;

  /// The tile's level.
  final CloudyIconTileVariant variant;

  // The web's box: 32 is the size the web kit gives it, and no token holds it;
  // the tile sizes its own glyph to the `.icon` rung.
  static const double _box = 32;

  @override
  Widget build(BuildContext context) {
    final colors = cloudyIconTileColors(
      CloudyTokens.of(context).palette,
      variant,
      brightness: Theme.of(context).brightness,
    );
    return Container(
      key: const ValueKey('cloudyIconTileBody'),
      width: _box,
      height: _box,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.fill,
        border: Border.all(color: colors.line),
        borderRadius: CloudyRadii.all,
      ),
      child: IconTheme(
        data: IconThemeData(color: colors.glyph),
        child: CloudyIcon(icon, size: CloudyIconSize.base),
      ),
    );
  }
}
