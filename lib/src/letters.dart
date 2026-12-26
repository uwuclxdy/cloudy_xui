// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The middle of a word. A line of text has room over and under its letters, and
// they do not stand in the middle of it: the font asks for more room under them
// than over them, and the line under them is drawn on a whole pixel. In a pill
// that holds the line tight both show. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/foundations.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A word in [style], set so that its letters stand in the middle of the box
/// its line has: half way between the line they stand on and the top of a
/// capital. Words beside each other keep one line under them, whichever
/// letters they have. Internal.
class CloudyLetters extends SingleChildRenderObjectWidget {
  /// Sets [child], a text in [style].
  const CloudyLetters({
    required this.style,
    required super.child,
    super.key,
    this.scaler,
    this.under = false,
  });

  /// Whether [child] stands under a drawing or another line: its box then ends
  /// at the line its letters stand on, so the two are in the middle together.
  final bool under;

  /// The room over the capitals of a line in [style] that is set by this.
  static double airOver(BuildContext context, TextStyle style) =>
      MediaQuery.textScalerOf(context).scale(style.fontSize!) *
      ((style.height ?? 1) - _capitalOf(style)) /
      2;

  // How high a capital is, in the size of its letters.
  static double _capitalOf(TextStyle style) =>
      style.fontFamily == CloudyType.monoFamily ? 0.73 : 0.707;

  /// The letters.
  final TextStyle style;

  /// What the text is scaled by; null is what the reader has set.
  final TextScaler? scaler;

  double _size(BuildContext context) =>
      (scaler ?? MediaQuery.textScalerOf(context)).scale(style.fontSize!);

  @override
  RenderCloudyLetters createRenderObject(BuildContext context) {
    final letters = RenderCloudyLetters();
    updateRenderObject(context, letters);
    return letters;
  }

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyLetters renderObject,
  ) => renderObject.take(
    _size(context),
    style.height ?? 1,
    _capitalOf(style),
    under: under,
  );
}

/// The render object of [CloudyLetters]. Internal.
class RenderCloudyLetters extends RenderShiftedBox {
  /// Sets no letters until it has [take]n some.
  RenderCloudyLetters() : super(null);

  double _size = 0;
  double _height = 0;
  double _capital = 0;
  bool _under = false;

  /// Takes letters of [size], on lines of [height] times it, with capitals of
  /// [capital] times it; see [CloudyLetters.under].
  void take(double size, double height, double capital, {required bool under}) {
    if (size == _size &&
        height == _height &&
        capital == _capital &&
        under == _under) {
      return;
    }
    _size = size;
    _height = height;
    _capital = capital;
    _under = under;
    markNeedsLayout();
  }

  // Letters that are off by less than one of the three pixels a phone has for
  // each stand right already.
  static const double _right = 1 / 3;

  double _lineOf(Size child) {
    final lines = (child.height / (_size * _height)).round();
    return child.height / (lines < 1 ? 1 : lines);
  }

  double _drop(Size child, double? baseline) {
    if (_under || baseline == null || child.height == 0) return 0;
    // The engine draws a line's letters on a whole pixel of its paragraph.
    final drop =
        _lineOf(child) / 2 - (baseline.roundToDouble() - _size * _capital / 2);
    return drop.abs() < _right ? 0 : drop;
  }

  Size _room(BoxConstraints constraints, Size child, double? baseline) {
    if (!_under || baseline == null || child.height == 0) return child;
    final below = _lineOf(child) - baseline.roundToDouble();
    return constraints.constrain(Size(child.width, child.height - below));
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final child = this.child;
    if (child == null) return constraints.smallest;
    return _room(
      constraints,
      child.getDryLayout(constraints),
      child.getDryBaseline(constraints, TextBaseline.alphabetic),
    );
  }

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final child = this.child;
    final at = child?.getDryBaseline(constraints, baseline);
    if (child == null || at == null) return null;
    return at + _drop(child.getDryLayout(constraints), at);
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(constraints, parentUsesSize: true);
    final baseline = child.getDistanceToBaseline(
      TextBaseline.alphabetic,
      onlyReal: true,
    );
    size = _room(constraints, child.size, baseline);
    (child.parentData! as BoxParentData).offset = Offset(
      0,
      _drop(child.size, baseline),
    );
  }
}
