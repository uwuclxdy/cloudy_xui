// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The web's `text-wrap: balance` for a text child: the info table's text
// values and the prose headings (tokens.css `h1, h2, h3, h4`) both wrap
// through it.
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A text wrapped balanced, the web's `text-wrap: balance`: laid out at the
/// narrowest width that keeps the line count its full width gives, never
/// narrower than its widest word, so a balanced text breaks only where a plain
/// wrap could and runs to as many lines. Its box is the balanced width, so a
/// caller that fills a wider slot places it. Internal.
class CloudyBalancedText extends SingleChildRenderObjectWidget {
  /// Constructs the balanced box.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyBalancedText({required Widget super.child, super.key});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderBalanced();
}

class _RenderBalanced extends RenderProxyBox {
  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final child = this.child;
    if (child == null) return constraints.smallest;
    return constraints.constrain(child.getDryLayout(_balanced(constraints)));
  }

  @override
  double? computeDryBaseline(
    covariant BoxConstraints constraints,
    TextBaseline baseline,
  ) => child?.getDryBaseline(_balanced(constraints), baseline);

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(_balanced(constraints), parentUsesSize: true);
    size = constraints.constrain(child.size);
  }

  // The child's box protocol alone (its widest word, its dry height at a
  // width), so it holds whatever the child builds under it.
  BoxConstraints _balanced(BoxConstraints constraints) {
    final child = this.child!;
    final max = constraints.maxWidth;
    if (!max.isFinite || child.getMaxIntrinsicWidth(double.infinity) <= max) {
      return constraints.loosen();
    }
    double height(double width) => child
        .getDryLayout(
          BoxConstraints(maxWidth: width, maxHeight: constraints.maxHeight),
        )
        .height;
    final full = height(max);
    bool keeps(double width) => (height(width) - full).abs() < 0.5;
    var low = child.getMinIntrinsicWidth(double.infinity).clamp(0.0, max);
    var high = max;
    if (keeps(low)) {
      high = low;
    } else {
      // `keeps` fails at low and holds at high: halve until a quarter pixel.
      while (high - low > 0.25) {
        final mid = (low + high) / 2;
        if (keeps(mid)) {
          high = mid;
        } else {
          low = mid;
        }
      }
    }
    return BoxConstraints(maxWidth: high, maxHeight: constraints.maxHeight);
  }
}
