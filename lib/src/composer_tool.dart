// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyComposerTool, a button in the second row of a typing box, and how the
// box draws it.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/choices.dart';
import 'package:cloudy_xui/src/control_paint.dart';
import 'package:cloudy_xui/src/icon.dart' show CloudyIcon;
import 'package:cloudy_xui/src/letters.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/select.dart' show CloudySelectOption;
import 'package:cloudy_xui/src/strength.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:cloudy_xui/src/words.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A button in the second row of a `CloudyComposer`: a model, a permission
/// mode, a folder, an account.
///
/// Its drawing stands before its name. With [atRest] the drawing alone stays in
/// the one row of the closed box, for what has to be known before the box is
/// opened.
@immutable
class CloudyComposerTool {
  /// The tool called [label].
  const CloudyComposerTool({
    required this.label,
    required this.onPressed,
    this.mark,
    this.bare = false,
    this.atRest = false,
    this.tone = CloudyTone.plain,
    this.expanded,
    this.id,
    this.semanticLabel,
  }) : assert(
         mark != null || (!bare && !atRest),
         'CloudyComposerTool: without its name a tool needs a mark.',
       );

  /// What it is set to: 'Opus', 'web-shop'. Drawn beside [mark], cut with dots
  /// where the row has no room for it.
  final String label;

  /// What a screen reader says; null is [label].
  final String? semanticLabel;

  /// Runs on a press; null switches it off.
  final VoidCallback? onPressed;

  /// Its drawing, 18 px: an icon, or a painter that takes its colour from the
  /// [IconTheme]. An icon leaves its room to a [label] that would be cut beside
  /// it; bars, a ring, a picture say something and stay.
  final Widget? mark;

  /// Whether the drawing stands alone and [label] is only said.
  final bool bare;

  /// Whether the drawing stays in sight while the box is closed.
  final bool atRest;

  /// What it warns of: [CloudyTone.needsYou] for a mode that lets everything
  /// through, [CloudyTone.stopped] for a folder that is gone. A tool that warns
  /// lies on its tone, open and closed.
  final CloudyTone tone;

  /// Whether the list or the menu it opens is open, for a screen reader; null
  /// for a tool that opens none.
  final bool? expanded;

  /// See [CloudyPressable.id]: what a menu grows out of.
  final Object? id;

  /// Whether it lies on a tone that warns.
  bool get warns => tone == CloudyTone.needsYou || tone == CloudyTone.stopped;
}

/// A tool that picks one of several: it hands over the [options] and hears the
/// pick, and the box does the rest.
///
/// A press grows the box into the list. What is picked there stands in the box
/// at once, a light glides to it, and once it has arrived the list goes back
/// into the box. The tool shows the picked option's label and its drawing.
///
/// ```dart
/// CloudyComposerPick<Model>(
///   name: 'Model',
///   value: model,
///   onChanged: (next) => setState(() => model = next),
///   atRest: true,
///   options: const [
///     CloudySelectOption(
///       value: Model.opus,
///       label: 'Opus',
///       note: 'Best for hard work',
///       leading: CloudyStrength(3),
///     ),
///     CloudySelectOption(
///       value: Model.haiku,
///       label: 'Haiku',
///       note: 'Fastest, for small jobs',
///       leading: CloudyStrength(1),
///     ),
///   ],
/// )
/// ```
class CloudyComposerPick<T> extends CloudyComposerTool {
  /// Picks one of [options].
  CloudyComposerPick({
    required this.name,
    required this.value,
    required this.options,
    required this.onChanged,
    this.notesAtEnd = true,
    Widget? mark,
    super.bare,
    super.atRest,
    super.tone,
    Object? id,
  }) : super(
         label: _picked(value, options)?.label ?? name,
         semanticLabel: switch (_picked(value, options)) {
           final picked? => '$name, ${picked.label}',
           null => name,
         },
         mark: mark ?? _picked(value, options)?.leading,
         onPressed: null,
         id: id ?? name,
       );

  static CloudySelectOption<T>? _picked<T>(
    T? value,
    List<CloudySelectOption<T>> options,
  ) => options.where((option) => option.value == value).firstOrNull;

  /// What is picked: 'Model'. The tool says it while nothing is, and a screen
  /// reader calls the list by it.
  final String name;

