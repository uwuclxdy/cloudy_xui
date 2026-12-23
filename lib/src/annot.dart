// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyAnnot: the annotation (components.css "---- Annotation ----"), the
// editorial accent's one job. It marks the single thing on a screen that
// needs saying (a threshold, a rollout, a cutover), once per screen; accent-2
// never colours a value, a control or a status. Two forms: the eyebrow label
// in accent-2 beside a 2px rule that fills the row (`.annot` + `.annot-rule`),
// and a 2px accent-2 bar in a row's own gutter (`.annot-mark`).
import 'package:cloudy_xui/src/label.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/widgets.dart';

/// Which annotation form this is.
enum CloudyAnnotVariant {
  /// `.annot` with `.annot-rule`: the label, then a rule to the row's end.
  rule,

  /// `.annot-mark`: a bar in the marked row's own gutter, so the row's text
  /// stays on the same column as every unmarked row.
  mark,
}

/// One widget for the annotation. The rule form takes [label]; the mark form
/// takes the marked row as [child].
///
/// ```dart
/// CloudyAnnot(label: 'rollout')
/// CloudyAnnot(
///   variant: CloudyAnnotVariant.mark,
///   child: Text('14:02:11 build 4812 rolled out to 12 of 12 nodes'),
/// )
/// ```
class CloudyAnnot extends StatelessWidget {
  /// Constructs a [CloudyAnnot].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyAnnot({
    super.key,
    this.variant = CloudyAnnotVariant.rule,
    this.label,
    this.child,
  }) : assert(
         variant == CloudyAnnotVariant.rule
             ? label != null && child == null
             : child != null && label == null,
         'CloudyAnnot: the rule form takes a label, the mark form a child',
       );

  /// Which form this is.
  final CloudyAnnotVariant variant;

  /// The rule form's label, as authored; painted in the tracked caps.
  final String? label;

  /// The mark form's marked row. It keeps its own colours.
  final Widget? child;

  /// The web's bar and rule: 2px.
  static const double stroke = 2;

  @override
  Widget build(BuildContext context) {
    final ink = CloudyTokens.of(context).palette.accent2;
    return switch (variant) {
      CloudyAnnotVariant.rule => Row(
        children: [
          CloudyCaps(label!, color: ink, nowrap: true),
          const SizedBox(width: CloudySpace.s3),
          Expanded(
            child: Container(
              key: const ValueKey('cloudyAnnotRule'),
              height: stroke,
              decoration: BoxDecoration(
                color: ink,
                borderRadius: CloudyRadii.pillAll,
              ),
            ),
          ),
        ],
      ),
      // The bar and its gap sit in the gutter, pulled back by exactly their
      // width (the web's negative inline-start margin), so the row lays out
      // where an unmarked one does.
      CloudyAnnotVariant.mark => Stack(
        clipBehavior: Clip.none,
        children: [
          child!,
          PositionedDirectional(
            start: -(stroke + CloudySpace.s3),
            top: 0,
            bottom: 0,
            width: stroke,
            child: ColoredBox(
              key: const ValueKey('cloudyAnnotMark'),
              color: ink,
            ),
          ),
        ],
      ),
    };
  }
}
