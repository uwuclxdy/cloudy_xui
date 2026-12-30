// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// What every text field of the package is built of: the box, which paints the
// field's ground and seats a mark at its start and a control at its end, and
// the lines, which hold the words themselves. The lines grow and shrink with a
// movement, scroll inside past their last one, fade where they hold more than
// they show, and take the finger wherever it lands on the box. Internal:
// CloudyInput and CloudyTextBox build on it.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;
import 'dart:ui' as ui show Gradient;

import 'package:cloudy_xui/src/fade.dart';
import 'package:cloudy_xui/src/field.dart';
import 'package:cloudy_xui/src/field_seat.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/growing.dart';
import 'package:cloudy_xui/src/keeper.dart' show CloudyRests;
import 'package:cloudy_xui/src/native_bar.dart' show cloudyShow;
import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

/// Where a text field stands, and so how it is drawn.
enum CloudyInputPlace {
  /// A field of its own, as wide as its place: a groove inside a block or a
  /// card, a block of its own on the page.
  alone,

  /// A low, round field at the end of a row, beside the row's label.
  inRow,

  /// No box: the words alone, for a surface that draws its own ground, as a
  /// typing box or a card that holds more than the field.
  none,
}

/// What a [CloudyInputPlace] measures, and what it lies on. Internal.
@immutable
class CloudyFieldLook {
  /// The look of [place] at [context] for a line [line] tall; [single] when the
  /// field never holds a second one. What the field round the box [says] stands
  /// in the box too.
  factory CloudyFieldLook.of(
    BuildContext context,
    CloudyInputPlace place, {
    required double line,
    required bool single,
    CloudyFieldSay? says,
  }) {
    final look = CloudyFieldLook._place(
      context,
      place,
      line: line,
      single: single,
    );
    if (says == null) return look;
    return CloudyFieldLook._(
      look.fill,
      look.corners,
      line,
      line,
      look.inset,
      air: says.words.label == null ? look.above : _labelled,
    );
  }

  factory CloudyFieldLook._place(
    BuildContext context,
    CloudyInputPlace place, {
    required double line,
    required bool single,
  }) {
    if (place == CloudyInputPlace.none) {
      return CloudyFieldLook._(null, BorderRadius.zero, line, line, 0);
    }
    final p = CloudyTokens.of(context).palette;
    final inside =
        CloudyGround.maybeOf(context) != null || CloudyCardGround.of(context);
    final fill = inside ? p.track : p.surface1;
    double row(double least) => math.max(least, line + 2 * CloudySpace.nested);
    return switch (place) {
      CloudyInputPlace.inRow => CloudyFieldLook._(
        fill,
        single ? CloudyRadii.allPill : CloudyRadii.allNested,
        row(CloudyControls.inRow),
        line,
        CloudySpace.inset,
      ),
      _ when inside => CloudyFieldLook._(
        fill,
        CloudyRadii.allNested,
        row(CloudyControls.row),
        line,
        CloudySpace.inset,
      ),
      _ => CloudyFieldLook._(
        fill,
        CloudyRadii.allBlock,
        row(CloudyControls.head),
        line,
        CloudySpace.inset,
      ),
    };
  }

  const CloudyFieldLook._(
    this.fill,
    this.corners,
    this.row,
    this.line,
    this.inset, {
    this.air = 0,
  });

  // A label over a line, as high as a name over a line in a list.
  static const double _labelled = 9;

  /// The space over and under all that stands in a box with a label or a note;
  /// zero in one that holds the words alone.
  final double air;

  /// Its ground; null for none.
  final Color? fill;

  /// Its corners.
  final BorderRadius corners;

  /// The height of the box round one line.
  final double row;

  /// The height of a line of text.
  final double line;

  /// The box's edge to the words.
  final double inset;

  /// The space over the first line and under the last one.
  double get above => (row - line) / 2;
}

/// What a line of a field measures, and the caret on it.
@immutable
class CloudyTextLine {
  const CloudyTextLine._(this.height, this.caret);

  /// The line [style] sets at [context], where the reader's text size and line
  /// height count.
  factory CloudyTextLine.of(BuildContext context, TextStyle style) {
    final override = MediaQuery.maybeLineHeightScaleFactorOverrideOf(context);
    final read = override == null ? style : style.copyWith(height: override);
    final painter = TextPainter(
      text: TextSpan(text: ' ', style: read),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      strutStyle: StrutStyle.fromTextStyle(read, forceStrutHeight: true),
    )..layout();
    final height = painter.preferredLineHeight;
    final full = painter.getFullHeightForCaret(
      const TextPosition(offset: 0),
      Rect.fromLTWH(0, 0, 1, height),
    );
    painter.dispose();
    // The framework centres the caret on the strut's box, which can round
    // taller than the line, and draws it 2 taller than asked on Apple's
    // platforms. This one stays inside its line, so nothing cuts it.
    final caret = math.min(height - 2, 2 * height - full);
    final apple =
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;
    return CloudyTextLine._(height, apple ? caret - 2 : caret);
  }

  /// The height of the line.
  final double height;

  /// The `cursorHeight` that draws the caret 2 lower than the line on every
  /// platform.
  final double caret;
}

/// The box of a text field: [field] on the look's ground, [lead] over its
/// start, [end] beside its end.
class CloudyFieldBox extends StatefulWidget {
  /// The box of [field].
  const CloudyFieldBox({
    required this.look,
    required this.field,
    super.key,
    this.fill,
    this.wrong = false,
    this.carried = false,
    this.lead,
    this.end,
    this.says,
  });

  /// The size of [lead] and what it takes from the words' start.
  static const double leadSize = 18;

  /// How much of the field's start belongs to [lead].
  static const double leadRoom = leadSize + CloudySpace.beside;

  /// Its measures.
  final CloudyFieldLook look;

  /// Its ground in place of the look's.
  final Color? fill;

  /// Whether what it holds is wrong: its ground turns to the tone of what has
  /// stopped.
  final bool wrong;

  /// Whether the box says the field's words in its own node.
  final bool carried;

  /// The words, padded to the box's edges.
  final Widget field;

