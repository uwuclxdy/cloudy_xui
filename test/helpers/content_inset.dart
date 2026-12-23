// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// The vertical insets between a box and its content: the first box down the
/// box's single-child render chain whose rect is not the box's own, whatever
/// put it there (a padding, a border's layout, a decoration's padding).
({double top, double bottom}) contentInsets(WidgetTester tester, Finder box) {
  final outer = tester.renderObject<RenderBox>(box);
  final rect = outer.localToGlobal(Offset.zero) & outer.size;
  RenderObject node = outer;
  while (node is RenderObjectWithChildMixin<RenderBox>) {
    final child = node.child;
    if (child == null) break;
    final inner = child.localToGlobal(Offset.zero) & child.size;
    if (inner != rect) {
      return (top: inner.top - rect.top, bottom: rect.bottom - inner.bottom);
    }
    node = child;
  }
  throw StateError('no content box under $box');
}