  /// The picked option's value; null while none is.
  final T? value;

  /// The options, top to bottom.
  final List<CloudySelectOption<T>> options;

  /// Told the value of an option a person picks, the picked one included. Null
  /// switches the tool off.
  final ValueChanged<T>? onChanged;

  /// See [CloudyChoices.notesAtEnd].
  final bool notesAtEnd;

  /// Its list, which runs [onSeen] once a pick has been seen. Internal: the box
  /// builds it.
  Widget list({required VoidCallback onSeen}) => CloudyChoices<T>(
    value: value,
    options: options,
    onChanged: onChanged,
    semanticLabel: name,
    notesAtEnd: notesAtEnd,
    onSeen: onSeen,
  );

  /// The button of it, which runs [open]. Internal: the box draws it.
  CloudyComposerTool button({
    required VoidCallback open,
    required bool expanded,
  }) => CloudyComposerTool(
    label: label,
    semanticLabel: semanticLabel,
    mark: mark,
    bare: bare,
    atRest: atRest,
    tone: tone,
    id: id,
    expanded: expanded,
    onPressed: onChanged == null ? null : open,
  );
}

/// The width of a tool whose name is cut to fit [wide]: one with no room for a
/// few letters is its drawing alone, and gets there without a jump. Internal.
double cloudyToolWidth(double wide) {
  const least = _RenderFace._leastNamed;
  return wide >= least
      ? wide
      : math.max(CloudyControls.button, least - (least - wide) * 3);
}

/// Whether the drawing of [tool] says nothing its name does not, and leaves its
/// room, [cloudyMarkRoom], to a name that would be cut. Internal.
bool cloudyGivesWay(CloudyComposerTool tool) =>
    tool.mark is CloudyIcon && !tool.bare && !tool.atRest && !tool.warns;

/// See [cloudyGivesWay]. Internal.
const double cloudyMarkRoom =
    _RenderFace._side + _Face.markSize + _RenderFace._gap - CloudySpace.inset;

/// The least width of a tool whose cut name can still be read. Internal.
const double cloudyLeastRead = 76;

/// [tool] as the box draws it, its name and its tile coming with [seen].
/// Internal.
class CloudyToolButton extends StatefulWidget {
  /// The button of [tool].
  const CloudyToolButton({required this.tool, required this.seen, super.key});

  /// What it is.
  final CloudyComposerTool tool;

  /// How much of the second row shows.
  final ValueListenable<double> seen;

  @override
  State<CloudyToolButton> createState() => _CloudyToolButtonState();
}

