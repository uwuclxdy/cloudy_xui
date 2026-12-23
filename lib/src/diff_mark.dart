// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyDiffMark: the diff marks (components.css "---- Diff marks ----").
// A tinted background only: the add/remove colour at 22 percent, the text
// keeping its own reading contrast.
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/widgets.dart';

/// Which tint a diff mark carries.
enum CloudyDiffVariant {
  /// `.diff-add`: success at 22 percent.
  add,

  /// `.diff-remove`: danger at 22 percent.
  remove,
}

/// One widget for a diff mark: a line of code whose tint carries the semantics,
/// never the text colour.
class CloudyDiffMark extends StatelessWidget {
  /// Constructs a [CloudyDiffMark].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyDiffMark({required this.text, required this.variant, super.key});

  /// The marked line.
  final String text;

  /// The add or remove tint.
  final CloudyDiffVariant variant;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final tint = variant == CloudyDiffVariant.add ? p.success : p.danger;
    return Container(
      key: const ValueKey('cloudyDiffMarkBody'),
      padding: const EdgeInsets.symmetric(horizontal: 1),
      decoration: BoxDecoration(
        color: CloudyMix.tint(tint, 0.22, p.tintGround, p),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Text(text, style: CloudyType.code.copyWith(color: p.text)),
    );
  }
}
