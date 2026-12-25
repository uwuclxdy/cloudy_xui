// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// Tells the soft edge that runs through new words what they lie on.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Marks [child] as words on a ground of their own, where words that arrive
/// are covered by [ground] until the edge has reached them: taken out of the
/// picture they would leave a hole in it. Internal.
class CloudyWordsGround extends SingleChildRenderObjectWidget {
  /// Marks [child] as lying on [ground].
  const CloudyWordsGround({
    required this.ground,
    required Widget super.child,
    super.key,
  });

  /// The one colour all of [child]'s words lie on. Null for a block that
  /// lets its own words come and go: no edge runs through it.
  final Color? ground;

  @override
  RenderCloudyWordsGround createRenderObject(BuildContext context) =>
      RenderCloudyWordsGround(ground);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyWordsGround renderObject,
  ) => renderObject.ground = ground;
}

/// The mark of a [CloudyWordsGround] in the render tree. Internal.
class RenderCloudyWordsGround extends RenderProxyBox {
  /// Constructs the mark.
  RenderCloudyWordsGround(this.ground);

  /// See [CloudyWordsGround.ground].
  Color? ground;
}
