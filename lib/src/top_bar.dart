// CloudyTopBar: the top bar (cloudy's rulings, docs/decisions.md 2026-10-11:
// the bar takes data, and on iOS 26+ it is Apple's own UIKit bar). Its height
// off iOS follows the window as the web's bars do: `.mobile-topbar` at 768px
// and under (`--topbar-h` 52, 16px padding), `.navbar` over it (`--navbar-h`
// 56, `--space-8` padding), read through the web's inclusive
// `max-width: 768px` the way the banner and the setting row read it.
//
// On iOS with Liquid Glass (26+) it is a UINavigationBar in a platform view
// (native_bar.dart): Apple's glass and adaptive item colours, Onest, the
// sprite glyphs and the sapphire CTA, over the 1a fade. Everywhere else the
// package draws it in the row of cloudy's reference shots: the back control
// leading, the title (and the subtitle under it) centred on the bar, the
// actions as one shared capsule and the CTA trailing. Off glass it sits on
// the web's slab: surface-1 under a line-soft bottom hairline, the title in
// `.logo-name`, the subtitle the caption (`.prose figcaption`: `--t-2`,
// `--text-3`), the actions `.navbar-actions`' 8px apart. On macOS 26+ glass
// the slab goes: the back control, the action group and the CTA float as
// glass capsules of one host, the CTA's tinted sapphire, each button pressing
// on its own (Flutter takes macOS clicks), and the title sits on the fade
// from the page colour, solid through the OS inset and clear at the bar's
// bottom edge. A capsule is its control's box, so a control inside one draws
// no edge or fill of its own there. The two package forms share one tree, so
// a Reduce Transparency flip keeps every control's state.
import 'package:cloudy_xui/src/bar_item.dart';
import 'package:cloudy_xui/src/button.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/native_bar.dart';
import 'package:cloudy_xui/src/press.dart';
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

const Color _clear = Color(0x00000000);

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

  /// The trailing actions, one shared capsule.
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
  }

  @override
  void dispose() {
    _support.removeListener(_onSupport);
    super.dispose();
  }

  void _onSupport() => setState(() {});

  @override
  Widget build(BuildContext context) => cloudyNativeBars()
      ? _NativeTopBar(bar: widget)
      : _PackageTopBar(bar: widget, glass: _support.value);
}

