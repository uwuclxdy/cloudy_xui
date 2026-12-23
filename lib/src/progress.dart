// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyProgress: the determinate progress bar (components.css
// "---- Progress ----"). A 3px surface2 track with an accent pill fill whose
// width animates over --dur-far (on Android on the default spring). On iOS
// 26+ the bar is Apple's UIProgressView (native_control.dart): Apple's 4pt
// track, the accent fill and UIKit's own fill animation.
import 'dart:math' as math;

import 'package:cloudy_xui/src/native_control.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/spring.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// One widget for the determinate progress bar. Use it for a value that climbs
/// to 100 and is then done, never as a busy indicator.
class CloudyProgress extends StatelessWidget {
  /// Constructs a [CloudyProgress] with a [value] in 0..1.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyProgress({required this.value, super.key, this.semanticLabel});

  /// The fraction complete, 0..1.
  final double value;

  /// The announced label; the value is announced as a percentage.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final clamped = value.clamp(0.0, 1.0);
    return CloudyNativeSwitchover(
      // Apple's bar's own Flutter node reads its label, and the percent
      // UIKit reads as its value.
      builder: (context, {required native}) => native
          ? CloudyNativeControl<Never>(
              kind: CloudyNativeProgress(value: clamped, label: semanticLabel),
              onChanged: null,
            )
          : _drawn(context, clamped),
    );
  }

  Widget _drawn(BuildContext context, double clamped) {
    final p = CloudyTokens.of(context).palette;
    // No reduced-motion block names `.progress-bar`: the width keeps its
    // transition, on the web's cubic.
    final travel = cloudyMove(
      Theme.of(context).platform,
      CloudyMotion.far,
      CloudyMotion.standard,
      reduce: cloudyReduceMotion(context),
    );
    return Semantics(
      label: semanticLabel,
      value: '${(clamped * 100).round()}%',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(CloudyRadii.pill),
        child: SizedBox(
          key: const ValueKey('cloudyProgressTrack'),
          height: 3,
          width: double.infinity,
          child: ColoredBox(
            color: p.surface2,
            child: LayoutBuilder(
              builder: (context, constraints) =>
                  TweenAnimationBuilderPreserved<double>(
                    tween: Tween<double>(end: clamped),
                    duration: travel.duration,
                    curve: travel.move,
                    builder: (context, v, _) => Align(
                      alignment: Alignment.centerLeft,
                      child: SizedBox(
                        key: const ValueKey('cloudyProgressFill'),
                        // A spring dips under an empty bar; a width cannot.
                        width: math.max(0, constraints.maxWidth * v),
                        height: 3,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: p.accent,
                            borderRadius: BorderRadius.circular(
                              CloudyRadii.pill,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
            ),
          ),
        ),
      ),
    );
  }
}
