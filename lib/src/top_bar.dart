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
// package draws it in the row of cloudy's reference shots: the back control
// leading, the title (and the subtitle under it) centred on the bar, the
// actions and the CTA trailing, on the web's slab: surface-1 under a
// line-soft bottom hairline, the title in `.logo-name`, the subtitle the
// caption (`.prose figcaption`: `--t-2`, `--text-3`), the actions
// `.navbar-actions`' 8px apart.
import 'dart:async';

import 'package:cloudy_xui/src/bar_item.dart';
import 'package:cloudy_xui/src/button.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/native_bar.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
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

/// One widget for the top bar: a back control, a title and a subtitle, the
/// actions and the one filled CTA, every one optional. Mount it through
/// `CloudyScaffold`, which lays the page under it and hands the page its
/// height.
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

  /// Invoked by the back control; null shows none.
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

class _NativeTopBarState extends State<_NativeTopBar> {
  double? _extent;
  bool _glyphsReady = false;
  CloudyBarExtents? _extents;

  Iterable<CloudyIcons> get _icons => [
    for (final item in [...widget.bar.actions, ?widget.bar.cta]) ?item.icon,
  ];

  @override
  void initState() {
    super.initState();
    _loadGlyphs();
  }

  @override
  void didUpdateWidget(_NativeTopBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_icons.every(cloudyBarGlyphSettled)) _loadGlyphs();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _extents = CloudyBarExtentsScope.maybeOf(context);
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

  Map<String, Object?> _item(CloudyBarItem item) => {
    'label': item.label,
    'enabled': item.onPressed != null,
    'icon': item.icon == null ? null : cloudyBarGlyph(item.icon!),
  };

  String _signature(CloudyBarItem? item) => item == null
      ? '-'
      : '${item.label}|${item.icon?.name}|${item.onPressed != null}';

  VoidCallback? _onEvent(String method, Object? arguments) {
    final bar = widget.bar;
    return switch ((method, arguments)) {
      ('back', _) => () => bar.onBack?.call(),
      ('cta', _) => () => bar.cta?.onPressed?.call(),
      ('action', {'index': final int index})
          when index >= 0 && index < bar.actions.length =>
        () => bar.actions[index].onPressed?.call(),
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
    return SizedBox(
      height: extent,
      child: Stack(
        fit: StackFit.expand,
        children: [
          _fade(p.bg, inset: inset, extent: extent),
          if (_glyphsReady)
            CloudyNativeBar(
              name: 'top bar',
              viewType: 'cloudy_xui/navbar',
              payload: {
                'title': bar.title,
                'subtitle': bar.subtitle,
                'back': bar.onBack != null,
                'actions': [for (final item in bar.actions) _item(item)],
                'cta': bar.cta == null ? null : _item(bar.cta!),
                'accent': p.accent.toARGB32(),
                'onAccent': p.onAccent.toARGB32(),
                'textDisabled': p.textDisabled.toARGB32(),
                'dark': dark,
              },
              signature: [
                bar.title,
                bar.subtitle,
                bar.onBack != null,
                for (final item in bar.actions) _signature(item),
                _signature(bar.cta),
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
    final onBack = bar.onBack;
    final cta = bar.cta;
    final row = NavigationToolbar(
      // The title centres on the bar while it fits between the two ends.
      middleSpacing: CloudySpace.s3,
      leading: onBack == null
          ? null
          : Center(
              widthFactor: 1,
              child: CloudyButton(
                icon: CloudyIcons.chevronLeft,
                semanticLabel: MaterialLocalizations.of(context)
                    .backButtonTooltip,
                onPressed: onBack,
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
