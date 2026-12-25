// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyDiffMark: a stretch of code that came or went. Its ground says which;
// its text keeps the colour text is read in.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/code_selection.dart' show cloudyCopiesDrawn;
import 'package:cloudy_xui/src/exact_signs.dart' show cloudyDrawnCode;
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/widgets.dart';

/// Whether the marked code came or went.
enum CloudyDiffVariant {
  /// It came: green.
  add,

  /// It went: red.
  remove,
}

/// A stretch of code that came or went.
class CloudyDiffMark extends StatelessWidget {
  /// Constructs a [CloudyDiffMark].
  const CloudyDiffMark({required this.text, required this.variant, super.key});

  /// The marked code.
  final String text;

  /// Whether it came or went.
  final CloudyDiffVariant variant;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final tint = variant == CloudyDiffVariant.add ? p.success : p.danger;
    final drawn = cloudyDrawnCode(text);
    return Container(
      key: const ValueKey('cloudyDiffMarkBody'),
      padding: const EdgeInsets.symmetric(horizontal: 1),
      decoration: BoxDecoration(
        color: CloudyMix.tint(tint, 0.22, p.tintGround, p),
        borderRadius: const BorderRadius.all(Radius.circular(2)),
      ),
      child: cloudyCopiesDrawn(
        drawn,
        Text(drawn, style: CloudyType.codeLines.copyWith(color: p.text)),
      ),
    );
  }
}
