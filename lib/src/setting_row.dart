// CloudySettingRow + CloudySettingsCard: the setting row family
// (components.css "---- Setting rows ----"). A row is a label over a
// description with a control beside them; a row whose control is a switch is
// one target and draws the switch itself (Apple's UISwitch on iOS 26+, which
// takes no touch of its own). The web's card drops its padding
// for the rows because CSS can see a card's children; a Flutter row cannot see
// its siblings, so the settings card owns the flush layout, the dividers and
// the edge rows' corners.
import 'dart:math' as math;

import 'package:cloudy_xui/src/card.dart';
import 'package:cloudy_xui/src/native_control.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/slider.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/toggle.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A card holding setting rows flush: no inline padding, a `lineSoft` divider
/// between rows, and the edge rows on the card's corners. A [header] or
/// [footer] keeps the card's 20px gutter, and with either present the card
/// keeps its 20px block padding:
///
/// ```dart
/// CloudySettingsCard(
///   header: const Text('Scaling'),
///   rows: [
///     CloudySettingRow(
///       label: 'Auto-scale instances',
///       description: 'Add workers when queue depth passes 100.',
///       value: autoscale,
///       onChanged: setAutoscale,
///     ),
///   ],
/// )
/// ```
class CloudySettingsCard extends StatelessWidget {
  /// Constructs a [CloudySettingsCard].
  // ignore: unnecessary_type_name_in_constructor
  const CloudySettingsCard({
    required this.rows,
    super.key,
    this.header,
    this.footer,
  });

  /// The rows, top to bottom.
  final List<CloudySettingRow> rows;

  /// Content above the rows (a title), on the card's gutter.
  final Widget? header;

  /// Content under the rows (a save row), on the card's gutter.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final header = this.header;
    final footer = this.footer;
    const gutter = EdgeInsets.symmetric(horizontal: CloudySpace.s5);
    return CloudyCard(
      padding: header != null || footer != null
          ? const EdgeInsets.symmetric(vertical: CloudySpace.s5)
          : EdgeInsets.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (header != null) Padding(padding: gutter, child: header),
          for (var i = 0; i < rows.length; i++)
            _CloudySettingSlot(
              // The card's list matches the app's row keys, so a keyed row
              // moving to a new place keeps its state.
              key: switch (rows[i].key) {
                final Key key => ValueKey<Key>(key),
                null => null,
              },
              top: header == null && i == 0,
              bottom: footer == null && i == rows.length - 1,
              divider: i > 0,
              child: rows[i],
            ),
          if (footer != null) Padding(padding: gutter, child: footer),
        ],
      ),
    );
  }
}

/// A setting row's control slot, the web's `.setting-control .input` and
/// `.setting-control .select`. The input and the select read it themselves, as
/// the css descendant selectors do, so a wrapper around either keeps the rule;
/// stacked, the column hands the control the full row instead. Internal: the
/// package exports the families, never this scope.
class CloudySettingControlScope extends InheritedWidget {
  /// Constructs a [CloudySettingControlScope].
  // ignore: unnecessary_type_name_in_constructor
  const CloudySettingControlScope({
    required this.beside,
    required super.child,
    super.key,
  });

  /// Whether the control sits beside the text: over 768px, and a switch at
  /// every width.
  final bool beside;

  /// [width] in a row's control slot beside the text, null anywhere else.
  static double? widthOf(BuildContext context, double width) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<CloudySettingControlScope>();
    return scope != null && scope.beside ? width : null;
  }

  /// Whether a control at [context] sits in a row's control slot.
  static bool inSlot(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CloudySettingControlScope>() !=
      null;

  @override
  bool updateShouldNotify(CloudySettingControlScope oldWidget) =>
      beside != oldWidget.beside;
}

