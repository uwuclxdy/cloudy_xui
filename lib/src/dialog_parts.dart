// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// What a dialog and an alert are made of: the title, the room their words and
// their answers share where the screen is low, and the line a dialog's answers
// stand on. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:cloudy_xui/src/dialog_route.dart' show CloudyDialogWords;
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/moving.dart' show cloudyPaintFaded;
import 'package:cloudy_xui/src/overlay_route.dart' show cloudyApple;
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The title, announced as a header; on iOS and macOS it names the dialog.
class CloudyDialogHead extends StatelessWidget {
  /// Shows [child] as the title.
  const CloudyDialogHead({required this.child, super.key});

  // The first line stands as far from the edge over it as the label of a row
  // does.
  static const double _over = 14;

  /// The words.
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    key: const ValueKey('cloudyModalHead'),
    padding: const EdgeInsets.fromLTRB(
      CloudySpace.inset,
      _over,
      CloudySpace.inset,
      0,
    ),
    child: Semantics(
      container: true,
      header: true,
      // On Apple's platforms the title names the dialog; elsewhere the panel's
      // dialog label does.
      namesRoute: cloudyApple ? true : null,
      child: CloudyDialogWords.title(
        child: DefaultTextStyle.merge(
          style: CloudyType.name.copyWith(
            color: CloudyTokens.of(context).palette.text,
          ),
          child: child,
        ),
      ),
    ),
  );
}

/// The words over the answers. Where the screen is too low for both, the
/// answers keep their height and the words scroll; answers that would leave
/// the words less than half of it scroll too.
class CloudyDialogRoom extends MultiChildRenderObjectWidget {
  /// Puts [words] over [answers].
  CloudyDialogRoom({required Widget words, required Widget answers, super.key})
    : super(children: [words, answers]);

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderRoom();
}

class _RoomData extends ContainerBoxParentData<RenderBox>;

