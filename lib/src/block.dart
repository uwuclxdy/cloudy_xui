// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The block: a group on one tone, its rows parted by a cut to the ground.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/keeper.dart' show CloudyRests;
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Things that belong together, on one tone with round corners, parted by a
/// 2px cut to what lies under the block. It wears no line and no shadow: the
/// tone holds it together, and the space round it keeps it apart.
///
/// Each child is a `CloudyBlockRow`, or a widget that builds one: the row
/// paints its share of the block, so a child that is none shows with no ground.
/// Inside another block it is a nested one, its corners smaller and its tone a
/// step off the outer block's; wrap it in [CloudySpace.nested].
///
/// ```dart
/// CloudyBlock(
///   children: [
///     for (final s in running) SessionRow(s), // builds a CloudyBlockRow
///   ],
/// )
/// ```
///
/// A list of things that need no attention stands on the page with no block:
/// the same rows, straight in the list.
class CloudyBlock extends StatelessWidget {
  /// A block of [children], top to bottom.
  const CloudyBlock({required this.children, super.key, this.tone});

  /// What the block says; null is the tone it lies on, plain on the page.
  final CloudyTone? tone;

  /// Its rows.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final ground = CloudyGround.maybeOf(context);
    return CloudyOpaqueGround(
      kind: CloudyGroundKind.card,
      child: CloudyRows(
        children: [
          for (final (i, child) in children.indexed)
            CloudySlot(
              // The child's own key, so a row keeps its state when the rows
              // change places.
              key: child.key == null ? null : ValueKey<Key>(child.key!),
              tone: tone ?? ground?.tone ?? CloudyTone.plain,
              nested: ground != null,
              first: i == 0,
              last: i == children.length - 1,
              child: child,
            ),
        ],
      ),
    );
  }
}

/// Rows under each other, parted by a cut that is never taller than the rows it
/// parts: one that folds away takes its cut with it.
/// Internal: a block and a group stack their rows by it.
class CloudyRows extends MultiChildRenderObjectWidget {
  /// Stacks [children].
  const CloudyRows({required super.children, super.key});

  @override
  RenderBox createRenderObject(BuildContext context) => _RenderRows();
}

class _RowsData extends ContainerBoxParentData<RenderBox>;

class _RenderRows extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _RowsData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _RowsData>
    implements CloudyRests {
  @override
  double restsAt(double Function(RenderBox child) of) => _stack(of);

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _RowsData) child.parentData = _RowsData();
  }

  double _stack(
    double Function(RenderBox row) heightOf, [
    void Function(RenderBox row, double top)? put,
  ]) {
    var bottom = 0.0;
    for (var row = firstChild; row != null; row = childAfter(row)) {
      final height = heightOf(row);
      final top = bottom + math.min(CloudySpace.cut, math.min(bottom, height));
      put?.call(row, top);
      bottom = top + height;
    }
    return bottom;
  }

  static BoxConstraints _row(BoxConstraints constraints) =>
      constraints.hasBoundedWidth
      ? BoxConstraints.tightFor(width: constraints.maxWidth)
      : const BoxConstraints();

  @override
  void performLayout() {
    final inner = _row(constraints);
    var width = 0.0;
    final height = _stack((row) {
      row.layout(inner, parentUsesSize: true);
      width = math.max(width, row.size.width);
      return row.size.height;
    }, (row, top) => (row.parentData! as _RowsData).offset = Offset(0, top));
    size = constraints.constrain(Size(width, height));
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final inner = _row(constraints);
    var width = 0.0;
    final height = _stack((row) {
      final size = row.getDryLayout(inner);
      width = math.max(width, size.width);
      return size.height;
    });
    return constraints.constrain(Size(width, height));
  }

  double _widest(double Function(RenderBox row) of) =>
      getChildrenAsList().map(of).fold(0, math.max);

  @override
  double computeMinIntrinsicWidth(double height) =>
      _widest((row) => row.getMinIntrinsicWidth(double.infinity));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _widest((row) => row.getMaxIntrinsicWidth(double.infinity));

  @override
  double computeMinIntrinsicHeight(double width) =>
      _stack((row) => row.getMinIntrinsicHeight(width));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _stack((row) => row.getMaxIntrinsicHeight(width));

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToFirstActualBaseline(baseline);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}

/// One place in a block: the tone, and which corners are the block's own.
/// Internal: `CloudyBlockRow` reads it.
class CloudySlot extends InheritedTheme {
  /// Puts [child] in a place of a block.
  const CloudySlot({
    required CloudyTone this.tone,
    required this.nested,
    required this.first,
    required this.last,
    required super.child,
    super.key,
    this.inTray = false,
  });

  /// No tone of its own. A run on the page still has a first and last row.
  const CloudySlot.none({
    required super.child,
    super.key,
    this.first = true,
    this.last = true,
  }) : tone = null,
       nested = false,
       inTray = false;

  /// The block's tone; null for no place.
  final CloudyTone? tone;

  /// Whether the block lies inside another.
  final bool nested;

  /// Whether no row stands above it.
  final bool first;

  /// Whether no row stands under it.
  final bool last;

  /// Whether the block lies in a tray sunk into the page: it has the corners
  /// of a nested block and the tones of one on the page.
  final bool inTray;

  /// The place at [context]; null outside a block, and inside a row.
  static CloudySlot? maybeOf(BuildContext context) {
    final slot = context.dependOnInheritedWidgetOfExactType<CloudySlot>();
    return slot?.tone == null ? null : slot;
  }

  @override
  Widget wrap(BuildContext context, Widget child) => switch (tone) {
    null => CloudySlot.none(first: first, last: last, child: child),
    final tone => CloudySlot(
      tone: tone,
      nested: nested,
      first: first,
      last: last,
      inTray: inTray,
      child: child,
    ),
  };

  @override
  bool updateShouldNotify(CloudySlot oldWidget) =>
      tone != oldWidget.tone ||
      nested != oldWidget.nested ||
      first != oldWidget.first ||
      last != oldWidget.last ||
      inTray != oldWidget.inTray;
}
