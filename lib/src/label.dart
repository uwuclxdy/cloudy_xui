// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyLabel: the small heading over a group.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/widgets.dart';

/// How far the label steps back.
enum CloudyLabelTone {
  /// Over a group of rows.
  standard,

  /// Quieter: over a heading or a section that speaks for itself.
  eyebrow,
}

/// The small heading over a group, in [CloudyType.group], as it is written.
///
/// ```dart
/// CloudyLabel('Notifications')
/// ```
class CloudyLabel extends StatelessWidget {
  /// Constructs a [CloudyLabel].
  const CloudyLabel(
    this.text, {
    super.key,
    this.tone = CloudyLabelTone.standard,
  });

  /// The label, sentence case.
  final String text;

  /// How far it steps back.
  final CloudyLabelTone tone;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return Text(
      text,
      style: CloudyType.group.copyWith(
        color: switch (tone) {
          CloudyLabelTone.standard => p.text3,
          CloudyLabelTone.eyebrow => p.text4,
        },
      ),
    );
  }
}
