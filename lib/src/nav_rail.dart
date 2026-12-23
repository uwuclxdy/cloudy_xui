// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyNavRail: the sidebar's head and nav list (components.css "---- Sidebar
// nav ----", "---- Rail collapse: 252px to 66px, animated ----", the geometry
// and label blocks after it; references/shells.md "Sidebar"). A surface-1
// column with a line-soft right edge holds an optional head above the groups:
// a tracked-caps label in text-4 over 34px rows two apart, groups 12 apart. A
// row is its own dot, an optional 14px glyph, its 14px label and an optional
// `.nav-badge` at its end: text-3 at rest, text-2 on surface-2 under the
// pointer, text at 500 on the accent-quiet band when active, every colour on
// --dur-tint. The active row's own dot is the marker: it grows 6x6 to 6x16 and
// takes the accent and its glow while the leaving row's dot shrinks back on
// the same frame, over --dur-near (on Android the fast spring); there is no
// sliding bar. The list wears the scroll-edge fade inside the column.
//
// `brand` and `onCollapsedChanged` draw the head, `.sidebar-logo`: the mark and
// the wordmark over a line-soft rule, the collapse chevron in the slot the row
// keeps for it. It sits above the scroll-edge fade, pinned: the list alone
// scrolls, and a column shorter than the head clips it, the web's `.sidebar {
// overflow: hidden }`. The chevron only asks; `collapsed` stays the app's.
// Every inset is the web's logical one, so a right-to-left rail mirrors whole;
// only the column's edge border is physical, as `border-right` is.
//
// `collapsed` folds the column to the 66px rail. The move runs on one number,
// the web's `--rail` (1 the 252px column, 0 the rail): the width, the list's
// inset, each row's margin, width and padding and every value of the head are
// all functions of it, and all monotone, so the rows become centred 40px pills
// with their dots dead centre and the chevron rides the closing edge to sit
// above the mark, turning as it goes, while the rule mixes away. The mark is
// 28 + 8 * rail, shells.md's 36 open and 28 folded and the size the chevron's
// centring assumes, where components.css leaves it 36. A badge leaves past the
// closing edge, never over the dot. Expanding is the entrance (--dur-far,
// ease-out; on Android the default spring, held at the column's width), folding
// the exit at 0.6x (--dur-out-far, ease). Width and padding animate layout, the
// web's named deviation: a rail fold moves where the page starts, which no
// transform does. The labels, the wordmark and the badges crossfade on their
// own clock (out --dur-out-near ease, in --dur-near ease-out); a folded group
// label, a plain wordmark and a badge leave the semantics tree, a row and a
// wordmark link keep their names. Reduced motion snaps the fold and the dot and
// keeps every fade.
// The coarse block floors the rows and the chevron at 44, and the link's hit
// box around the mark, its look and every layout value unmoved.
import 'dart:math' as math;

import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/label.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/scroll_fade.dart';
import 'package:cloudy_xui/src/sona.dart';
import 'package:cloudy_xui/src/spring.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// A nav row's band and label: `.nav-item` text-3 on nothing, `:hover`
/// text-2 on surface-2, `.active` text on the accent-quiet band. The band
/// rule follows every hover in the web file, so a hovered active row keeps it.
({Color band, Color label}) cloudyNavRowColors(
  CloudyPalette p, {
  required bool active,
  required bool hovered,
}) {
  if (active) return (band: p.accentQuiet, label: p.text);
  if (hovered) return (band: p.surface2, label: p.text2);
  return (band: const Color(0x00000000), label: p.text3);
}

/// A nav row dot's colour: `.nav-dot` text-4, `.nav-item:hover .nav-dot`
/// text-3, `.nav-item.active .nav-dot` accent (after the hover in the file).
Color cloudyNavDotColor(
  CloudyPalette p, {
  required bool active,
  required bool hovered,
}) {
  if (active) return p.accent;
  return hovered ? p.text3 : p.text4;
}

/// A row badge's fill and label: `.nav-badge` text-3 on surface-2, `.active`
/// drops the fill for the band and takes the accent label.
({Color fill, Color label}) cloudyNavBadgeColors(
  CloudyPalette p, {
  required bool active,
}) {
  if (active) {
    return (fill: const Color(0x00000000), label: CloudyMix.accentLabel(p));
  }
  return (fill: p.surface2, label: p.text3);
}

/// The chevron's box and glyph: `.sidebar-collapse` text-4 on nothing,
/// `:hover` text-2 on surface-2.
({Color box, Color glyph}) cloudyNavCollapseColors(
  CloudyPalette p, {
  required bool hovered,
}) {
  if (hovered) return (box: p.surface2, glyph: p.text2);
  return (box: const Color(0x00000000), glyph: p.text4);
}

/// One row of the nav list: its label, an optional glyph and an optional badge.
class CloudyNavItem {
  /// Constructs a [CloudyNavItem].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyNavItem(this.label, {this.icon, this.badge});

