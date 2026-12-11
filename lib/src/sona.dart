// CloudySona: the `.sona` slot (components.css "---- Sona ----"). A 32px
// image slot on the well with the rose brand ring and a striped placeholder
// when empty. The brand art is the app's; the stripes are the image
// placeholder's own painter.
import 'package:cloudy_xui/src/img_placeholder.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/widgets.dart';

/// One widget for the `.sona` slot: the brand mark's ring with an image, or the
/// striped placeholder when empty. Decorative by itself; the wordmark beside it
/// keeps the accessible name.
class CloudySona extends StatelessWidget {
  /// Constructs a [CloudySona].
  // ignore: unnecessary_type_name_in_constructor
  const CloudySona({super.key, this.size = 32, this.image});

  /// The slot's side length; the web base is 32px.
  final double size;

  /// The brand art; a broken one reveals the striped placeholder.
  final ImageProvider? image;

  static const double _ring = 2;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return Container(
      key: const ValueKey('cloudySonaBody'),
      width: size,
      height: size,
      // Over the ground, as the web's border paints over its background: the
      // well runs to the border box, the stripes start at the padding box.
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(CloudyRadii.r2),
        border: Border.all(color: p.brandRing, width: _ring),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(CloudyRadii.r2),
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
                    borderRadius: BorderRadius.circular(CloudyRadii.r2),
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
