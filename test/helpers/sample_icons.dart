// Shared deterministic glyphs for golden samples. A bundled icon font does not
// render under alchemist's CI (Ahem) mode, so every golden family draws its
// own font-free marks; this is the one ring glyph they share.
import 'package:material_ui/material_ui.dart';

/// A deterministic, font-free glyph: a ring in the icon theme's own colour.
class SampleGlyph extends StatelessWidget {
  /// Constructs the sample glyph.
  // ignore: unnecessary_type_name_in_constructor
  const SampleGlyph({super.key});

  @override
  Widget build(BuildContext context) {
    final color = IconTheme.of(context).color ?? Colors.black;
    return SizedBox.expand(
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: color, width: 2),
        ),
      ),
    );
  }
}
