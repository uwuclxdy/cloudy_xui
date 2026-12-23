// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyTabs: underline tabs (components.css "---- Tabs (underline) ----",
// references/components.md "Tabs (underline)"). The row owns its line-soft
// hairline and the 2px accent ink `ui.js` builds inside it. Each tab rests in
// text-4, hovers text-2 and reads accent-text when selected, the colour riding
// --dur-tint; an optional `.tab-badge` count chip follows the label. The ink is
// laid out once at a base width and carried by one transform, translate for
// its position and scaleX for its length, so both ride the slide curve over
// --dur-slide together (references/motion.md); reduced motion lands it at once
// (`.tab-ink { transition: opacity }`). The coarse block raises the padding to
// 12px and floors the tab at 44. The family reports the selection; switching a
// panel is the app's.
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/spring.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// A tab label's colour: `.tab` text-4, `.tab:hover` text-2, `.tab.active`
/// accent-text (after the hover at the same specificity, so a hovered
/// selected tab keeps it).
Color cloudyTabLabel(
  CloudyPalette p, {
  required bool selected,
  required bool hovered,
}) {
  if (selected) return p.accentText;
  return hovered ? p.text2 : p.text4;
}

/// A tab badge's fill and label: `.tab-badge` surface-2 / text-3,
/// `.tab.active .tab-badge` accent-quiet / the accent label.
({Color fill, Color label}) cloudyTabBadgeColors(
  CloudyPalette p, {
  required bool selected,
}) => selected
    ? (fill: p.accentQuiet, label: CloudyMix.accentLabel(p))
    : (fill: p.surface2, label: p.text3);

/// One underline tab: its label and an optional count chip.
class CloudyTab {
  /// Constructs a [CloudyTab].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyTab(this.label, {this.badge});

  /// The tab label, sentence case.
  final String label;

  /// The `.tab-badge` count chip's text; null draws none.
  final String? badge;
}

/// One widget for underline tabs: a row of tabs on its own hairline, one
/// selected, the accent ink sliding under it.
///
/// ```dart
/// CloudyTabs(
///   tabs: const [CloudyTab('Overview'), CloudyTab('Activity', badge: '12')],
///   selectedIndex: index,
///   onSelected: (i) => setState(() => index = i),
/// )
/// ```
class CloudyTabs extends StatefulWidget {
  /// Constructs a [CloudyTabs].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyTabs({
    required this.tabs,
    required this.selectedIndex,
    required this.onSelected,
    super.key,
    this.autofocus = false,
  }) : assert(tabs.length > 0, 'CloudyTabs: tabs is empty'),
       assert(
         selectedIndex >= 0 && selectedIndex < tabs.length,
         'CloudyTabs: selectedIndex is outside the tabs',
       );

  /// The tabs, in reading order: from the right under right-to-left text.
  final List<CloudyTab> tabs;

  /// The index of the selected tab.
  final int selectedIndex;

  /// Invoked with the index of a tab on a tap, Enter, or Space.
  final ValueChanged<int> onSelected;

  /// Whether the selected tab requests focus on mount.
  final bool autofocus;

  @override
  State<CloudyTabs> createState() => _CloudyTabsState();
}

