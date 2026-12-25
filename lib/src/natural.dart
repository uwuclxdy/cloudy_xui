// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// Tells how high something is, whatever part of it is in sight.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Tells [onHeight] how high [child] is, in the layout that made it so: what
/// it leads to waits for the frame's end. Internal.
class CloudyNatural extends SingleChildRenderObjectWidget {
  /// Listens to the height of [child].
  const CloudyNatural({
    required this.onHeight,
    required Widget super.child,
    super.key,
  });

  /// Runs with each new height; null listens to none.
  final ValueChanged<double>? onHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderNatural()..onHeight = onHeight;

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) => (renderObject as _RenderNatural).onHeight = onHeight;
}

class _RenderNatural extends RenderProxyBox {
  ValueChanged<double>? onHeight;
  double? _told;

  @override
  void performLayout() {
    super.performLayout();
    if (_told == size.height) return;
    _told = size.height;
    onHeight?.call(size.height);
  }
}