  /// The row label, sentence case.
  final String label;

  /// The optional 14px row glyph (`.nav-item svg`), dimmed at rest.
  final CloudyIcons? icon;

  /// The `.nav-badge` count at the row's end, as authored; null draws none.
  final String? badge;
}

/// The sidebar's brand row: the mark and the wordmark.
class CloudyNavBrand {
  /// Constructs a [CloudyNavBrand].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyNavBrand({required this.name, this.image, this.onPressed});

  /// The wordmark.
  final String name;

  /// The image in the mark's slot; null draws the striped slot.
  final ImageProvider? image;

  /// Makes the mark and the wordmark one home link; null draws no target.
  final VoidCallback? onPressed;
}

/// One group of rows under an optional tracked-caps label.
class CloudyNavGroup {
  /// Constructs a [CloudyNavGroup].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyNavGroup({required this.items, this.label});

  /// The `.nav-group-label` as authored (painted uppercase); null draws none.
  final String? label;

  /// The rows, top to bottom.
  final List<CloudyNavItem> items;
}

/// One widget for the nav rail: the sidebar column, its optional brand and
/// collapse chevron, and its nav list, one row active, foldable to the 66px
/// rail.
///
/// ```dart
/// CloudyNavRail(
///   brand: CloudyNavBrand(name: 'Acme', onPressed: goHome),
///   groups: const [
///     CloudyNavGroup(
///       label: 'Foundation',
///       items: [CloudyNavItem('Colors'), CloudyNavItem('Inputs', badge: '4')],
///     ),
///   ],
///   selectedIndex: index,
///   onSelected: (i) => setState(() => index = i),
///   collapsed: folded,
///   onCollapsedChanged: (value) => setState(() => folded = value),
/// )
/// ```
///
/// The column takes the height it is given: the head stays pinned at its top
/// and the list scrolls in the rest. Under an unbounded height it is the head
/// and the list at their own heights.
///
/// Tab and a screen reader meet the brand link, then the chevron, then the
/// rows, open or folded and in either direction, as the web's DOM orders
/// them; the folded chevron sits above the mark without moving ahead of it.
/// Tab takes the rail as one run, before or after a page's controls and
/// never among them, so a fold leaves every Tab count as it was; a reader
/// keeps a page's own nodes in the order they read in beside the rail.
class CloudyNavRail extends StatefulWidget {
  /// Constructs a [CloudyNavRail].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyNavRail({
    required this.groups,
    required this.selectedIndex,
    required this.onSelected,
    super.key,
    this.collapsed = false,
    this.brand,
    this.onCollapsedChanged,
    this.collapseLabel = 'Collapse sidebar',
    this.expandLabel = 'Expand sidebar',
  });

  /// The groups, top to bottom.
  final List<CloudyNavGroup> groups;

  /// The active row, counted across the groups in order; null marks none.
  final int? selectedIndex;

  /// Invoked with a row's index on a tap, Enter, or Space.
  final ValueChanged<int> onSelected;

  /// Whether the column is folded to the 66px rail.
  final bool collapsed;

  /// The brand row; null draws none.
  final CloudyNavBrand? brand;

  /// Invoked with the state the chevron asks for; null draws no chevron. A
  /// layout under 768px wide passes null: the web shows no chevron there.
  final ValueChanged<bool>? onCollapsedChanged;

  /// The chevron's name while the column is open.
  final String collapseLabel;

  /// The chevron's name while the column is folded.
  final String expandLabel;

  @override
  State<CloudyNavRail> createState() => _CloudyNavRailState();
}