/// The fade under the bar on glass: the page colour, solid through the OS
/// inset (the status bar), clear at the bar's bottom edge.
Widget _fade(Color bg, {required double inset, required double extent}) =>
    IgnorePointer(
      key: const ValueKey('cloudyTopBarFade'),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: [0, inset / extent, 1],
            colors: [bg, bg, bg.withValues(alpha: 0)],
          ),
        ),
      ),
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
    if (_icons.any((icon) => cloudyBarGlyph(icon) == null)) _loadGlyphs();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _extents = CloudyBarExtentsScope.maybeOf(context);
  }

  void _loadGlyphs() {
    _glyphsReady = _icons.every((icon) => cloudyBarGlyph(icon) != null);
    if (_glyphsReady) return;
    cloudyBarGlyphs(_icons).then((_) {
      if (mounted) setState(() => _glyphsReady = true);
    }).ignore();
  }

  Map<String, Object?> _item(CloudyBarItem item) => {
    'label': item.label,
    'enabled': item.onPressed != null,
    'icon': item.icon == null ? null : cloudyBarGlyph(item.icon!),
  };

  String _signature(CloudyBarItem? item) => item == null
      ? '-'
      : '${item.label}|${item.icon?.name}|${item.onPressed != null}';

  void _onEvent(String method, Object? arguments) {
    final bar = widget.bar;
    switch ((method, arguments)) {
      case ('back', _):
        bar.onBack?.call();
      case ('cta', _):
        bar.cta?.onPressed?.call();
      case ('action', {'index': final int index})
          when index >= 0 && index < bar.actions.length:
        bar.actions[index].onPressed?.call();
      default:
        throw ArgumentError.value(arguments, method, 'not a top bar event');
    }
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
              viewType: 'cloudy_xui/navbar',
              payload: {
                'title': bar.title,
                'subtitle': bar.subtitle,
                'back': bar.onBack != null,
                'actions': [for (final item in bar.actions) _item(item)],
                'cta': bar.cta == null ? null : _item(bar.cta!),
                'accent': p.accent.toARGB32(),
                'dark': dark,
              },
              signature: [
                bar.title,
                bar.subtitle,
                bar.onBack != null,
                for (final item in bar.actions) _signature(item),
                _signature(bar.cta),
                p.accent.toARGB32(),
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
  const _PackageTopBar({required this.bar, required this.glass});

  // `.logo-name`: 600 var(--t-4)/1.25, letter-spacing -0.02em, text.
  static const TextStyle _titleStyle = TextStyle(
    fontFamily: CloudyType.sansFamily,
    fontSize: 16,
    height: 1.25,
    fontWeight: CloudyType.w600,
    letterSpacing: -0.32,
  );

  final CloudyTopBar bar;
  final bool glass;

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
      icon: icon == null ? null : CloudyIcon(icon),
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
              child: _Capsule(
                glass: glass,
                interactive: true,
                child: CloudyButton(
                  icon: const CloudyIcon(CloudyIcons.chevronLeft),
                  semanticLabel: MaterialLocalizations.of(context)
                      .backButtonTooltip,
                  onPressed: onBack,
                ),
              ),
            ),
      middle: _title(p, scaler),
      trailing: bar.actions.isEmpty && cta == null
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              spacing: CloudySpace.s2,
              children: [
                if (bar.actions.isNotEmpty)
                  // One shared capsule (her "5b kinda"); each button keeps its
                  // own press.
                  _Capsule(
                    glass: glass,
                    interactive: true,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      // `.navbar-actions { gap: 8px }`; inside one capsule
                      // the capsule is the box, so the buttons sit edge to
                      // edge.
                      spacing: glass ? 0 : CloudySpace.s2,
                      children: [for (final item in bar.actions) _button(item)],
                    ),
                  ),
                if (cta != null)
                  _CtaCapsule(
                    glass: glass,
                    child: _button(cta, variant: CloudyButtonVariant.fill),
                  ),
              ],
            ),
    );
    return Listener(
      // The bar is a surface: a press anywhere on it stays off the page.
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        height: inset.top + height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (glass)
              // Under the host's glass, so the capsules sample it with the
              // page.
              _fade(p.bg, inset: inset.top, extent: inset.top + height),
            DecoratedBox(
              key: const ValueKey('frame'),
              decoration: glass
                  ? const BoxDecoration()
                  : BoxDecoration(
                      color: p.surface1,
                      border: Border(bottom: BorderSide(color: p.lineSoft)),
                    ),
              child: CloudyGlassHost(
                child: SizedBox.expand(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      inset.left + pad,
                      inset.top,
                      inset.right + pad,
                      // The slab's content box sits above its hairline.
                      glass ? 0 : 1,
                    ),
                    child: row,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One glass capsule holding a slot. On glass the capsule is the control's
/// box, so the control's own edge ([remap], the `--line` edge by default)
/// gives way to it. An [interactive] capsule plays Apple's press on iOS.
class _Capsule extends StatelessWidget {
  /// Constructs the capsule.
  // ignore: unnecessary_type_name_in_constructor
  const _Capsule({
    required this.glass,
    required this.interactive,
    required this.child,
    this.tint,
    this.remap = _edgeless,
  });

  final bool glass;
  final bool interactive;
  final Widget child;
  final Color? tint;
  final CloudyPalette Function(CloudyPalette p) remap;

  static CloudyPalette _edgeless(CloudyPalette p) => p.copyWith(line: _clear);

  @override
  Widget build(BuildContext context) {
    return CloudyGlassPane(
      material: CloudyGlassMaterial.bar,
      shape: const CloudyGlassShape.capsule(),
      // Off glass the slab is the surface; the capsule paints nothing.
      tonal: _clear,
      tonalRadius: BorderRadius.zero,
      interactive: interactive,
      tint: tint,
      child: _CapsulePalette(remap: glass ? remap : null, child: child),
    );
  }
}

/// The CTA's capsule: its glass tinted sapphire (the accent at the bar's own
/// tint strength), the control's accent fill and edge giving way to it, its
/// on-accent label reading on the glass. The control's own focus ring went
/// with the accent, so the capsule rings itself while focus sits inside it.
class _CtaCapsule extends StatefulWidget {
  /// Constructs the CTA capsule.
  // ignore: unnecessary_type_name_in_constructor
  const _CtaCapsule({required this.glass, required this.child});

  final bool glass;
  final Widget child;

  @override
  State<_CtaCapsule> createState() => _CtaCapsuleState();
}

class _CtaCapsuleState extends State<_CtaCapsule> {
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addHighlightModeListener(_onHighlightMode);
  }

  @override
  void dispose() {
    FocusManager.instance.removeHighlightModeListener(_onHighlightMode);
    super.dispose();
  }

  void _onHighlightMode(FocusHighlightMode mode) {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final visible =
        widget.glass &&
        _focused &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (focused) => setState(() => _focused = focused),
      child: KeyedSubtree(
        key: const ValueKey('cloudyTopBarCtaRing'),
        child: cloudyFocusRing(
          focused: visible,
          accent: p.accent,
          radius: CloudyRadii.pill,
          keyline: p.bg,
          child: _Capsule(
            glass: widget.glass,
            interactive: true,
            tint: CloudyMix.tint(p.accent, p.glassBarTint.a, _clear),
            remap: (p) => p.copyWith(
              accent: _clear,
              accentHover: _clear,
              accentPress: _clear,
              bg: _clear,
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// The capsule's subtree on [remap] of the palette it reads, or on it as is.
/// The Theme stays in the tree either way, so a swap keeps the slot's state.
class _CapsulePalette extends StatelessWidget {
  /// Constructs the capsule palette.
  // ignore: unnecessary_type_name_in_constructor
  const _CapsulePalette({required this.remap, required this.child});

  final CloudyPalette Function(CloudyPalette p)? remap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final remap = this.remap;
    return Theme(
      data: remap == null
          ? theme
          : cloudyThemeWithPalette(
              theme,
              remap(CloudyTokens.of(context).palette),
            ),
      // A Theme re-provides its own icon theme; keep the ambient one.
      child: IconTheme(data: IconTheme.of(context), child: child),
    );
  }
}
