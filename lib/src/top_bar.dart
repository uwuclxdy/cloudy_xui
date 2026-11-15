// CloudyTopBar: the top bar (cloudy's rulings, docs/decisions.md 2026-10-11:
// the bar takes data, and on iOS 26+ it is Apple's own UIKit bar). Its height
// off iOS follows the window as the web's bars do: `.mobile-topbar` at 768px
// and under (`--topbar-h` 52, 16px padding), `.navbar` over it (`--navbar-h`
// 56, `--space-8` padding), read through the web's inclusive
// `max-width: 768px` the way the callout and the setting row read it.
//
// On iOS with Liquid Glass (26+) it is a UINavigationBar in a platform view
// (native_bar.dart): Apple's glass and adaptive item colours, Onest, the
// sprite glyphs and the sapphire CTA, over the 1a fade. Everywhere else the
// package draws it in the row of cloudy's reference shots: the start holding
// a scaffold's drawer menu and `< Back` after it, the title (and the subtitle
// under it) centred on the bar, the actions and the CTA trailing, on the
// web's slab: surface-1 under a line-soft bottom hairline, the title in
// `.logo-name`, the subtitle the caption (`.prose figcaption`: `--t-2`,
// `--text-3`), the actions `.navbar-actions`' 8px apart.
//
// Back draws on macOS, Windows and Linux only. Android and iOS draw no
// top-bar back, Apple's bar included: Android's system back and the iOS edge
// swipe go back there.
import 'dart:async';

import 'package:cloudy_xui/src/bar_item.dart';
import 'package:cloudy_xui/src/button.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/native_bar.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// The web's `max-width: 768px` boundary, inclusive.
const double _narrowMax = 768;

/// `--topbar-h` and `--navbar-h` (tokens.css).
const double _topbarH = 52;
const double _navbarH = 56;

/// Apple's UINavigationBar height before the native bar reports its own: 54,
/// as the iOS 27 simulator reported it (116 under a 62pt status bar).
const double cloudyNativeTopBarHeight = 54;

/// The package-drawn top bar's own height by the window's width: 52 at 768px
/// and under, 56 over it. The OS inset above it is not included.
double cloudyTopBarHeight(BuildContext context) =>
    MediaQuery.sizeOf(context).width <= _narrowMax ? _topbarH : _navbarH;

/// The bar's inline padding: `.mobile-topbar`'s `--space-4`, `.navbar`'s
/// `--space-8`.
double _inlinePadding(BuildContext context) =>
    MediaQuery.sizeOf(context).width <= _narrowMax
    ? CloudySpace.s4
    : CloudySpace.s8;

/// Whether the bar draws `< Back` on [platform]: the desktops.
bool _drawsBack(TargetPlatform platform) => switch (platform) {
  TargetPlatform.macOS ||
  TargetPlatform.windows ||
  TargetPlatform.linux => true,
  TargetPlatform.android ||
  TargetPlatform.iOS ||
  TargetPlatform.fuchsia => false,
};

@internal
/// The menu a scaffold with a drawer hands the top bar it mounts, for the
/// bar's start: [item] (null for none), drawn as a button and sent as
/// Apple's leading item, and [focusNode], the drawn button's, which the
/// scaffold hands focus back to. Internal.
class CloudyTopBarMenu extends InheritedWidget {
  @internal
  /// Constructs a [CloudyTopBarMenu].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyTopBarMenu({
    required this.item,
    required this.focusNode,
    required super.child,
    super.key,
  });

  /// The menu: its glyph, its name and what a press does.
  final CloudyBarItem? item;

  /// The drawn menu button's focus node.
  final FocusNode focusNode;

  /// The nearest scaffold's menu; null outside one.
  static CloudyTopBarMenu? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CloudyTopBarMenu>();

  @override
  bool updateShouldNotify(CloudyTopBarMenu oldWidget) =>
      focusNode != oldWidget.focusNode ||
      item?.label != oldWidget.item?.label ||
      item?.icon != oldWidget.item?.icon ||
      item?.onPressed != oldWidget.item?.onPressed;
}

