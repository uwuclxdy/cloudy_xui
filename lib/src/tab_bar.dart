// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyTabBar: the bottom tab bar: one floating capsule, the selection
// reported by index as CloudyTabs does, drawn in the shape of Apple's iOS 26
// tab bar from reference shots: the items spread evenly across the capsule,
// each its icon over its label, a dark pill under the selected one. The web
// ships no bottom bar, so each item's type and states are the boxed segment's
// (components.css "---- Tabs (boxed segmented control) ----"): a `.tab-box`
// (6px 12px, 500 12/1.2, `text-3` at rest, `text-2` on a surface-2 hover, the
// press squash) in a track padded 3px with a 2px gap. The selection is one
// shared pill under the items that slides from the old one to the new one,
// the web's boxed-tabs ink (`.tabs-boxed-ink`): it rides `cloudyMove`'s
// slide clock (`CloudyMotion.slideCurve` off Android, `CloudySpring.standard`
// on it), its first placement lands un-animated (`.no-slide`), a re-place (a
// width or item-count change) never slides from a stale rect, and a change
// mid-slide carries on from the pill's pose on screen. Reduced motion keeps
// the web's opacity transition where its block drops the transform one: the
// pill fades out where it stood and in where it lands, on the tint clock,
// never travelling. Where Apple's own bar draws instead (iOS 26+ with Liquid
// Glass) no slide clock runs at all. The segment's own selection fill drops
// once the ink exists (`.tabs-boxed-wrap.has-ink .tab-box.active`); the items
// keep the hover tint and the label colour transition, the hover fill below
// the pill so the slide stays visible across it. The pill is `--well`,
// the web's sunken tone (the boxed track's own ground), the one surface token
// darker than the capsule's tone in both themes; it is opaque, so it resets
// the tint ground
// as every opaque ground does. On it the selection reads the accent label
// (`.tab.active .tab-badge`'s pair). A count chip is `.tab-badge` at the
// icon's corner; the selected item's chip lays no fill of its own over the
// pill. The coarse block floors an item at 44.
//
// The capsule wears the panel material (`--surface-1`): the shots float it
// as a raised surface over the page, in the capsule's own tone under the
// panel's float shadow. On iOS with Liquid Glass (26+) the bar is Apple's own
// UITabBar instead (native_bar.dart): Apple's glass, lens and adaptive item
// colours, the sprite glyphs, Onest, the chip in the web's colours and the
// selection in sapphire. Under either bar sits the top bar's page-colour fade
// mirrored: the page colour along the bottom edge through the home indicator,
// clear just above the capsule, so Apple's labels keep the ground their style
// assumes.
import 'dart:async';

import 'package:cloudy_xui/src/bar_item.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/native_bar.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/spring.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// The float gap between the capsule and the OS bottom inset.
const double cloudyTabBarGap = CloudySpace.s2;

// `.tabs-boxed-wrap { padding: 3px; gap: 2px }`, `.tab-box { padding: 6px
// 12px }`, the icon's 4px over its label, `.tab-badge { padding: 2px 5px }`.
const double _trackPad = 3;
const double _trackGap = 2;
const double _padY = 6;
const double _padX = 12;
const double _iconGap = CloudySpace.s1;
const double _badgePadX = 5;
const double _badgePadY = 2;

/// The widest an item spreads, so a wide window keeps a phone-sized capsule.
const double _itemMaxWidth = 96;

// `500 var(--t-2)/1.2` and `.tab-badge`'s `500 10px/1`.
const TextStyle _labelStyle = TextStyle(
  fontFamily: CloudyType.sansFamily,
  fontSize: 12,
  height: 1.2,
  fontWeight: CloudyType.w500,
);
const TextStyle _badgeStyle = TextStyle(
  fontFamily: CloudyType.sansFamily,
  fontSize: 10,
  height: 1,
  fontWeight: CloudyType.w500,
);

bool _coarse(BuildContext context) {
  final platform = Theme.of(context).platform;
  return platform == TargetPlatform.iOS || platform == TargetPlatform.android;
}