  /// A mark at the start; a finger on it lands on the words.
  final Widget? lead;

  /// A control at the end, beside the last line. It fades as it comes and
  /// goes, and one gives way to the next where it stands; the words have the
  /// room at once.
  final Widget? end;

  /// What the field round it says: its label stands over the words, its note
  /// under them. A finger on either lands on the words.
  final CloudyFieldSay? says;

  @override
  State<CloudyFieldBox> createState() => _CloudyFieldBoxState();
}

class _CloudyFieldBoxState extends State<CloudyFieldBox>
    with SingleTickerProviderStateMixin {
  late final CloudyGlide _wrong = CloudyGlide(
    vsync: this,
    value: widget.wrong ? 1 : 0,
  );

  @override
  void didUpdateWidget(CloudyFieldBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.wrong != widget.wrong) {
      _wrong.go(context, widget.wrong ? 1 : 0, moves: false);
    }
  }

  @override
  void dispose() {
    _wrong.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final CloudyFieldBox(:look, :lead, :end, :says) = widget;
    final control = CloudySwap(
      alignment: AlignmentDirectional.centerEnd,
      inTurn: true,
      child: end,
    );
    return _Box(
      look: look,
      fill: widget.fill ?? look.fill,
      wrongFill: p.dangerQuiet,
      declared: p.declared,
      wrong: _wrong,
      direction: Directionality.of(context),
      field: widget.field,
      over: says == null || says.words.label == null
          ? null
          : ExcludeSemantics(
              excluding: widget.carried,
              child: cloudyFieldLabel(context, says.words.label!),
            ),
      under: says == null
          ? null
          : ExcludeSemantics(
              excluding: widget.carried,
              child: cloudyFieldNote(
                says.words,
                CloudySpace.cut,
                speaks: false,
                focus: () => says.seat.focus,
              ),
            ),
      lead: lead == null
          ? null
          : IgnorePointer(
              child: IconTheme(
                data: IconThemeData(
                  color: p.text4,
                  size: CloudyFieldBox.leadSize,
                ),
                child: SizedBox.square(
                  dimension: CloudyFieldBox.leadSize,
                  child: Center(child: lead),
                ),
              ),
            ),
      // What lies in the box lies on a ground of its own, so a button there
      // is pressed to a tone that shows on it.
      end: look.fill == null
          ? control
          : CloudyGround.maybeOf(context) == null
          ? CloudyGround(tone: CloudyTone.plain, child: control)
          : CloudyGround.groove(child: control),
    );
  }
}

enum _Seat { lead, over, field, end, under }

class _Box extends SlottedMultiChildRenderObjectWidget<_Seat, RenderBox> {
  const _Box({
    required this.look,
    required this.fill,
    required this.wrongFill,
    required this.declared,
    required this.wrong,
    required this.direction,
    required this.field,
    required this.lead,
    required this.end,
    required this.over,
    required this.under,
  });

  final CloudyFieldLook look;
  final Color? fill;
  final Color wrongFill;
  final Map<int, CloudyChannels> declared;
  final CloudyGlide wrong;
  final TextDirection direction;
  final Widget field;
  final Widget? lead;
  final Widget end;
  final Widget? over;
  final Widget? under;

  @override
  Iterable<_Seat> get slots => _Seat.values;

  @override
  Widget? childForSlot(_Seat slot) => switch (slot) {
    _Seat.lead => lead,
    _Seat.over => over,
    _Seat.field => field,
    _Seat.end => end,
    _Seat.under => under,
  };

  @override
  RenderCloudyFieldBox createRenderObject(BuildContext context) =>
      RenderCloudyFieldBox(wrong)..take(this);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyFieldBox renderObject,
  ) => renderObject.take(this);
}