/// One widget for the top bar: the start, a title and a subtitle, the
/// actions and the one filled CTA, every one optional. Mount it through
/// `CloudyScaffold`, which lays the page under it, hands the page its height
/// and puts its drawer's menu button at the bar's start. The back control,
/// `< Back` after the menu, draws on macOS, Windows and Linux; Android and
/// iOS draw no top-bar back, Apple's bar included.
///
/// ```dart
/// CloudyTopBar(
///   title: 'Library',
///   subtitle: 'Synced',
///   onBack: pop,
///   actions: [
///     CloudyBarItem(
///       icon: CloudyIcons.search,
///       label: 'Search',
///       onPressed: search,
///     ),
///   ],
///   cta: CloudyBarItem(label: 'Save', onPressed: save),
/// )
/// ```
class CloudyTopBar extends StatefulWidget {
  /// Constructs a [CloudyTopBar].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyTopBar({
    super.key,
    this.title,
    this.subtitle,
    this.onBack,
    this.actions = const [],
    this.cta,
  });

  /// The page's title, centred on the bar.
  final String? title;

  /// A second line under the title.
  final String? subtitle;

  /// Invoked by `< Back` (the chevron and the localized back label), which
  /// draws at the bar's start, after a scaffold's drawer menu, on macOS,
  /// Windows and Linux by the theme's platform. Android and iOS draw no
  /// top-bar back, Apple's bar included, and the bar never calls it on
  /// Android or iOS: the system back and the iOS edge swipe pop the route
  /// there, so work beyond the pop (a save, a discard confirm) belongs in a
  /// `PopScope`. Null shows no back anywhere.
  final VoidCallback? onBack;

  /// The trailing actions: one shared capsule on Apple's bar, 8px apart on
  /// the package's slab.
  final List<CloudyBarItem> actions;

  /// The bar's one filled call to action, after the actions.
  final CloudyBarItem? cta;

  @override
  State<CloudyTopBar> createState() => _CloudyTopBarState();
}

class _CloudyTopBarState extends State<CloudyTopBar> {
  late final CloudyGlassSupport _support;

  @override
  void initState() {
    super.initState();
    _support = CloudyGlassSupport.instance..addListener(_onSupport);
    cloudyHoldForProbe();
  }

  @override
  void dispose() {
    _support.removeListener(_onSupport);
    super.dispose();
  }

  void _onSupport() => setState(() {});

  @override
  Widget build(BuildContext context) => cloudyNativeApple()
      ? _NativeTopBar(bar: widget)
      : _PackageTopBar(bar: widget);
}

/// The fade under Apple's bar: the page colour, solid through the OS
/// inset (the status bar), clear at the bar's bottom edge.
Widget _fade(Color bg, {required double inset, required double extent}) =>
    CloudyBarFade(
      key: const ValueKey('cloudyTopBarFade'),
      color: bg,
      inset: inset,
      extent: extent,
      bottom: false,
    );

// MARK: Apple's bar

class _NativeTopBar extends StatefulWidget {
  /// Constructs the native top bar.
  // ignore: unnecessary_type_name_in_constructor
  const _NativeTopBar({required this.bar});

  final CloudyTopBar bar;

  @override
  State<_NativeTopBar> createState() => _NativeTopBarState();
}

/// The items Apple's bar shows: the scaffold's menu, the actions, the CTA.
typedef _BarItems = ({
  CloudyBarItem? menu,
  List<CloudyBarItem> actions,
  CloudyBarItem? cta,
});

class _NativeTopBarState extends State<_NativeTopBar> {
  double? _extent;
  CloudyBarExtents? _extents;
  CloudyBarItem? _menu;

  // What Apple's bar shows: the bar's items once every glyph they carry has
  // settled, until then the ones it showed last, so a new glyph never takes
  // the bar off screen. Null until the first set settles: no view before.
  _BarItems? _shown;

  // The glyph load in flight; its end syncs again.
  Future<void>? _loading;

  Iterable<CloudyIcons> get _icons => [
    for (final item in [?_menu, ...widget.bar.actions, ?widget.bar.cta])
      ?item.icon,
  ];

  @override
  void didUpdateWidget(_NativeTopBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _extents = CloudyBarExtentsScope.maybeOf(context);
    _menu = CloudyTopBarMenu.maybeOf(context)?.item;
    _sync();
  }

  /// Shows the bar's items once every glyph they carry has settled, and
  /// loads the ones that have not.
  void _sync() {
    if (_icons.every(cloudyBarGlyphSettled)) {
      final bar = widget.bar;
      _shown = (menu: _menu, actions: bar.actions, cta: bar.cta);
      return;
    }
    if (_loading != null) return;
    // A glyph that fails to render is reported there and its item shows
    // without it.
    final loading = _loading = cloudyBarGlyphs(_icons);
    unawaited(
      loading.then((_) {
        _loading = null;
        if (mounted) setState(_sync);
      }),
    );
  }

  Map<String, Object?> _item(CloudyBarItem item) => {
    'label': item.label,
    'enabled': item.onPressed != null,
    'icon': item.icon == null ? null : cloudyBarGlyph(item.icon!),
  };

  String _signature(CloudyBarItem? item) => item == null
      ? '-'
      : '${item.label}|${item.icon?.name}|${item.onPressed != null}';

  // A press runs the item the bar showed under it.
  VoidCallback? _onEvent(String method, Object? arguments) {
    final shown = _shown!;
    final menu = shown.menu;
    return switch ((method, arguments)) {
      ('menu', _) when menu != null => () => menu.onPressed?.call(),
      ('cta', _) => () => shown.cta?.onPressed?.call(),
      ('action', {'index': final int index})
          when index >= 0 && index < shown.actions.length =>
        () => shown.actions[index].onPressed?.call(),
      _ => null,
    };
  }