/// Where a row sits in its card: which card corners it takes and whether a
/// divider parts it from the row above (the web's `:first-child`,
/// `:last-child` and `.setting-row + .setting-row`).
class _CloudySettingSlot extends InheritedWidget {
  /// Constructs the slot a settings card hands one row.
  // ignore: unnecessary_type_name_in_constructor
  const _CloudySettingSlot({
    required this.top,
    required this.bottom,
    required this.divider,
    required super.child,
    super.key,
  });

  final bool top;
  final bool bottom;
  final bool divider;

  static _CloudySettingSlot? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_CloudySettingSlot>();

  @override
  bool updateShouldNotify(_CloudySettingSlot oldWidget) =>
      top != oldWidget.top ||
      bottom != oldWidget.bottom ||
      divider != oldWidget.divider;
}

/// One setting: a [label] over an optional [description], and with them
/// exactly one of the row's own switch ([value] + [onChanged]), a [slider] or
/// a [control].
///
/// A switch row is one target: a tap anywhere on it, Enter or Space flips the
/// switch, and it announces one switch node naming both lines; `onChanged:
/// null` disables it. The switch sits at the row's trailing end on every
/// width, centred on the text, as a phone's own settings list draws it.
///
/// A slider row draws the slider's value at the label line's trailing end on
/// a phone, when the slider draws one (its [CloudySlider.showValue]), and the
/// track under the text. Over 768px the slider takes a 200px slot beside the
/// text and draws its value beside its own track, so the label keeps the
/// whole text column.
///
/// A [slider] or [control] row hands taps to its control and reads [enabled]
/// for its text; a slider turned off on its own ([CloudySlider.enabled])
/// reads as a disabled row too, and takes the row's [enabled] through the
/// scope.
class CloudySettingRow extends StatefulWidget {
  /// Constructs a [CloudySettingRow].
  // ignore: unnecessary_type_name_in_constructor
  const CloudySettingRow({
    required this.label,
    super.key,
    this.description,
    this.value,
    this.onChanged,
    this.slider,
    this.control,
    this.enabled = true,
    this.focusNode,
    this.autofocus = false,
    this.busy = false,
  }) : assert(
         (value == null ? 0 : 1) +
                 (slider == null ? 0 : 1) +
                 (control == null ? 0 : 1) ==
             1,
         'CloudySettingRow: a row takes exactly one of a switch value, a '
         'slider or a control',
       ),
       assert(
         control is! CloudySlider,
         'CloudySettingRow: a slider goes in the slider slot, which draws its '
         'value on the label line and sizes its track',
       ),
       assert(
         value == null || enabled,
         'CloudySettingRow: a switch row disables through onChanged: null',
       ),
       assert(
         !busy || value != null,
         "CloudySettingRow: busy is a switch row's; a slider or control row "
         'holds its own',
       );

  /// The setting's name, sentence case.
  final String label;

  /// One line on what the setting does.
  final String? description;

  /// The switch state of a switch row. Null selects a [slider] or [control]
  /// row.
  final bool? value;

  /// Invoked with the flipped value on a switch row. Null disables the row,
  /// unless [busy].
  final ValueChanged<bool>? onChanged;

  /// The slider of a slider row. Its value, through its own
  /// [CloudySlider.format] and [CloudySlider.showValue], draws once: at the
  /// label line's trailing end on a phone, beside its track over 768px.
  final CloudySlider? slider;

  /// The control of a non-switch row: a `CloudyInput` takes the web's 160px
  /// floor, a `CloudySelect` 200px (more for a longer option), wrapped or
  /// not; any other control keeps its own size. Under 768px an input or a
  /// drawn select fills the row. On iOS 26+ the select is Apple's button at
  /// its own width: at the 200px slot's trailing end beside the text, under
  /// the label at its start stacked.
  final Widget? control;

  /// Whether a [slider] or [control] row's control can act. Off drops the
  /// hover, steps the row's text to `textDisabled` and turns a hosted
  /// [slider] off ([CloudySlider.enabled]). A slider off on its own reads the
  /// row as off too.
  final bool enabled;

