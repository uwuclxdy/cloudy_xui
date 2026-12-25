// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyAnnot: the one thing on a screen that needs saying (a threshold, a
// rollout, a cutover), in the second accent, which has no other use: never a
// value, a control or a status. A label with a rule to the end of its row, or
// a bar in the gutter of the row it marks.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Which annotation form this is.
enum CloudyAnnotVariant {
  /// The label, then a rule to the row's end.
  rule,

  /// A bar in the marked row's own gutter, so the row's text stays on the same
  /// column as every unmarked row.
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

  /// The rule form's label.
  final String? label;

  /// The mark form's marked row. It keeps its own colours.
  final Widget? child;

  /// How thick the bar and the rule are.
  static const double stroke = 2;

  @override
  Widget build(BuildContext context) {
    final ink = CloudyTokens.of(context).palette.accent2;
    return switch (variant) {
      CloudyAnnotVariant.rule => _Ruled(
        color: ink,
        textDirection: Directionality.of(context),
        child: Text(
          label!,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: CloudyType.group.copyWith(color: ink),
        ),
      ),
      // The bar and its gap sit in the gutter, pulled back by exactly their
      // width, so the row lays out where an unmarked one does.
      CloudyAnnotVariant.mark => Stack(
        clipBehavior: Clip.none,
        children: [
          child!,
          PositionedDirectional(
            start: -(stroke + CloudySpace.point),
            top: 0,
            bottom: 0,
            width: stroke,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: ink,
                borderRadius: CloudyRadii.pillAll,
              ),
            ),
          ),
        ],
      ),
    };
  }
}

/// A label with a rule from its end to the end of the row, whatever the label
/// leaves; a label too long for the row ends in dots before the rule is gone.
class _Ruled extends SingleChildRenderObjectWidget {
  const _Ruled({
    required this.color,
    required this.textDirection,
    required super.child,
  });

  final Color color;
  final TextDirection textDirection;

  @override
  _RenderRuled createRenderObject(BuildContext context) =>
      _RenderRuled(color, textDirection);

  @override
  void updateRenderObject(BuildContext context, _RenderRuled renderObject) =>
      renderObject.take(color, textDirection);
}

class _RenderRuled extends RenderShiftedBox {
  _RenderRuled(this._color, this._direction) : super(null);

  Color _color;
  TextDirection _direction;

  static const double _gap = CloudySpace.inset;

  // The least of the rule that still reads as one.
  static const double _least = CloudySpace.text;

  void take(Color color, TextDirection direction) {
    if (direction != _direction) markNeedsLayout();
    _color = color;
    _direction = direction;
    markNeedsPaint();
  }

  BoxConstraints _room(BoxConstraints constraints) => BoxConstraints(
    maxWidth: math.max(0, constraints.maxWidth - _gap - _least),
  );

  Size _around(BoxConstraints constraints, Size label) => constraints.constrain(
    Size(
      constraints.maxWidth.isFinite
          ? constraints.maxWidth
          : label.width + _gap + _least,
      label.height,
    ),
  );

  @override
  double computeMinIntrinsicWidth(double height) =>
      super.computeMinIntrinsicWidth(height) + _gap + _least;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      super.computeMaxIntrinsicWidth(height) + _gap + _least;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _around(constraints, child!.getDryLayout(_room(constraints)));

  @override
  void performLayout() {
    final child = this.child!..layout(_room(constraints), parentUsesSize: true);
    size = _around(constraints, child.size);
    (child.parentData! as BoxParentData).offset = Offset(
      _direction == TextDirection.ltr ? 0 : size.width - child.size.width,
      0,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    final from = child!.size.width + _gap;
    final rule = Rect.fromLTWH(
      _direction == TextDirection.ltr ? from : 0,
      (size.height - CloudyAnnot.stroke) / 2,
      size.width - from,
      CloudyAnnot.stroke,
    );
    context.canvas.drawRRect(
      RRect.fromRectAndRadius(
        rule.shift(offset),
        const Radius.circular(CloudyAnnot.stroke / 2),
      ),
      Paint()..color = _color,
    );
  }
}