/// An item's height: its padding round the icon over the label, floored at
/// 44 on a coarse pointer.
double _itemHeight(BuildContext context) {
  final line =
      MediaQuery.textScalerOf(context).scale(_labelStyle.fontSize!) *
      _labelStyle.height!;
  final natural = CloudyIconSize.lg.px + _iconGap + line + 2 * _padY;
  return _coarse(context) && natural < CloudyControls.minTarget
      ? CloudyControls.minTarget
      : natural;
}

/// Apple's UITabBar extent before the native bar reports its own, the OS
/// inset not included: 49, as the iOS 27 simulator reported it (83 over a
/// 34pt home indicator).
const double cloudyNativeTabBarHeight = 49;

/// The package-drawn capsule's own height; the float gap and the OS inset
/// below it are not included.
double cloudyTabBarHeight(BuildContext context) =>
    _itemHeight(context) + 2 * _trackPad;

/// One item of a [CloudyTabBar].
@immutable
class CloudyTabBarItem {
  /// Constructs a [CloudyTabBarItem].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyTabBarItem({required this.icon, required this.label, this.badge});

  /// The item's glyph.
  final CloudyIcons icon;

  /// The item's name, sentence case: its semantics label wherever the bar
  /// shows it or not.
  final String label;

  /// The count chip's text; null draws none.
  final String? badge;
}

/// One widget for the bottom tab bar: one floating capsule of items, one
/// selected. Mount it through `CloudyScaffold`, which floats it over the
/// page and hands the page its height.
///
/// ```dart
/// CloudyTabBar(
///   items: const [
///     CloudyTabBarItem(icon: CloudyIcons.grid, label: 'Home'),
///     CloudyTabBarItem(icon: CloudyIcons.bell, label: 'Inbox', badge: '3'),
///   ],
///   selectedIndex: index,
///   onSelected: (i) => setState(() => index = i),
/// )
/// ```
class CloudyTabBar extends StatefulWidget {
  /// Constructs a [CloudyTabBar].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyTabBar({
    required this.selectedIndex,
    required this.onSelected,
    required this.items,
    super.key,
  }) : assert(items.length > 0, 'CloudyTabBar: items is empty'),
       assert(
         selectedIndex >= 0 && selectedIndex < items.length,
         'CloudyTabBar: selectedIndex is outside the items',
       );

  /// The index of the selected item.
  final int selectedIndex;

  /// Invoked with an item's index on a tap, Enter, or Space.
  final ValueChanged<int> onSelected;

  /// The items, start to end.
  final List<CloudyTabBarItem> items;

  @override
  State<CloudyTabBar> createState() => _CloudyTabBarState();
}