/// The box behind [CloudyFieldBox]. Internal: tests read the ground it paints.
class RenderCloudyFieldBox extends RenderBox
    with SlottedContainerRenderObjectMixin<_Seat, RenderBox>
    implements CloudyRests {
  /// Paints its ground by [_wrong].
  RenderCloudyFieldBox(this._wrong);

  final CloudyGlide _wrong;
  double _row = 0;
  double _inset = 0;
  double _air = 0;
  BorderRadius _corners = BorderRadius.zero;
  Color? _fill;
  Color _wrongFill = const Color(0x00000000);
  Map<int, CloudyChannels> _declared = const {};
  TextDirection _direction = TextDirection.ltr;

  /// Takes the widget's values.
  // ignore: library_private_types_in_public_api
  void take(_Box box) {
    if (_row != box.look.row ||
        _inset != box.look.inset ||
        _air != box.look.air ||
        _direction != box.direction) {
      _row = box.look.row;
      _inset = box.look.inset;
      _air = box.look.air;
      _direction = box.direction;
      markNeedsLayout();
    }
    if (_corners != box.look.corners ||
        _fill != box.fill ||
        _wrongFill != box.wrongFill ||
        !identical(_declared, box.declared)) {
      _corners = box.look.corners;
      _fill = box.fill;
      _wrongFill = box.wrongFill;
      _declared = box.declared;
      markNeedsPaint();
    }
  }

  /// The ground as painted now; null for a field without a box.
  Color? get fill {
    final fill = _fill;
    if (fill == null) return null;
    return cloudyOklabLerp(
      fill,
      _wrongFill,
      _wrong.value.clamp(0.0, 1.0),
      _declared,
    );
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _wrong.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _wrong.removeListener(markNeedsPaint);
    super.detach();
  }

  RenderBox get _field => childForSlot(_Seat.field)!;
  RenderBox? get _lead => childForSlot(_Seat.lead);
  RenderBox get _end => childForSlot(_Seat.end)!;

  @override
  double restsAt(double Function(RenderBox child) of) => [
    _field,
    ?childForSlot(_Seat.over),
    ?childForSlot(_Seat.under),
  ].fold(size.height, (high, child) => high + of(child) - child.size.height);

  @override
  Iterable<RenderBox> get children => [
    for (final seat in _Seat.values) ?childForSlot(seat),
  ];

  // A field with no width given takes what a short value needs.
  static const double _free = 160;

  static double _widthIn(BoxConstraints constraints) => constraints
      .constrainWidth(constraints.hasBoundedWidth ? double.infinity : _free);

  // The end control keeps the same distance from the box's three edges, and
  // one that is only a word keeps the words' own.
  double _besideEnd(Size end) =>
      clampDouble((_row - end.height) / 2, 0, _inset);

  double _taken(Size end) => end.isEmpty ? 0 : end.width + _besideEnd(end);

  // How far a control taller than a line of a field without a box stands over
  // it, and under it: the words keep that room, so it stands beside their last
  // line whether there are one or ten.
  double _over(Size end) => math.max(0, (end.height - _row) / 2);

  Size _sizeOf(Size field, Size end) =>
      Size(field.width + _taken(end), field.height + 2 * _over(end));

  BoxConstraints _fieldIn(BoxConstraints constraints, Size end) {
    final width = math.max<double>(0, _widthIn(constraints) - _taken(end));
    return constraints
        .deflate(EdgeInsets.symmetric(vertical: _over(end)))
        .copyWith(minWidth: width, maxWidth: width);
  }

  // A box with a note, and most often a label: both begin where the words do.
  // The control at the end keeps to the lower edge of the words, as far off it
  // as it stands clear in a box of one line.
  Size _holdAll(
    BoxConstraints constraints,
    ChildLayouter lay, [
    void Function(RenderBox child, double start, double top)? seat,
  ]) {
    final over = childForSlot(_Seat.over);
    final under = childForSlot(_Seat.under)!;
    final wide = _widthIn(constraints);
    final lead = _lead;
    final start =
        _inset +
        (lead == null ? 0 : CloudyFieldBox.leadRoom) +
        (_direction == TextDirection.rtl ? _caretRoom : 0);
    double room(double end) => math.max(0, wide - start - end);
    final end = lay(_end, constraints.loosen());
    final label = over == null
        ? 0.0
        : lay(
            over,
            BoxConstraints.tightFor(width: room(_inset + end.width)),
          ).height;
    final note = lay(
      under,
      BoxConstraints.tightFor(width: room(_inset + end.width)),
    ).height;
    final clear = (2 * _air + label + _row - end.height) / 2;
    final beside = clampDouble(clear, 0, _inset);
    final taken = end.isEmpty ? 0.0 : end.width + beside;
    final words = lay(
      _field,
      constraints
          .deflate(EdgeInsets.only(top: 2 * _air + label + note))
          .copyWith(
            minWidth: math.max(0, wide - taken),
            maxWidth: math.max(0, wide - taken),
          ),
    );
    final top = _air + label;
    final foot = top + words.height;
    if (seat != null) {
      if (over != null) seat(over, start, _air);
      seat(_field, 0, top);
      seat(under, start, foot);
      if (lead != null) {
        final mark = lay(lead, constraints.loosen());
        seat(lead, _inset, _air + (label + _row - mark.height) / 2);
      }
      // A control that has gone leaves its edge where it was, and fades there.
      if (!end.isEmpty) _beside = beside;
      seat(_end, wide - _beside - end.width, foot - (_row + end.height) / 2);
    }
    return constraints.constrain(Size(wide, foot + note + _air));
  }

  // What Flutter's editable text keeps free at its right edge for the caret:
  // its width and a pixel. Words that start there stand that far in.
  static const double _caretRoom = 3;

  bool get _holds => childForSlot(_Seat.under) != null;

  @override
  void performLayout() {
    if (_holds) {
      final placed = <(RenderBox, double, double)>[];
      size = _holdAll(
        constraints,
        ChildLayoutHelper.layoutChild,
        (child, start, top) => placed.add((child, start, top)),
      );
      final ltr = _direction == TextDirection.ltr;
      for (final (child, start, top) in placed) {
        (child.parentData! as BoxParentData).offset = Offset(
          ltr ? start : size.width - start - child.size.width,
          top,
        );
      }
      return;
    }
    final end = _end..layout(constraints.loosen(), parentUsesSize: true);
    final field = _field
      ..layout(_fieldIn(constraints, end.size), parentUsesSize: true);
    size = constraints.constrain(_sizeOf(field.size, end.size));
    final ltr = _direction == TextDirection.ltr;
    void seat(RenderBox child, double start, double top) {
      (child.parentData! as BoxParentData).offset = Offset(
        ltr ? start : size.width - start - child.size.width,
        top,
      );
    }

    seat(field, 0, math.max(0, (size.height - field.size.height) / 2));
    final over = _over(end.size);
    final row = math.min(_row, size.height);
    final lead = _lead;
    if (lead != null) {
      lead.layout(constraints.loosen(), parentUsesSize: true);
      seat(lead, _inset, over + (row - lead.size.height) / 2);
    }
    // A control that has gone leaves its edge where it was, and fades there.
    if (!end.size.isEmpty) _beside = _besideEnd(end.size);
    seat(
      end,
      size.width - _beside - end.size.width,
      size.height - over - (row + end.size.height) / 2,
    );
  }

  double _beside = 0;

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    if (_holds) return _holdAll(constraints, ChildLayoutHelper.dryLayoutChild);
    final end = _end.getDryLayout(constraints.loosen());
    return constraints.constrain(
      _sizeOf(_field.getDryLayout(_fieldIn(constraints, end)), end),
    );
  }

  double _endWidth() => _taken(_end.getDryLayout(const BoxConstraints()));

  @override
  double computeMinIntrinsicWidth(double height) =>
      _field.getMinIntrinsicWidth(double.infinity) + _endWidth();

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _field.getMaxIntrinsicWidth(double.infinity) + _endWidth();

  @override
  double computeMinIntrinsicHeight(double width) =>
      computeMaxIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) => width.isFinite
      ? getDryLayout(BoxConstraints.tightFor(width: width)).height
      : _field.getMaxIntrinsicHeight(width);

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final distance = _field.getDistanceToActualBaseline(baseline);
    return distance == null
        ? null
        : distance + (_field.parentData! as BoxParentData).offset.dy;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (fill case final fill? when fill.a > 0) {
      context.canvas.drawRRect(
        _corners.toRRect(offset & size),
        Paint()..color = fill,
      );
    }
    for (final child in [
      ?childForSlot(_Seat.over),
      _field,
      ?childForSlot(_Seat.under),
      ?_lead,
      _end,
    ]) {
      context.paintChild(
        child,
        offset + (child.parentData! as BoxParentData).offset,
      );
    }
  }

  // Whatever is no control of its own is the field's: its edges, the space
  // round a control, and a box taller than its words.
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    bool reach(RenderBox child, Offset at) => result.addWithPaintOffset(
      offset: (child.parentData! as BoxParentData).offset,
      position: at,
      hitTest: (result, at) => child.hitTest(result, position: at),
    );
    if (reach(_end, position)) return true;
    final field = _field;
    final area = (field.parentData! as BoxParentData).offset & field.size;
    return reach(field, _within(position, area));
  }
}

