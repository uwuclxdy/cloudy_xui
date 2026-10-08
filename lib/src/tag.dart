// CloudyTag: the tag family (components.css "---- Tag / Pill ----" `.tag`,
// `.tag-dot`, `.tag-default` / `-accent` / `-success` / `-warning` /
// `-danger` / `-info`) plus the removable chip the filter bar wears
// (`.filter-chip` and its `.close` at chip scale, "---- Filter bar ----").
// The status pairs are the web's two `color-mix` formulas, carried by
// CloudyMix: the fill 14 percent of the status over the ground, the text 80/20
// toward `text` (70/30 in light). Info folds into the accent.
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/press.dart';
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
class CloudyTag extends StatefulWidget {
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

  @override
  State<CloudyTag> createState() => _CloudyTagState();
}

class _CloudyTagState extends State<CloudyTag> {
  FocusNode? _focusNode;

  bool get _removable => widget.onRemove != null;

  FocusNode get _node => _focusNode ??= FocusNode();

  @override
  void dispose() {
    _focusNode?.dispose();
    super.dispose();
  }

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
      widget.variant,
      brightness: Theme.of(context).brightness,
    );
    if (!_removable) return _pill(colors, coarse: false);
    final coarse = _coarse(context);
    if (!coarse) {
      return _pill(colors, coarse: false, remove: _press(p, colors, coarse));
    }
    // The coarse chip is the target: the row carries the floor, so the press
    // wraps the whole pill and the glyph box keeps its 22px.
    return _press(p, colors, coarse);
  }

  Widget _press(CloudyPalette p, CloudyTagColors colors, bool coarse) {
    return CloudyPress(
      onPressed: widget.onRemove,
      focusNode: _node,
      semanticLabel: widget.removeLabel!,
      // `.close` is not in the web's press block.
      squash: false,
      builder:
          (context, {required hovered, required pressed, required focused}) {
            final remove = _RemoveGlyph(
              p: p,
              rest: colors.text,
              hovered: hovered,
              focused: focused,
              coarse: coarse,
            );
            return coarse
                ? _pill(colors, coarse: true, remove: remove)
                : remove;
          },
    );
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
          if (widget.dot) ...[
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
            widget.label,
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

/// The chip's `.close`: a pill box holding the 8px x glyph in the chip's own
/// text colour; hover turns the glyph `danger` on a `well` fill (the one
/// remove hover, 6.62:1 dark / 4.89:1 light per components.css), both over
/// the tint duration.
class _RemoveGlyph extends StatelessWidget {
  /// Constructs the remove glyph box.
  // ignore: unnecessary_type_name_in_constructor
  const _RemoveGlyph({
    required this.p,
    required this.rest,
    required this.hovered,
    required this.focused,
    required this.coarse,
  });

  final CloudyPalette p;
  final Color rest;
  final bool hovered;
  final bool focused;
  final bool coarse;

  @override
  Widget build(BuildContext context) {
    final size = coarse ? 22.0 : 16.0;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: hovered ? 1 : 0),
      duration: CloudyMotion.tint,
      curve: CloudyMotion.standard,
      builder: (context, t, _) => cloudyFocusRing(
        focused: focused,
        accent: p.accent,
        radius: size / 2,
        child: Container(
          key: const ValueKey('cloudyTagClose'),
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: Color.lerp(p.well.withValues(alpha: 0), p.well, t),
            borderRadius: CloudyRadii.pillAll,
            boxShadow: focused
                ? [BoxShadow(color: p.bg, spreadRadius: 1)]
                : null,
          ),
          child: Center(
            child: IconTheme(
              data: IconThemeData(
                color: Color.lerp(rest, p.danger, t),
                size: 8,
              ),
              child: const CloudyIcon(CloudyIcons.x),
            ),
          ),
        ),
      ),
    );
  }
}
