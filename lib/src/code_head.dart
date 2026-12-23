// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyCodeHead: the label strip above block code (components.css
// `.code-head`). Mono 11px 500 in text-4 on the well, a line-soft border on
// every side but the bottom, the top corners at r1. The block below it draws
// its own full border and squares its top corners, so the two read as one
// box.
import 'dart:math' as math;

import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// The label strip a code block or a log view carries on top: a file name,
/// and the language or exit status pinned to the strip's right. The strip is
/// one line: a file name wider than its room ends in `…` and a screen reader
/// hears it whole. The file name gives way first; only once it is gone does
/// the language itself end in `…`, so the strip never overflows, and both
/// are read whole.
///
/// ```dart
/// const CloudyCodeHead(fileName: 'deploy.sh', language: 'bash')
/// ```
class CloudyCodeHead extends StatelessWidget {
  /// Constructs a [CloudyCodeHead].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyCodeHead({super.key, this.fileName, this.language});

  /// The file name on the strip's left.
  final String? fileName;

  /// The language (or exit status), the strip's trailing slot.
  final String? language;

  static Widget _line(String text, TextStyle style) => Text(
    text,
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.ellipsis,
    style: style,
  );

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final style = CloudyType.kbd.copyWith(
      fontWeight: CloudyType.w500,
      height: 1,
      color: p.text4,
    );
    return Container(
      key: const ValueKey('cloudyCodeHead'),
      padding: const EdgeInsets.symmetric(
        horizontal: CloudySpace.s4,
        vertical: CloudySpace.s2,
      ),
      decoration: BoxDecoration(
        color: p.well,
        border: Border(
          top: BorderSide(color: p.lineSoft),
          left: BorderSide(color: p.lineSoft),
          right: BorderSide(color: p.lineSoft),
        ),
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(CloudyRadii.r1),
        ),
      ),
      // The web's `.code-head > :last-child { margin-left: auto }` pins the
      // last slot (the language, or a lone file name) to the logical end; the
      // name takes what the language leaves, down to nothing, and only a
      // language that cannot fit the strip alone gives way itself.
      child: CloudyReadingOrder(
        child: _HeadRow(
          hasName: fileName != null,
          hasLanguage: language != null,
          children: [
            if (fileName != null) _line(fileName!, style),
            if (language != null) _line(language!, style),
          ],
        ),
      ),
    );
  }
}

/// The strip's one line: the file name at the start and the language pinned
/// to the logical end. The name gives way first, down to nothing; the
/// language keeps its whole width until it alone no longer fits in the
/// strip, and then it gives way too, on its own one line.
class _HeadRow extends MultiChildRenderObjectWidget {
  /// Constructs the row.
  // ignore: unnecessary_type_name_in_constructor
  const _HeadRow({
    required this.hasName,
    required this.hasLanguage,
    required super.children,
  });

  /// Whether the first child is the file name.
  final bool hasName;

  /// Whether the last child is the language.
  final bool hasLanguage;

  @override
  _RenderHeadRow createRenderObject(BuildContext context) => _RenderHeadRow(
    hasName: hasName,
    hasLanguage: hasLanguage,
    textDirection: Directionality.of(context),
  );

  @override
  void updateRenderObject(BuildContext context, _RenderHeadRow renderObject) {
    renderObject
      ..hasName = hasName
      ..hasLanguage = hasLanguage
      ..textDirection = Directionality.of(context);
  }
}

class _HeadRowParentData extends ContainerBoxParentData<RenderBox>;

class _RenderHeadRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _HeadRowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _HeadRowParentData> {
  /// Constructs the row.
  // ignore: unnecessary_type_name_in_constructor
  _RenderHeadRow({
    required this._hasName,
    required this._hasLanguage,
    required this._textDirection,
  });

  static const double _gap = CloudySpace.s3;

  bool _hasName;
  bool get hasName => _hasName;
  set hasName(bool value) {
    if (value == _hasName) return;
    _hasName = value;
    markNeedsLayout();
  }

  bool _hasLanguage;
  bool get hasLanguage => _hasLanguage;
  set hasLanguage(bool value) {
    if (value == _hasLanguage) return;
    _hasLanguage = value;
    markNeedsLayout();
  }

