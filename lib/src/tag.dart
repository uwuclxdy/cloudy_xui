// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyTag: the pill. An account, a state in a word, a count: one line on a
// quiet ground, on any surface. One that does something is a button and looks
// like one: as high as the other controls in a row, its words in full ink.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/control_paint.dart' show CloudyToneFade;
import 'package:cloudy_xui/src/glued_text.dart' show cloudyQuietInk;
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/letters.dart';
import 'package:cloudy_xui/src/moving.dart';
import 'package:cloudy_xui/src/pose.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/thin_ground.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:cloudy_xui/src/words.dart';
import 'package:flutter/widgets.dart';

/// What a pill's colour says.
enum CloudyTagVariant {
  /// Nothing: a name, a count.
  standard,

  /// The app says it: a category, a flag, a filter that is on.
  accent,

  /// All is well.
  success,

  /// Something to look at.
  warning,

  /// Something is broken.
  danger,

  /// The app says it; drawn as [accent].
  info,

  /// The picked one of several, in the hand's own ink.
  chosen,
}

/// A pill's colours: its ground, its words and its stone.
typedef CloudyTagColors = ({Color fill, Color text});

/// Resolves a pill's colours. Internal.
CloudyTagColors cloudyTagColors(CloudyPalette p, CloudyTagVariant variant) =>
    switch (variant) {
      CloudyTagVariant.standard => (fill: cloudyQuietInk(p), text: p.text2),
      CloudyTagVariant.accent || CloudyTagVariant.info => (
        fill: cloudyThinGround(p.accent, p),
        text: CloudyMix.accentLabel(p),
      ),
      CloudyTagVariant.success => (
        fill: cloudyThinGround(p.success, p),
        text: p.success,
      ),
      CloudyTagVariant.warning => (
        fill: cloudyThinGround(p.warning, p),
        text: p.warning,
      ),
      CloudyTagVariant.danger => (
        fill: cloudyThinGround(p.danger, p),
        text: p.dangerText,
      ),
      CloudyTagVariant.chosen => (fill: p.ink, text: p.onInk),
    };

/// A pill: one line, [CloudyControls.pill] high while it is only read.
///
/// ```dart
/// CloudyTag('live', variant: CloudyTagVariant.success, dot: true)
/// ```
///
/// Where its room is less than its words need (`Flexible` in a row) they end
/// in dots; a screen reader hears them whole.
///
/// With [onTap] it is a button, and stands a third higher so that a person sees
/// it; a finger reaches the full target round it. With
/// [onRemove] it is a filter that can be taken away: the whole pill removes
/// it, and its accessible name is [removeLabel] (`Remove live filter`). Lay
/// several of those in a `CloudyTagWrap`.
///
/// Other words and another [variant] are gone over into: a figure changes in
/// its place, and what stands beside the pill glides along.
class CloudyTag extends StatefulWidget {
  /// Constructs a [CloudyTag].
  const CloudyTag(
    this.label, {
    super.key,
    this.variant = CloudyTagVariant.standard,
    this.dot = false,
    this.onTap,
    this.semanticLabel,
    this.onRemove,
    this.removeLabel,
  }) : assert(
         onRemove == null || removeLabel != null,
         'CloudyTag: a removable tag names its remove control',
       ),
       assert(
         onRemove == null || onTap == null,
         'CloudyTag: a pill does one thing: it opens or it goes',
       );

  /// The pill's words: a noun or a state, sentence case.
  final String label;

  /// What its colour says.
  final CloudyTagVariant variant;

  /// Whether a stone in the words' colour leads them. Pair a colour that says
  /// something with a word, never colour alone.
  final bool dot;

  /// Runs on a tap, on Enter and on Space; null draws a pill that is only
  /// read.
  final VoidCallback? onTap;

  /// What a screen reader calls the button of [onTap]; null says [label].
  final String? semanticLabel;

  /// Removes the pill; non-null draws the cross at its end.
  final VoidCallback? onRemove;

  /// The remove control's accessible name; required with [onRemove].
  final String? removeLabel;

  @override
  State<CloudyTag> createState() => _CloudyTagState();
}

class _CloudyTagState extends State<CloudyTag> with TickerProviderStateMixin {
  // The stone that leads its words, and the cross that ends them: smaller than
  // those that stand alone, as the word is what a person reads.
  static const double _stone = 8;
  static const double _glyph = 14;
  static const double _air = _glyph * 0.2;
  static const double _cross = 0.75;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final onPressed = widget.onRemove ?? widget.onTap;
    final (:fill, :text) = cloudyTagColors(p, widget.variant);
    // What can be pressed has its words in full ink, not in the quieter one of
    // words that are only read.
    final ink = onPressed != null && widget.variant == CloudyTagVariant.standard
        ? p.text
        : text;
    final style = CloudyType.word.copyWith(
      color: ink,
      overflow: TextOverflow.ellipsis,
    );
    final scale =
        MediaQuery.textScalerOf(context).scale(style.fontSize!) /
        style.fontSize!;
    final words = Row(
      mainAxisSize: MainAxisSize.min,
      // Where it is made wider than its words, as round a single figure.
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.dot) ...[
          Container(
            key: const ValueKey('cloudyTagDot'),
            width: _stone * scale,
            height: _stone * scale,
            decoration: BoxDecoration(
              color: ink,
              borderRadius: BorderRadius.circular(_stone * 0.3 * scale),
            ),
          ),
          const SizedBox(width: CloudySpace.point),
        ],
        Flexible(
          child: CloudyLetters(
            style: style,
            child: CloudyWords(
              widget.label,
              vsync: this,
              style: style,
              glidesWidth: true,
              tints: false,
              maxLines: 1,
              softWrap: false,
            ),
          ),
        ),
        if (widget.onRemove != null) ...[
          const SizedBox(width: CloudySpace.point),
          // Quieter than the word: that is read, the cross is only found.
          IconTheme(
            key: const ValueKey('cloudyTagClose'),
            data: IconThemeData(
              color: ink,
              opacity: _cross,
              size: _glyph * scale,
            ),
            child: const CloudyIcon(CloudyIcons.x),
          ),
        ],
      ],
    );
    final inked = CloudyTinted(
      vsync: this,
      colour: ink,
      groundTurns: true,
      child: words,
    );
    if (onPressed == null) {
      return CloudyTintedGround(
        key: const ValueKey('cloudyTagBody'),
        vsync: this,
        colour: fill,
        corners: CloudyRadii.pillAll,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          child: inked,
        ),
      );
    }
    return CloudyPressable(
      key: const ValueKey('cloudyTagBody'),
      onPressed: onPressed,
      semanticLabel: widget.removeLabel ?? widget.semanticLabel ?? widget.label,
      fill: fill,
      pressedFill: cloudyOneUp(fill, ink, p),
      corners: CloudyRadii.pillAll,
      child: CloudyToneFade(
        state: widget.variant,
        tone: (fill: fill, ink: ink),
        corners: CloudyRadii.pillAll,
        inks: false,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: CloudyControls.pillPressed,
          ),
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              CloudySpace.inset,
              CloudySpace.nested,
              // The cross has air of its own round it, which grows with it.
              widget.onRemove == null
                  ? CloudySpace.inset
                  : math.max(0, CloudySpace.beside - _air * (scale - 1)),
              CloudySpace.nested,
            ),
            child: inked,
          ),
        ),
      ),
    );
  }
}