  /// The focus node a switch row wires keyboard activation onto. One is
  /// created and disposed when null.
  final FocusNode? focusNode;

  /// Whether a switch row requests focus on mount.
  final bool autofocus;

  /// Whether a switch row's request is still running, as
  /// [CloudyToggle.busy]: a tap anywhere on the row, Enter, Space and a
  /// screen reader's tap flip nothing, while the row keeps its Tab stop, its
  /// focus, its enabled colours (the switch, the label and the description)
  /// and an enabled node. A switch row's alone. Outranks a null [onChanged].
  final bool busy;

  @override
  State<CloudySettingRow> createState() => _CloudySettingRowState();
}

class _CloudySettingRowState extends State<CloudySettingRow> {
  FocusNode? _ownNode;
  bool _hovered = false;
  // The row reshapes around its control (beside the text or stacked, under a
  // divider or not); the key carries the control's state, an input's text and
  // focus, across each reshape, as the web's one DOM node does.
  final GlobalKey _control = GlobalKey();

  bool get _switch => widget.value != null;

  // A busy switch row looks and reads enabled, as a busy button does.
  bool get _enabled => _switch
      ? widget.onChanged != null || widget.busy
      : widget.enabled && (widget.slider?.enabled ?? true);

  FocusNode get _focusNode => widget.focusNode ?? (_ownNode ??= FocusNode());

  @override
  void dispose() {
    _ownNode?.dispose();
    super.dispose();
  }

  void _setHovered(bool value) {
    if (_hovered != value) setState(() => _hovered = value);
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final slot = _CloudySettingSlot.maybeOf(context);
    if (!_switch) {
      final row = _body(context, p, slot, hovered: _hovered && _enabled);
      if (!_enabled) return row;
      return MouseRegion(
        onEnter: (_) => _setHovered(true),
        onExit: (_) => _setHovered(false),
        child: row,
      );
    }
    final description = widget.description;
    final semanticLabel = description == null
        ? widget.label
        : '${widget.label}\n$description';
    final onChanged = widget.onChanged;
    return CloudyNativeSwitchover(
      builder: (context, {required native}) => CloudyPress(
        onPressed: onChanged == null
            ? null
            : () => cloudyToggleFlip(context, onChanged, value: widget.value!),
        busy: widget.busy,
        focusNode: _focusNode,
        autofocus: widget.autofocus,
        semanticLabel: semanticLabel,
        // The web's press block names .btn and .tab-box only: the row gets no
        // jelly press, and it announces the switch's state, not a button.
        squash: false,
        button: false,
        toggled: widget.value,
        builder:
            (context, {required hovered, required pressed, required focused}) =>
                _body(
                  context,
                  p,
                  slot,
                  hovered: hovered,
                  fadeText: true,
                  // Apple's switch shows the row's state; the row stays the
                  // one target and the one screen-reader element, so the
                  // switch takes no touch of its own.
                  control: native
                      ? IgnorePointer(
                          child: CloudyNativeControl<bool>(
                            kind: CloudyNativeSwitch(
                              value: widget.value!,
                              enabled: _enabled,
                              busy: widget.busy,
                              label: semanticLabel,
                            ),
                            onChanged: null,
                            focused: focused,
                          ),
                        )
                      : CloudyToggleTrack(
                          value: widget.value!,
                          enabled: _enabled,
                          focused: focused,
                        ),
                ),
      ),
    );
  }

