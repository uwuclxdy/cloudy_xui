// CloudyNavRail: the sidebar's nav list (components.css "---- Sidebar nav
// ----", "---- Rail collapse: 252px to 66px, animated ----", the geometry and
// label blocks after it; references/shells.md "Sidebar"). A surface-1 column
// with a line-soft right edge holds the groups: a tracked-caps label in text-4
// over 34px rows two apart, groups 12 apart. A row is its own dot, an optional
// 14px glyph and its 14px label: text-3 at rest, text-2 on surface-2 under the
// pointer, text at 500 on the accent-quiet band when active, every colour on
// --dur-tint. The active row's own dot is the marker: it grows 6x6 to 6x16 and
// takes the accent and its glow while the leaving row's dot shrinks back on
// the same frame, over --dur-near (on Android the fast spring); there is no
// sliding bar. The list wears the scroll-edge fade inside the column.
//
// `collapsed` folds the column to the 66px rail. The move runs on one number,
// the web's `--rail` (1 the 252px column, 0 the rail): the width, the list's
// inset, each row's margin, width and padding are all functions of it, and all
// monotone, so the rows become centred 40px pills with their dots dead centre.
// Expanding is the entrance (--dur-far, ease-out; on Android the default
// spring, held at the column's width), folding the exit at 0.6x
// (--dur-out-far, ease). Width and padding animate layout, the web's named
// deviation: a rail fold moves where the page starts, which no transform does.
// The labels crossfade on their own clock (out --dur-out-near ease, in
// --dur-near ease-out); a folded group label leaves the semantics tree, a row
// keeps its name. Reduced motion snaps the fold and the dot and keeps every
// fade. The coarse block floors the rows at 44.
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/label.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/scroll_fade.dart';
import 'package:cloudy_xui/src/spring.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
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

/// One row of the nav list: its label and an optional glyph.
class CloudyNavItem {
  /// Constructs a [CloudyNavItem].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyNavItem(this.label, {this.icon});

  /// The row label, sentence case.
  final String label;

  /// The optional 14px row glyph (`.nav-item svg`), dimmed at rest.
  final CloudyIcons? icon;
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

/// One widget for the nav rail: the sidebar column and its nav list, one row
/// active, foldable to the 66px rail.
///
/// ```dart
/// CloudyNavRail(
///   groups: const [
///     CloudyNavGroup(label: 'Foundation', items: [CloudyNavItem('Colors')]),
///   ],
///   selectedIndex: index,
///   onSelected: (i) => setState(() => index = i),
///   collapsed: folded,
/// )
/// ```
///
/// The column takes the height it is given and its list scrolls inside it.
class CloudyNavRail extends StatefulWidget {
  /// Constructs a [CloudyNavRail].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyNavRail({
    required this.groups,
    required this.selectedIndex,
    required this.onSelected,
    super.key,
    this.collapsed = false,
  });

  /// The groups, top to bottom.
  final List<CloudyNavGroup> groups;

  /// The active row, counted across the groups in order; null marks none.
  final int? selectedIndex;

  /// Invoked with a row's index on a tap, Enter, or Space.
  final ValueChanged<int> onSelected;

  /// Whether the column is folded to the 66px rail.
  final bool collapsed;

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
  static const double _padY = CloudySpace.s4;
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

  // `400 var(--t-3)/1 var(--font-sans)`; `.active` takes 500.
  static final TextStyle _rowStyle = CloudyType.base.copyWith(height: 1);

  late final AnimationController _fold;
  late final AnimationController _fade;
  late List<FocusNode> _focusNodes;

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
    final rowHeight = _coarse(context) ? CloudyControls.minTarget : _rowHeight;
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
            child: Padding(
              padding: const EdgeInsets.only(
                top: _padY,
                bottom: _padY,
                right: _border,
              ),
              // Bounded, the column fills its slot and the list scrolls
              // inside it; unbounded, it is the list's own height.
              child: Align(
                alignment: Alignment.topLeft,
                // `.sidebar-nav` wears the scroll-edge fade; the rail's
                // surface and border stay outside the mask.
                child: CloudyScrollFade(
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
              ),
            ),
          ),
        );
      },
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
          alignment: Alignment.centerLeft,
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
    required double height,
    required double dim,
  }) {
    final active = i == widget.selectedIndex;
    final reduce = cloudyReduceMotion(context);
    final folded = 1 - rail;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: _pillMargin * folded),
      child: CloudyPress(
        onPressed: () => widget.onSelected(i),
        focusNode: _focusNodes[i],
        // No jelly press: the web's press block names `.btn` and `.tab-box`.
        squash: false,
        selected: active,
        semanticLabel: item.label,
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
                    padding: EdgeInsets.only(
                      left: _rowPad + _pillPadExtra * folded,
                      right: _rowPad * rail,
                    ),
                    clipBehavior: Clip.hardEdge,
                    decoration: BoxDecoration(
                      color: band,
                      borderRadius: CloudyRadii.all,
                    ),
                    child: child,
                  ),
                  // The row clips its own overflow: a label slides under the
                  // closing edge rather than reflowing.
                  child: OverflowBox(
                    alignment: Alignment.centerLeft,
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
              );
            },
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