class _CloudyTabsState extends State<CloudyTabs>
    with SingleTickerProviderStateMixin {
  // `.tab { padding: 9px 14px }`, the coarse block's 12px, `.tab-badge
  // { padding: 2px 5px }` and the tab's own 8px gap.
  static const double _padX = 14;
  static const double _padY = 9;
  static const double _coarsePadY = 12;
  static const double _badgePadX = 5;
  static const double _badgePadY = 2;

  // `500 var(--t-3)/1.2 var(--font-sans)` and `500 10px/1 var(--font-sans)`.
  static final TextStyle _labelStyle = CloudyType.base.copyWith(
    fontWeight: CloudyType.w500,
    height: 1.2,
  );
  static final TextStyle _badgeStyle = CloudyType.base.copyWith(
    fontSize: 10,
    fontWeight: CloudyType.w500,
    height: 1,
  );

  late List<FocusNode> _focusNodes;
  late final AnimationController _slideController;
  late final CurvedAnimation _slide;

  @override
  void initState() {
    super.initState();
    _focusNodes = List.generate(widget.tabs.length, (_) => FocusNode());
    // The slide runs whenever the package's reduced-motion reading is off,
    // which an app can force through `MediaQuery` (Reduce Motion overrides it),
    // so the OS disable-animations flag must not cut it to the 5% a normal
    // controller runs under it.
    _slideController = AnimationController(
      vsync: this,
      duration: CloudyMotion.slide,
      value: 1, // rest: the ink sits under the selected tab
      animationBehavior: AnimationBehavior.preserve,
    );
    _slide = CurvedAnimation(
      parent: _slideController,
      curve: CloudyMotion.slideCurve,
    );
  }

  @override
  void didUpdateWidget(covariant CloudyTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tabs.length != widget.tabs.length) {
      for (final node in _focusNodes) {
        node.dispose();
      }
      _focusNodes = List.generate(widget.tabs.length, (_) => FocusNode());
      _slideController.value = 1; // a new tab list lands, never slides
    } else if (oldWidget.selectedIndex != widget.selectedIndex) {
      if (cloudyReduceMotion(context)) {
        _slideController.value = 1;
      } else {
        final slide = cloudyMove(
          Theme.of(context).platform,
          CloudyMotion.slide,
          CloudyMotion.slideCurve,
        );
        _slide.curve = slide.move;
        _slideController
          ..duration = slide.duration
          ..forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    for (final node in _focusNodes) {
      node.dispose();
    }
    _slide.dispose();
    _slideController.dispose();
    super.dispose();
  }

  // A new tab ticks; the selected one pressed again does not.
  void _select(int i) {
    if (i != widget.selectedIndex) cloudySelectionTick(context);
    widget.onSelected(i);
  }

  bool _coarse(BuildContext context) {
    final platform = Theme.of(context).platform;
    return platform == TargetPlatform.iOS || platform == TargetPlatform.android;
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final scaler = MediaQuery.textScalerOf(context);
    final line = scaler.scale(_labelStyle.fontSize!) * _labelStyle.height!;
    final coarse = _coarse(context);
    final natural = line + 2 * (coarse ? _coarsePadY : _padY);
    final height = coarse && natural < CloudyControls.minTarget
        ? CloudyControls.minTarget
        : natural;
    final badgeHeight =
        scaler.scale(_badgeStyle.fontSize!) * _badgeStyle.height! +
        2 * _badgePadY;
    // The tabs are one control to a tooltip or a menu anchor around them.
    return CloudyControlFamily(
      child: CloudyReadingOrder(
        child: _TabsLayout(
          selectedIndex: widget.selectedIndex,
          slide: _slide,
          hairline: p.lineSoft,
          children: [
            IgnorePointer(
              child: DecoratedBox(
                key: const ValueKey('cloudyTabsInk'),
                decoration: BoxDecoration(
                  color: p.accent,
                  borderRadius: CloudyRadii.pillAll,
                ),
              ),
            ),
            for (var i = 0; i < widget.tabs.length; i++)
              _tab(p, i, height: height, badgeHeight: badgeHeight),
          ],
        ),
      ),
    );
  }

  Widget _tab(
    CloudyPalette p,
    int i, {
    required double height,
    required double badgeHeight,
  }) {
    final tab = widget.tabs[i];
    final selected = i == widget.selectedIndex;
    final badge = tab.badge;
    return CloudyPress(
      onPressed: () => _select(i),
      focusNode: _focusNodes[i],
      autofocus: widget.autofocus && selected,
      // No jelly press: the web's press block names `.btn` and `.tab-box`.
      squash: false,
      button: false,
      selected: selected,
      semanticLabel: badge == null ? tab.label : '${tab.label} $badge',
      builder:
          (context, {required hovered, required pressed, required focused}) =>
              _tabBody(
                p,
                i,
                selected: selected,
                hovered: hovered,
                focused: focused,
                height: height,
                badgeHeight: badgeHeight,
              ),
    );
  }

  Widget _tabBody(
    CloudyPalette p,
    int i, {
    required bool selected,
    required bool hovered,
    required bool focused,
    required double height,
    required double badgeHeight,
  }) {
    final tab = widget.tabs[i];
    final badge = tab.badge;
    final chip = cloudyTabBadgeColors(p, selected: selected);
    final body = Container(
      key: ValueKey('cloudyTabBody$i'),
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: _padX),
      alignment: Alignment.center,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedDefaultTextStylePreserved(
            duration: CloudyMotion.tint,
            curve: CloudyMotion.standard,
            style: _labelStyle.copyWith(
              color: cloudyTabLabel(p, selected: selected, hovered: hovered),
            ),
            child: Text(tab.label, maxLines: 1, softWrap: false),
          ),
          if (badge != null) ...[
            const SizedBox(width: CloudySpace.s2),
            Container(
              key: ValueKey('cloudyTabBadge$i'),
              height: badgeHeight,
              padding: const EdgeInsets.symmetric(horizontal: _badgePadX),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: chip.fill,
                borderRadius: CloudyRadii.pillAll,
              ),
              child: Text(
                badge,
                maxLines: 1,
                softWrap: false,
                style: _badgeStyle.copyWith(color: chip.label),
              ),
            ),
          ],
        ],
      ),
    );
    // The web's `:focus-visible` outline and its bg keyline on a square tab,
    // painted outside the clear box with no layout.
    return cloudyFocusRing(
      focused: focused,
      accent: p.accent,
      radius: 0,
      keyline: p.bg,
      child: body,
    );
  }
}

