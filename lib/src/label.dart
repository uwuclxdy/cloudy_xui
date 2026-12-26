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

/// Whether the label is a heading, or a word beside one.
enum CloudyLabelTone {
  /// The heading of a group of rows.
  standard,

  /// A quiet line over a heading that says what it belongs to.
  eyebrow,
}

/// The heading of a group that stands on the page, as it is written. It looks
/// as the name of a `CloudyGroup` does, whose rows and name lie in one tray.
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

  /// Whether it is the heading itself or the quiet line over one.
  final CloudyLabelTone tone;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return switch (tone) {
      CloudyLabelTone.standard => Semantics(
        header: true,
        child: Text(text, style: CloudyType.name.copyWith(color: p.text)),
      ),
      CloudyLabelTone.eyebrow => Text(
        text,
        style: CloudyType.note.copyWith(color: p.text4),
      ),
    };
  }
}
