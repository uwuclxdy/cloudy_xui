// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySkeleton: a still placeholder in the shape of what is on its way.
// Nothing shimmers. In a CloudyLoadingSwap its bars fade by themselves; alone
// they just stand.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A still bar where content will be.
///
/// Build the wait from the same parts as the content, with these in place of
/// its texts and marks: [CloudySkeleton.line] is exactly as tall as a line of
/// the text it stands for, at every text size, so nothing jumps when the
/// content comes.
///
/// ```dart
/// CloudyBlockRow(
///   minHeight: CloudyControls.rowNamed,
///   child: Row(
///     spacing: CloudySpace.inset,
///     children: [
///       const CloudySkeleton.mark(),
///       Column(
///         crossAxisAlignment: CrossAxisAlignment.start,
///         children: [
///           const CloudySkeleton.line(style: CloudyType.name, width: 160),
///           const CloudySkeleton.line(width: 96),
///         ],
///       ),
///     ],
///   ),
/// )
/// ```
class CloudySkeleton extends StatelessWidget {
  /// A block of [width] by [height]: a picture, a chart, a card.
  const CloudySkeleton({
    required double this.width,
    required double this.height,
    super.key,
  }) : _style = null,
       _child = null;

  /// One line of text in `style`. It is as wide as [width], or as its place
  /// when null.
  const CloudySkeleton.line({
    super.key,
    this.width,
    TextStyle this._style = CloudyType.note,
  }) : height = null,
       _child = null;

  /// The mark or the icon at the start of a row, [size] square.
  const CloudySkeleton.mark({super.key, double size = 20})
    : width = size,
      height = size,
      _style = null,
      _child = null;

  /// One line in the exact room of `child`, a text whose words are known or can
  /// be guessed (`100%`). The child is laid out and never shown.
  const CloudySkeleton.over({required Widget this._child, super.key})
    : width = null,
      height = null,
      _style = null;

  /// Its width; null takes the width it is given.
  final double? width;

  /// A block's height; null for a line, which has its text's.
  final double? height;

  final TextStyle? _style;
  final Widget? _child;

  // The height the engine gives one line of a style at a size: asked once, as
  // it can round what the style says.
  static final Map<(double, double?), double> _lineHeights = {};

  static double _lineHeight(TextStyle style, TextScaler scaler) {
    final size = scaler.scale(style.fontSize!);
    return _lineHeights[(size, style.height)] ??= () {
      final text = TextPainter(
        text: TextSpan(
          text: ' ',
          style: style.copyWith(fontSize: size),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final height = text.height;
      text.dispose();
      return height;
    }();
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final style = _style;
    return _Bar(
      size: Size(
        width ?? double.infinity,
        height ??
            (style == null
                ? 0
                : _lineHeight(style, MediaQuery.textScalerOf(context))),
      ),
      line: height == null,
      color: p.text4.withValues(alpha: 0.14),
      shown: CloudySkeletonFade.maybeOf(context),
      child: _child,
    );
  }
}

/// How far the placeholders under it are shown, 0 to 1. Internal: a
/// `CloudyLoadingSwap` fades them and leaves the blocks they lie on standing.
class CloudySkeletonFade extends InheritedWidget {
  /// Hands [shown] down.
  const CloudySkeletonFade({
    required this.shown,
    required super.child,
    super.key,
  });

  /// How far they are shown.
  final ValueListenable<double> shown;

  /// The nearest one; null where placeholders just stand.
  static ValueListenable<double>? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CloudySkeletonFade>()?.shown;

  @override
  bool updateShouldNotify(CloudySkeletonFade oldWidget) =>
      shown != oldWidget.shown;
}

class _Bar extends SingleChildRenderObjectWidget {
  const _Bar({
    required this.size,
    required this.line,
    required this.color,
    required this.shown,
    super.child,
  });

  final Size size;
  final bool line;
  final Color color;
  final ValueListenable<double>? shown;

  @override
  _RenderBar createRenderObject(BuildContext context) =>
      _RenderBar()..take(this);

  @override
  void updateRenderObject(BuildContext context, _RenderBar renderObject) =>
      renderObject.take(this);
}

class _RenderBar extends RenderProxyBox {
  Size _wanted = Size.zero;
  bool _line = false;
  Color _color = const Color(0x00000000);
  ValueListenable<double>? _shown;

  void take(_Bar bar) {
    if (_wanted != bar.size) {
      _wanted = bar.size;
      markNeedsLayout();
    }
    if (_shown != bar.shown) {
      if (attached) {
        _shown?.removeListener(markNeedsPaint);
        bar.shown?.addListener(markNeedsPaint);
      }
      _shown = bar.shown;
      markNeedsPaint();
    }
    if (_line == bar.line && _color == bar.color) return;
    _line = bar.line;
    _color = bar.color;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _shown?.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _shown?.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  Size computeSizeForNoChild(BoxConstraints constraints) =>
      constraints.constrain(_wanted);

  double get _natural => _wanted.width.isFinite ? _wanted.width : 0;

  @override
  double computeMinIntrinsicWidth(double height) =>
      child == null ? _natural : super.computeMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      child == null ? _natural : super.computeMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) =>
      child == null ? _wanted.height : super.computeMinIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      child == null ? _wanted.height : super.computeMaxIntrinsicHeight(width);

  // The child only lends its room.
  @override
  bool paintsChild(RenderBox child) => false;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      false;

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {}

  @override
  void paint(PaintingContext context, Offset offset) {
    final shown = (_shown?.value ?? 1).clamp(0.0, 1.0);
    if (shown == 0 || size.isEmpty) return;
    // A line's bar is as thick as its small letters are tall.
    final box = _line
        ? Rect.fromCenter(
            center: offset + size.center(Offset.zero),
            width: size.width,
            height: size.height * 0.5,
          )
        : offset & size;
    context.canvas.drawRRect(
      RRect.fromRectAndRadius(
        box,
        Radius.circular(math.min(CloudyRadii.nested, box.shortestSide / 2)),
      ),
      Paint()..color = _color.withValues(alpha: _color.a * shown),
    );
  }
}