/// The point of [area] nearest to [position], its far edges left out as a hit
/// test leaves them.
Offset _within(Offset position, Rect area) => Offset(
  clampDouble(
    position.dx,
    area.left,
    math.max(area.left, area.right - precisionErrorTolerance),
  ),
  clampDouble(
    position.dy,
    area.top,
    math.max(area.top, area.bottom - precisionErrorTolerance),
  ),
);

/// What stands in an empty field: [child] is gone in the frame of the first
/// letter, comes back softly when the field is empty again, and steps aside
/// for the caret, which would lie on its first letter. It lies under the words
/// and builds nothing on a letter. Internal.
class CloudyFieldHint extends StatefulWidget {
  /// The hint of the field [controller] and [focusNode] belong to.
  const CloudyFieldHint({
    required this.controller,
    required this.focusNode,
    required this.caret,
    required this.child,
    super.key,
  });

  /// The field's text.
  final TextEditingController controller;

  /// The field's focus.
  final FocusNode focusNode;

  /// Whether the field shows a caret while it has the focus.
  final bool caret;

  /// The words.
  final Widget child;

  @override
  State<CloudyFieldHint> createState() => _CloudyFieldHintState();
}

class _CloudyFieldHintState extends State<CloudyFieldHint>
    with TickerProviderStateMixin {
  late final CloudyGlide _shown = CloudyGlide(
    vsync: this,
    value: widget.controller.text.isEmpty ? 1 : 0,
  );
  late final CloudyGlide _aside = CloudyGlide(
    vsync: this,
    value: _steps ? 1 : 0,
  );

  bool get _steps => widget.caret && widget.focusNode.hasFocus;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_sync);
    widget.focusNode.addListener(_sync);
  }

  @override
  void didUpdateWidget(CloudyFieldHint oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_sync);
      widget.controller.addListener(_sync);
    }
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode.removeListener(_sync);
      widget.focusNode.addListener(_sync);
    }
    _sync();
  }

  void _sync() {
    final empty = widget.controller.text.isEmpty;
    if (!empty) {
      if (_shown.goal != 0) _shown.hold(0);
    } else if (_shown.goal != 1) {
      _shown.go(context, 1, moves: false);
    }
    final aside = _steps ? 1.0 : 0.0;
    if (_aside.goal != aside) _aside.go(context, aside);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_sync);
    widget.focusNode.removeListener(_sync);
    _shown.dispose();
    _aside.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CloudyFade(
    on: _shown,
    shows: () => _shown.value,
    there: () => _shown.goal == 1,
    child: _Aside(
      aside: _aside,
      way: Directionality.of(context) == TextDirection.ltr
          ? CloudySpace.cut
          : -CloudySpace.cut,
      child: widget.child,
    ),
  );
}

class _Aside extends SingleChildRenderObjectWidget {
  const _Aside({required this.aside, required this.way, required super.child});

  final CloudyGlide aside;
  final double way;

  @override
  _RenderAside createRenderObject(BuildContext context) =>
      _RenderAside(aside, way);

  @override
  void updateRenderObject(BuildContext context, _RenderAside renderObject) =>
      renderObject.way = way;
}

class _RenderAside extends RenderProxyBox {
  _RenderAside(this._aside, this._way);

  final CloudyGlide _aside;

  /// How far it steps, sideways.
  double get way => _way;
  double _way;
  set way(double value) {
    if (value == _way) return;
    _way = value;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _aside.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _aside.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      super.paint(context, offset + Offset(_way * _aside.value, 0));
}

/// Words that change their colour with a movement: [child], all of it set in
/// [ink], comes from the colour it showed when [change] changed. The frames of
/// it only paint. A colour that changes by itself, as in a change of theme, is
/// shown as it comes. Internal.
class CloudyInkChange extends StatefulWidget {
  /// The words of [child].
  const CloudyInkChange({
    required this.change,
    required this.ink,
    required this.child,
    super.key,
  });

  /// What the colour stands for.
  final Object change;

  /// The colour [child] is set in.
  final Color ink;

  /// The words.
  final Widget child;

  @override
  State<CloudyInkChange> createState() => _CloudyInkChangeState();
}

class _CloudyInkChangeState extends State<CloudyInkChange>
    with SingleTickerProviderStateMixin {
  late final CloudyGlide _there = CloudyGlide(vsync: this, value: 1);
  late Color _from = widget.ink;

  Color _shown(Color ink) => Color.lerp(_from, ink, _there.value)!;

  @override
  void didUpdateWidget(CloudyInkChange oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.change == widget.change) return;
    _from = _shown(oldWidget.ink);
    _there
      ..hold(0)
      ..go(context, 1, moves: false);
  }

  @override
  void dispose() {
    _there.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _Ink(there: _there, ink: widget.ink, from: _from, child: widget.child);
}

class _Ink extends SingleChildRenderObjectWidget {
  const _Ink({
    required this.there,
    required this.ink,
    required this.from,
    required super.child,
  });

  final CloudyGlide there;
  final Color ink;
  final Color from;

  @override
  _RenderInk createRenderObject(BuildContext context) =>
      _RenderInk(there)..take(this);

  @override
  void updateRenderObject(BuildContext context, _RenderInk renderObject) =>
      renderObject.take(this);
}

class _RenderInk extends RenderProxyBox {
  _RenderInk(this._there);

