// CloudyTag: the tag family (components.css "---- Tag / Pill ----" `.tag`,
// `.tag-dot`, `.tag-default` / `-accent` / `-success` / `-warning` /
// `-danger` / `-info`) plus the removable chip the filter bar wears
// (`.filter-chip` and its `.close` at chip scale, "---- Filter bar ----").
// The status pairs are the web's two `color-mix` formulas, carried by
// CloudyMix: the fill 14 percent of the status over the ground, the text 80/20
// toward `text` (70/30 in light). Info folds into the accent.
import 'package:cloudy_xui/src/close.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The web tag variants. `.tag-data` (the mono chip) is not ported.
enum CloudyTagVariant {
  /// `.tag-default`: `surface2` fill, `text3` text, a `line` edge.
  standard,

  /// `.tag-accent`: the accent's quiet fill, a category or a flag.
  accent,

  /// `.tag-success`.
  success,

  /// `.tag-warning`.
  warning,

  /// `.tag-danger`.
  danger,

  /// `.tag-info`: the accent hue in the status formulas.
  info,
}

/// The resolved tag costume: the fill as painted (translucent for the status
/// variants, composited over whatever the tag sits on), the text and dot
/// colour, and the 1px edge.
typedef CloudyTagColors = ({Color fill, Color text, Color border});

/// Resolves a tag's colours. [brightness] picks the accent tag's light label,
/// the web's 70/30 remix (`accentText` alone reads under 4.5:1 on its fill
/// there).
CloudyTagColors cloudyTagColors(
  CloudyPalette p,
  CloudyTagVariant variant, {
  required Brightness brightness,
}) {
  CloudyTagColors status(Color c) => (
    fill: CloudyMix.tagFill(c),
    text: CloudyMix.tagText(c, p),
    border: Colors.transparent,
  );
  return switch (variant) {
    CloudyTagVariant.standard => (
      fill: p.surface2,
      text: p.text3,
      border: p.line,
    ),
    CloudyTagVariant.accent => (
      fill: p.accentQuiet,
      text: brightness == Brightness.dark
          ? p.accentText
          : CloudyMix.tagText(p.accent, p),
      border: Colors.transparent,
    ),
    CloudyTagVariant.success => status(p.success),
    CloudyTagVariant.warning => status(p.warning),
    CloudyTagVariant.danger => status(p.danger),
    CloudyTagVariant.info => status(p.accent),
  };
}

/// One widget for the tag family. A status pill:
///
/// ```dart
/// CloudyTag('live', variant: CloudyTagVariant.success, dot: true)
/// ```
///
/// With [onRemove] it is the filter chip: a remove control at chip scale whose
/// accessible name is [removeLabel] (`Remove live filter`). On a coarse pointer
/// the chip row carries the 44px floor and the whole chip is the remove target;
/// the remove glyph keeps its own 22px box.
class CloudyTag extends StatelessWidget {
  /// Constructs a [CloudyTag].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyTag(
    this.label, {
    super.key,
    this.variant = CloudyTagVariant.standard,
    this.dot = false,
    this.onRemove,
    this.removeLabel,
  }) : assert(
         onRemove == null || removeLabel != null,
         'CloudyTag: a removable tag names its remove control',
       );

  /// The tag text: a noun fragment, sentence case.
  final String label;

  /// Which web tag this is.
  final CloudyTagVariant variant;

  /// Whether the 6px dot leads the text, in the text's colour. Pair a status
  /// colour with a dot or a word, never colour alone.
  final bool dot;

  /// Removes the tag; non-null turns on the chip form.
  final VoidCallback? onRemove;

  /// The remove control's accessible name; required with [onRemove].
  final String? removeLabel;

  // The web's coarse-pointer block, read off the theme's platform as the
  // button does.
  bool _coarse(BuildContext context) {
    final platform = Theme.of(context).platform;
    return platform == TargetPlatform.iOS || platform == TargetPlatform.android;
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final colors = cloudyTagColors(
      p,
      variant,
      brightness: Theme.of(context).brightness,
    );
    final onRemove = this.onRemove;
    if (onRemove == null) return _pill(colors, coarse: false);
    final coarse = _coarse(context);
    final remove = CloudyClose(
      label: removeLabel!,
      onPressed: onRemove,
      // `.filter-chip .close`: the glyph in the chip's own text colour at
      // rest; hover turns it `danger` on a `well` fill (the one remove hover,
      // 6.62:1 dark / 4.89:1 light per components.css).
      colors: (p, {required hovered}) => hovered
          ? (glyph: p.danger, fill: p.well)
          : (glyph: colors.text, fill: p.well.withValues(alpha: 0)),
      side: coarse ? 22 : 16,
      radius: CloudyRadii.pill,
      glyphSize: 8,
      keyline: true,
      // The coarse chip is the target: the row carries the floor, so the
      // press wraps the whole pill and the glyph box keeps its 22px.
      frame: coarse
          ? (close) => _pill(colors, coarse: true, remove: close)
          : null,
      boxKey: const ValueKey('cloudyTagClose'),
    );
    return coarse ? remove : _pill(colors, coarse: false, remove: remove);
  }

  Widget _pill(CloudyTagColors colors, {required bool coarse, Widget? remove}) {
    final chip = remove != null;
    return Container(
      key: const ValueKey('cloudyTagBody'),
      constraints: coarse
          ? const BoxConstraints(minHeight: CloudyControls.minTarget)
          : null,
      padding: EdgeInsets.fromLTRB(coarse ? 10 : 8, 3, chip ? 4 : 8, 3),
      decoration: BoxDecoration(
        color: colors.fill,
        border: Border.all(color: colors.border),
        borderRadius: CloudyRadii.pillAll,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot) ...[
            Container(
              key: const ValueKey('cloudyTagDot'),
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: colors.text,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            maxLines: 1,
            softWrap: false,
            style: CloudyType.xs.copyWith(height: 1, color: colors.text),
          ),
          if (remove != null) ...[const SizedBox(width: 5), remove],
        ],
      ),
    );
  }
}
