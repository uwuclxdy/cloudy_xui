// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySegmented: the boxed segmented control (components.css
// "---- Tabs (boxed segmented control) ----"). A well track (r1 radius, 3px
// padding, 2px gaps) holds the segments; one surface1 ink pill (the lit edge
// plus a small contact shadow) sits behind them, laid out from the segments'
// live rects every layout and sliding between them over --dur-slide on the
// slide curve on a selection change; reduced motion lands it at once
// (`.tabs-boxed-ink { transition: opacity }`). Each segment is a tab-box:
// transparent at rest in text3, surface2 + text2 on hover, text over the pill
// when selected, the jelly press from the shared CloudyPress. On iOS 26+ the
// control is Apple's UISegmentedControl (native_control.dart).
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/menu.dart';
import 'package:cloudy_xui/src/native_control.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/setting_row.dart'
    show CloudySettingSlotContent, cloudyJoinSlot, cloudyLeaveSlot;
import 'package:cloudy_xui/src/spring.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The resolved colours for one segment. `fill` is the segment's own fill as
/// painted (transparent where the ink pill or the track shows through); `label`
/// is the text colour.
typedef CloudySegmentColors = ({Color fill, Color label});

/// Resolves a segment's (fill, label) for a state. The web's cascade:
/// `.tab-box` rests transparent in `text3`, `.tab-box:hover` fills `surface2`
/// in `text2`, and `.tab-box.active` paints `text` over the ink pill's
/// `surface1` (the segment itself is transparent once the pill exists).
CloudySegmentColors cloudySegmentColors(
  CloudyPalette p, {
  required bool selected,
  required bool hovered,
}) {
  if (selected) return (fill: Colors.transparent, label: p.text);
  if (hovered) return (fill: p.surface2, label: p.text2);
  return (fill: Colors.transparent, label: p.text3);
}

/// One widget for the boxed segmented control: a list of segments, one
/// selected, the ink pill sliding between them.
///
/// The control is one Tab stop, the selected segment. While focus is in the
/// control, every pick (a key, a tap, a screen reader's tap) moves focus onto
/// the picked segment; with focus elsewhere, a pick leaves it there. From a
/// focused segment the arrows pick the next segment and wrap at the ends:
/// ArrowRight the one drawn on the right and ArrowLeft the one drawn on the
/// left, under right-to-left text too, ArrowDown the next index and ArrowUp
/// the previous one. Home and End pick the first and the last segment. A
/// held key's repeats keep stepping. With Alt, Control or Meta held, these
/// keys pass up. As a [CloudyMenu] anchor, ArrowDown and ArrowUp are the
/// menu's, which opens on them, and so are Home and End while it is open
/// (on the drawn menu they reach its rows); ArrowRight and ArrowLeft, and
/// Home and End while it is closed, stay the control's.
class CloudySegmented extends StatefulWidget {
  /// Constructs a [CloudySegmented].
  // ignore: unnecessary_type_name_in_constructor
  const CloudySegmented({
    required this.segments,
    required this.selectedIndex,
    required this.onSelected,
    super.key,
    this.autofocus = false,
  }) : assert(segments.length > 0, 'CloudySegmented: segments is empty'),
       assert(
         selectedIndex >= 0 && selectedIndex < segments.length,
         'CloudySegmented: selectedIndex is outside the segments',
       );

  /// The segment labels, sentence case.
  final List<String> segments;

  /// The index of the selected segment.
  final int selectedIndex;

  /// Invoked with the picked index on a tap, Enter, Space, an arrow, Home, or
  /// End. The control shows [selectedIndex] until the app passes the pick
  /// back.
  final ValueChanged<int> onSelected;

  /// Whether the selected segment requests focus on mount.
  final bool autofocus;

  @override
  State<CloudySegmented> createState() => _CloudySegmentedState();
}