  void _onExtent(double extent) {
    setState(() => _extent = extent);
    _extents?.top = extent;
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    // Apple's colours in the app's theme, not the OS appearance.
    final dark = Theme.of(context).brightness == Brightness.dark;
    final inset = MediaQuery.paddingOf(context).top;
    final extent = _extent ?? inset + cloudyNativeTopBarHeight;
    final bar = widget.bar;
    final shown = _shown;
    return SizedBox(
      height: extent,
      child: Stack(
        fit: StackFit.expand,
        children: [
          _fade(p.bg, inset: inset, extent: extent),
          if (shown != null)
            CloudyNativeBar(
              name: 'top bar',
              viewType: 'cloudy_xui/navbar',
              // No back goes out: iOS goes back by the edge swipe.
              payload: {
                'title': bar.title,
                'subtitle': bar.subtitle,
                'menu': shown.menu == null ? null : _item(shown.menu!),
                'actions': [for (final item in shown.actions) _item(item)],
                'cta': shown.cta == null ? null : _item(shown.cta!),
                'accent': p.accent.toARGB32(),
                'onAccent': p.onAccent.toARGB32(),
                'textDisabled': p.textDisabled.toARGB32(),
                'dark': dark,
              },
              signature: [
                bar.title,
                bar.subtitle,
                _signature(shown.menu),
                for (final item in shown.actions) _signature(item),
                _signature(shown.cta),
                p.accent.toARGB32(),
                p.onAccent.toARGB32(),
                p.textDisabled.toARGB32(),
                dark,
              ].join('\n'),
              onEvent: _onEvent,
              onExtent: _onExtent,
            ),
        ],
      ),
    );
  }
}

// MARK: the package's bar

class _PackageTopBar extends StatelessWidget {
  /// Constructs the package-drawn top bar.
  // ignore: unnecessary_type_name_in_constructor
  const _PackageTopBar({required this.bar});

  // `.logo-name`: 600 var(--t-4)/1.25, letter-spacing -0.02em, text.
  static const TextStyle _titleStyle = TextStyle(
    fontFamily: CloudyType.sansFamily,
    fontSize: 16,
    height: 1.25,
    fontWeight: CloudyType.w600,
    letterSpacing: -0.32,
  );

  final CloudyTopBar bar;

  /// An item as the package's button: its icon named by its label, else its
  /// label.
  static Widget _button(
    CloudyBarItem item, {
    CloudyButtonVariant variant = CloudyButtonVariant.primary,
  }) {
    final icon = item.icon;
    return CloudyButton(
      variant: variant,
      label: icon == null ? item.label : null,
      icon: icon,
      semanticLabel: item.label,
      onPressed: item.onPressed,
    );
  }

  Widget? _title(CloudyPalette p, TextScaler scaler) {
    final title = bar.title;
    final subtitle = bar.subtitle;
    if (title == null && subtitle == null) return null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (title != null)
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: CloudyType.scaled(
              _titleStyle,
              scaler,
            ).copyWith(color: p.text),
          ),
        if (subtitle != null)
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: CloudyType.sm.copyWith(color: p.text3),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final inset = MediaQuery.paddingOf(context);
    final height = cloudyTopBarHeight(context);
    final pad = _inlinePadding(context);
    final scaler = MediaQuery.textScalerOf(context);
    final menu = CloudyTopBarMenu.maybeOf(context);
    final menuItem = menu?.item;
    final onBack = _drawsBack(Theme.of(context).platform) ? bar.onBack : null;
    final cta = bar.cta;
    final start = [
      if (menu != null && menuItem != null)
        CloudyButton(
          icon: menuItem.icon,
          semanticLabel: menuItem.label,
          onPressed: menuItem.onPressed,
          focusNode: menu.focusNode,
        ),
      if (onBack != null)
        CloudyButton(
          icon: CloudyIcons.chevronLeft,
          label: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: onBack,
        ),
    ];
    final row = NavigationToolbar(
      // The title centres on the bar while it fits between the two ends.
      middleSpacing: CloudySpace.s3,
      leading: start.isEmpty
          ? null
          : Center(
              widthFactor: 1,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                // The trailing end's `.navbar-actions { gap: 8px }`.
                spacing: CloudySpace.s2,
                children: start,
              ),
            ),
      middle: _title(p, scaler),
      trailing: bar.actions.isEmpty && cta == null
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              // `.navbar-actions { gap: 8px }`.
              spacing: CloudySpace.s2,
              children: [
                for (final item in bar.actions) _button(item),
                if (cta != null)
                  _button(cta, variant: CloudyButtonVariant.fill),
              ],
            ),
    );
    return Listener(
      // The bar is a surface: a press anywhere on it stays off the page.
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        height: inset.top + height,
        child: DecoratedBox(
          key: const ValueKey('frame'),
          decoration: BoxDecoration(
            color: p.surface1,
            border: Border(bottom: BorderSide(color: p.lineSoft)),
          ),
          child: SizedBox.expand(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                inset.left + pad,
                inset.top,
                inset.right + pad,
                // The slab's content box sits above its hairline.
                1,
              ),
              child: CloudyReadingOrder(child: row),
            ),
          ),
        ),
      ),
    );
  }
}