/// Lays the tabs out from the row's start (its right under right-to-left
/// text, as `.tabs` flexes under `dir="rtl"`) on the row's hairline and
/// carries the ink (the first child) on a paint transform: laid out once at
/// [_inkBase] wide, translated to the selected tab and scaled to its width,
/// so a slide moves only the transform and never relays out (the web's
/// `--ink-base` and `translate3d(x) scaleX(w / base)`). The tab rects are
/// read at every layout, so a text scale, a label or a width change lands the
/// ink in the same frame.
class _TabsLayout extends MultiChildRenderObjectWidget {
  /// Constructs the tab row layout.
  // ignore: unnecessary_type_name_in_constructor
  const _TabsLayout({
    required this.selectedIndex,
    required this.slide,
    required this.hairline,
    required super.children,
  });

  final int selectedIndex;
  final Animation<double> slide;
  final Color hairline;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderTabs(
    tabCount: children.length - 1,
    selectedIndex: selectedIndex,
    slide: slide,
    hairline: hairline,
    textDirection: Directionality.of(context),
  );

  @override
  void updateRenderObject(BuildContext context, _RenderTabs renderObject) {
    renderObject
      ..tabCount = children.length - 1
      ..selectedIndex = selectedIndex
      ..slide = slide
      ..hairline = hairline
      ..textDirection = Directionality.of(context);
  }
}

class _TabsParentData extends ContainerBoxParentData<RenderBox>;

// `.tab-ink { --ink-base: 100px; height: 2px }`.
const double _inkBase = 100;
const double _inkHeight = 2;

class _RenderTabs extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _TabsParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _TabsParentData> {
  /// Constructs the render box.
  // ignore: unnecessary_type_name_in_constructor
  _RenderTabs({
    required this._tabCount,
    required this._selectedIndex,
    required this._slide,
    required this._hairline,
    required this._textDirection,
  });

  int _selectedIndex;
  Animation<double> _slide;
  Color _hairline;
  int _tabCount;
  TextDirection _textDirection;

  // The tab rects as last laid out, the ink as last placed, and where a
  // running slide started: the start is the one thing a layout cannot
  // re-derive, since it is where the ink stood when the selection moved.
  List<Rect> _tabRects = const [];
  Rect? _inkRect;
  Rect? _slideFrom;

  int get tabCount => _tabCount;
  set tabCount(int value) {
    if (value == _tabCount) return;
    _tabCount = value;
    _slideFrom = null;
    markNeedsLayout();
  }

  int get selectedIndex => _selectedIndex;
  set selectedIndex(int value) {
    if (value == _selectedIndex) return;
    _selectedIndex = value;
    _slideFrom = _inkRect;
    markNeedsPaint();
  }

