// CloudyTabBar: the bottom tab bar (cloudy's API, docs/decisions.md
// 2026-10-11): one floating capsule, the selection reported by index as
// CloudyTabs does, drawn in the shape of Apple's iOS 26 tab bar from her
// reference shots: the items spread evenly across the capsule, each its
// icon over its label, a dark pill under the selected one. The web ships no
// bottom bar, so each item's type and states are the boxed segment's
// (components.css "---- Tabs (boxed segmented control) ----"): a `.tab-box`
// (6px 12px, 500 12/1.2, `text-3` at rest, `text-2` on a surface-2 hover, the
// press squash) in a track padded 3px with a 2px gap. The selected pill is
// `--well`, the web's sunken tone (the boxed track's own ground), the one
// surface token darker than the capsule's tone in both themes; it is opaque,
// so it resets the tint ground as every opaque ground does. On it the
// selection reads the accent label (`.tab.active .tab-badge`'s pair). A count
// chip is `.tab-badge` at the icon's corner; the selected item's chip lays no
// fill of its own over the pill. The coarse block floors an item at 44.
//
// The capsule wears the panel material (`--surface-1`): the shots float it
// as a raised surface over the page, in the capsule's own tone under the
// panel's float shadow. On iOS with Liquid Glass (26+) the bar is Apple's own
// UITabBar instead (cloudy's ruling, 2026-10-11; native_bar.dart): Apple's
// glass, lens and adaptive item colours, the sprite glyphs, Onest, the chip
// in the web's colours and the selection in sapphire. Under either bar sits
// the top bar's page-colour fade mirrored (cloudy's ruling, 2026-10-11): the
// page colour along the bottom edge through the home indicator, clear just
// above the capsule, so Apple's labels keep the ground their style assumes.
import 'dart:async';

import 'package:cloudy_xui/src/bar_item.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/native_bar.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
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

class _CloudyTabBarState extends State<CloudyTabBar> {
  late List<FocusNode> _focusNodes;
  late final CloudyGlassSupport _support;

  @override
  void initState() {
    super.initState();
    _focusNodes = List.generate(widget.items.length, (_) => FocusNode());
    _support = CloudyGlassSupport.instance..addListener(_onSupport);
    cloudyHoldForProbe();
  }

  @override
  void didUpdateWidget(covariant CloudyTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.items.length != widget.items.length) {
      for (final node in _focusNodes) {
        node.dispose();
      }
      _focusNodes = List.generate(widget.items.length, (_) => FocusNode());
    }
  }

  @override
  void dispose() {
    _support.removeListener(_onSupport);
    for (final node in _focusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _onSupport() => setState(() {});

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
    final track = Padding(
      padding: const EdgeInsets.all(_trackPad),
      child: CloudyControlFamily(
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
                  ),
                ),
            ],
          ),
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
    super.key,
  });

  final int index;
  final CloudyTabBarItem item;
  final bool selected;
  final double height;
  final FocusNode focusNode;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final badge = item.badge;
    return CloudyPress(
      onPressed: onPressed,
      focusNode: focusNode,
      button: false,
      selected: selected,
      semanticLabel: badge == null ? item.label : '${item.label} $badge',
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
    final fill = selected
        ? p.well
        : hovered
        ? p.surface2
        : null;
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
        decoration: fill == null
            ? null
            : BoxDecoration(color: fill, borderRadius: CloudyRadii.pillAll),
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