  final CloudyGlide _there;
  Color _ink = const Color(0xFF000000);
  Color _from = const Color(0xFF000000);

  void take(_Ink words) {
    _ink = words.ink;
    _from = words.from;
    _tick();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _there.addListener(_tick);
  }

  @override
  void detach() {
    _there.removeListener(_tick);
    super.detach();
  }

  bool _changing = false;

  void _tick() {
    final changing = _there.value != 1 && _from != _ink;
    if (!changing && !_changing) return;
    if (changing != _changing) {
      _changing = changing;
      markNeedsCompositingBitsUpdate();
    }
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => _changing;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_changing) return super.paint(context, offset);
    final shown = Color.lerp(_from, _ink, _there.value)!;
    // Letters are drawn in the ink, so each channel goes by its share.
    double share(double now, double ink) => now / math.max(ink, 1 / 255);
    final red = share(shown.r, _ink.r);
    final green = share(shown.g, _ink.g);
    final blue = share(shown.b, _ink.b);
    context.pushColorFilter(
      offset,
      ColorFilter.matrix([
        ...[red, 0, 0, 0, 0],
        ...[0, green, 0, 0, 0],
        ...[0, 0, blue, 0, 0],
        ...[0, 0, 0, 1, 0],
      ]),
      super.paint,
    );
  }
}

/// The text itself, under [node]; null where there is none. Internal.
RenderEditable? cloudyEditableIn(RenderObject? node) {
  if (node == null || node is RenderEditable) return node as RenderEditable?;
  RenderEditable? found;
  node.visitChildren((child) => found ??= cloudyEditableIn(child));
  return found;
}

/// The scroll of the words inside a field. While the lines move they scroll
/// the words themselves, in the frame they are laid out in; the field's own
/// wish to show the caret, which comes a frame later and on a clock of its
/// own, is met by then.
class CloudyFieldScroll extends ScrollController {
  /// Whether the lines scroll the words now.
  bool led = false;

  /// What lies beyond the words' two edges, while that is not where they are
  /// scrolled to; null from it at any other time.
  (double, double)? Function()? beyond;

  @override
  Future<void> animateTo(
    double offset, {
    required Duration duration,
    required Curve curve,
  }) => led
      ? Future<void>.value()
      : super.animateTo(offset, duration: duration, curve: curve);

  @override
  void jumpTo(double value) {
    if (!led) super.jumpTo(value);
  }
}

/// The words of a field: [child], a text field with no box and no line limit
/// of its own, between [minLines] and [maxLines] tall.
class CloudyTextLines extends SingleChildRenderObjectWidget {
  /// The lines of [child].
  const CloudyTextLines({
    required this.growth,
    required this.controller,
    required this.scroll,
    required this.line,
    required this.pad,
    required this.minLines,
    required this.maxLines,
    required super.child,
    this.sideways = false,
    super.key,
  });

  /// The height of the lines.
  final CloudyGrowth growth;

  /// The field's text.
  final TextEditingController controller;

  /// The field's own scroll.
  final CloudyFieldScroll scroll;

  /// The height of one line.
  final double line;

  /// The space round the lines, which is the field's as well.
  final EdgeInsets pad;

  /// The fewest lines it stands at.
  final int minLines;

  /// The most lines it stands at before the words scroll; null for no end.
  final int? maxLines;

  /// Whether the field holds one line that runs on sideways.
  final bool sideways;

  @override
  RenderCloudyTextLines createRenderObject(BuildContext context) =>
      RenderCloudyTextLines(growth, controller, scroll)..take(this);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyTextLines renderObject,
  ) => renderObject.take(this);
}

/// The lines behind [CloudyTextLines].
///
/// The field is laid out once per change, at the height its words need, and a
/// frame of the move only shows more or less of it. A change of the words, of
/// the width or of the line limits moves the height; a new field, another
/// text or another text size stands at its height at once, and so does a
/// height a finger gives from outside. While the box shows less than the field
/// holds it shows the part with the caret. When the line limit changes, as in a
/// box that opens and closes, the words travel with the height: closed without
/// the keyboard, they rest at their start.
class RenderCloudyTextLines extends RenderProxyBox implements CloudyRests {
  /// Constructs the lines.
  RenderCloudyTextLines(this._growth, this._controller, this._scroll)
    : _value = _controller.value;

  final CloudyGrowth _growth;

  @override
  double restsAt(double Function(RenderBox child) of) =>
      _growth.goal + _pad.vertical;
  TextEditingController _controller;
  final CloudyFieldScroll _scroll;
  double _line = 0;
  EdgeInsets _pad = EdgeInsets.zero;
  int _minLines = 1;
  int? _maxLines = 1;
  bool _sideways = false;

  /// Takes the widget's values.
  void take(CloudyTextLines lines) {
    if (!identical(_controller, lines.controller)) {
      if (attached) {
        _controller.removeListener(_changed);
        lines.controller.addListener(_changed);
      }
      _controller = lines.controller;
      _value = _controller.value;
      _edited = _reveal = false;
      _another = true;
      markNeedsLayout();
    }
    if (_line == lines.line &&
        _pad == lines.pad &&
        _minLines == lines.minLines &&
        _maxLines == lines.maxLines &&
        _sideways == lines.sideways) {
      return;
    }
    if (_line != lines.line) _another = true;
    _line = lines.line;
    _pad = lines.pad;
    _minLines = lines.minLines;
    _maxLines = lines.maxLines;
    _sideways = lines.sideways;
    markNeedsLayout();
  }

  // What the controller held last, and what has changed since the last layout:
  // the words, or where the caret is. Another text or another text size starts
  // over.
  TextEditingValue _value;
  bool _edited = false;
  bool _reveal = false;
  bool _another = true;

  // What the last layout was made for.
  double _most = 0;
  double _reach = 0;
  bool _held = false;
  double _width = 0;

  // How far up the field is shown in a box shorter than it, and how much of it
  // the box shows.
  double _shift = 0;
  double _view = 0;