  TextDirection _textDirection;
  TextDirection get textDirection => _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _HeadRowParentData) {
      child.parentData = _HeadRowParentData();
    }
  }

  RenderBox? get _name => _hasName ? firstChild : null;

  RenderBox? get _language =>
      _hasLanguage ? (_hasName ? lastChild : firstChild) : null;

  double _maxWidth() => constraints.maxWidth.isFinite
      ? constraints.maxWidth
      : _intrinsicWidth((child) => child.getMaxIntrinsicWidth(double.infinity));

  double _intrinsicWidth(double Function(RenderBox child) measure) {
    final name = _name;
    final language = _language;
    var total = 0.0;
    if (name != null) total += measure(name);
    if (language != null) total += measure(language);
    if (name != null && language != null) total += _gap;
    return total;
  }

  double _intrinsicHeight(
    double width,
    double Function(RenderBox child, double width) measure,
  ) {
    var line = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final value = measure(child, width);
      if (value > line) line = value;
    }
    return line;
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _intrinsicWidth((child) => child.getMinIntrinsicWidth(height));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _intrinsicWidth((child) => child.getMaxIntrinsicWidth(height));

  @override
  double computeMinIntrinsicHeight(double width) => _intrinsicHeight(
    width,
    (child, extent) => child.getMinIntrinsicHeight(extent),
  );

  @override
  double computeMaxIntrinsicHeight(double width) => _intrinsicHeight(
    width,
    (child, extent) => child.getMaxIntrinsicHeight(extent),
  );

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final width = constraints.maxWidth.isFinite
        ? constraints.maxWidth
        : _intrinsicWidth(
            (child) => child.getMaxIntrinsicWidth(double.infinity),
          );
    final maxHeight = constraints.maxHeight;
    final name = _name;
    final language = _language;
    if (name == null && language == null) {
      return constraints.constrain(Size(width, 0));
    }
    if (language == null) {
      final box = name!.getDryLayout(
        BoxConstraints(maxWidth: width, maxHeight: maxHeight),
      );
      return constraints.constrain(Size(width, box.height));
    }
    final languageBox = name == null
        ? language.getDryLayout(
            BoxConstraints(maxWidth: width, maxHeight: maxHeight),
          )
        : language.getDryLayout(BoxConstraints(maxHeight: maxHeight));
    var line = languageBox.height;
    if (name != null) {
      final room = width - languageBox.width - _gap;
      final nameMax = room <= 0 ? math.min(1, width).toDouble() : room;
      final nameBox = name.getDryLayout(
        BoxConstraints(maxWidth: nameMax, maxHeight: maxHeight),
      );
      if (nameBox.height > line) line = nameBox.height;
    }
    return constraints.constrain(Size(width, line));
  }

  // The base's `Row` reported its highest child's baseline, so a parent that
  // baseline-aligns the strip beside a taller text still puts the strip's one
  // line on that text's baseline. Each child's own placement offset counts,
  // so a taller box's centring reaches the baseline too.
  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToHighestActualBaseline(baseline);

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final width = constraints.maxWidth.isFinite
        ? constraints.maxWidth
        : _intrinsicWidth(
            (child) => child.getMaxIntrinsicWidth(double.infinity),
          );
    final maxHeight = constraints.maxHeight;
    final name = _name;
    final language = _language;
    if (name == null && language == null) return null;
    final boxes = <(RenderBox, BoxConstraints)>[];
    if (language == null) {
      boxes.add((name!, BoxConstraints(maxWidth: width, maxHeight: maxHeight)));
    } else if (name == null) {
      boxes.add((
        language,
        BoxConstraints(maxWidth: width, maxHeight: maxHeight),
      ));
    } else {
      final languageBox = language.getDryLayout(
        BoxConstraints(maxHeight: maxHeight),
      );
      final room = width - languageBox.width - _gap;
      boxes
        ..add((
          name,
          BoxConstraints(
            maxWidth: room <= 0 ? math.min(1, width).toDouble() : room,
            maxHeight: maxHeight,
          ),
        ))
        ..add((
          language,
          room <= 0
              ? BoxConstraints(maxWidth: width, maxHeight: maxHeight)
              : BoxConstraints(maxHeight: maxHeight),
        ));
    }
    var line = 0.0;
    for (final (child, childConstraints) in boxes) {
      final box = child.getDryLayout(childConstraints);
      if (box.height > line) line = box.height;
    }
    final height = constraints.constrain(Size(width, line)).height;
    double? result;
    for (final (child, childConstraints) in boxes) {
      final box = child.getDryLayout(childConstraints);
      final childBaseline = child.getDryBaseline(childConstraints, baseline);
      if (childBaseline != null) {
        final distance = childBaseline + (height - box.height) / 2;
        result = result == null ? distance : math.min(result, distance);
      }
    }
    return result;
  }

  @override
  void performLayout() {
    final width = _maxWidth();
    final maxHeight = constraints.maxHeight;
    final name = _name;
    final language = _language;
    if (name == null && language == null) {
      size = constraints.constrain(Size(width, 0));
      return;
    }
    final rtl = _textDirection == TextDirection.rtl;
    if (language == null) {
      name!.layout(
        BoxConstraints(maxWidth: width, maxHeight: maxHeight),
        parentUsesSize: true,
      );
      size = constraints.constrain(Size(width, name.size.height));
      _place(name, rtl ? 0 : width - name.size.width);
      return;
    }
    if (name == null) {
      language.layout(
        BoxConstraints(maxWidth: width, maxHeight: maxHeight),
        parentUsesSize: true,
      );
      size = constraints.constrain(Size(width, language.size.height));
      _place(language, rtl ? 0 : width - language.size.width);
      return;
    }
    language.layout(BoxConstraints(maxHeight: maxHeight), parentUsesSize: true);
    final room = width - language.size.width - _gap;
    if (room <= 0) {
      // The name is gone: the language takes the strip, and the name keeps
      // the least non-empty box, for a box with an empty rect is dropped
      // from the semantics tree and a reader would lose the name.
      name.layout(
        BoxConstraints(
          maxWidth: math.min(1, width).toDouble(),
          maxHeight: maxHeight,
        ),
        parentUsesSize: true,
      );
      language.layout(
        BoxConstraints(maxWidth: width, maxHeight: maxHeight),
        parentUsesSize: true,
      );
    } else {
      name.layout(
        BoxConstraints(maxWidth: room, maxHeight: maxHeight),
        parentUsesSize: true,
      );
    }
    final line = math.max(name.size.height, language.size.height);
    size = constraints.constrain(Size(width, line));
    _place(name, rtl ? width - name.size.width : 0);
    _place(language, rtl ? 0 : width - language.size.width);
  }

  void _place(RenderBox child, double x) {
    (child.parentData! as _HeadRowParentData).offset = Offset(
      x,
      (size.height - child.size.height) / 2,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