  Widget _body(
    BuildContext context,
    CloudyPalette p,
    _CloudySettingSlot? slot, {
    required bool hovered,
    bool fadeText = false,
    Widget? control,
  }) {
    // The web's `@media (max-width: 768px)`, inclusive. A switch is as
    // narrow on a phone as beside the text, so it trails there too.
    final beside = _switch || MediaQuery.sizeOf(context).width > 768;
    final slider = widget.slider;
    final description = widget.description;
    // One screen-reader element per row, as a switch row: the slider's own
    // node names both lines, so the row's texts stay out of the tree.
    final slotted = CloudySettingControlScope(
      key: _control,
      beside: beside,
      child:
          control ??
          (slider == null
              ? widget.control!
              : CloudySliderRowScope(
                  name: description == null
                      ? widget.label
                      : '${widget.label}\n$description',
                  drawsValue: !beside,
                  enabled: widget.enabled,
                  child: slider,
                )),
    );
    // One tone for every line when off: size and weight already carry the
    // hierarchy, so the colour says only "off".
    final labelStyle = CloudyType.base.copyWith(
      height: 1.3,
      color: _enabled ? p.text2 : p.textDisabled,
    );
    // A switch row's state change fades every colour it moves; a control or
    // slider row keeps its lines as the web draws them.
    Widget line(String text, TextStyle style) => fadeText
        ? _TintText(
            colour: style.color!,
            builder: (colour) =>
                Text(text, style: style.copyWith(color: colour)),
          )
        : Text(text, style: style);
    final name = ExcludeSemantics(
      excluding: slider != null,
      child: line(
        widget.label,
        labelStyle.copyWith(fontWeight: CloudyType.w500),
      ),
    );
    // On a phone the value takes the label line's trailing end. A line too
    // narrow for both (a long formatter at a large text scale) drops the
    // value to its own line under the label instead of overflowing, still
    // ending on the content's trailing edge. Over 768px the slider draws the
    // value beside its own track and the label line is the label alone.
    final value = slider == null || !slider.showValue
        ? null
        : CloudySliderValue(
            slider: slider,
            textKey: const ValueKey('cloudySettingValue'),
            style: labelStyle.copyWith(fontFeatures: CloudyType.tnum),
          );
    final label = value == null || beside
        ? name
        : _SliderLabelLine(
            spacing: CloudySpace.s3,
            runSpacing: CloudySpace.s1,
            textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
            children: [name, value],
          );
    final desc = description == null
        ? null
        : ExcludeSemantics(
            excluding: slider != null,
            child: line(
              description,
              CloudyType.sm.copyWith(
                height: 1.55,
                color: _enabled ? p.text3 : p.textDisabled,
              ),
            ),
          );
    final Widget content;
    if (!beside) {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          label,
          if (desc != null) ...[const SizedBox(height: CloudySpace.s3), desc],
          const SizedBox(height: CloudySpace.s3),
          slotted,
        ],
      );
    } else {
      content = Row(
        children: [
          Expanded(
            child: Column(
              key: const ValueKey('cloudySettingText'),
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                label,
                if (desc != null) ...[
                  const SizedBox(height: CloudySpace.s1),
                  desc,
                ],
              ],
            ),
          ),
          const SizedBox(width: CloudySpace.s6),
          // A slider fills what it is given, so beside the text it takes the
          // select's slot: a defined track, the rest left to the text.
          if (slider == null) slotted else SizedBox(width: 200, child: slotted),
        ],
      );
    }
    const r = Radius.circular(CloudyRadii.r2);
    final top = slot?.top ?? false ? r : Radius.zero;
    final bottom = slot?.bottom ?? false ? r : Radius.zero;
    final surface = AnimatedContainerPreserved(
      key: const ValueKey('cloudySettingSurface'),
      duration: CloudyMotion.tint,
      curve: CloudyMotion.standard,
      decoration: BoxDecoration(
        color: hovered ? p.surface2 : const Color(0x00000000),
        borderRadius: BorderRadius.only(
          topLeft: top,
          topRight: top,
          bottomLeft: bottom,
          bottomRight: bottom,
        ),
      ),
      padding: const EdgeInsets.symmetric(
        vertical: CloudySpace.s4,
        horizontal: CloudySpace.s5,
      ),
      child: content,
    );
    if (!(slot?.divider ?? false)) return surface;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ColoredBox(
          key: const ValueKey('cloudySettingDivider'),
          color: p.lineSoft,
          child: const SizedBox(height: 1),
        ),
        surface,
      ],
    );
  }
}

