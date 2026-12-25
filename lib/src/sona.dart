// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySona: the slot of the brand's own picture, in the brand's ring, with
// the placeholder's stripes while it is empty. The picture is the app's.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/img_placeholder.dart';
import 'package:cloudy_xui/src/pose.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:flutter/widgets.dart';

/// The brand mark's ring with a picture, or the striped placeholder when empty.
/// Decorative by itself; the name beside it keeps the accessible name.
class CloudySona extends StatelessWidget {
  /// Constructs a [CloudySona].
  const CloudySona({super.key, this.size = 32, this.image});

  /// The slot's side length.
  final double size;

  /// The brand art; a broken one reveals the striped placeholder.
  final ImageProvider? image;

  static const double _ring = 2;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final corner = BorderRadius.circular(size * 0.3);
    return Container(
      key: const ValueKey('cloudySonaBody'),
      width: size,
      height: size,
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
                  ClipRRect(borderRadius: corner, child: cloudyPhoto(image!)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
