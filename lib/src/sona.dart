// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySona: the `.sona` slot (components.css "---- Sona ----"). A 32px
// image slot on the well with the rose brand ring and a striped placeholder
// when empty. The brand art is the app's; the stripes are the image
// placeholder's own painter.
import 'package:cloudy_xui/src/img_placeholder.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/widgets.dart';

/// One widget for the `.sona` slot: the brand mark's ring with an image, or the
/// striped placeholder when empty. Decorative by itself; the wordmark beside it
/// keeps the accessible name.
class CloudySona extends StatelessWidget {
  /// Constructs a [CloudySona].
  // ignore: unnecessary_type_name_in_constructor
  const CloudySona({super.key, this.size = 32, this.image})
    : _radius = CloudyRadii.r1;

  @internal
  /// A brand mark whose corner follows its host's fold: the nav rail's runs
  /// from r1 open to a full circle on its folded 28px mark. Internal.
  // ignore: unnecessary_type_name_in_constructor
  const CloudySona.mark({
    required this.size,
    required this._radius,
    super.key,
    this.image,
  });

  /// The slot's side length; the web base is 32px.
  final double size;

  /// The brand art; a broken one reveals the striped placeholder.
  final ImageProvider? image;

  final double _radius;

  static const double _ring = 2;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final corner = BorderRadius.circular(_radius);
    return Container(
      key: const ValueKey('cloudySonaBody'),
      width: size,
      height: size,
      // Over the ground, as the web's border paints over its background: the
      // well runs to the border box, the stripes start at the padding box.
      foregroundDecoration: BoxDecoration(
        borderRadius: corner,
        border: Border.all(color: p.brandRing, width: _ring),
      ),
      child: ClipRRect(
        borderRadius: corner,
        child: ColoredBox(
          color: p.well,
          child: Padding(
            padding: const EdgeInsets.all(_ring),
            child: Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(painter: CloudyStripes.placeholder(p)),
                if (image != null)
                  // `.sona img { border-radius: inherit }`.
                  ClipRRect(
                    borderRadius: corner,
                    child: Image(
                      image: image!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