/// A row's line colour on the tint clock: a state change that moves the line
/// (disabled to enabled, or across a busy spell) fades as the track's fill
/// does, never cutting.
class _TintText extends StatelessWidget {
  /// Constructs the fade: [builder] receives the colour this frame holds.
  // ignore: unnecessary_type_name_in_constructor
  const _TintText({required this.colour, required this.builder});

  /// The colour the line rests at once the fade lands.
  final Color colour;

  /// Builds the line in the colour this frame holds.
  final Widget Function(Color colour) builder;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilderPreserved<Color?>(
    tween: ColorTween(end: colour),
    duration: CloudyMotion.tint,
    curve: CloudyMotion.standard,
    builder: (context, value, _) => builder(value!),
  );
}

/// A phone slider row's label line: the label at the leading end and the
/// value at the trailing one while both fit on a line; a value too wide to
/// sit beside the label drops under it and keeps the trailing end, where a
/// [Wrap] would start a lone run at the leading one. A render object rather
/// than a [Wrap] for that placement, and rather than a [Row] because the
/// golden groups size a scenario by its intrinsics.
class _SliderLabelLine extends MultiChildRenderObjectWidget {
  /// Constructs the line: the label, then the value.
  // ignore: unnecessary_type_name_in_constructor
  const _SliderLabelLine({
    required this.spacing,
    required this.runSpacing,
    required this.textDirection,
    required super.children,
  });

  /// The gap between the label and the value on one line.
  final double spacing;

  /// The gap between the two lines a dropped value takes.
  final double runSpacing;

  /// Which visual end the label leads at: the value takes the other.
  final TextDirection textDirection;

  @override
  _RenderSliderLabelLine createRenderObject(BuildContext context) =>
      _RenderSliderLabelLine(spacing, runSpacing, textDirection);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSliderLabelLine renderObject,
  ) {
    renderObject
      ..spacing = spacing
      ..runSpacing = runSpacing
      ..textDirection = textDirection;
  }
}

class _SliderLabelLineParentData extends ContainerBoxParentData<RenderBox>;

class _RenderSliderLabelLine extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _SliderLabelLineParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _SliderLabelLineParentData> {
  /// Constructs the line.
  // ignore: unnecessary_type_name_in_constructor
  _RenderSliderLabelLine(this._spacing, this._runSpacing, this._textDirection);

  double _spacing;
  double _runSpacing;
  TextDirection _textDirection;

  double get spacing => _spacing;

  set spacing(double value) {
    if (value == _spacing) return;
    _spacing = value;
    markNeedsLayout();
  }

  double get runSpacing => _runSpacing;

  set runSpacing(double value) {
    if (value == _runSpacing) return;
    _runSpacing = value;
    markNeedsLayout();
  }