class _RenderRoom extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _RoomData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _RoomData> {
  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _RoomData) child.parentData = _RoomData();
  }

  double _sum(double Function(RenderBox child) of) =>
      of(firstChild!) + of(lastChild!);

  double _most(double Function(RenderBox child) of) =>
      math.max(of(firstChild!), of(lastChild!));

  @override
  double computeMinIntrinsicWidth(double height) =>
      _most((c) => c.getMinIntrinsicWidth(double.infinity));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _most((c) => c.getMaxIntrinsicWidth(double.infinity));

  @override
  double computeMinIntrinsicHeight(double width) =>
      _sum((c) => c.getMinIntrinsicHeight(width));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _sum((c) => c.getMaxIntrinsicHeight(width));

  Size _layout(
    BoxConstraints constraints,
    Size Function(RenderBox child, BoxConstraints constraints) measure,
  ) {
    final all = constraints.maxHeight;
    BoxConstraints within(double height) => BoxConstraints(
      minWidth: constraints.minWidth,
      maxWidth: constraints.maxWidth,
      maxHeight: height,
    );
    var words = measure(firstChild!, within(all));
    final answers = measure(
      lastChild!,
      within(math.max(all - words.height, all / 2)),
    );
    if (words.height + answers.height > all) {
      words = measure(firstChild!, within(all - answers.height));
    }
    return constraints.constrain(
      Size(math.max(words.width, answers.width), words.height + answers.height),
    );
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _layout(constraints, (child, inner) => child.getDryLayout(inner));

  @override
  void performLayout() {
    size = _layout(constraints, (child, inner) {
      child.layout(inner, parentUsesSize: true);
      return child.size;
    });
    (lastChild!.parentData! as _RoomData).offset = Offset(
      0,
      firstChild!.size.height,
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}

/// The answers of an alert, each on a line of its own, or two of them in one
/// row. From one to the other is one move, in which neither lies on the other.
class CloudyAlertAnswers extends StatefulWidget {
  /// Lays out [children] in a room [width] wide.
  const CloudyAlertAnswers({
    required this.children,
    required this.width,
    required this.least,
    required this.row,
    required this.lowestLeads,
    super.key,
  });

  /// The answers as they stand under each other, the highest first.
  final List<Widget> children;

  /// The room they have.
  final double width;

  /// How wide each has to be for its words to stand on one line.
  final List<double> least;

  /// How wide each is in the row; null has them under each other.
  final List<double>? row;

  /// Whether the row begins with the one that is the lowest otherwise.
  final bool lowestLeads;

  @override
  State<CloudyAlertAnswers> createState() => _CloudyAlertAnswersState();
}

class _CloudyAlertAnswersState extends State<CloudyAlertAnswers>
    with SingleTickerProviderStateMixin {
  // 0 in a row, 1 under each other.
  late final CloudyGlide _stacked;

  double get _to => widget.row == null ? 1 : 0;

  @override
  void initState() {
    super.initState();
    _stacked = CloudyGlide(vsync: this, value: _to);
  }

  @override
  void didUpdateWidget(CloudyAlertAnswers oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_stacked.goal == _to) return;
    // Another window is another card, which stands at once.
    oldWidget.width == widget.width
        ? _stacked.go(context, _to)
        : _stacked.hold(_to);
  }

  @override
  void dispose() {
    _stacked.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CloudyReadingOrder(
    child: _Answers(
      stacked: _stacked,
      least: widget.least,
      row: widget.row,
      lowestLeads: widget.lowestLeads,
      direction: Directionality.of(context),
      children: widget.children,
    ),
  );
}

class _Answers extends MultiChildRenderObjectWidget {
  const _Answers({
    required this.stacked,
    required this.least,
    required this.row,
    required this.lowestLeads,
    required this.direction,
    required super.children,
  });

  final CloudyGlide stacked;
  final List<double> least;
  final List<double>? row;
  final bool lowestLeads;
  final TextDirection direction;

  @override
  _RenderAnswers createRenderObject(BuildContext context) =>
      _RenderAnswers(this);

  @override
  void updateRenderObject(BuildContext context, _RenderAnswers renderObject) =>
      renderObject.take(this);
}

class _RenderAnswers extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _RoomData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _RoomData> {
  _RenderAnswers(this._answers);

  static const double _gap = CloudySpace.nested;

  _Answers _answers;

  void take(_Answers answers) {
    _answers = answers;
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _answers.stacked.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _answers.stacked.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _RoomData) child.parentData = _RoomData();
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _answers.least.reduce(math.max);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _answers.least.reduce(math.max);

  @override
  double computeMinIntrinsicHeight(double width) =>
      getDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  Size _layout(
    BoxConstraints constraints,
    Size Function(RenderBox child, BoxConstraints constraints) measure, {
    bool place = false,
  }) {
    final _Answers(:stacked, :least, :row, :lowestLeads, :direction) = _answers;
    final children = getChildrenAsList();
    final room = constraints.maxWidth;
    final way = stacked.value.clamp(0.0, 1.0);
    void put(RenderBox child, Offset at) {
      if (place) (child.parentData! as _RoomData).offset = at;
    }

    if (children.length != 2 || way == 1) {
      var y = 0.0;
      for (final child in children) {
        final size = measure(child, BoxConstraints.tightFor(width: room));
        put(child, Offset(0, y));
        y += size.height + _gap;
      }
      return constraints.constrain(Size(room, y - _gap));
    }
    // One goes down before both take the whole width, and has room beside the
    // other before it comes up again.
    final down = math.min(1, 2 * way).toDouble();
    final wide = math.max(0, 2 * way - 1).toDouble();
    final sizes = [
      for (final (i, child) in children.indexed)
        measure(
          child,
          BoxConstraints.tightFor(
            width: math.max(
              lerpDouble(row?[i] ?? (room - _gap) / 2, room, wide)!,
              math.min(least[i], room),
            ),
          ),
        ),
    ];
    final [high, low] = sizes;
    final line = math.max(high.height, low.height);
    for (final (i, child) in children.indexed) {
      final atStart = (i == 1) == lowestLeads;
      final under = i == 0 ? 0.0 : high.height + _gap;
      put(
        child,
        Offset(
          atStart == (direction == TextDirection.ltr)
              ? 0
              : room - sizes[i].width,
          lerpDouble((line - sizes[i].height) / 2, under, down)!,
        ),
      );
    }
    return constraints.constrain(
      Size(room, lerpDouble(line, high.height + _gap + low.height, down)!),
    );
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _layout(constraints, (child, inner) => child.getDryLayout(inner));

  @override
  void performLayout() {
    size = _layout(constraints, (child, inner) {
      child.layout(inner, parentUsesSize: true);
      return child.size;
    }, place: true);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  static Rect _placeOf(RenderBox child) =>
      (child.parentData! as _RoomData).offset & child.size;

  // Words that have outgrown the row have the two of them on each other at
  // first: the one that goes down comes to light as it gets clear.
  double get _lowSeen {
    if (childCount != 2) return 1;
    final over = _placeOf(firstChild!).intersect(_placeOf(lastChild!));
    if (over.width <= 0 || over.height <= 0) return 1;
    return 1 - 2 * over.height / lastChild!.size.height;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in getChildrenAsList()) {
      cloudyPaintFaded(
        context,
        offset + _placeOf(child).topLeft,
        child,
        child == lastChild ? _lowSeen : 1,
        (context, at) => context.paintChild(child, at),
      );
    }
  }
}

/// The answers of a dialog on one line: the last one is what the dialog is for
/// and takes all the room the others leave. Where the words of all of them do
/// not fit, each has a line of its own, the last one on top.
class CloudyDialogAnswers extends StatelessWidget {
  /// Lays out [children].
  const CloudyDialogAnswers({required this.children, super.key});

  /// The answers.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => CloudyReadingOrder(
    child: _Line(direction: Directionality.of(context), children: children),
  );
}

class _Line extends MultiChildRenderObjectWidget {
  const _Line({required this.direction, required super.children});

  final TextDirection direction;

  @override
  _RenderLine createRenderObject(BuildContext context) =>
      _RenderLine(direction);

  @override
  void updateRenderObject(BuildContext context, _RenderLine renderObject) =>
      renderObject.direction = direction;
}

class _RenderLine extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _RoomData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _RoomData> {
  _RenderLine(this._direction);

  static const double _gap = CloudySpace.nested;

  TextDirection _direction;
  // Only the widget sets it.
  // ignore: avoid_setters_without_getters
  set direction(TextDirection value) {
    if (value == _direction) return;
    _direction = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _RoomData) child.parentData = _RoomData();
  }

  Iterable<double> _all(double Function(RenderBox child) of) =>
      getChildrenAsList().map(of);

  double _sum(Iterable<double> of) =>
      of.fold<double>(0, (sum, one) => sum + one) + _gap * (childCount - 1);

  @override
  double computeMinIntrinsicWidth(double height) =>
      _all((c) => c.getMinIntrinsicWidth(double.infinity)).reduce(math.max);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _sum(_all((c) => c.getMaxIntrinsicWidth(double.infinity)));

  double _height(double width, double Function(RenderBox child, double) of) =>
      computeMaxIntrinsicWidth(double.infinity) <= width
      ? _all((c) => of(c, double.infinity)).reduce(math.max)
      : _sum(_all((c) => of(c, width)));

  @override
  double computeMinIntrinsicHeight(double width) =>
      _height(width, (c, width) => c.getMinIntrinsicHeight(width));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _height(width, (c, width) => c.getMaxIntrinsicHeight(width));

  Size _layout(
    BoxConstraints constraints,
    Size Function(RenderBox child, BoxConstraints constraints) measure, {
    bool place = false,
  }) {
    final children = getChildrenAsList();
    // How wide each is by itself: read off a layout, since a child of the
    // app's may have no intrinsic size.
    final own = [
      for (final c in children) measure(c, const BoxConstraints()).width,
    ];
    final room = constraints.hasBoundedWidth ? constraints.maxWidth : _sum(own);
    void put(RenderBox child, Offset at) {
      if (place) (child.parentData! as _RoomData).offset = at;
    }

    if (_sum(own) <= room) {
      own.last += room - _sum(own);
      final sizes = [
        for (final (i, c) in children.indexed)
          measure(c, BoxConstraints.tightFor(width: own[i])),
      ];
      final high = sizes.map((size) => size.height).reduce(math.max);
      var x = 0.0;
      for (final (i, child) in children.indexed) {
        final size = sizes[i];
        put(
          child,
          Offset(
            _direction == TextDirection.ltr ? x : room - x - size.width,
            (high - size.height) / 2,
          ),
        );
        x += size.width + _gap;
      }
      return constraints.constrain(Size(room, high));
    }
    var y = 0.0;
    for (final child in children.reversed) {
      final size = measure(child, BoxConstraints.tightFor(width: room));
      put(child, Offset(0, y));
      y += size.height + _gap;
    }
    return constraints.constrain(Size(room, y - _gap));
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _layout(constraints, (child, inner) => child.getDryLayout(inner));

  @override
  void performLayout() {
    size = _layout(constraints, (child, inner) {
      child.layout(inner, parentUsesSize: true);
      return child.size;
    }, place: true);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}
