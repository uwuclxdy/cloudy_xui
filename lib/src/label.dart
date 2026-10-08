// CloudyLabel: the eyebrow `.label` (tokens.css "---- Utilities ----"), the
// tracked caps that are the system's signature: 11px weight 500 at the one
// tracking value, uppercased by the widget as the web's `text-transform` does.
// The caps have three places only: section eyebrows, table headers and
// navigation-list group labels.
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/widgets.dart';

/// Which colour the eyebrow takes. The web colours `.label` by where it sits.
enum CloudyLabelTone {
  /// `.label`: text-3, the bare treatment (a palette or shortcut group head).
  standard,

  /// `.section-head > .label`, `.hero-copy > .label`: text-4, the eyebrow over
  /// a section or a hero. Never the accent: an accent eyebrow down a page
  /// turns the signature into wallpaper.
  eyebrow,
}

/// One widget for the eyebrow label. Write [text] as authored; the widget
/// uppercases it and a screen reader still hears the authored string.
///
/// ```dart
/// CloudyLabel('Components', tone: CloudyLabelTone.eyebrow)
/// ```
class CloudyLabel extends StatelessWidget {
  /// Constructs a [CloudyLabel].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyLabel(
    this.text, {
    super.key,
    this.tone = CloudyLabelTone.standard,
  });

  /// The label as authored; painted uppercase.
  final String text;

  /// Which colour the label takes.
  final CloudyLabelTone tone;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return CloudyCaps(
      text,
      color: switch (tone) {
        CloudyLabelTone.standard => p.text3,
        CloudyLabelTone.eyebrow => p.text4,
      },
    );
  }
}

/// The caps costume every tracked label paints with. Internal: the package
/// exports [CloudyLabel]; the annotation reuses this for its accent-2 label.
class CloudyCaps extends StatelessWidget {
  /// Constructs the caps text in [color]. [nowrap] keeps it on one line.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyCaps(
    this.text, {
    required this.color,
    super.key,
    this.nowrap = false,
  });

  /// The text as authored.
  final String text;

  /// The ink colour.
  final Color color;

  /// The web's `white-space: nowrap`.
  final bool nowrap;

  @override
  Widget build(BuildContext context) {
    const caps = CloudyType.label;
    // The tracking is an em value on the web, so it scales with the rendered
    // font size; Flutter's letterSpacing is logical px and ignores the text
    // scaler, so the em is applied to the scaled size here.
    final em = caps.letterSpacing! / caps.fontSize!;
    final scaled = MediaQuery.textScalerOf(context).scale(caps.fontSize!);
    return Text(
      text.toUpperCase(),
      semanticsLabel: text,
      maxLines: nowrap ? 1 : null,
      softWrap: !nowrap,
      style: caps.copyWith(color: color, letterSpacing: em * scaled),
    );
  }
}