class _CloudyTabBarState extends State<CloudyTabBar>
    with SingleTickerProviderStateMixin {
  late List<FocusNode> _focusNodes;
  late final CloudyGlassSupport _support;
  late final AnimationController _slideController;
  late final CurvedAnimation _slide;
  // One channel per item, kept across a new item list so an item's hover
  // survives it: the item's own [CloudyPress] reports its resolved state
  // here, and the item's hover fill reads it. The bar keeps no hover
  // tracker of its own.
  late final List<ValueNotifier<CloudyPressResolved>> _fillChannels;

  @override
  void initState() {
    super.initState();
    _focusNodes = List.generate(widget.items.length, (_) => FocusNode());
    _fillChannels = List.generate(
      widget.items.length,
      (_) => ValueNotifier((transform: Matrix4.identity(), hovered: false)),
    );
    _support = CloudyGlassSupport.instance..addListener(_onSupport);
    cloudyHoldForProbe();
    // The pill's slide runs whenever the package's reduced-motion reading is
    // off, which an app can force through `MediaQuery` (Reduce Motion
    // overrides it), so the OS disable-animations flag must not cut it to the
    // 5% a normal controller runs under it.
    _slideController = AnimationController(
      vsync: this,
      duration: CloudyMotion.slide,
      value: 1, // rest: the pill sits under the selected item
      animationBehavior: AnimationBehavior.preserve,
    );
    _slide = CurvedAnimation(
      parent: _slideController,
      curve: CloudyMotion.slideCurve,
    );
  }

  @override
  void didUpdateWidget(covariant CloudyTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.items.length != widget.items.length) {
      for (final node in _focusNodes) {
        node.dispose();
      }
      _focusNodes = List.generate(widget.items.length, (_) => FocusNode());
      _syncFillChannels();
      _slideController.value = 1; // a new item list lands, never slides
    } else if (oldWidget.selectedIndex != widget.selectedIndex) {
      if (cloudyNativeApple()) {
        _slideController.value = 1; // Apple's bar draws no pill: no clock
      } else if (cloudyReduceMotion(context)) {
        // The web's reduced-motion block keeps the ink's opacity transition
        // and drops its transform one: the pill fades out where it stood
        // and in where it lands, on the tint clock, never travelling.
        final fade = cloudyMove(
          Theme.of(context).platform,
          CloudyMotion.tint,
          CloudyMotion.standard,
          reduce: true,
        );
        _slide.curve = fade.fade;
        _slideController
          ..duration = fade.duration
          ..forward(from: 0);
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
    _support.removeListener(_onSupport);
    for (final node in _focusNodes) {
      node.dispose();
    }
    for (final channel in _fillChannels) {
      channel.dispose();
    }
    _slide.dispose();
    _slideController.dispose();
    super.dispose();
  }

  void _onSupport() {
    if (cloudyNativeApple()) {
      // A bar that swaps to Apple's draws no pill: a slide still running
      // when the answer lands has nothing left to paint, so it stops now
      // rather than scheduling frames to the end of its clock.
      _slideController.value = 1;
      // Apple's bar unmounts every item's press, and a channel keeps what
      // its press last reported: cleared here, a drawn bar built later
      // starts each fill unhovered, as its new press starts.
      for (final channel in _fillChannels) {
        channel.value = (transform: Matrix4.identity(), hovered: false);
      }
    }
    setState(() {});
  }

  // A new item list appends or drops channels; the kept ones stay, so an
  // item whose slot survives the change keeps its fill. A channel's value
  // is written by the item's own [CloudyPress], never by the bar.
  void _syncFillChannels() {
    final count = widget.items.length;
    while (_fillChannels.length > count) {
      _fillChannels.removeLast().dispose();
    }
    _fillChannels.addAll(
      List.generate(
        count - _fillChannels.length,
        (_) => ValueNotifier((transform: Matrix4.identity(), hovered: false)),
      ),
    );
  }

  // A new item ticks; the selected one pressed again does not.
  void _select(int i) {
    if (i != widget.selectedIndex) cloudySelectionTick(context);
    widget.onSelected(i);
  }

  @override
  Widget build(BuildContext context) {
    // The bar is one control to a tooltip or a menu anchor around it, drawn
    // or Apple's; Apple's platform view node carries no action and no role.
    if (cloudyNativeApple()) {
      return CloudyControlFamily(
        unseen: true,
        child: _NativeTabBar(bar: widget),
      );
    }
    final p = CloudyTokens.of(context).palette;
    const material = CloudyGlassMaterial.panel;
    final height = _itemHeight(context);
    final media = MediaQuery.of(context);
    final room =
        media.size.width - media.padding.horizontal - 2 * CloudySpace.s4;
    final width = (widget.items.length * _itemMaxWidth + 2 * _trackPad).clamp(
      0.0,
      room > 0 ? room : 0.0,
    );
    final reduceMotion = cloudyReduceMotion(context);
    // The slide repaints the track alone: neither the capsule around it nor
    // the page under it.
    final track = RepaintBoundary(
      child: Padding(
        padding: const EdgeInsets.all(_trackPad),
        child: Stack(
          children: [
            // A hovered item's fill paints below the shared pill, so its tint
            // stays and the pill stays visible across it. It holds no state
            // of its own: it reads the item's own press state through its
            // channel.
            IgnorePointer(
              child: Row(
                spacing: _trackGap,
                children: [
                  for (var i = 0; i < widget.items.length; i++)
                    Expanded(
                      child: _HoverFill(
                        index: i,
                        height: height,
                        selected: i == widget.selectedIndex,
                        channel: _fillChannels[i],
                      ),
                    ),
                ],
              ),
            ),
            _PillTrack(
              key: const ValueKey('cloudyTabBarPillTrack'),
              itemCount: widget.items.length,
              selectedIndex: widget.selectedIndex,
              slide: _slide,
              reduceMotion: reduceMotion,
              itemGap: _trackGap,
              textDirection: Directionality.of(context),
              children: [
                // The pill paints under its items (`pointer-events: none`),
                // the way `ui.js` builds the ink first in the wrap.
                IgnorePointer(
                  child: DecoratedBox(
                    key: const ValueKey('cloudyTabBarPill'),
                    decoration: BoxDecoration(
                      color: p.well,
                      borderRadius: CloudyRadii.pillAll,
                    ),
                  ),
                ),
                CloudyControlFamily(
                  child: CloudyReadingOrder(
                    child: Row(
                      spacing: _trackGap,
                      children: [
                        for (var i = 0; i < widget.items.length; i++)
                          Expanded(
                            child: _Item(
                              key: ValueKey('cloudyTabBarItem$i'),
                              index: i,
                              item: widget.items[i],
                              selected: i == widget.selectedIndex,
                              height: height,
                              focusNode: _focusNodes[i],
                              onPressed: () => _select(i),
                              resolved: _fillChannels[i],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    final inset = media.padding.bottom;
    return Stack(
      children: [
        Positioned.fill(
          child: _fade(
            p.bg,
            inset: inset,
            extent: inset + cloudyTabBarGap + cloudyTabBarHeight(context),
          ),
        ),
        // The capsule floats its gap over the OS inset.
        Padding(
          padding: EdgeInsets.only(bottom: inset + cloudyTabBarGap),
          child: Center(
            heightFactor: 1,
            child: SizedBox(
              width: width,
              child: CloudyGlassHost(
                child: CloudyGlassPane(
                  material: material,
                  shape: const CloudyGlassShape.capsule(),
                  tonal: material.ground(p),
                  tonalRadius: CloudyRadii.pillAll,
                  interactive: true,
                  child: track,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The fade under the bar: the page colour, solid through the OS inset (the
/// home indicator), clear at the bar's top edge, just above the capsule.
Widget _fade(Color bg, {required double inset, required double extent}) =>
    CloudyBarFade(
      key: const ValueKey('cloudyTabBarFade'),
      color: bg,
      inset: inset,
      extent: extent,
      bottom: true,
    );

class _PillTrackParentData extends ContainerBoxParentData<RenderBox>;

/// The track holding the shared pill and the items: the pill lays out tight
/// to the selected item's rect and slides to the next one on [slide], the
/// items painting over it. Its first child is the pill, its last the items.
class _PillTrack extends MultiChildRenderObjectWidget {
  /// Constructs the pill track.
  // ignore: unnecessary_type_name_in_constructor
  const _PillTrack({
    required this.itemCount,
    required this.selectedIndex,
    required this.slide,
    required this.reduceMotion,
    required this.itemGap,
    required this.textDirection,
    required super.children,
    super.key,
  });

  final int itemCount;
  final int selectedIndex;
  final Animation<double> slide;
  final bool reduceMotion;
  final double itemGap;
  final TextDirection textDirection;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderPillTrack(
    itemCount: itemCount,
    selectedIndex: selectedIndex,
    slide: slide,
    reduceMotion: reduceMotion,
    itemGap: itemGap,
    textDirection: textDirection,
  );

  @override
  void updateRenderObject(BuildContext context, _RenderPillTrack renderObject) {
    renderObject
      ..itemCount = itemCount
      ..selectedIndex = selectedIndex
      ..slide = slide
      ..reduceMotion = reduceMotion
      ..itemGap = itemGap
      ..textDirection = textDirection;
  }
}

class _RenderPillTrack extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _PillTrackParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _PillTrackParentData> {
  /// Constructs the pill track's render box.
  // ignore: unnecessary_type_name_in_constructor
  _RenderPillTrack({
    required this._itemCount,
    required this._selectedIndex,
    required this._slide,
    required this._reduceMotion,
    required this._itemGap,
    required this._textDirection,
  });

  int _itemCount;
  int _selectedIndex;
  Animation<double> _slide;
  bool _reduceMotion;
  double _itemGap;
  TextDirection _textDirection;

  // The item rects as last laid out, the pill's pose as last painted, and
  // where a running slide started: the start is the one thing a layout
  // cannot re-derive, since it is where the pill stood when the selection
  // moved. A re-derive happens only in performLayout's rect-compare below,
  // which clears the start whenever the geometry changed.
  List<Rect> _itemRects = const [];
  Rect? _pillRect;
  Rect? _from;

  int get itemCount => _itemCount;
  set itemCount(int value) {
    if (value == _itemCount) return;
    _itemCount = value;
    markNeedsLayout();
  }

  int get selectedIndex => _selectedIndex;
  set selectedIndex(int value) {
    if (value == _selectedIndex) return;
    final composited = alwaysNeedsCompositing;
    _selectedIndex = value;
    _from = _pillRect;
    if (composited != alwaysNeedsCompositing) markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  double get itemGap => _itemGap;
  set itemGap(double value) {
    if (value == _itemGap) return;
    _itemGap = value;
    markNeedsLayout();
  }

  Animation<double> get slide => _slide;
  set slide(Animation<double> value) {
    if (identical(value, _slide)) return;
    if (attached) _slide.removeListener(markNeedsPaint);
    _slide = value;
    if (attached) _slide.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  bool get reduceMotion => _reduceMotion;
  set reduceMotion(bool value) {
    if (value == _reduceMotion) return;
    _reduceMotion = value;
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  TextDirection get textDirection => _textDirection;

  // A flip mirrors the row, so the pill lands, never slides across it.
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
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
    if (child.parentData is! _PillTrackParentData) {
      child.parentData = _PillTrackParentData();
    }
  }

  // The items spread evenly across the content's width, `itemGap` between
  // them (the `Expanded` row's own rule); under RTL the row mirrors.
  List<Rect> _deriveRects(Size content) {
    final span = (content.width - (_itemCount - 1) * _itemGap) / _itemCount;
    final rtl = _textDirection == TextDirection.rtl;
    return [
      for (var i = 0; i < _itemCount; i++)
        Rect.fromLTWH(
          rtl
              ? content.width - (i + 1) * span - i * _itemGap
              : i * (span + _itemGap),
          0,
          span,
          content.height,
        ),
    ];
  }

  Rect _targetRect() =>
      _itemRects[_selectedIndex.clamp(0, _itemRects.length - 1)];

  /// Where the pill stands on screen: the selected item's rect, or on the
  /// way to it from where a slide started. The slide ends when its clock
  /// does: a spring passes 1 on the way. A reduced-motion fade shows both
  /// rects, and this reads as whichever one the fade leaves visible.
  Rect _pillPose() {
    final to = _targetRect();
    final from = _from;
    if (from == null || _slide.isCompleted) {
      _from = null;
      return to;
    }
    if (_reduceMotion) return _slide.value < 0.5 ? from : to;
    return Rect.lerp(from, to, _slide.value)!;
  }

  bool _rectsEqual(List<Rect> a, List<Rect> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  // A reduced-motion fade paints the pill through opacity layers: an
  // ancestor's clip takes its layer form only for a child that says so.
  @override
  bool get alwaysNeedsCompositing =>
      firstChild != null && _reduceMotion && _from != null;

  // The pill paints first: the items paint over it, the way the web's ink
  // sits under its segments. The travel is the paint offset's, the pill's
  // laid-out box never leaves the selected item's rect, so a slide never
  // relays out.
  @override
  void paint(PaintingContext context, Offset offset) {
    final from = _from;
    if (_reduceMotion && from != null && !_slide.isCompleted) {
      // No travel: the pill fades out where it stood while the other fades
      // in where it lands, both on the tint clock.
      final t = _slide.value.clamp(0.0, 1.0);
      _pillRect = t < 0.5 ? from : _targetRect();
      _paintPill(context, offset, from, 1 - t);
      _paintPill(context, offset, _targetRect(), t);
    } else {
      _paintPill(context, offset, _pillRect = _pillPose(), 1);
    }
    var child = childAfter(firstChild!);
    while (child != null) {
      context.paintChild(
        child,
        (child.parentData! as _PillTrackParentData).offset + offset,
      );
      child = childAfter(child);
    }
  }

  void _paintPill(
    PaintingContext context,
    Offset offset,
    Rect rect,
    double opacity,
  ) {
    // The pane clips nothing of its own, and a spring passes 1 on the way:
    // past the end items the pill paints outside the capsule's rounded end.
    // The web's ink never leaves its wrap, so the pill is clipped to the
    // pane's outline: the track's box grown by the pane's pad, a stadium.
    final bounds = Rect.fromLTRB(
      -_trackPad,
      -_trackPad,
      size.width + _trackPad,
      size.height + _trackPad,
    );
    context.pushClipRRect(
      alwaysNeedsCompositing,
      offset,
      bounds,
      RRect.fromRectAndRadius(bounds, Radius.circular(bounds.height / 2)),
      (context, offset) => _paintPillAt(context, offset, rect, opacity),
    );
  }

  void _paintPillAt(
    PaintingContext context,
    Offset offset,
    Rect rect,
    double opacity,
  ) {
    final at = rect.topLeft + offset;
    final alpha = (opacity.clamp(0.0, 1.0) * 255).round();
    if (alpha == 0) return;
    if (alpha == 255) {
      context.paintChild(firstChild!, at);
      return;
    }
    context.pushOpacity(
      at,
      alpha,
      (context, offset) => context.paintChild(firstChild!, offset),
    );
  }

  // The pill's paint bounds follow its on-screen pose, not its laid-out box.
  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (identical(child, firstChild)) {
      final pill = _pillRect;
      if (pill != null) {
        transform.translateByDouble(pill.left, pill.top, 0, 1);
        return;
      }
    }
    super.applyPaintTransform(child, transform);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  // The pill is out of flow; the items decide the intrinsic extent.
  @override
  double computeMinIntrinsicWidth(double height) =>
      lastChild!.getMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      lastChild!.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) =>
      lastChild!.getMinIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      lastChild!.getMaxIntrinsicHeight(width);

  @override
  void performLayout() {
    final content = lastChild!..layout(constraints, parentUsesSize: true);
    size = constraints.constrain(content.size);
    final rects = _deriveRects(content.size);
    if (!_rectsEqual(rects, _itemRects)) {
      // A new item list or a new geometry: re-placed, never a stale slide.
      _itemRects = rects;
      _from = null;
      _pillRect = null;
    }
    final target = _itemRects[_selectedIndex.clamp(0, _itemRects.length - 1)];
    final pillChild = firstChild!;
    final data = pillChild.parentData! as _PillTrackParentData;
    pillChild.layout(BoxConstraints.tight(target.size));
    data.offset = target.topLeft;
  }
}

/// One item's hover fill: the track paints it below the shared pill, so a
/// hovered item keeps its tint while the pill stays visible across it. It
/// keeps no hover state or transform of its own: the item's [CloudyPress]
/// reports its resolved state into [channel], the fill's tint rides the
/// reported hover and its box wears the reported transform, so the fill and
/// the item body move and tint together on every frame.
class _HoverFill extends StatefulWidget {
  /// Constructs one item's hover fill.
  // ignore: unnecessary_type_name_in_constructor
  const _HoverFill({
    required this.index,
    required this.height,
    required this.selected,
    required this.channel,
  });

  final int index;
  final double height;
  final bool selected;
  final ValueListenable<CloudyPressResolved> channel;

  @override
  State<_HoverFill> createState() => _HoverFillState();
}

class _HoverFillState extends State<_HoverFill> {
  late bool _hovered;

  @override
  void initState() {
    super.initState();
    _hovered = widget.channel.value.hovered;
    widget.channel.addListener(_onChannel);
  }

  @override
  void didUpdateWidget(covariant _HoverFill oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.channel, widget.channel)) {
      oldWidget.channel.removeListener(_onChannel);
      _hovered = widget.channel.value.hovered;
      widget.channel.addListener(_onChannel);
    }
  }

  @override
  void dispose() {
    widget.channel.removeListener(_onChannel);
    super.dispose();
  }

  // A hover change is reported from the item's own pointer events, so it may
  // rebuild the decoration here; a transform change is reported from the
  // press's animation frames, inside its build, where a sibling widget may
  // only repaint, so it sets the fill's transform on its render box alone.
  void _onChannel() {
    final state = widget.channel.value;
    if (state.hovered != _hovered) {
      _hovered = state.hovered;
      setState(() {});
      return;
    }
    (context.findRenderObject()! as RenderTransform).transform =
        state.transform;
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final state = widget.channel.value;
    _hovered = state.hovered;
    return Transform(
      transform: state.transform,
      alignment: Alignment.center,
      child: AnimatedContainerPreserved(
        key: ValueKey('cloudyTabBarHoverFill${widget.index}'),
        duration: CloudyMotion.tint,
        curve: CloudyMotion.standard,
        height: widget.height,
        // One box in every state, clear unless hovered and unselected: a
        // hover change, and the selection a click makes, fade its colour on
        // the tint clock, where a box added or dropped would cut.
        decoration: BoxDecoration(
          color: state.hovered && !widget.selected ? p.surface2 : null,
          borderRadius: CloudyRadii.pillAll,
        ),
      ),
    );
  }
}

class _NativeTabBar extends StatefulWidget {
  /// Constructs the native tab bar.
  // ignore: unnecessary_type_name_in_constructor
  const _NativeTabBar({required this.bar});

  final CloudyTabBar bar;

  @override
  State<_NativeTabBar> createState() => _NativeTabBarState();
}

class _NativeTabBarState extends State<_NativeTabBar> {
  double? _extent;
  bool _glyphsReady = false;
  CloudyBarExtents? _extents;
  // Bumped after each native selection, so the next build pushes Dart's
  // selection back even when the app kept it.
  int _resync = 0;

  Iterable<CloudyIcons> get _icons => widget.bar.items.map((item) => item.icon);

  @override
  void initState() {
    super.initState();
    _loadGlyphs();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _extents = CloudyBarExtentsScope.maybeOf(context);
  }

  @override
  void didUpdateWidget(_NativeTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_icons.every(cloudyBarGlyphSettled)) _loadGlyphs();
  }

  void _loadGlyphs() {
    _glyphsReady = _icons.every(cloudyBarGlyphSettled);
    if (_glyphsReady) return;
    // A glyph that fails to render is reported there and its item shows
    // without it.
    unawaited(
      cloudyBarGlyphs(_icons).then((_) {
        if (mounted) setState(() => _glyphsReady = true);
      }),
    );
  }

  VoidCallback? _onEvent(String method, Object? arguments) {
    switch ((method, arguments)) {
      case ('selected', {'index': final int index})
          when index >= 0 && index < widget.bar.items.length:
        setState(() => _resync++);
        // A new tab ticks; the selected one picked again does not.
        if (index != widget.bar.selectedIndex) cloudySelectionTick(context);
        return () => widget.bar.onSelected(index);
      default:
        return null;
    }
  }

  void _onExtent(double extent) {
    setState(() => _extent = extent);
    _extents?.bottom = extent;
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    // Apple's colours in the app's theme, not the OS appearance.
    final dark = Theme.of(context).brightness == Brightness.dark;
    final inset = MediaQuery.paddingOf(context).bottom;
    final extent = _extent ?? inset + cloudyNativeTabBarHeight;
    final bar = widget.bar;
    return SizedBox(
      height: extent,
      child: Stack(
        fit: StackFit.expand,
        children: [
          _fade(p.bg, inset: inset, extent: extent),
          if (_glyphsReady)
            CloudyNativeBar(
              name: 'tab bar',
              viewType: 'cloudy_xui/tabbar',
              payload: {
                'items': [
                  for (final item in bar.items)
                    {
                      'label': item.label,
                      'icon': cloudyBarGlyph(item.icon),
                      'badge': item.badge,
                    },
                ],
                'selected': bar.selectedIndex,
                'accent': p.accent.toARGB32(),
                'chip': p.surface2.toARGB32(),
                'chipText': p.text3.toARGB32(),
                'dark': dark,
              },
              signature: [
                for (final item in bar.items)
                  '${item.label}|${item.icon.name}|${item.badge}',
                bar.selectedIndex,
                p.accent.toARGB32(),
                p.surface2.toARGB32(),
                p.text3.toARGB32(),
                dark,
                _resync,
              ].join('\n'),
              onEvent: _onEvent,
              onExtent: _onExtent,
            ),
        ],
      ),
    );
  }
}

class _Item extends StatelessWidget {
  /// Constructs one item.
  // ignore: unnecessary_type_name_in_constructor
  const _Item({
    required this.index,
    required this.item,
    required this.selected,
    required this.height,
    required this.focusNode,
    required this.onPressed,
    required this.resolved,
    super.key,
  });

  final int index;
  final CloudyTabBarItem item;
  final bool selected;
  final double height;
  final FocusNode focusNode;
  final VoidCallback onPressed;

  /// The bar's channel for this item: the press reports its resolved state
  /// here for the hover fill under the pill.
  final ValueNotifier<CloudyPressResolved> resolved;

  @override
  Widget build(BuildContext context) {
    final badge = item.badge;
    return CloudyPress(
      onPressed: onPressed,
      focusNode: focusNode,
      button: false,
      selected: selected,
      semanticLabel: badge == null ? item.label : '${item.label} $badge',
      resolved: resolved,
      builder: (
        context, {
        required hovered,
        required pressed,
        required focused,
      }) => _body(context, hovered: hovered, focused: focused),
    );
  }

  Widget _body(
    BuildContext context, {
    required bool hovered,
    required bool focused,
  }) {
    final p = CloudyTokens.of(context).palette;
    final scaler = MediaQuery.textScalerOf(context);
    final ink = selected
        ? CloudyMix.accentLabel(p)
        : hovered
        ? p.text2
        : p.text3;
    // `.tab-box`'s `color` transition: the label and the glyph's
    // `currentColor` share the one property.
    final content = TweenAnimationBuilderPreserved<Color?>(
      tween: ColorTween(end: ink),
      duration: CloudyMotion.tint,
      curve: CloudyMotion.standard,
      builder: (context, tint, _) {
        final color = tint ?? ink;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _icon(p, scaler, color),
            const SizedBox(height: _iconGap),
            SizedBox(
              height: scaler.scale(_labelStyle.fontSize!) * _labelStyle.height!,
              child: Center(
                widthFactor: 1,
                child: Text(
                  item.label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: _labelStyle.copyWith(color: color),
                ),
              ),
            ),
          ],
        );
      },
    );
    return cloudyFocusRing(
      focused: focused,
      accent: p.accent,
      radius: CloudyRadii.pill,
      // The selection drops the keyline: `.tab-box.active` sets its own
      // box-shadow and `.tabs-boxed-wrap.has-ink .tab-box.active` sets none,
      // either outranking the base `:focus-visible` one.
      keyline: selected ? null : p.bg,
      child: AnimatedContainerPreserved(
        key: const ValueKey('cloudyTabBarItemBody'),
        duration: CloudyMotion.tint,
        curve: CloudyMotion.standard,
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: _padX),
        alignment: Alignment.center,
        child: content,
      ),
    );
  }

  Widget _icon(CloudyPalette p, TextScaler scaler, Color ink) {
    final glyph = IconTheme(
      data: IconThemeData(
        color: ink,
        // `.navbar-link svg { opacity: var(--icon-dim) }`, 1 when active.
        opacity: selected ? 1 : p.iconDim,
      ),
      child: CloudyIcon(item.icon, size: CloudyIconSize.lg),
    );
    final badge = item.badge;
    if (badge == null) return glyph;
    final chip = Container(
      key: ValueKey('cloudyTabBarBadge$index'),
      height:
          scaler.scale(_badgeStyle.fontSize!) * _badgeStyle.height! +
          2 * _badgePadY,
      padding: const EdgeInsets.symmetric(horizontal: _badgePadX),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? null : p.surface2,
        borderRadius: CloudyRadii.pillAll,
      ),
      child: Text(
        badge,
        maxLines: 1,
        softWrap: false,
        style: _badgeStyle.copyWith(
          color: selected ? CloudyMix.accentLabel(p) : p.text3,
        ),
      ),
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        glyph,
        // The chip rides the glyph's top end corner.
        PositionedDirectional(
          top: -CloudySpace.s1,
          start: CloudySpace.s3,
          child: chip,
        ),
      ],
    );
  }
}
