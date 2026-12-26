// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyDiffMark: words that came or went, in a line of text. They look as a
// code word does, on a ground in the colour of what happened to them, and what
// went is struck through as well.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/code_selection.dart' show cloudyCopiesDrawn;
import 'package:cloudy_xui/src/diff.dart' show CloudyDiffWords;
import 'package:cloudy_xui/src/exact_signs.dart' show cloudyDrawnCode;
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/thin_ground.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/widgets.dart';

/// Whether the marked code came or went.
enum CloudyDiffVariant {
  /// It came: green.
  add,

  /// It went: red.
  remove,
}

/// A stretch of code that came or went, among other words. For whole lines of
/// a file take a `CloudyDiffView`.
class CloudyDiffMark extends StatelessWidget {
  /// Constructs a [CloudyDiffMark].
  const CloudyDiffMark({
    required this.text,
    required this.variant,
    super.key,
    this.words = const CloudyDiffWords(),
  });

  /// The marked code.
  final String text;

  /// Whether it came or went.
  final CloudyDiffVariant variant;

  /// What a screen reader says before [text], [CloudyDiffWords.added] or
  /// [CloudyDiffWords.removed]: it does not see the colour.
  final CloudyDiffWords words;

  // A code word's ground, as high as it and as far past the word.
  static const double _height = 20 / 13;
  static const double _room = 4;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final went = variant == CloudyDiffVariant.remove;
    final drawn = cloudyDrawnCode(text);
    return Container(
      key: const ValueKey('cloudyDiffMarkBody'),
      padding: const EdgeInsets.symmetric(horizontal: _room),
      decoration: BoxDecoration(
        color: cloudyThinGround(went ? p.danger : p.success, p),
        borderRadius: const BorderRadius.all(Radius.circular(CloudyRadii.word)),
      ),
      child: cloudyCopiesDrawn(
        drawn,
        Text(
          drawn,
          semanticsLabel: '${went ? words.removed : words.added} $drawn',
          style: CloudyType.codeWord.copyWith(
            height: _height,
            color: went ? p.dangerText : p.success,
            decoration: went ? TextDecoration.lineThrough : null,
            decorationColor: p.dangerText,
          ),
        ),
      ),
    );
  }
}