class _CloudyToolButtonState extends State<CloudyToolButton>
    with TickerProviderStateMixin {
  // Whether the tile is all there. Until then the face draws it, coming up;
  // from then on it is the press's own, which sinks and changes its tone.
  late bool _lies = widget.seen.value >= 1;

  @override
  void initState() {
    super.initState();
    widget.seen.addListener(_look);
  }

  @override
  void didUpdateWidget(CloudyToolButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    final (old, now) = (oldWidget.tool, widget.tool);
    if (old.tone != now.tone ||
        (old.label != now.label && _another(old.mark, now.mark))) {
      _turns++;
    }
    if (identical(oldWidget.seen, widget.seen)) return;
    oldWidget.seen.removeListener(_look);
    widget.seen.addListener(_look);
    _lies = widget.seen.value >= 1;
  }

  // Whether [now] takes the place of [old]: the same icon stays, and bars go up
  // and down by themselves.
  static bool _another(Widget? old, Widget? now) => switch ((old, now)) {
    (CloudyIcon(icon: final was), CloudyIcon(:final icon)) => was != icon,
    (CloudyStrength(), CloudyStrength()) => false,
    _ => !identical(old, now),
  };

  // How often the drawing has become another one, or taken another ink.
  int _turns = 0;

  void _look() {
    final lies = widget.seen.value >= 1;
    if (lies != _lies) setState(() => _lies = lies);
  }

  @override
  void dispose() {
    widget.seen.removeListener(_look);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final tool = widget.tool;
    final fills = CloudyToneFills.of(tool.tone, p, nested: true);
    final ink = switch (tool.tone) {
      CloudyTone.needsYou => p.warning,
      CloudyTone.stopped => p.dangerText,
      _ => p.text3,
    };
    final tile = tool.warns || (!tool.bare && _lies);
    final mark = tool.mark;
    return CloudyPressable(
      onPressed: tool.onPressed,
      semanticLabel: tool.semanticLabel ?? tool.label,
      expanded: tool.expanded,
      id: tool.id,
      fill: tile ? fills.rest : null,
      pressedFill: tile ? fills.up : null,
      child: CloudyToneFade(
        state: tool.tone,
        // Where it had no tile the box's own ground fades off the new one.
        tone: (fill: tile ? fills.rest : p.surface1, ink: ink),
        corners: CloudyRadii.allNested,
        inks: false,
        child: _Face(
          seen: widget.seen,
          tile: tile || tool.bare ? null : fills.rest,
          direction: Directionality.of(context),
          givesWay: cloudyGivesWay(tool),
          mark: mark == null
              ? null
              : SizedBox.square(
                  dimension: _Face.markSize,
                  child: Center(
                    child: CloudySwap(
                      state: _turns,
                      inTurn: true,
                      grows: true,
                      focus: false,
                      child: IconTheme(
                        data: IconThemeData(color: ink, size: _Face.markSize),
                        child: mark,
                      ),
                    ),
                  ),
                ),
          label: tool.bare
              ? null
              : CloudyLetters(
                  style: CloudyType.word,
                  child: CloudyWords(
                    tool.label,
                    vsync: this,
                    glidesWidth: true,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: CloudyType.word.copyWith(
                      color: tool.warns ? ink : p.text2,
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

enum _Seat { mark, label }

/// The drawing and the name on their tile. It is as wide as the least width it
/// is given and cuts the name for the most, so a tile that grows lays its name
/// out once.
class _Face extends SlottedMultiChildRenderObjectWidget<_Seat, RenderBox> {
  const _Face({
    required this.seen,
    required this.tile,
    required this.direction,
    required this.givesWay,
    required this.mark,
    required this.label,
  });

  static const double markSize = 18;

  /// Whether [mark] says nothing the name does not: it leaves its room to a
  /// name that is cut beside it.
  final bool givesWay;

  final ValueListenable<double> seen;
  final Color? tile;
  final TextDirection direction;
  final Widget? mark;
  final Widget? label;

  @override
  Iterable<_Seat> get slots => _Seat.values;

  @override
  Widget? childForSlot(_Seat slot) => switch (slot) {
    _Seat.mark => mark,
    _Seat.label => label,
  };

  @override
  _RenderFace createRenderObject(BuildContext context) =>
      _RenderFace(seen)..take(tile, direction, givesWay: givesWay);

  @override
  void updateRenderObject(BuildContext context, _RenderFace renderObject) =>
      renderObject
        ..seen = seen
        ..take(tile, direction, givesWay: givesWay);
}

class _RenderFace extends RenderBox
    with SlottedContainerRenderObjectMixin<_Seat, RenderBox> {
  _RenderFace(this._seen);

  ValueListenable<double> _seen;
  // Written by the widget alone, which never reads it back.
  // ignore: avoid_setters_without_getters
  set seen(ValueListenable<double> value) {
    if (identical(value, _seen)) return;
    if (attached) {
      _seen.removeListener(markNeedsPaint);
      value.addListener(markNeedsPaint);
    }
    _seen = value;
    markNeedsPaint();
  }

  Color? _tile;
  TextDirection _direction = TextDirection.ltr;

  // Whether the drawing leaves its room to a name that is too long for it, and
  // whether it does now.
  bool _givesWay = false;
  bool _yields = false;

  void take(Color? tile, TextDirection direction, {required bool givesWay}) {
    if (direction != _direction || givesWay != _givesWay) markNeedsLayout();
    if (tile != _tile) markNeedsPaint();
    _tile = tile;
    _direction = direction;
    _givesWay = givesWay;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _seen.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _seen.removeListener(markNeedsPaint);
    super.detach();
  }

  RenderBox? get _mark => childForSlot(_Seat.mark);
  RenderBox? get _label => childForSlot(_Seat.label);

  static const double _side = (CloudyControls.button - _Face.markSize) / 2;
  static const double _gap = CloudySpace.nested;

  // Fewer letters than this say nothing.
  static const double _leastLabel = 28;

  // A name alone is worth more than its drawing from here on.
  static const double _leastAlone = 40;

  // The least width of a drawing with its name.
  static const double _leastNamed =
      _side + _Face.markSize + _gap + _leastLabel + CloudySpace.inset;

  // What stands beside the name.
  double get _round =>
      (_mark == null ? CloudySpace.inset : _side + _Face.markSize + _gap) +
      CloudySpace.inset;

  // How much of the name shows: the last letters go softly.
  double _named = 0;

  double _want(double Function(RenderBox label) wide) {
    final label = _label;
    return label == null ? CloudyControls.button : _round + wide(label);
  }

  @override
  double computeMinIntrinsicWidth(double height) => CloudyControls.button;

  @override
  double computeMaxIntrinsicWidth(double height) => math.max(
    CloudyControls.button,
    _want((label) => label.getMaxIntrinsicWidth(double.infinity)),
  );

  @override
  double computeMinIntrinsicHeight(double width) => math.max(
    CloudyControls.button,
    (_label?.getMinIntrinsicHeight(double.infinity) ?? 0) + _gap,
  );

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final wide = math.max(CloudyControls.button, constraints.minWidth);
    return constraints.constrain(Size(wide, computeMinIntrinsicHeight(wide)));
  }

  @override
  void performLayout() {
    _mark?.layout(const BoxConstraints(), parentUsesSize: true);
    final label = _label;
    final most = constraints.maxWidth;
    _yields =
        _givesWay &&
        label != null &&
        most - 2 * CloudySpace.inset >= _leastAlone &&
        label.getMaxIntrinsicWidth(double.infinity) > most - _round;
    final alone = _mark == null || _yields;
    final round = alone ? 2 * CloudySpace.inset : _round;
    final room = most - round;
    _named = alone ? 1 : ((room - _leastLabel) / _gap).clamp(0.0, 1.0);
    label?.layout(
      BoxConstraints(maxWidth: math.max(0, room)),
      parentUsesSize: true,
    );
    size = constraints.constrain(
      Size(
        math.max(CloudyControls.button, constraints.minWidth),
        math.max(CloudyControls.button, (label?.size.height ?? 0) + _gap),
      ),
    );
    void put(RenderBox child, double start) =>
        (child.parentData! as BoxParentData).offset = Offset(
          _direction == TextDirection.ltr
              ? start
              : size.width - start - child.size.width,
          (size.height - child.size.height) / 2,
        );
    if (_mark case final mark?) put(mark, _side);
    if (label != null) {
      put(label, alone ? CloudySpace.inset : round - CloudySpace.inset);
    }
  }

  final LayerHandle<ClipRRectLayer> _clip = LayerHandle<ClipRRectLayer>();

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final share = _seen.value;
    final tile = _tile;
    final shape = CloudyRadii.allNested.toRRect(Offset.zero & size);
    if (tile != null && share > 0) {
      context.canvas.drawRRect(
        shape.shift(offset),
        Paint()..color = tile.withValues(alpha: tile.a * share),
      );
    }
    void paintSeat(PaintingContext context, Offset offset, RenderBox child) =>
        context.paintChild(
          child,
          offset + (child.parentData! as BoxParentData).offset,
        );
    if (_mark case final mark? when !_yields) paintSeat(context, offset, mark);
    final label = _label;
    final named = share * _named;
    if (label == null || named == 0) {
      _clip.layer = null;
      return;
    }
    if (named == 1) {
      _clip.layer = null;
      return paintSeat(context, offset, label);
    }
    // A layer of its own, as the one that fades in it: a clip of the canvas
    // would not hold that.
    _clip.layer = context.pushClipRRect(
      true,
      offset,
      Offset.zero & size,
      shape,
      (context, offset) => context.pushOpacity(
        offset,
        (named * 255).round(),
        (context, offset) => paintSeat(context, offset, label),
      ),
      oldLayer: _clip.layer,
    );
  }

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final at = (child.parentData! as BoxParentData).offset;
    transform.translateByDouble(at.dx, at.dy, 0, 1);
  }
}
