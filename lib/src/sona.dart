// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySona: the place of the brand's own picture, in the brand's ring. While
// it is empty it is the place of any picture: a quiet tile with its sign. The
// picture is the app's.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/img_placeholder.dart' show CloudyPictureSign;
import 'package:cloudy_xui/src/laid_ground.dart';
import 'package:cloudy_xui/src/pose.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:flutter/widgets.dart';

/// The brand mark: its picture in the brand's ring, or a quiet tile with the
/// sign of a picture when empty. Decorative by itself; the name beside it keeps
/// the accessible name.
class CloudySona extends StatelessWidget {
  /// Constructs a [CloudySona].
  const CloudySona({super.key, this.size = 32, this.image});

  /// The slot's side length.
  final double size;

  /// The brand art; a broken one reveals the empty tile.
  final ImageProvider? image;

  static const double _signed = 28;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final corner = BorderRadius.circular(size * 0.3);
    return Container(
      key: const ValueKey('cloudySonaBody'),
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: cloudyLaidColour(context),
        borderRadius: corner,
      ),
      foregroundDecoration: image == null
          ? null
          : BoxDecoration(
              borderRadius: corner,
              // Thinner on a small one, where 2px would be a frame.
              border: Border.all(
                color: p.brandRing,
                width: (size / 24).clamp(1, 2),
              ),
            ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // On a smaller tile nobody could tell what the sign is.
          if (size >= _signed)
            Center(
              child: SizedBox.square(
                dimension: size * 0.5,
                child: const CloudyPictureSign(),
              ),
            ),
          if (image != null) cloudyPhoto(image!),
        ],
      ),
    );
  }
}