  TextDirection get textDirection => _textDirection;

  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _SliderLabelLineParentData) {
      child.parentData = _SliderLabelLineParentData();
    }
  }

  RenderBox get _name => firstChild!;

  RenderBox get _value => lastChild!;

  @override
  double computeMinIntrinsicWidth(double height) => math.max(
    _name.getMinIntrinsicWidth(height),
    _value.getMinIntrinsicWidth(height),
  );

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _name.getMaxIntrinsicWidth(height) +
      _spacing +
      _value.getMaxIntrinsicWidth(height);

  // Whether the value sits on the label's line at [width], as the Wrap put
  // its runs: the label's and the value's natural widths, the value no wider
  // than the line.
  bool _beside(double width) =>
      _name.getMaxIntrinsicWidth(double.infinity) +
          _spacing +
          math.min(_value.getMaxIntrinsicWidth(double.infinity), width) <=
      width;

  double _intrinsicHeight(double width, double Function(RenderBox, double) of) {
    if (!width.isFinite || _beside(width)) {
      return math.max(of(_name, width), of(_value, width));
    }
    return of(_name, width) + _runSpacing + of(_value, width);
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _intrinsicHeight(width, (child, w) => child.getMinIntrinsicHeight(w));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _intrinsicHeight(width, (child, w) => child.getMaxIntrinsicHeight(w));

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final width = constraints.maxWidth;
    // A shrink-wrapping parent leaves no width to fill: the runs sit beside
    // each other at their natural size, as `performLayout` lays them there.
    if (!width.isFinite) {
      return constraints.constrain(
        Size(
          _name.getMaxIntrinsicWidth(double.infinity) +
              _spacing +
              _value.getMaxIntrinsicWidth(double.infinity),
          math.max(
            _name.getMaxIntrinsicHeight(double.infinity),
            _value.getMaxIntrinsicHeight(double.infinity),
          ),
        ),
      );
    }
    return constraints.constrain(
      Size(
        width,
        _intrinsicHeight(width, (child, w) => child.getMaxIntrinsicHeight(w)),
      ),
    );
  }

  // The line's baseline is its label's, at the place the layout put it, so a
  // baseline-aligned parent lines up on the setting's name.
  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final name = _name;
    final distance = name.getDistanceToActualBaseline(baseline);
    if (distance == null) return null;
    return distance +
        (name.parentData! as _SliderLabelLineParentData).offset.dy;
  }

  @override
  double? computeDryBaseline(
    covariant BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final name = _name;
    final width = constraints.maxWidth;
    final nameBaseline = name.getDryBaseline(
      width.isFinite
          ? BoxConstraints(maxWidth: width, maxHeight: constraints.maxHeight)
          : BoxConstraints(maxHeight: constraints.maxHeight),
      baseline,
    );
    if (nameBaseline == null) return null;
    if (width.isFinite && !_beside(width)) return nameBaseline;
    final nameHeight = name.getMaxIntrinsicHeight(width);
    final height = math.max(nameHeight, _value.getMaxIntrinsicHeight(width));
    return nameBaseline + (height - nameHeight) / 2;
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final name = _name;
    final value = _value;
    final ltr = _textDirection == TextDirection.ltr;
    // A shrink-wrapping parent leaves no width to fill: the runs sit beside
    // each other and the line is their width.
    if (!width.isFinite) {
      name.layout(constraints.loosen(), parentUsesSize: true);
      value.layout(constraints.loosen(), parentUsesSize: true);
      size = constraints.constrain(
        Size(
          name.size.width + _spacing + value.size.width,
          math.max(name.size.height, value.size.height),
        ),
      );
      (name.parentData! as _SliderLabelLineParentData).offset = Offset(
        ltr ? 0 : size.width - name.size.width,
        (size.height - name.size.height) / 2,
      );
      (value.parentData! as _SliderLabelLineParentData).offset = Offset(
        ltr ? size.width - value.size.width : 0,
        (size.height - value.size.height) / 2,
      );
      return;
    }
    value.layout(
      BoxConstraints(maxWidth: width, maxHeight: constraints.maxHeight),
      parentUsesSize: true,
    );
    name.layout(
      BoxConstraints(maxWidth: width, maxHeight: constraints.maxHeight),
      parentUsesSize: true,
    );
    final beside = name.size.width + _spacing + value.size.width <= width;
    final height = beside
        ? math.max(name.size.height, value.size.height)
        : name.size.height + _runSpacing + value.size.height;
    size = constraints.constrain(Size(width, height));
    (name.parentData! as _SliderLabelLineParentData).offset = Offset(
      ltr ? 0 : size.width - name.size.width,
      beside ? (size.height - name.size.height) / 2 : 0,
    );
    (value.parentData! as _SliderLabelLineParentData).offset = Offset(
      ltr ? size.width - value.size.width : 0,
      beside
          ? (size.height - value.size.height) / 2
          : name.size.height + _runSpacing,
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}
