// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySkeleton: the skeleton family (components.css "---- Skeleton ----").
// A solid surface2 block, r1 corners, no shimmer by spec.
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/widgets.dart';

/// One widget for the skeleton. Solid colour only; match the shape of the
/// content being loaded.
class CloudySkeleton extends StatelessWidget {
  /// Constructs a [CloudySkeleton].
  // ignore: unnecessary_type_name_in_constructor
  const CloudySkeleton({required this.width, required this.height, super.key});

  /// The block width.
  final double width;

  /// The block height.
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return Container(
      key: const ValueKey('cloudySkeletonBody'),
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: p.surface2,
        borderRadius: BorderRadius.circular(CloudyRadii.r1),
      ),
    );
  }
}