  Animation<double> get slide => _slide;
  set slide(Animation<double> value) {
    if (identical(value, _slide)) return;
    if (attached) _slide.removeListener(markNeedsPaint);
    _slide = value;
    if (attached) _slide.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  Color get hairline => _hairline;
  set hairline(Color value) {
    if (value == _hairline) return;
    _hairline = value;
    markNeedsPaint();
  }

  // A flip mirrors the row, so the ink lands, never slides across it.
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
    _slide.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _slide.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _TabsParentData) {
      child.parentData = _TabsParentData();
    }
  }

  @override
  void performLayout() {
    final ink = firstChild!
      ..layout(BoxConstraints.tight(const Size(_inkBase, _inkHeight)));

    var x = 0.0;
    var rowHeight = 0.0;
    var child = childAfter(ink);
    while (child != null) {
      child.layout(const BoxConstraints(), parentUsesSize: true);
      if (child.size.height > rowHeight) rowHeight = child.size.height;
      x += child.size.width;
      child = childAfter(child);
    }
    // `.tabs` is a block flex row: the full width it is given, its hairline
    // 1px under the tabs.
    final width = constraints.hasBoundedWidth ? constraints.maxWidth : x;
    size = constraints.constrain(Size(width, rowHeight + 1));

    // The row starts at its right edge under right-to-left text.
    final rtl = _textDirection == TextDirection.rtl;
    final rects = <Rect>[];
    var start = 0.0;
    child = childAfter(ink);
    while (child != null) {
      final left = rtl ? size.width - start - child.size.width : start;
      (child.parentData! as _TabsParentData).offset = Offset(left, 0);
      rects.add(Rect.fromLTWH(left, 0, child.size.width, child.size.height));
      start += child.size.width;
      child = childAfter(child);
    }
    _tabRects = rects;
  }

  /// Where the ink is painted now: the selected tab's span, or on the way to
  /// it from where a slide started.
  Rect _currentInk() {
    final tab = _tabRects[_selectedIndex.clamp(0, _tabRects.length - 1)];
    final to = Rect.fromLTWH(
      tab.left,
      size.height - _inkHeight,
      tab.width,
      _inkHeight,
    );
    // The slide ends when its clock does: a spring passes 1 on the way.
    final from = _slideFrom;
    if (from == null || _slide.isCompleted) {
      _slideFrom = null;
      return to;
    }
    return Rect.lerp(from, to, _slide.value)!;
  }

  Matrix4 _inkTransform(Rect ink) => Matrix4.identity()
    ..translateByDouble(ink.left, ink.top, 0, 1)
    ..scaleByDouble(ink.width / _inkBase, 1, 1, 1);

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (identical(child, firstChild)) {
      transform.multiply(_inkTransform(_inkRect ?? _currentInk()));
      return;
    }
    super.applyPaintTransform(child, transform);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    context.canvas.drawRect(
      Rect.fromLTWH(offset.dx, offset.dy + size.height - 1, size.width, 1),
      Paint()..color = _hairline,
    );
    final ink = firstChild!;
    var child = childAfter(ink);
    while (child != null) {
      context.paintChild(
        child,
        (child.parentData! as _TabsParentData).offset + offset,
      );
      child = childAfter(child);
    }
    final rect = _inkRect = _currentInk();
    context.pushTransform(
      needsCompositing,
      offset,
      _inkTransform(rect),
      (context, offset) => context.paintChild(ink, offset),
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    // The ink takes no pointer; only the tabs are hit.
    var child = lastChild;
    while (child != null && !identical(child, firstChild)) {
      final offset = (child.parentData! as _TabsParentData).offset;
      final hit = result.addWithPaintOffset(
        offset: offset,
        position: position,
        hitTest: (result, transformed) =>
            child!.hitTest(result, position: transformed),
      );
      if (hit) return true;
      child = childBefore(child);
    }
    return false;
  }

  // The ink is out of flow; the tabs decide the intrinsic extent.
  double _sumWidth(double Function(RenderBox child) measure) {
    var total = 0.0;
    var child = childAfter(firstChild!);
    while (child != null) {
      total += measure(child);
      child = childAfter(child);
    }
    return total;
  }

  double _maxHeight(double Function(RenderBox child) measure) {
    var max = 0.0;
    var child = childAfter(firstChild!);
    while (child != null) {
      final h = measure(child);
      if (h > max) max = h;
      child = childAfter(child);
    }
    return max + 1;
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _sumWidth((child) => child.getMinIntrinsicWidth(double.infinity));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _sumWidth((child) => child.getMaxIntrinsicWidth(double.infinity));

  @override
  double computeMinIntrinsicHeight(double width) =>
      _maxHeight((child) => child.getMinIntrinsicHeight(double.infinity));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _maxHeight((child) => child.getMaxIntrinsicHeight(double.infinity));
}