  // Where the words and the height stood when the line limit changed; null
  // while the words stay where they are.
  ({double top, double height})? _slide;

  // Whether it was the limit that changed, and no line that was typed.
  bool _closes = false;

  bool _laying = false;

  // Whether the caret was in sight last: a box that takes less room keeps it
  // there, and leaves a reader alone who has scrolled away from it.
  bool _sees = false;

  bool get _caretInSight {
    final editable = _editable;
    if (_sideways || editable == null) return false;
    final line = _caretLine(editable);
    return line != null &&
        line.top > _shift - 1 &&
        line.bottom < _shift + _view + 1;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _growth.join(this);
    _controller.addListener(_changed);
    _scroll.addListener(_scrolled);
  }

  @override
  void detach() {
    _growth.leave(this);
    _controller.removeListener(_changed);
    _scroll.removeListener(_scrolled);
    super.detach();
  }

  final LayerHandle<ClipRectLayer> _clip = LayerHandle<ClipRectLayer>();
  final LayerHandle<ShaderMaskLayer> _mask = LayerHandle<ShaderMaskLayer>();
  final LayerHandle<ShaderMaskLayer> _cut = LayerHandle<ShaderMaskLayer>();

  @override
  void dispose() {
    _clip.layer = null;
    _mask.layer = null;
    _cut.layer = null;
    super.dispose();
  }

  void _changed() {
    final value = _controller.value;
    final words = value.text != _value.text;
    final caret = value.selection != _value.selection;
    _value = value;
    if (!words && !caret) return;
    _edited |= words;
    _reveal = true;
    markNeedsLayout();
  }

  ScrollPosition? get _position {
    if (_scroll.positions.length != 1) return null;
    final position = _scroll.position;
    return position.hasPixels && position.hasContentDimensions
        ? position
        : null;
  }

  @override
  void performLayout() {
    final child = this.child!;
    _laying = true;
    final inner = constraints.deflate(_pad);
    final maxLines = _maxLines;
    final most = math.max(
      maxLines == null ? double.infinity : maxLines * _line,
      inner.minHeight,
    );
    final least = math.max(_minLines * _line, inner.minHeight);
    final from = (
      top: _sideways ? 0.0 : (_position?.pixels ?? 0) + _shift,
      height: _view,
    );
    final before = child.hasSize ? child.size : null;
    // Closing over more lines than the new limit allows, the field keeps them
    // until the box stands, so the box has words to show all the way and the
    // field is laid out twice, not in every frame.
    final closes = inner.minHeight < most && (_growth.moving || most < _most);
    void lay(double reach) => child.layout(
      BoxConstraints(
        minWidth: inner.maxWidth,
        maxWidth: inner.maxWidth,
        maxHeight: math.min(_reach = reach, inner.maxHeight),
      ),
      parentUsesSize: true,
    );
    lay(_another || !closes ? most : math.max(most, _reach));
    final full = clampDouble(child.size.height, math.min(least, most), most);
    if (_sees && before != child.size && (_editable?.hasFocus ?? false)) {
      _reveal = true;
    }
    // A height from outside, under a finger, is taken as it comes; when it is
    // let go the lines travel home from there.
    final held = inner.minHeight >= full;
    if (_another || held) {
      _growth.land(full);
      _slide = null;
    } else {
      final limit = most != _most || _held;
      // One new line comes out from under the ones over it. With more of them,
      // as of a paste, the caret would be out of sight for too long.
      final more = full - from.height;
      final grows = !limit && _edited && more > 0.5 && more < 1.5 * _line;
      if ((full - _growth.goal).abs() > precisionErrorTolerance) {
        if (limit || _edited || _growth.moving || _width != inner.maxWidth) {
          _growth.send(full);
        } else {
          _growth.land(full);
        }
      }
      if ((limit || grows) && !_sideways) {
        _slide = from;
        _closes = limit;
      }
    }
    final moving = _growth.moving;
    if (!moving && _reach != most) lay(most);
    _most = most;
    _held = held;
    _width = inner.maxWidth;
    final tall = moving
        ? math.max(_growth.extent, math.min(_line, full))
        : full;
    size = constraints.constrain(
      Size(
        constraints.maxWidth,
        math.min(tall, inner.maxHeight) + _pad.vertical,
      ),
    );
    _view = size.height - _pad.vertical;
    _scroll.led = moving;
    if (!_sideways) _show(child, tall, full);
    _edited = _reveal = _another = false;
    if (!moving) _slide = null;
    if (_asked != null) _revealSoon();
    _sees = _caretInSight;
    _laying = false;
  }

  // Which words the box shows.
  void _show(RenderBox child, double tall, double full) {
    final spare = math.max<double>(0, child.size.height - _view);
    final editable = _editable;
    if (_slide case final slide?) {
      final way = full - slide.height;
      final t = _growth.moving && way != 0
          ? clampDouble((tall - slide.height) / way, 0, 1)
          : 1.0;
      final goal = _restFor(slide.top, full, editable);
      final top = slide.top + (goal - slide.top) * t;
      final position = _position;
      final pixels = clampDouble(top, 0, position?.maxScrollExtent ?? 0);
      if (position != null) _scrollTo(position, pixels);
      _shift = clampDouble(top - pixels, 0, spare);
      return;
    }
    var shift = clampDouble(_shift, 0, spare);
    if (editable != null) {
      _keepInRange(editable);
      final line = editable.hasFocus || _reveal ? _caretLine(editable) : null;
      if (line != null) {
        shift = math.max(shift, line.bottom - _view);
        shift = clampDouble(math.min(shift, line.top), 0, spare);
      }
    }
    _shift = shift;
  }

  // The first word a box [full] tall rests on, coming from [top].
  double _restFor(double top, double full, RenderEditable? editable) {
    final position = _position;
    if (position == null || editable == null) return 0;
    final end = math.max<double>(
      0,
      position.maxScrollExtent + position.viewportDimension - full,
    );
    // Closing without the keyboard the words go back to their start.
    if (!editable.hasFocus) {
      return full < _slide!.height ? 0 : clampDouble(top, 0, end);
    }
    final line = _caretLine(editable)?.translate(0, position.pixels);
    if (line == null) return clampDouble(top, 0, end);
    final fade = _marginIn(full, line.height);
    var rest = top;
    rest = math.max(rest, line.bottom + fade - full);
    rest = math.min(rest, line.top - fade);
    return clampDouble(rest, 0, end);
  }