class _CloudyNavRailState extends State<CloudyNavRail>
    with TickerProviderStateMixin {
  // `.sidebar` 252px, `.sidebar.rail` 66px, a 1px right border inside both.
  static const double _wide = 252;
  static const double _rail = 66;
  static const double _border = 1;
  // `.sidebar { padding: 16px 0 }`, `.sidebar-nav { padding: 0 12px }`.
  static const EdgeInsets _columnPad = EdgeInsets.only(
    top: CloudySpace.s4,
    bottom: CloudySpace.s4,
    right: _border,
  );
  static const double _navPad = CloudySpace.s3;
  // `.nav-group { margin-bottom: 12px; gap: 2px }`, `.nav-group-label
  // { height: 26px; padding: 0 8px }`.
  static const double _groupGap = CloudySpace.s3;
  static const double _rowGap = 2;
  static const double _labelHeight = 26;
  // `.nav-item { height: 34px; padding: 0 8px; gap: 8px }`, the rail's 40px
  // pill (12.5px of margin a side) and its 17px dot inset.
  static const double _rowHeight = 34;
  static const double _rowPad = CloudySpace.s2;
  static const double _pillMargin = 12.5;
  static const double _pillPadExtra = 9;
  // `.nav-dot` 6px, grown to `var(--space-4)`; `.nav-item svg` 14px.
  static const double _dot = 6;
  static const double _dotGrown = CloudySpace.s4;
  static const double _glyph = 14;
  // `.nav-badge { padding: 3px 7px }`; a badge and its gap take what the row's
  // content box leaves past the dot and its gap, so the marker always shows.
  static const EdgeInsets _badgePad = EdgeInsets.symmetric(
    horizontal: 7,
    vertical: 3,
  );
  static const double _badgeMax =
      _wide - _border - 2 * (_navPad + _rowPad) - _dot - _rowPad;
  // `--cbtn`; the mark's 28px folded and 36px open, the first also the height
  // `--cbtn-rise` and the chevron's top measure from; the logo row's 16px
  // inset, the 3px more it takes folded, and the 64px line the folded chevron
  // centres on.
  static const double _cbtn = 26;
  static const double _markFolded = 28;
  static const double _markOpen = 36;
  static const double _headPad = CloudySpace.s4;
  static const double _headPadFolded = 3;
  static const double _centreLine = 64;
  // The head's Tab and reading order: `.sidebar-logo`, then
  // `.sidebar-collapse`.
  static const double _linkOrder = 0;
  static const double _chevronOrder = 1;

  // `400 var(--t-3)/1 var(--font-sans)`; `.active` takes 500.
  static final TextStyle _rowStyle = CloudyType.base.copyWith(height: 1);
  // `.logo-name { font: 600 var(--t-4)/1.25; letter-spacing: -0.02em }`.
  static final TextStyle _nameStyle = CloudyType.md.copyWith(
    fontWeight: CloudyType.w600,
    height: 1.25,
    letterSpacing: -0.32,
  );
  // `.nav-badge { font: 500 10px/1 var(--font-mono) }`.
  static const TextStyle _badgeStyle = TextStyle(
    fontFamily: CloudyType.monoFamily,
    fontSize: 10,
    height: 1,
    fontWeight: CloudyType.w500,
  );

  late final AnimationController _fold;
  late final AnimationController _fade;
  late List<FocusNode> _focusNodes;
  final FocusNode _brandFocus = FocusNode();
  final FocusNode _collapseFocus = FocusNode();
  final _RailTraversalPolicy _traversal = _RailTraversalPolicy();
  // The link's node names it as the chevron's reading parent; one per rail,
  // since the identifier is unique in the semantics tree.
  final Object _headReading = Object();

  int get _rowCount =>
      widget.groups.fold(0, (sum, group) => sum + group.items.length);

  @override
  void initState() {
    super.initState();
    final open = widget.collapsed ? 0.0 : 1.0;
    // The fold runs whenever the package's reduced-motion reading is off, which
    // an app can force through `MediaQuery` (Reduce Motion overrides it), so
    // the OS disable-animations flag must not cut it to the 5% a normal
    // controller runs under it.
    _fold = AnimationController(
      vsync: this,
      value: open,
      animationBehavior: AnimationBehavior.preserve,
    );
    // The web keeps the rail's opacity transitions under reduced motion, so
    // the OS disable-animations flag must not cut the fade to the 5% a normal
    // controller runs under it.
    _fade = AnimationController(
      vsync: this,
      value: open,
      animationBehavior: AnimationBehavior.preserve,
    );
    _focusNodes = List.generate(_rowCount, (_) => FocusNode());
  }

  @override
  void didUpdateWidget(covariant CloudyNavRail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_focusNodes.length != _rowCount) {
      for (final node in _focusNodes) {
        node.dispose();
      }
      _focusNodes = List.generate(_rowCount, (_) => FocusNode());
    }
    if (oldWidget.collapsed == widget.collapsed) return;
    final folding = widget.collapsed;
    final target = folding ? 0.0 : 1.0;
    if (cloudyReduceMotion(context)) {
      _fold.value = target;
    } else if (folding) {
      _fold.animateTo(
        target,
        duration: CloudyMotion.outFar,
        curve: CloudyMotion.standard,
      );
    } else {
      // The fold's bounds hold the open move at the column's width: the
      // insets the rail derives from it never go negative.
      final open = cloudyMove(
        Theme.of(context).platform,
        CloudyMotion.far,
        CloudyMotion.easeOut,
      );
      _fold.animateTo(target, duration: open.duration, curve: open.move);
    }
    _fade.animateTo(
      target,
      duration: folding ? CloudyMotion.outNear : CloudyMotion.near,
      curve: folding ? CloudyMotion.standard : CloudyMotion.easeOut,
    );
  }

  @override
  void dispose() {
    for (final node in _focusNodes) {
      node.dispose();
    }
    _brandFocus.dispose();
    _collapseFocus.dispose();
    _fold.dispose();
    _fade.dispose();
    super.dispose();
  }

  bool _coarse(BuildContext context) {
    final platform = Theme.of(context).platform;
    return platform == TargetPlatform.iOS || platform == TargetPlatform.android;
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final dim = p.iconDim;
    final coarse = _coarse(context);
    final rowHeight = coarse ? CloudyControls.minTarget : _rowHeight;
    final cbtn = coarse ? CloudyControls.minTarget : _cbtn;
    // One Tab sequence open and folded, the head's link and chevron and then
    // the rows, before or after a page's controls but never between them: the
    // page's reading order would otherwise thread its own controls through
    // the rows by geometry, which the fold changes.
    return FocusTraversalGroup(
      policy: _traversal,
      child: _railBody(p, dim: dim, rowHeight: rowHeight, cbtn: cbtn),
    );
  }

  Widget _railBody(
    CloudyPalette p, {
    required double dim,
    required double rowHeight,
    required double cbtn,
  }) {
    return AnimatedBuilder(
      animation: Listenable.merge([_fold, _fade]),
      builder: (context, _) {
        final rail = _fold.value;
        final fade = _fade.value;
        final hidden = widget.collapsed && fade == 0;
        var index = 0;
        var groupIndex = 0;
        return SizedBox(
          width: _rail + (_wide - _rail) * rail,
          child: DecoratedBox(
            key: const ValueKey('cloudyNavRail'),
            decoration: BoxDecoration(
              color: p.surface1,
              border: Border(right: BorderSide(color: p.lineSoft)),
            ),
            child: _RailColumn(
              children: [
                if (widget.brand != null || widget.onCollapsedChanged != null)
                  _head(p, rail: rail, fade: fade, cbtn: cbtn),
                // `.sidebar-nav` wears the scroll-edge fade; the head,
                // the rail's surface and border stay outside the mask.
                CloudyScrollFade(
                  axis: Axis.vertical,
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(horizontal: _navPad * rail),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final group in widget.groups)
                          Padding(
                            padding: const EdgeInsets.only(bottom: _groupGap),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              spacing: _rowGap,
                              children: [
                                if (group.label case final label?)
                                  _groupLabel(
                                    p,
                                    label,
                                    groupIndex++,
                                    fade: fade,
                                    hidden: hidden,
                                  ),
                                for (final item in group.items)
                                  _row(
                                    p,
                                    item,
                                    index++,
                                    rail: rail,
                                    fade: fade,
                                    hidden: hidden,
                                    height: rowHeight,
                                    dim: dim,
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // `.sidebar-logo` and its `--rail` geometry. The chevron travels on insets,
  // so the row's flex line is the brand alone at every width; with no brand
  // the mark's height stays, so the rows sit where they would under one.
  Widget _head(
    CloudyPalette p, {
    required double rail,
    required double fade,
    required double cbtn,
  }) {
    final folded = 1 - rail;
    final chevron = widget.onCollapsedChanged != null;
    final slot = chevron ? cbtn + CloudySpace.s2 : 0.0;
    final rise = chevron ? math.max(0, (cbtn - _markFolded) / 2) : 0.0;
    final mark = _markFolded + (_markOpen - _markFolded) * rail;
    final top = rise * rail + slot * folded;
    final brand = widget.brand;
    // The link's coarse floor is a finger's, taken out of the head's padding,
    // so its box grows with nothing moving. With no chevron above it there is
    // no padding over the mark, and it grows downward alone.
    final floored = _coarse(context) && brand?.onPressed != null;
    final side = floored
        ? (CloudyControls.minTarget - _markFolded) / 2 * folded
        : 0.0;
    final reach = floored ? CloudyControls.minTarget - mark : 0.0;
    final over = math.min(reach / 2, top);
    return Padding(
      padding: const EdgeInsets.only(bottom: CloudySpace.s3),
      child: Container(
        key: const ValueKey('cloudyNavBrand'),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: p.lineSoft.withValues(alpha: p.lineSoft.a * rail),
            ),
          ),
        ),
        child: Stack(
          children: [
            Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                _headPad + _headPadFolded * folded - side,
                top - over,
                _headPad + slot * rail - side,
                _headPad - (reach - over),
              ),
              child: brand == null
                  ? SizedBox(height: mark)
                  : _brand(
                      p,
                      brand,
                      mark: mark,
                      rail: rail,
                      fade: fade,
                      floor: EdgeInsets.fromLTRB(
                        side,
                        over,
                        side,
                        reach - over,
                      ),
                    ),
            ),
            if (chevron)
              PositionedDirectional(
                top: math.max(0, (_markFolded - cbtn) / 2) * rail,
                end: _headPad * rail + (_centreLine - cbtn) / 2 * folded,
                child: _HeadOrder(
                  order: _chevronOrder,
                  // Read right after the link, never where the folded
                  // chevron sits above the mark; with no link it reads where
                  // it stands.
                  readingParent: brand?.onPressed == null ? null : _headReading,
                  child: _collapse(p, size: cbtn, rail: rail),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _brand(
    CloudyPalette p,
    CloudyNavBrand brand, {
    required double mark,
    required double rail,
    required double fade,
    required EdgeInsets floor,
  }) {
    // `--mark-corner`: r1 open, 7/6 of it on the folded 28px mark, half its
    // side, so the folded mark is the one full circle.
    final corner = CloudyRadii.r1 * (1 + (1 - rail) / 6);
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CloudySona.mark(size: mark, radius: corner, image: brand.image),
        // The name, its gap and its line take no room in the rail, so a link's
        // box is the mark. It clips at the slot's edge rather than under the
        // chevron.
        Flexible(
          child: ClipRect(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: rail,
              heightFactor: rail,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: CloudySpace.s2,
                ),
                child: Opacity(
                  opacity: fade,
                  child: Text(
                    brand.name,
                    key: const ValueKey('cloudyNavBrandName'),
                    maxLines: 1,
                    softWrap: false,
                    style: CloudyType.scaled(
                      _nameStyle,
                      MediaQuery.textScalerOf(context),
                    ).copyWith(color: p.text),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
    final onPressed = brand.onPressed;
    if (onPressed == null) return content;
    return _HeadOrder(
      order: _linkOrder,
      readsChildren: _headReading,
      child: CloudyPress(
        key: const ValueKey('cloudyNavBrandLink'),
        onPressed: onPressed,
        focusNode: _brandFocus,
        // No jelly press: the web's press block names `.btn` and `.tab-box`.
        squash: false,
        button: false,
        link: true,
        semanticLabel: brand.name,
        touchBand: floor,
        builder:
            (context, {required hovered, required pressed, required focused}) =>
                Padding(
                  padding: floor,
                  child: cloudyFocusRing(
                    focused: focused,
                    accent: p.accent,
                    // The link's ring traces the mark's corner.
                    radius: corner,
                    keyline: p.bg,
                    child: content,
                  ),
                ),
      ),
    );
  }

  Widget _collapse(
    CloudyPalette p, {
    required double size,
    required double rail,
  }) {
    final collapsed = widget.collapsed;
    final rest = cloudyNavCollapseColors(p, hovered: false);
    final hover = cloudyNavCollapseColors(p, hovered: true);
    return CloudyPress(
      key: const ValueKey('cloudyNavCollapse'),
      onPressed: () => widget.onCollapsedChanged?.call(!widget.collapsed),
      focusNode: _collapseFocus,
      // No jelly press: the web's press block names `.btn` and `.tab-box`.
      squash: false,
      expanded: !collapsed,
      semanticLabel: collapsed ? widget.expandLabel : widget.collapseLabel,
      builder:
          (context, {required hovered, required pressed, required focused}) =>
              cloudyFocusRing(
                focused: focused,
                accent: p.accent,
                radius: CloudyRadii.r1,
                // `.sidebar-collapse:focus-visible { outline-offset: -2px;
                // box-shadow: none }`: inside the box, no keyline.
                offset: -2,
                // `background` and `color`: one transition each.
                child: TweenAnimationBuilderPreserved<Color?>(
                  tween: ColorTween(end: hovered ? hover.box : rest.box),
                  duration: CloudyMotion.tint,
                  curve: CloudyMotion.standard,
                  builder: (context, box, child) => Container(
                    key: const ValueKey('cloudyNavCollapseBox'),
                    width: size,
                    height: size,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: box,
                      borderRadius: CloudyRadii.all,
                    ),
                    child: child,
                  ),
                  child: Transform.rotate(
                    key: const ValueKey('cloudyNavCollapseGlyph'),
                    angle: math.pi * (1 - rail),
                    child: TweenAnimationBuilderPreserved<Color?>(
                      tween: ColorTween(
                        end: hovered ? hover.glyph : rest.glyph,
                      ),
                      duration: CloudyMotion.tint,
                      curve: CloudyMotion.standard,
                      builder: (context, glyph, child) => IconTheme(
                        data: IconThemeData(color: glyph, size: _glyph),
                        child: child!,
                      ),
                      child: const CloudyIcon(CloudyIcons.chevronLeft),
                    ),
                  ),
                ),
              ),
    );
  }

  Widget _groupLabel(
    CloudyPalette p,
    String label,
    int g, {
    required double fade,
    required bool hidden,
  }) {
    // The label stays in layout at its own height through the fold, so no
    // row jumps; folded, it leaves the tree once its fade completes.
    return ExcludeSemantics(
      excluding: hidden,
      child: ClipRect(
        child: Container(
          key: ValueKey('cloudyNavGroupLabel$g'),
          height: _labelHeight,
          padding: const EdgeInsets.symmetric(horizontal: _rowPad),
          alignment: AlignmentDirectional.centerStart,
          child: Opacity(
            opacity: fade,
            child: CloudyCaps(label, color: p.text4, nowrap: true),
          ),
        ),
      ),
    );
  }

  Widget _row(
    CloudyPalette p,
    CloudyNavItem item,
    int i, {
    required double rail,
    required double fade,
    required bool hidden,
    required double height,
    required double dim,
  }) {
    final active = i == widget.selectedIndex;
    final reduce = cloudyReduceMotion(context);
    final folded = 1 - rail;
    final badge = item.badge;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: _pillMargin * folded),
      child: CloudyPress(
        onPressed: () => widget.onSelected(i),
        focusNode: _focusNodes[i],
        // No jelly press: the web's press block names `.btn` and `.tab-box`.
        squash: false,
        selected: active,
        semanticLabel: badge == null || hidden
            ? item.label
            : '${item.label} $badge',
        builder:
            (context, {required hovered, required pressed, required focused}) {
              final colors = cloudyNavRowColors(
                p,
                active: active,
                hovered: hovered,
              );
              return cloudyFocusRing(
                focused: focused,
                accent: p.accent,
                radius: CloudyRadii.r1,
                // The bg keyline as a ring: the band is translucent or clear,
                // and a shadow would fill it with bg.
                keyline: p.bg,
                child: TweenAnimationBuilderPreserved<Color?>(
                  tween: ColorTween(end: colors.band),
                  duration: CloudyMotion.tint,
                  curve: CloudyMotion.standard,
                  builder: (context, band, child) => Container(
                    key: ValueKey('cloudyNavRow$i'),
                    height: height,
                    padding: EdgeInsetsDirectional.only(end: _rowPad * rail),
                    clipBehavior: Clip.hardEdge,
                    decoration: BoxDecoration(
                      color: band,
                      borderRadius: CloudyRadii.all,
                    ),
                    child: child,
                  ),
                  child: Row(
                    children: [
                      // The row clips its own overflow: a label slides under
                      // the closing edge rather than reflowing. Beside a badge
                      // it clips at the badge's gap, the band's start left
                      // alone so the clip spares the dot's glow.
                      Expanded(
                        child: ClipRect(
                          clipBehavior: badge == null
                              ? Clip.none
                              : Clip.hardEdge,
                          child: Padding(
                            padding: EdgeInsetsDirectional.only(
                              start: _rowPad + _pillPadExtra * folded,
                            ),
                            child: OverflowBox(
                              alignment: AlignmentDirectional.centerStart,
                              maxWidth: double.infinity,
                              child: _rowContent(
                                p,
                                item,
                                i,
                                active: active,
                                hovered: hovered,
                                label: colors.label,
                                fade: fade,
                                dim: dim,
                                reduce: reduce,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (badge != null)
                        _badge(
                          p,
                          badge,
                          i,
                          active: active,
                          rail: rail,
                          fade: fade,
                        ),
                    ],
                  ),
                ),
              );
            },
      ),
    );
  }

  // Its slot shrinks to nothing with the fold, the badge held at the slot's
  // start, so it leaves past the row's closing edge and past its clip, as the
  // web's does while its opacity runs (measured 2026-11-07, reduced motion),
  // and no frame lays it on the dot.
  Widget _badge(
    CloudyPalette p,
    String badge,
    int i, {
    required bool active,
    required double rail,
    required double fade,
  }) {
    final rest = cloudyNavBadgeColors(p, active: false);
    final band = cloudyNavBadgeColors(p, active: true);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: rail,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _badgeMax),
        child: Padding(
          padding: const EdgeInsetsDirectional.only(start: _rowPad),
          child: Opacity(
            opacity: fade,
            // `background` and `color`: one transition each.
            child: TweenAnimationBuilderPreserved<Color?>(
              tween: ColorTween(end: active ? band.fill : rest.fill),
              duration: CloudyMotion.tint,
              curve: CloudyMotion.standard,
              builder: (context, fill, child) => Container(
                key: ValueKey('cloudyNavBadge$i'),
                padding: _badgePad,
                decoration: BoxDecoration(
                  color: fill,
                  borderRadius: CloudyRadii.pillAll,
                ),
                child: child,
              ),
              child: TweenAnimationBuilderPreserved<Color?>(
                tween: ColorTween(end: active ? band.label : rest.label),
                duration: CloudyMotion.tint,
                curve: CloudyMotion.standard,
                builder: (context, label, _) => Text(
                  badge,
                  maxLines: 1,
                  softWrap: false,
                  style: _badgeStyle.copyWith(color: label),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _rowContent(
    CloudyPalette p,
    CloudyNavItem item,
    int i, {
    required bool active,
    required bool hovered,
    required Color label,
    required double fade,
    required double dim,
    required bool reduce,
  }) {
    final icon = item.icon;
    final grow = cloudyMove(
      Theme.of(context).platform,
      CloudyMotion.near,
      CloudyMotion.standard,
    );
    return TweenAnimationBuilderPreserved<Color?>(
      tween: ColorTween(end: label),
      duration: CloudyMotion.tint,
      curve: CloudyMotion.standard,
      builder: (context, color, _) => Row(
        mainAxisSize: MainAxisSize.min,
        spacing: _rowPad,
        children: [
          // The dot: its length on --dur-near, its colour and glow on
          // --dur-tint; in the rail every dot keeps its 6px box.
          AnimatedContainerPreserved(
            key: ValueKey('cloudyNavDot$i'),
            width: _dot,
            height: active && !widget.collapsed ? _dotGrown : _dot,
            duration: reduce ? Duration.zero : grow.duration,
            curve: grow.move,
            child: TweenAnimationBuilderPreserved<Decoration>(
              tween: DecorationTween(
                end: BoxDecoration(
                  color: cloudyNavDotColor(p, active: active, hovered: hovered),
                  borderRadius: CloudyRadii.pillAll,
                  boxShadow: active ? [p.accentGlow] : null,
                ),
              ),
              duration: CloudyMotion.tint,
              curve: CloudyMotion.standard,
              builder: (context, decoration, _) => Container(
                key: ValueKey('cloudyNavDotFill$i'),
                decoration: decoration,
              ),
            ),
          ),
          if (icon != null)
            Opacity(
              opacity: fade,
              child: TweenAnimationBuilderPreserved<double>(
                // `.sidebar .nav-item > svg { transition: opacity
                // var(--dur-near) var(--ease-out) }`.
                tween: Tween(end: active ? 1 : dim),
                duration: CloudyMotion.near,
                curve: CloudyMotion.easeOut,
                builder: (context, opacity, _) => Opacity(
                  opacity: opacity,
                  child: IconTheme(
                    data: IconThemeData(color: color, size: _glyph),
                    child: CloudyIcon(icon),
                  ),
                ),
              ),
            ),
          Opacity(
            opacity: fade,
            child: Text(
              item.label,
              maxLines: 1,
              softWrap: false,
              style: _rowStyle.copyWith(
                color: color,
                fontWeight: active ? CloudyType.w500 : CloudyType.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The rail's Tab order: the head's link and chevron by their
/// [FocusTraversalOrder], then the rows in reading order. Arrow keys go to the
/// policy around the rail: each policy keeps its own directional history, and
/// a second one splits it from the page's, so a reverse move back across the
/// rail's edge would return to a stale entry and leave focus in place.
class _RailTraversalPolicy extends OrderedTraversalPolicy {
  @override
  bool inDirection(FocusNode currentNode, TraversalDirection direction) {
    FocusNode? node = currentNode;
    while (node != null &&
        identical(FocusTraversalGroup.maybeOfNode(node), this)) {
      node = node.parent;
    }
    final around = node == null ? null : FocusTraversalGroup.maybeOfNode(node);
    return around?.inDirection(currentNode, direction) ??
        super.inDirection(currentNode, direction);
  }
}

/// A head control's place in Tab order and in reading order, one number for
/// both. The link's control names [readsChildren], the chevron's
/// [readingParent] the same: the chevron then reads as the link's child, in
/// reading order only, and a touch still finds it where it is drawn.
class _HeadOrder extends StatelessWidget {
  /// Constructs the slot.
  // ignore: unnecessary_type_name_in_constructor
  const _HeadOrder({
    required this.order,
    required this.child,
    this.readsChildren,
    this.readingParent,
  });

  final double order;
  final Object? readsChildren;
  final Object? readingParent;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    Widget node = _HeadNode(
      order: order,
      readingParent: readingParent,
      child: child,
    );
    // The link's own place among its reading children holds the sort key, so
    // it reads ahead of the chevron the geometry puts first when folded.
    if (readsChildren case final Object id?) {
      node = _HeadNode(readsChildren: id, child: node);
    }
    // An empty node keeps the chevron's rect where the page's nodes sort,
    // so they sort as they do around the chevron itself.
    if (readingParent != null) node = _HeadNode(child: node);
    return FocusTraversalOrder(order: NumericFocusOrder(order), child: node);
  }
}

/// A node of its own around one control: a sort key or a reading-order
/// link sits on the node it places, and a `Semantics` around a control lays
/// it on the node above. Its rect takes the control's Android ring, which a
/// `Semantics(container: true)` would cut to the box.
class _HeadNode extends SingleChildRenderObjectWidget {
  /// Constructs the node.
  // ignore: unnecessary_type_name_in_constructor
  const _HeadNode({
    required Widget super.child,
    this.order,
    this.readsChildren,
    this.readingParent,
  });

  final double? order;
  final Object? readsChildren;
  final Object? readingParent;

  @override
  _RenderHeadNode createRenderObject(BuildContext context) => _RenderHeadNode()
    ..order = order
    ..readsChildren = readsChildren
    ..readingParent = readingParent;

  @override
  void updateRenderObject(BuildContext context, _RenderHeadNode renderObject) {
    renderObject
      ..order = order
      ..readsChildren = readsChildren
      ..readingParent = readingParent;
  }
}

class _RenderHeadNode extends RenderCloudyMergedControl {
  double? _order;
  double? get order => _order;
  set order(double? value) {
    if (value == _order) return;
    _order = value;
    markNeedsSemanticsUpdate();
  }

  Object? _readsChildren;
  Object? get readsChildren => _readsChildren;
  set readsChildren(Object? value) {
    if (identical(value, _readsChildren)) return;
    _readsChildren = value;
    markNeedsSemanticsUpdate();
  }

  Object? _readingParent;
  Object? get readingParent => _readingParent;
  set readingParent(Object? value) {
    if (identical(value, _readingParent)) return;
    _readingParent = value;
    markNeedsSemanticsUpdate();
  }

  // The control keeps its own node, label and flags; this one only places it.
  @override
  bool get mergesControl => false;

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    if (_order case final double order?) config.sortKey = OrdinalSortKey(order);
    config
      ..traversalParentIdentifier = _readsChildren
      ..traversalChildIdentifier = _readingParent;
  }

  @override
  List<DiagnosticsNode> describeExtraControls(int controls) => [
    ErrorSummary('A CloudyNavRail head slot holds exactly one control.'),
    ErrorDescription(
      'It holds $controls, which would share one place in the reading order.',
    ),
  ];
}

/// The head over the list: the web's `.sidebar` flex column, whose head is
/// `flex-shrink: 0` and whose nav gives. Bounded, it fills its slot and the
/// list scrolls in what the head leaves; unbounded, it is the two heights. A
/// column shorter than the head leaves the list nothing and clips the head,
/// `.sidebar { overflow: hidden }`, where a `Column` reports an overflow. It
/// clips only then: a clip at rest cuts the column's antialiased edge on a
/// half-pixel offset (measured 2026-11-07).
class _RailColumn extends MultiChildRenderObjectWidget {
  /// Constructs the column.
  // ignore: unnecessary_type_name_in_constructor
  const _RailColumn({required super.children});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderRailColumn();
}

class _RailColumnParentData extends ContainerBoxParentData<RenderBox>;

class _RenderRailColumn extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _RailColumnParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _RailColumnParentData> {
  static const EdgeInsets _pad = _CloudyNavRailState._columnPad;

  final LayerHandle<ClipRectLayer> _clip = LayerHandle<ClipRectLayer>();
  bool _cut = false;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _RailColumnParentData) {
      child.parentData = _RailColumnParentData();
    }
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  // The last child is the list: only it takes what is left, and an unbounded
  // column leaves it unbounded.
  double _stack(BoxConstraints constraints, ChildLayouter layoutChild) {
    final inner = constraints.deflate(_pad);
    final width = BoxConstraints.tightFor(width: inner.maxWidth);
    var height = 0.0;
    for (final child in getChildrenAsList()) {
      height += layoutChild(
        child,
        child == lastChild
            ? width.copyWith(maxHeight: math.max(0, inner.maxHeight - height))
            : width,
      ).height;
    }
    return height;
  }

  Size _box(BoxConstraints constraints, double height) => constraints.constrain(
    Size(
      constraints.maxWidth,
      constraints.hasBoundedHeight
          ? constraints.maxHeight
          : height + _pad.vertical,
    ),
  );

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _box(constraints, _stack(constraints, ChildLayoutHelper.dryLayoutChild));

  @override
  void performLayout() {
    final height = _stack(constraints, ChildLayoutHelper.layoutChild);
    size = _box(constraints, height);
    _cut = _pad.top + height > size.height;
    var y = _pad.top;
    for (final child in getChildrenAsList()) {
      (child.parentData! as _RailColumnParentData).offset = Offset(0, y);
      y += child.size.height;
    }
  }

  double _tall(double Function(RenderBox) height) =>
      getChildrenAsList().map(height).reduce((a, b) => a + b) + _pad.vertical;

  @override
  double computeMinIntrinsicHeight(double width) => _tall(
    (child) =>
        child.getMinIntrinsicHeight(math.max(0, width - _pad.horizontal)),
  );

  @override
  double computeMaxIntrinsicHeight(double width) => _tall(
    (child) =>
        child.getMaxIntrinsicHeight(math.max(0, width - _pad.horizontal)),
  );

  @override
  void paint(PaintingContext context, Offset offset) {
    _clip.layer = _cut
        ? context.pushClipRect(
            needsCompositing,
            offset,
            Offset.zero & size,
            defaultPaint,
            oldLayer: _clip.layer,
          )
        : null;
    if (!_cut) defaultPaint(context, offset);
  }

  @override
  Rect? describeApproximatePaintClip(RenderObject child) =>
      _cut ? Offset.zero & size : null;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
