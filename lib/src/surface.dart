// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The floating-panel surface the overlay families share. Internal: the
// families export their own widgets built on it.
//
// A panel is one static glass pane on iOS 26+, with Apple's own rim;
// everywhere else, and under Reduce Transparency, one opaque tone with no
// line and no shadow: the scrim under it keeps it apart from the page.

import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:material_ui/material_ui.dart';

/// The panel pane: the panel material in [shape] on glass, surface-1 on
/// [tonalRadius] off it, the content clipped to whichever outline paints.
/// Never interactive: no panel plays Apple's press swell. [veil] lays
/// surface-1 over the glass tint, 0 to 1 (the sheet going opaque toward its
/// full stop).
class CloudyPanelPane extends StatelessWidget {
  /// Constructs a [CloudyPanelPane].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyPanelPane({
    required this.shape,
    required this.tonalRadius,
    required this.child,
    super.key,
    this.veil = 0,
    this.tone,
  });

  /// The native corner shape on glass.
  final CloudyGlassShape shape;

  /// The web radius off glass.
  final BorderRadius tonalRadius;

  /// How much surface-1 lies opaque over the glass tint, 0 to 1.
  final double veil;

  /// Its fill off glass; null is surface-1.
  final Color? tone;

  /// The panel's content.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return CloudyGlassPane(
      material: CloudyGlassMaterial.panel,
      shape: shape,
      tonal: tone ?? p.surface1,
      tonalRadius: tonalRadius,
      clip: true,
      veil: veil,
      child: child,
    );
  }
}

/// A panel on its own glass host: the modal's surface, and that of a part's
/// panel on glass.
/// [tonal] holds it on its tonal surface (a panel that must not join glass
/// where it stands).
class CloudyPanelSurface extends StatelessWidget {
  /// Constructs a [CloudyPanelSurface].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyPanelSurface({
    required this.shape,
    required this.tonalRadius,
    required this.child,
    super.key,
    this.tonal = false,
    this.tone,
  });

  /// The native corner shape on glass.
  final CloudyGlassShape shape;

  /// The web radius off glass.
  final BorderRadius tonalRadius;

  /// Holds the panel on its tonal surface.
  final bool tonal;

  /// Its fill off glass; null is surface-1.
  final Color? tone;

  /// The panel's content.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // The panel resets --tint-ground on its opaque surface, and as a new
    // surface it is off any card it opened over; on glass the pane mixes
    // every tint onto surface-1 instead.
    return CloudyOpaqueGround(
      kind: CloudyGroundKind.surface,
      child: CloudyGlassHost(
        tonal: tonal,
        child: CloudyPanelPane(
          shape: shape,
          tonalRadius: tonalRadius,
          tone: tone,
          child: child,
        ),
      ),
    );
  }
}