  // Past its last line the field scrolls inside. After a change its caret is
  // brought into view in this layout, clear of the fade where there is more
  // beyond it, so the field's own reveal after the frame finds it shown. Words
  // that grew fewer under the scroll are brought back into range at once.
  void _keepInRange(RenderEditable editable) {
    final position = _position;
    if (position == null) return;
    var to = position.pixels;
    final line = _reveal ? _caretLine(editable) : null;
    if (line != null) {
      final view = position.viewportDimension;
      final fade = _marginIn(view, line.height);
      if (line.top - fade < 0) {
        to += line.top - fade;
      } else if (line.bottom + fade > view) {
        to += line.bottom + fade - view;
      }
    }
    _scrollTo(position, clampDouble(to, 0, position.maxScrollExtent));
  }

  static double _marginIn(double view, double line) =>
      clampDouble((view - line) / 2, 0, CloudySpace.fade);

  // A viewport's own correction, because no scroll notification may fire
  // inside a layout: handing the dimensions in again sends the new place once
  // the frame is done.
  void _scrollTo(ScrollPosition position, double to) {
    if (to == position.pixels) return;
    position
      ..correctBy(to - position.pixels)
      ..applyContentDimensions(
        position.minScrollExtent,
        position.maxScrollExtent,
      );
    _editable?.markNeedsPaint();
  }

  // The caret's line in the field as it scrolls now; null with no caret.
  static Rect? _caretLine(RenderEditable editable) {
    final selection = editable.selection;
    if (selection == null || !selection.isValid) return null;
    final foot = editable
        .getEndpointsForSelection(
          TextSelection.collapsed(
            offset: selection.extentOffset,
            affinity: selection.affinity,
          ),
        )
        .first
        .point;
    return Rect.fromLTRB(
      foot.dx,
      foot.dy - editable.preferredLineHeight,
      foot.dx,
      foot.dy,
    );
  }

  RenderEditable? _found;
  RenderEditable? get _editable {
    final found = _found;
    if (found != null && found.attached) return found;
    return _found = cloudyEditableIn(child);
  }

  // How the field asked for its caret to be shown while the box still grows:
  // the space it wants round the line. The list is scrolled along with the
  // height then, since it has no room yet for the line's last place.
  EdgeInsets? _asked;
  bool _soon = false;

  Rect? get _caretOnBox {
    final editable = _editable;
    final line = editable == null ? null : _caretLine(editable);
    return line?.translate(_pad.left, _pad.top - _shift);
  }

  @override
  void showOnScreen({
    RenderObject? descendant,
    Rect? rect,
    Duration duration = Duration.zero,
    Curve curve = Curves.ease,
  }) {
    if (descendant != null && _growth.held) return;
    final caret = _caretOnBox;
    if (descendant is RenderEditable &&
        rect != null &&
        caret != null &&
        _growth.moving &&
        _growth.inList) {
      final wish = MatrixUtils.transformRect(
        descendant.getTransformTo(this),
        rect,
      );
      _asked = EdgeInsets.fromLTRB(
        math.max(0, caret.left - wish.left),
        math.max(0, caret.top - wish.top),
        math.max(0, wish.right - caret.right),
        math.max(0, wish.bottom - caret.bottom),
      );
      return;
    }
    cloudyShow(
      this,
      descendant: descendant,
      rect: rect,
      duration: duration,
      curve: curve,
    );
  }