class _CloudySegmentedState extends State<CloudySegmented>
    with SingleTickerProviderStateMixin {
  // The web's track padding and gap, and the segment padding (components.css
  // "---- Tabs (boxed segmented control) ----").
  static const double _trackPad = 3;
  static const double _gap = 2;
  static const double _padY = 6;
  static const double _padX = 12;

  late List<FocusNode> _focusNodes;
  late final AnimationController _slideController;
  late final CurvedAnimation _slideCurve;

  // The web label is `500 var(--t-2)/1.2 var(--font-sans)`.
  TextStyle get _labelStyle =>
      CloudyType.sm.copyWith(fontWeight: CloudyType.w500, height: 1.2);

  // The web's segment grows with its label: the 6px vertical padding holds at
  // every text scale (components.css `.tab-box { padding: 6px 12px }`). A
  // touch platform keeps that size, and a finger reaches a segment through
  // the touch floor around it.
  double get _segmentHeight {
    final scale = MediaQuery.textScalerOf(context).scale(_labelStyle.fontSize!);
    return scale * _labelStyle.height! + _padY * 2;
  }

  // The titles as last built, so a list the app edits in place still reads
  // as new, and an equal new list keeps the one native already shows.
  late List<String> _segments;

  // The row slot this control joined as one that needs the width.
  CloudySettingSlotContent? _slot;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _slot = cloudyJoinSlot(context, this, _slot, wide: true);
  }

  @override
  void activate() {
    super.activate();
    _slot = cloudyJoinSlot(context, this, _slot, wide: true);
  }

  @override
  void deactivate() {
    cloudyLeaveSlot(this, _slot);
    _slot = null;
    super.deactivate();
  }

  @override
  void initState() {
    super.initState();
    _segments = List.unmodifiable(widget.segments);
    _focusNodes = List.generate(_segments.length, (_) => FocusNode());
    _syncTabStop();
    // The slide runs whenever the package's reduced-motion reading is off,
    // which an app can force through `MediaQuery` (Reduce Motion overrides it),
    // so the OS disable-animations flag must not cut it to the 5% a normal
    // controller runs under it.
    _slideController = AnimationController(
      vsync: this,
      duration: CloudyMotion.slide,
      animationBehavior: AnimationBehavior.preserve,
    )..value = 1.0; // rest: the pill sits on the selected segment
    _slideCurve = CurvedAnimation(
      parent: _slideController,
      curve: CloudyMotion.slideCurve,
    );
  }

  @override
  void didUpdateWidget(covariant CloudySegmented oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = _segments;
    if (!listEquals(old, widget.segments)) {
      _segments = List.unmodifiable(widget.segments);
    }
    if (old.length != _segments.length) {
      for (final node in _focusNodes) {
        node.dispose();
      }
      _focusNodes = List.generate(_segments.length, (_) => FocusNode());
      // A new segment list snaps the pill, never slides it.
      _slideController.value = 1.0;
    } else if (oldWidget.selectedIndex != widget.selectedIndex) {
      if (cloudyReduceMotion(context)) {
        _slideController.value = 1.0;
      } else {
        final slide = cloudyMove(
          Theme.of(context).platform,
          CloudyMotion.slide,
          CloudyMotion.slideCurve,
        );
        _slideCurve.curve = slide.move;
        _slideController
          ..duration = slide.duration
          ..forward(from: 0);
      }
    }
    _syncTabStop();
  }

  // Skipped, never unfocusable, as the web's `tabindex=-1`: the arrows and a
  // pick still focus every segment.
  void _syncTabStop() {
    for (var i = 0; i < _focusNodes.length; i++) {
      _focusNodes[i].skipTraversal = i != widget.selectedIndex;
    }
  }

  @override
  void dispose() {
    for (final node in _focusNodes) {
      node.dispose();
    }
    _slideCurve.dispose();
    _slideController.dispose();
    super.dispose();
  }

  // A new segment ticks; the selected one pressed again does not. Every pick
  // (a key, a tap, Apple's control, a screen reader's tap) moves focus onto
  // the picked segment while the control holds it, so the next arrow steps
  // from the pick; focus elsewhere stays where it is.
  void _select(int i) {
    if (_focusNodes.any((n) => n.hasFocus)) _focusNodes[i].requestFocus();
    if (i != widget.selectedIndex) cloudySelectionTick(context);
    widget.onSelected(i);
  }

  // One handler above both paths' segments, so each segment's own keys
  // (Enter, Space) stay its own. It steps from the focused segment, as the
  // web's does from `document.activeElement`: a pick the app has not taken
  // yet still moves on from where focus went. Repeats step too, as the
  // browser repeats keydown.
  KeyEventResult _onArrowKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    // A chord is the platform's or the app's (Alt+Left is back), never a
    // step; Shift adds no meaning of its own here, so it still steps.
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isAltPressed ||
        keyboard.isControlPressed ||
        keyboard.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    final from = _focusNodes.indexWhere((n) => n.hasFocus);
    if (from < 0) return KeyEventResult.ignored;
    final right = Directionality.of(context) == TextDirection.rtl ? -1 : 1;
    final to = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowRight => from + right,
      LogicalKeyboardKey.arrowLeft => from - right,
      LogicalKeyboardKey.arrowDown => from + 1,
      LogicalKeyboardKey.arrowUp => from - 1,
      LogicalKeyboardKey.home => 0,
      LogicalKeyboardKey.end => _focusNodes.length - 1,
      _ => null,
    };
    if (to == null) return KeyEventResult.ignored;
    // Under a menu anchor, the keys that open and enter the menu are its own.
    if (CloudyMenuAnchorKeys.menuTakes(context, event.logicalKey)) {
      return KeyEventResult.ignored;
    }
    _select(to % _focusNodes.length);
    return KeyEventResult.handled;
  }

  BoxShadow _contactShadow(CloudyPalette p) {
    // The web writes the pill's contact shadow inline (components.css
    // "---- Tabs (boxed segmented control) ----"), not as a token.
    final color = Theme.of(context).brightness == Brightness.dark
        ? cloudyOklchToColor(0.14, 0.02, 280).withValues(alpha: 0.45)
        : cloudyOklchToColor(0.55, 0.03, 275).withValues(alpha: 0.20);
    return BoxShadow(color: color, offset: const Offset(0, 1), blurRadius: 3);
  }

  // The segments are one control to a tooltip or a menu anchor around it.
  @override
  Widget build(BuildContext context) => CloudyControlFamily(
    child: CloudyReadingOrder(
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        onKeyEvent: _onArrowKey,
        child: CloudyNativeSwitchover(
          builder: (context, {required native}) =>
              native ? _apple(context) : _drawn(context),
        ),
      ),
    ),
  );

  // Apple's control takes its own touches; each segment keeps the drawn
  // one's focus and keys, its ring and its screen-reader node over the
  // segment's share of the control (Apple's segments split its width
  // equally). The keys span Apple's control whatever width the parent gives,
  // and the control sits at the start and runs from it, as the drawn
  // segments do: native lays Apple's segments out in the direction sent.
  Widget _apple(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: 1,
      heightFactor: 1,
      child: Stack(
        children: [
          CloudyNativeControl<int>(
            kind: CloudyNativeSegmented(
              segments: _segments,
              value: widget.selectedIndex,
              enabled: true,
              rtl: Directionality.of(context) == TextDirection.rtl,
            ),
            // Apple's control plays no haptic of its own on a pick: a tap on
            // a segment or a thumb drag across segments on the iOS 27
            // simulator reached no UIKit feedback generator, so the drawn
            // path's tick plays.
            onChanged: _select,
          ),
          Positioned.fill(
            child: Row(
              children: [
                for (var i = 0; i < _segments.length; i++)
                  Expanded(
                    child: _AppleSegmentKeys(
                      label: _segments[i],
                      selected: i == widget.selectedIndex,
                      focusNode: _focusNodes[i],
                      autofocus: widget.autofocus && i == widget.selectedIndex,
                      // The pick a touch on Apple's segment reports.
                      onPressed: () => _select(i),
                      accent: p.accent,
                      // As on the drawn selection: Apple's thumb keeps its
                      // own edge, as `.tabs-boxed-wrap.has-ink
                      // .tab-box.active { box-shadow: none }` leaves the ink.
                      keyline: i == widget.selectedIndex ? null : p.bg,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _drawn(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return CloudySmallTargets(
      child: Container(
        key: const ValueKey('cloudySegmentedTrack'),
        padding: const EdgeInsets.all(_trackPad),
        decoration: BoxDecoration(color: p.well, borderRadius: CloudyRadii.all),
        child: _SegmentedLayout(
          segmentCount: _segments.length,
          selectedIndex: widget.selectedIndex,
          slide: _slideCurve,
          gap: _gap,
          children: [
            _inkPill(p),
            for (var i = 0; i < _segments.length; i++) _segment(p, i),
          ],
        ),
      ),
    );
  }

  Widget _inkPill(CloudyPalette p) {
    return IgnorePointer(
      child: Container(
        key: const ValueKey('cloudySegmentedInk'),
        decoration: BoxDecoration(
          color: p.surface1,
          borderRadius: BorderRadius.circular(CloudyRadii.r1 - _trackPad),
          border: p.litEdge,
          boxShadow: [_contactShadow(p)],
        ),
      ),
    );
  }

  Widget _segment(CloudyPalette p, int i) {
    return CloudyPress(
      onPressed: () => _select(i),
      focusNode: _focusNodes[i],
      autofocus: widget.autofocus && i == widget.selectedIndex,
      semanticLabel: _segments[i],
      button: false,
      selected: i == widget.selectedIndex,
      builder:
          (context, {required hovered, required pressed, required focused}) =>
              _segmentBody(
                p,
                _segments[i],
                selected: i == widget.selectedIndex,
                hovered: hovered,
                focused: focused,
              ),
    );
  }

  Widget _segmentBody(
    CloudyPalette p,
    String label, {
    required bool selected,
    required bool hovered,
    required bool focused,
  }) {
    final colors = cloudySegmentColors(p, selected: selected, hovered: hovered);
    final height = _segmentHeight;
    // The ring takes no layout, or the 2px segment gaps would read as 12px.
    return cloudyFocusRing(
      focused: focused,
      accent: p.accent,
      radius: CloudyRadii.r1 - _trackPad,
      // The web's `box-shadow: 0 0 0 1px var(--bg)`, except on the selection:
      // `.tabs-boxed-wrap.has-ink .tab-box.active { box-shadow: none }`
      // outranks it, so the ink pill keeps its own edge and shadow.
      keyline: selected ? null : p.bg,
      child: AnimatedContainerPreserved(
        duration: CloudyMotion.tint,
        curve: CloudyMotion.standard,
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: _padX),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.fill,
          borderRadius: BorderRadius.circular(CloudyRadii.r1 - _trackPad),
        ),
        child: AnimatedDefaultTextStylePreserved(
          duration: CloudyMotion.tint,
          curve: CloudyMotion.standard,
          style: _labelStyle.copyWith(color: colors.label),
          child: Text(label, maxLines: 1, softWrap: false),
        ),
      ),
    );
  }
}

/// One native segment's focus and screen-reader node: Enter or Space picks
/// it, as on the drawn segment's press, a screen reader's tap as a touch on
/// Apple's segment does, and keyboard focus rings its share of Apple's
/// control. As on the drawn path, only the selected segment's node is a Tab
/// stop, and the arrows, Home and End are handled above every segment.
class _AppleSegmentKeys extends StatefulWidget {
  /// Constructs one segment's keys.
  // ignore: unnecessary_type_name_in_constructor
  const _AppleSegmentKeys({
    required this.label,
    required this.selected,
    required this.focusNode,
    required this.autofocus,
    required this.onPressed,
    required this.accent,
    required this.keyline,
  });

  final String label;
  final bool selected;
  final FocusNode focusNode;
  final bool autofocus;
  final VoidCallback onPressed;
  final Color accent;
  final Color? keyline;

  @override
  State<_AppleSegmentKeys> createState() => _AppleSegmentKeysState();
}

class _AppleSegmentKeysState extends State<_AppleSegmentKeys> {
  @override
  void initState() {
    super.initState();
    FocusManager.instance.addHighlightModeListener(_handleHighlightMode);
  }

  @override
  void dispose() {
    FocusManager.instance.removeHighlightModeListener(_handleHighlightMode);
    super.dispose();
  }

  void _handleHighlightMode(FocusHighlightMode mode) {
    if (mounted) setState(() {});
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) =>
      cloudyActivationKey(event, takes: true).apply(event, widget.onPressed);

  // A screen reader's tap picks as a touch on Apple's segment does: the
  // picked one reports no change, and a throw is reported naming the
  // control.
  void _onTap() {
    if (widget.selected) return;
    cloudyRunAppCallback(
      "while handling a screen reader's action on the native segmented",
      widget.onPressed,
    );
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: widget.label,
    // A tooltip's message around the control, as the other native kinds'
    // nodes carry it.
    hint: CloudyMergedAdditions.of(context)?.hint,
    // A control from its first frame, as the drawn segment's press is.
    enabled: true,
    selected: widget.selected,
    inMutuallyExclusiveGroup: true,
    onTap: _onTap,
    child: Focus(
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      includeSemantics: false,
      onFocusChange: (_) => setState(() {}),
      onKeyEvent: _onKeyEvent,
      child: cloudyFocusRing(
        focused:
            widget.focusNode.hasFocus &&
            FocusManager.instance.highlightMode ==
                FocusHighlightMode.traditional,
        accent: widget.accent,
        radius: CloudyRadii.pill,
        keyline: widget.keyline,
        child: const SizedBox.expand(),
      ),
    ),
  );
}

/// Lays the segments out from the start (the right under right-to-left
/// text, as the web's segmented row flexes under `dir="rtl"`) and places the
/// ink pill (the first child) from the segments' live rects at every layout,
/// so no cached measurement can disagree with what is laid out: a text scale,
/// a label or a width change lands the pill on the selected segment in the
/// same frame. A selection change slides it from where it stood to the new
/// segment as [slide] runs. The box sizes to the segments' extent (the web's
/// `inline-flex` wrap).
class _SegmentedLayout extends MultiChildRenderObjectWidget {
  /// Constructs the segmented layout.
  // ignore: unnecessary_type_name_in_constructor
  const _SegmentedLayout({
    required this.segmentCount,
    required this.selectedIndex,
    required this.slide,
    required this.gap,
    required super.children,
  });

  final int segmentCount;
  final int selectedIndex;
  final Animation<double> slide;
  final double gap;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSegmented(
    segmentCount: segmentCount,
    selectedIndex: selectedIndex,
    slide: slide,
    gap: gap,
    textDirection: Directionality.of(context),
  );

  @override
  void updateRenderObject(BuildContext context, _RenderSegmented renderObject) {
    // A new segment list snaps: the count setter drops the slide start and
    // the state has already set the slide to its end.
    renderObject
      ..segmentCount = segmentCount
      ..selectedIndex = selectedIndex
      ..slide = slide
      ..gap = gap
      ..textDirection = Directionality.of(context);
  }
}

class _SegmentedParentData extends ContainerBoxParentData<RenderBox>;

class _RenderSegmented extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _SegmentedParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _SegmentedParentData> {
  /// Constructs the render box.
  // ignore: unnecessary_type_name_in_constructor
  _RenderSegmented({
    required this._segmentCount,
    required this._selectedIndex,
    required this._slide,
    required this._gap,
    required this._textDirection,
  });

  int _segmentCount;
  int _selectedIndex;
  Animation<double> _slide;
  double _gap;
  TextDirection _textDirection;

  // The pill as last laid out, and the rect a running slide started from.
  // The start is the one thing a layout cannot re-derive: it is where the
  // pill stood when the selection moved, mid-slide included.
  Rect? _pillRect;
  Rect? _slideFrom;

  int get segmentCount => _segmentCount;
  set segmentCount(int value) {
    if (value == _segmentCount) return;
    _segmentCount = value;
    _slideFrom = null;
    markNeedsLayout();
  }

  int get selectedIndex => _selectedIndex;
  set selectedIndex(int value) {
    if (value == _selectedIndex) return;
    _selectedIndex = value;
    _slideFrom = _pillRect;
    markNeedsLayout();
  }

  Animation<double> get slide => _slide;
  set slide(Animation<double> value) {
    if (identical(value, _slide)) return;
    if (attached) _slide.removeListener(markNeedsLayout);
    _slide = value;
    if (attached) _slide.addListener(markNeedsLayout);
    markNeedsLayout();
  }

  double get gap => _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  // A flip mirrors the row, so the pill lands, never slides across it.
  TextDirection get textDirection => _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    _slideFrom = null;
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _slide.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _slide.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _SegmentedParentData) {
      child.parentData = _SegmentedParentData();
    }
  }

  @override
  void performLayout() {
    // The first child is the pill; the rest are the segments, from the start.
    final pill = firstChild!;
    var child = childAfter(pill);

    // A Row's constraints for its children: width unbounded (a segment sizes
    // to its label), height loose up to the box's own.
    final segmentConstraints = BoxConstraints(maxHeight: constraints.maxHeight);
    final rects = <Rect>[];
    var x = 0.0;
    var maxHeight = 0.0;
    while (child != null) {
      child.layout(segmentConstraints, parentUsesSize: true);
      if (child.size.height > maxHeight) maxHeight = child.size.height;
      rects.add(Rect.fromLTWH(x, 0, child.size.width, child.size.height));
      x += child.size.width + _gap;
      child = childAfter(child);
    }
    size = constraints.constrain(Size(rects.isEmpty ? 0 : x - _gap, maxHeight));

    // Centre each segment on the cross axis (the web's align-items default
    // stretches, but every segment shares one height, so it reads the same),
    // and start the row at the right edge under right-to-left text.
    final rtl = _textDirection == TextDirection.rtl;
    child = childAfter(pill);
    for (var i = 0; i < rects.length; i++) {
      final dy = (size.height - rects[i].height) / 2;
      final dx = rtl ? size.width - rects[i].right - rects[i].left : 0.0;
      rects[i] = rects[i].translate(dx, dy);
      (child!.parentData! as _SegmentedParentData).offset = rects[i].topLeft;
      child = childAfter(child);
    }

    final to = rects[_selectedIndex.clamp(0, rects.length - 1)];
    // The slide ends when its clock does: a spring passes 1 on the way.
    final settled = _slide.isCompleted;
    final from = _slideFrom;
    final rect = from == null || settled
        ? to
        : Rect.lerp(from, to, _slide.value)!;
    if (settled) _slideFrom = null;
    pill.layout(BoxConstraints.tight(rect.size));
    (pill.parentData! as _SegmentedParentData).offset = rect.topLeft;
    _pillRect = rect;
  }

  // The pill is out of flow; the segments decide the intrinsic extent.
  double _intrinsicWidth(double Function(RenderBox child) measure) {
    var child = childAfter(firstChild!);
    var total = 0.0;
    var count = 0;
    while (child != null) {
      total += measure(child);
      count++;
      child = childAfter(child);
    }
    return count == 0 ? 0 : total + _gap * (count - 1);
  }

  double _intrinsicHeight(double Function(RenderBox child) measure) {
    var child = childAfter(firstChild!);
    var max = 0.0;
    while (child != null) {
      final h = measure(child);
      if (h > max) max = h;
      child = childAfter(child);
    }
    return max;
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _intrinsicWidth((child) => child.getMinIntrinsicWidth(height));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _intrinsicWidth((child) => child.getMaxIntrinsicWidth(height));

  @override
  double computeMinIntrinsicHeight(double width) =>
      _intrinsicHeight((child) => child.getMinIntrinsicHeight(double.infinity));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _intrinsicHeight((child) => child.getMaxIntrinsicHeight(double.infinity));

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}
