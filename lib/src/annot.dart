// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyAnnot: the one thing on a screen that needs saying (a threshold, a
// rollout, a cutover), in the second accent, which has no other use: never a
// value, a control or a status. A flag that stands on what it names, or a light
// ground under the one line that counts.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/letters.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/thin_ground.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/widgets.dart';

/// Which annotation form this is.
enum CloudyAnnotVariant {
  /// The label, as a flag that stands on what comes under it.
  rule,

  /// A light ground under the marked words, which stay on the same column as
  /// those of every unmarked row.
  mark,
}

/// The annotation, once per screen. The rule form takes [label]; the mark form
/// takes the marked row as [child].
///
/// ```dart
/// CloudyAnnot(label: 'Rollout')
/// CloudyAnnot(
///   variant: CloudyAnnotVariant.mark,
///   child: Text('14:02:11 build 4812 rolled out to 12 of 12 nodes'),
/// )
/// ```
class CloudyAnnot extends StatelessWidget {
  /// Constructs a [CloudyAnnot].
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

  /// The rule form's label. One too long for its row ends in dots.
  final String? label;

  /// The mark form's marked row. It keeps its own colours.
  final Widget? child;

  // How far the ground reaches past the marked words.
  static const double _beside = CloudySpace.between;
  static const double _over = 2;

  // The ground's corner, in px.
  static const Radius _groundCorner = Radius.circular(12);

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final ground = cloudyThinGround(p.accent2, p);
    return switch (variant) {
      CloudyAnnotVariant.rule => Align(
        alignment: AlignmentDirectional.centerStart,
        heightFactor: 1,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: ground,
            borderRadius: const BorderRadiusDirectional.only(
              topStart: _groundCorner,
              topEnd: _groundCorner,
              bottomEnd: _groundCorner,
              bottomStart: Radius.circular(3),
            ).resolve(Directionality.of(context)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: CloudySpace.beside,
              vertical: 3,
            ),
            child: CloudyLetters(
              style: CloudyType.group,
              child: Text(
                label!,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: CloudyType.group.copyWith(color: p.accent2),
              ),
            ),
          ),
        ),
      ),
      CloudyAnnotVariant.mark => Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: -_beside,
            right: -_beside,
            top: -_over,
            bottom: -_over,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: ground,
                borderRadius: const BorderRadius.all(
                  Radius.circular(CloudyRadii.word + _over),
                ),
              ),
            ),
          ),
          child!,
        ],
      ),
    };
  }
}