  void _revealSoon() {
    if (_soon) return;
    _soon = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _soon = false;
      final asked = _asked;
      final caret = attached ? _caretOnBox : null;
      if (asked == null || caret == null) return _asked = null;
      final moving = _growth.moving;
      if (!moving) _asked = null;
      _growth.reveal(asked.inflateRect(caret), whole: !moving);
    }, debugLabel: 'CloudyTextLines.reveal');
  }

  // What the box holds back at the start and at the end of its scroll.
  (double, double) get _hidden {
    if (_scroll.beyond?.call() case final beyond?) return beyond;
    final position = _position;
    if (position == null) return (0, 0);
    final before = math.max<double>(0, position.pixels);
    final after = math.max<double>(
      0,
      position.maxScrollExtent - position.pixels,
    );
    if (_sideways) {
      return axisDirectionIsReversed(position.axisDirection)
          ? (after, before)
          : (before, after);
    }
    final spare = math.max<double>(0, child!.size.height - _view);
    return (before + _shift, after + spare - _shift);
  }

  (double, double) _painted = (0, 0);

  // The fade opens with what lies behind it and never takes more than a third
  // of what is shown.
  (double, double) get _fades {
    final (before, after) = _hidden;
    final most = math.min(
      CloudySpace.fade,
      (_sideways ? size.width - _pad.horizontal : _view) / 3,
    );
    return (math.min(before, most), math.min(after, most));
  }

  void _scrolled() {
    if (_laying || !hasSize) return;
    _sees = _caretInSight;
    if (_fades != _painted) markNeedsPaint();
  }

  Offset get _at => Offset(_pad.left, _pad.top - _shift);

  Rect get _window => Rect.fromLTWH(
    _pad.left,
    _pad.top,
    math.max(0, size.width - _pad.horizontal),
    math.max(0, _view),
  );

  bool get _cropped => child!.size.height > _view + precisionErrorTolerance;

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    void words(PaintingContext context, Offset offset) {
      if (!_cropped) {
        _clip.layer = null;
        context.paintChild(child, offset + _at);
        return;
      }
      _clip.layer = context.pushClipRect(
        needsCompositing,
        offset,
        _window,
        (context, offset) => context.paintChild(child, offset + _at),
        oldLayer: _clip.layer,
      );
    }

    // The caret at the edge of a line stands past the words' own box.
    final area = _window.inflate(2);
    void faded(
      LayerHandle<ShaderMaskLayer> mask,
      ui.Gradient? ramp,
      PaintingContextCallback painter,
      PaintingContext context,
      Offset offset,
    ) {
      if (ramp == null) {
        mask.layer = null;
        return painter(context, offset);
      }
      final layer = (mask.layer ??= ShaderMaskLayer())
        ..shader = ramp
        ..maskRect = area.shift(offset)
        ..blendMode = BlendMode.dstIn;
      context.pushLayer(layer, painter, offset);
    }

    final (start, end) = _painted = _fades;
    final dots = _dots;
    // The dots stand for the lines below the first: what the box still shows
    // of the second one leaves while they come, before the box cuts it.
    final second = dots == null ? 0.0 : math.max<double>(0, _view - _line);
    final left = second * (1 - (dots?.shown ?? 0));
    faded(
      _mask,
      second < 0.5
          ? cloudyEdgeRamp(
              area.size,
              start,
              dots == null ? end : 0,
              sideways: _sideways,
            )
          : cloudyEdgeRamp(
              Size(area.width, area.height - second + left),
              start,
              math.max(0.5, left),
            ),
      (context, offset) => faded(
        _cut,
        dots == null || dots.room == 0
            ? null
            // The mask is 2 wider than the words at either end.
            : _roomForDots(
                area.width,
                dots.room + 2,
                dots.soft,
                dots.shown,
                dots.leads,
              ),
        words,
        context,
        offset,
      ),
      context,
      offset,
    );
    if (dots != null) {
      final painter = dots.painter;
      context.canvas.saveLayer(
        null,
        Paint()..color = Color.fromRGBO(0, 0, 0, dots.shown),
      );
      painter
        ..paint(context.canvas, offset + dots.at)
        ..dispose();
      context.canvas.restore();
    }
  }

  // Several lines closed to one end in dots, so nobody takes the first line
  // for all there is. They stand after the last of its words that leaves them
  // room, or over the end of a word that fills the box.
  ({
    TextPainter painter,
    Offset at,
    double shown,
    double room,
    double soft,
    bool leads,
  })?
  get _dots {
    final editable = _editable;
    final (before, after) = _hidden;
    if (_sideways ||
        editable == null ||
        before >= 1 ||
        after < _line / 2 ||
        (_growth.moving && (_slide == null || !_closes))) {
      return null;
    }
    final shown = clampDouble(3 - 2 * _view / _line, 0, 1);
    if (shown == 0) return null;
    final painter = TextPainter(
      text: TextSpan(text: '\u2026', style: editable.text?.style),
      textDirection: editable.textDirection,
      textScaler: editable.textScaler,
    )..layout();
    final leads = editable.textDirection == TextDirection.rtl;
    final wide = editable.size.width;
    double freeAfter(String words) {
      final foot = editable
          .getEndpointsForSelection(
            TextSelection.collapsed(
              offset: words.length,
              affinity: TextAffinity.upstream,
            ),
          )
          .first
          .point;
      return leads ? foot.dx : wide - foot.dx;
    }

    // A line that broke at a space ends with it; the dots follow the word.
    final first = editable.getLineAtOffset(const TextPosition(offset: 0));
    final line = _controller.text.substring(0, first.end).trimRight();
    var words = line;
    var free = freeAfter(words);
    while (free < painter.width) {
      final space = math.max(0, words.lastIndexOf(RegExp(r'\s')));
      final shorter = words.substring(0, space).trimRight();
      if (shorter.isEmpty) break;
      words = shorter;
      free = freeAfter(words);
    }
    final fits = free >= painter.width;
    final x = fits ? free : painter.width;
    return (
      painter: painter,
      at:
          _at +
          Offset(
            leads ? x - painter.width : wide - x,
            (_line - painter.height) / 2,
          ),
      shown: shown,
      room: words == line && fits ? 0 : x,
      soft: fits ? 0.5 : CloudySpace.beside,
      leads: leads,
    );
  }

  // Takes the last [room] of a line [wide] away for the dots, and fades what
  // is [soft] before it.
  static ui.Gradient _roomForDots(
    double wide,
    double room,
    double soft,
    double shown,
    bool leads,
  ) {
    const solid = Color(0xFF000000);
    final gone = solid.withValues(alpha: 1 - shown);
    return ui.Gradient.linear(
      leads ? Offset(wide, 0) : Offset.zero,
      leads ? Offset.zero : Offset(wide, 0),
      [solid, solid, gone, gone],
      [0, 1 - (room + soft) / wide, 1 - room / wide, 1],
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final child = this.child;
    if (child == null) return false;
    return result.addWithPaintOffset(
      offset: _at,
      position: _within(position, _window.intersect(_at & child.size)),
      hitTest: (result, at) => child.hitTest(result, position: at),
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.translateByDouble(_at.dx, _at.dy, 0, 1);

  @override
  Rect? describeApproximatePaintClip(RenderObject child) =>
      _cropped ? _window : null;

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final inner = constraints.deflate(_pad);
    final maxLines = _maxLines;
    final most = math.max(
      maxLines == null ? double.infinity : maxLines * _line,
      inner.minHeight,
    );
    final double tall;
    if (_growth.moving) {
      tall = _view;
    } else {
      final field = child!.getDryLayout(
        BoxConstraints(
          minWidth: inner.maxWidth,
          maxWidth: inner.maxWidth,
          maxHeight: math.min(most, inner.maxHeight),
        ),
      );
      tall = math.max(field.height, math.min(_minLines * _line, most));
    }
    return constraints.constrain(
      Size(
        constraints.maxWidth,
        math.min(tall, inner.maxHeight) + _pad.vertical,
      ),
    );
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      super.computeMinIntrinsicWidth(double.infinity) + _pad.horizontal;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      super.computeMaxIntrinsicWidth(double.infinity) + _pad.horizontal;

  @override
  double computeMinIntrinsicHeight(double width) =>
      computeMaxIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) => width.isFinite
      ? getDryLayout(BoxConstraints.tightFor(width: width)).height
      : _minLines * _line + _pad.vertical;

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final distance = child?.getDistanceToActualBaseline(baseline);
    return distance == null ? null : distance + _at.dy;
  }
}
