// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyTopBar: the top bar (the bar takes data, and on iOS 26+ it is
// Apple's own UIKit bar). Its height off iOS follows the window as the web's
// bars do: `.mobile-topbar` at 768px and under (`--topbar-h` 52, 16px padding),
// `.navbar` over it (`--navbar-h` 56, `--space-8` padding), read through the
// web's inclusive `max-width: 768px` the way the callout and the setting row
// read it. At large text it grows to hold its title's and subtitle's lines.
//
// When its controls do not fit its own width, the drawn bar gives way in
// this order, each step only while the rest still does not fit: a labelled
// control shows only its icon (the desktop `< Back`), then the trailing actions
// fold into one overflow menu, the last ones first and the CTA after every
// action, and only then does the title cut to `…`, the subtitle before it. A
// step a live resize changes lands in that frame: no cell's width animates, and
// the content the step takes off the bar fades out where it stood while the
// content it brings on fades in.
//
// On iOS with Liquid Glass (26+) it is a UINavigationBar in a platform view
// (native_bar.dart): Apple's glass and adaptive item colours, Onest, the
// sprite glyphs and the sapphire CTA, over the page-colour fade. Everywhere
// else the package draws it like the reference shots: the start holding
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
import 'dart:math' as math;

import 'package:cloudy_xui/src/bar_item.dart';
import 'package:cloudy_xui/src/button.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/menu.dart';
import 'package:cloudy_xui/src/native_bar.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/spring.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tooltip.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// The web's `max-width: 768px` boundary, inclusive.
const double _narrowMax = 768;

/// `--topbar-h` and `--navbar-h` (tokens.css).
const double _topbarH = 52;
const double _navbarH = 56;

/// The slab's bottom hairline, under its content box.
const double _hairline = 1;

/// Apple's UINavigationBar height before the native bar reports its own: 54,
/// as the iOS 27 simulator reported it (116 under a 62pt status bar).
const double cloudyNativeTopBarHeight = 54;

// `.logo-name`: 600 var(--t-4)/1.25, letter-spacing -0.02em, text.
const TextStyle _titleStyle = TextStyle(
  fontFamily: CloudyType.sansFamily,
  fontSize: 16,
  height: 1.25,
  fontWeight: CloudyType.w600,
  letterSpacing: -0.32,
);

// The caption (`.prose figcaption`: `--t-2`, `--text-3`).
const TextStyle _subtitleStyle = CloudyType.sm;

/// The package-drawn [bar]'s own height: 52 at 768px and under, 56 over it,
/// or, at a text size whose title and subtitle lines outgrow the content box
/// over the hairline, just tall enough to hold them. Each line counts whole
/// pixels rounded up, so a line laid out to the whole pixel (the widget-test
/// font rounds each line box) never outgrows the box. The OS inset above it
/// is not included.
double cloudyTopBarHeight(BuildContext context, CloudyTopBar bar) {
  final base = MediaQuery.sizeOf(context).width <= _narrowMax
      ? _topbarH
      : _navbarH;
  final scaler = MediaQuery.textScalerOf(context);
  double line(TextStyle style) =>
      (scaler.scale(style.fontSize!) * style.height! - precisionErrorTolerance)
          .ceilToDouble();
  final lines =
      (bar.title == null ? 0 : line(_titleStyle)) +
      (bar.subtitle == null ? 0 : line(_subtitleStyle));
  return math.max(base, lines + _hairline);
}

/// The action focus nodes the mounted top bars hold between them: what a test
/// reads to pin that an action the list drops gives its node up. Internal.
@visibleForTesting
int debugCloudyTopBarActionNodes = 0;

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
/// Off iOS 26+, where the bar's own width cannot hold everything, it gives
/// way in this order, each step only while the rest still does not fit:
/// `< Back` shows only its chevron (its label stays its name and tooltip);
/// then the actions fold into one overflow menu button, the last ones
/// first, the CTA after every action, each a row of the menu with its
/// label, icon and callback; only then do the subtitle and the title cut to
/// `…` on one line, read whole by a screen reader. A step a live resize
/// changes lands in the frame it changes — no cell animates its width — and
/// the content the step takes off the bar fades out where it stood while the
/// content it brings on fades in. At large text the bar grows taller to hold
/// its title and subtitle, and `CloudyScaffold` pads the page by its real
/// height. Apple's bar handles its own.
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

/// `.navbar-actions { gap: 8px }`: between two controls of one end.
const double _gap = CloudySpace.s2;

/// The room the title keeps from each end; with no title, what parts the
/// two ends.
const double _middleSpacing = CloudySpace.s3;

void _noop() {}

/// An item as the package's button: its icon named by its label, else its
/// label.
Widget _button(
  CloudyBarItem item, {
  CloudyButtonVariant variant = CloudyButtonVariant.primary,
  FocusNode? focusNode,
}) {
  final icon = item.icon;
  return CloudyButton(
    variant: variant,
    label: icon == null ? item.label : null,
    icon: icon,
    semanticLabel: item.label,
    onPressed: item.onPressed,
    focusNode: focusNode,
  );
}

Widget _titleLine(String title, CloudyPalette p, TextScaler scaler) => Text(
  title,
  maxLines: 1,
  overflow: TextOverflow.ellipsis,
  textAlign: TextAlign.center,
  style: CloudyType.scaled(_titleStyle, scaler).copyWith(color: p.text),
);

Widget _subtitleLine(String subtitle, CloudyPalette p) => Text(
  subtitle,
  maxLines: 1,
  overflow: TextOverflow.ellipsis,
  textAlign: TextAlign.center,
  style: _subtitleStyle.copyWith(color: p.text3),
);

class _PackageTopBar extends StatefulWidget {
  /// Constructs the package-drawn top bar.
  // ignore: unnecessary_type_name_in_constructor
  const _PackageTopBar({required this.bar});

  final CloudyTopBar bar;

  @override
  State<_PackageTopBar> createState() => _PackageTopBarState();
}

class _PackageTopBarState extends State<_PackageTopBar> {
  final FocusNode _backLabelFocus = FocusNode(debugLabel: 'CloudyTopBar back');
  final FocusNode _backIconFocus = FocusNode(
    debugLabel: 'CloudyTopBar back chevron',
  );
  final FocusNode _moreFocus = FocusNode(debugLabel: 'CloudyTopBar more');
  final FocusNode _ctaFocus = FocusNode(debugLabel: 'CloudyTopBar CTA');

  // One node per action, keyed by the token that tells the item from the
  // list's others: focus follows an item through a list that moves it.
  final Map<Object, FocusNode> _actionFocus = {};

  // The give-way the bar laid out last; null before its first layout.
  _Fit? _fit;

  // The text scales the fit was measured at, resolved in that frame: what the
  // content a step leaves was painted at. The platform's own scaler reads the
  // live setting at every call, so a ghost that kept it would paint the new
  // size through a text-size change.
  _FitScale _fitScale = _FitScale.of(TextScaler.noScaling);

  // The trailing controls the bar drew last and, per action, the token that
  // tells it from the list's other actions across frames: the item a ghost
  // that leaves paints, and the cell it paints in.
  List<CloudyBarItem> _drawnActions = const [];
  List<Object> _drawnKeys = const [];
  CloudyBarItem? _drawnCta;

  // The middle lines the bar drew last: the strings a ghost paints.
  String? _drawnTitle;
  String? _drawnSubtitle;

  // What still fades out after a step took it off the bar, and where it stood:
  // actions by token, the CTA, the overflow button, `< Back`'s other form, and
  // a middle line whose form (whole or cut) changed. A record's presence is
  // the fade's: the control is off the bar while it is held.
  final Map<Object, _TrailGhost> _actionGhosts = {};
  _TrailGhost? _ctaGhost;
  _TrailGhost? _moreGhost;
  _BackGhost? _backGhost;
  _LineGhost? _titleGhost;
  _LineGhost? _subtitleGhost;

  // Each middle line's form as last built: true for the cut one, null while
  // the bar has no such line.
  bool? _titleCut;
  bool? _subtitleCut;

  bool _menuOpen = false;

  @override
  void dispose() {
    for (final node in [
      _backLabelFocus,
      _backIconFocus,
      _moreFocus,
      _ctaFocus,
    ]) {
      node.dispose();
    }
    for (final node in _actionFocus.values) {
      debugCloudyTopBarActionNodes--;
      node.dispose();
    }
    // A frame's disposal still pending finds nothing to give up twice.
    _actionFocus.clear();
    super.dispose();
  }

  /// The focus node of the action [key] names, made on first use.
  FocusNode _actionNode(Object key) => _actionFocus.putIfAbsent(key, () {
    debugCloudyTopBarActionNodes++;
    return FocusNode(debugLabel: 'CloudyTopBar action ${_actionFocus.length}');
  });

  /// Hands focus to [node] after the frame, once it is in the tree.
  void _focusLater(FocusNode node) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && node.context != null) node.requestFocus();
    });
  }

  /// One token per action of [now]: the token of the drawn item it continues
  /// (the same label and icon, the first unused), else a fresh one, so a list
  /// the app rebuilds with fresh items keeps its actions' cells and ghosts.
  /// Two actions of one label and icon are told apart by their order.
  static List<Object> _matchActions(
    List<CloudyBarItem> drawn,
    List<Object> keys,
    List<CloudyBarItem> now,
  ) {
    final used = List<bool>.filled(drawn.length, false);
    final out = <Object>[];
    for (final item in now) {
      Object? kept;
      for (var i = 0; i < drawn.length; i++) {
        if (used[i]) continue;
        if (drawn[i].label == item.label && drawn[i].icon == item.icon) {
          used[i] = true;
          kept = keys[i];
          break;
        }
      }
      out.add(kept ?? Object());
    }
    return out;
  }

  /// The end row's cells in [fit], in order, each as wide as the plan gives
  /// it with the gap before it: a cell's trailing edge is where its body ends.
  static List<double> _endCellWidths(_Fit fit) {
    final w = fit.widths;
    final cells = <double>[];
    void add(double body) => cells.add(cells.isEmpty ? body : _gap + body);
    for (var i = 0; i < fit.shown; i++) {
      add(w.actions[i]);
    }
    if (fit.folds) add(w.icon);
    if (fit.ctaShown) add(w.cta!);
    return cells;
  }

  /// The gap from the end row's trailing edge to the body that ends cell
  /// [cell]: the cells after it.
  static double _gapAfter(List<double> cells, int cell) {
    var gap = 0.0;
    for (var i = cell + 1; i < cells.length; i++) {
      gap += cells[i];
    }
    return gap;
  }

  /// The left edge of the body that ends cell [cell] in [fit]'s content
  /// frame: where the content a step drops stood. The end row runs from the
  /// content's right edge in a left-to-right bar and its left edge in a
  /// right-to-left one.
  static double _bodyX(
    _Fit fit,
    List<double> cells,
    int cell,
    double body, {
    required bool rtl,
  }) {
    final gap = _gapAfter(cells, cell);
    return rtl ? gap : fit.width - gap - body;
  }

  /// Notes what the change from [from] to [to] leaves fading out and where
  /// it stood, and moves focus off a control that leaves onto the one taking
  /// its place: a folding action's or CTA's to the overflow button, the
  /// overflow button's to the first control back on the bar, one form of
  /// `< Back`'s to the other.
  ///
  /// A ghost keeps the place its old form stood in the bar's own frame: a
  /// step that moves the content box (the 768px padding) or the bar's height
  /// leaves it where the eye last saw it.
  void _step(
    _Fit from,
    _Fit to, {
    required bool rtl,
    required bool menu,
    required _FitScale scale,
    required List<Object> keys,
  }) {
    final cells = _endCellWidths(from);
    final centre = from.origin.dy + from.height / 2;
    _TrailGhost trail(CloudyBarItem? item, int cell, double body) => (
      item: item,
      left: from.origin.dx + _bodyX(from, cells, cell, body, rtl: rtl),
      centre: centre,
      scaler: scale.button,
    );
    // Every action the last frame drew that the new plan leaves off the bar —
    // one it folds, or one the list dropped — fades out where it stood; an
    // action the bar shows again drops its ghost. The item, never its place,
    // tells the two lists' actions apart: a removal moves every item after
    // it one place over.
    final live = <Object>{
      for (var i = 0; i < to.shown && i < keys.length; i++) keys[i],
    };
    for (var i = 0; i < _drawnActions.length; i++) {
      final key = _drawnKeys[i];
      if (live.contains(key)) {
        _actionGhosts.remove(key);
      } else if (i < from.shown) {
        _actionGhosts[key] = trail(_drawnActions[i], i, from.widths.actions[i]);
        // The item left the bar: the keyboard goes to the overflow button
        // while one holds the rest of the list, else to the action that takes
        // its cell, else the CTA, so the bar keeps it as it does on a fold.
        if (_actionNode(key).hasFocus) {
          _focusLater(
            to.folds
                ? _moreFocus
                : i < to.shown
                ? _actionNode(keys[i])
                : _ctaFocus,
          );
        }
      }
    }
    if (to.ctaShown) {
      _ctaGhost = null;
    } else if (from.ctaShown && to.widths.cta != null) {
      // The CTA is the row's last cell.
      _ctaGhost = trail(_drawnCta, cells.length - 1, from.widths.cta!);
      if (_ctaFocus.hasFocus) _focusLater(_moreFocus);
    }
    if (to.folds) {
      _moreGhost = null;
    } else if (from.folds) {
      _menuOpen = false;
      // The overflow button follows the actions the plan shows.
      _moreGhost = trail(null, from.shown, from.widths.icon);
      if (_moreFocus.hasFocus) {
        _focusLater(
          to.shown > from.shown ? _actionNode(keys[from.shown]) : _ctaFocus,
        );
      }
    }
    if (from.backLabelled != to.backLabelled) {
      _backGhost = (
        labelled: from.backLabelled,
        left:
            from.origin.dx +
            (rtl
                ? from.width - from.start
                : menu
                ? from.widths.icon + _gap
                : 0),
        centre: centre,
        scaler: scale.button,
      );
      final (old, now) = from.backLabelled
          ? (_backLabelFocus, _backIconFocus)
          : (_backIconFocus, _backLabelFocus);
      if (old.hasFocus) _focusLater(now);
    }
  }

  /// Lands `< Back`'s swap: the form on its way out unmounts.
  void _onBackSettled() {
    if (_backGhost != null) setState(() => _backGhost = null);
  }

  /// The bar's row for the give-way [fit] its width settled on.
  Widget _content(BuildContext context, _Fit fit) {
    final bar = widget.bar;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final last = _fit;
    final platform = Theme.of(context).platform;
    final localizations = MaterialLocalizations.of(context);
    final menu = CloudyTopBarMenu.maybeOf(context);
    final menuItem = menu?.item;
    final onBack = _drawsBack(platform) ? bar.onBack : null;
    final actions = bar.actions;
    // Per action, the token that continues the item the bar drew last.
    final keys = _matchActions(_drawnActions, _drawnKeys, actions);
    // The scales and strings the frame before this one was measured at: what
    // the content a step leaves was painted with.
    final lastScale = _fitScale;
    final lastTitle = _drawnTitle;
    final lastSubtitle = _drawnSubtitle;
    // A plan change runs a step, and so does a list whose items changed under
    // a plan that did not: an action swapped for one of its own width leaves
    // the fit equal, and the item that left still has to fade out.
    if (last != null && (last != fit || !listEquals(keys, _drawnKeys))) {
      _step(
        last,
        fit,
        rtl: rtl,
        menu: menu != null && menuItem != null,
        scale: lastScale,
        keys: keys,
      );
    }
    _fit = fit;
    final cta = bar.cta;
    // A control other than an action takes its fade with it when the bar no
    // longer holds it: nothing stays mounted at a target no run ever leaves.
    // An action's ghost outlives the list's length: its own fade ends it.
    if (cta == null) _ctaGhost = null;
    if (onBack == null) _backGhost = null;
    if (bar.title == null) _titleGhost = null;
    if (bar.subtitle == null) _subtitleGhost = null;
    // A control the bar gains after its first layout comes in from nothing.
    final appear = last != null;
    final w = fit.widths;
    final p = CloudyTokens.of(context).palette;
    final scaler = MediaQuery.textScalerOf(context);

    // A control's cell takes the width the plan gives it in this frame; a
    // control the plan drops leaves the cell empty and draws only where it
    // stood.
    Widget cell(Key key, double? width, Widget child, {required bool end}) =>
        _Slot(key: key, width: width, end: end, child: child);
    Widget presence(
      Key key, {
      required bool shown,
      required VoidCallback onGone,
      required Widget child,
    }) => _Presence(
      key: key,
      shown: shown,
      appear: appear,
      onGone: onGone,
      child: child,
    );
    // A ghost keeps the text size its old form was painted at, so a step the
    // reader's text size caused leaves an old form its old size.
    Widget scaled(TextScaler? at, Widget child) => MediaQuery(
      data: at == null
          ? MediaQuery.of(context)
          : MediaQuery.of(context).copyWith(textScaler: at),
      child: child,
    );

    final back = _backGhost;
    final start = <Widget>[
      if (menu != null && menuItem != null)
        CloudyButton(
          icon: menuItem.icon,
          semanticLabel: menuItem.label,
          onPressed: menuItem.onPressed,
          focusNode: menu.focusNode,
        ),
      if (onBack != null)
        cell(
          const ValueKey('back'),
          fit.backLabelled ? w.back : w.icon,
          _BackForms(
            labelled: fit.backLabelled,
            ghost: back == null
                ? null
                : (
                    labelled: back.labelled,
                    offset: Offset(
                      back.left -
                          (fit.origin.dx +
                              (rtl
                                  ? fit.width - fit.start
                                  : menuItem != null
                                  ? w.icon + _gap
                                  : 0)),
                      back.centre - (fit.origin.dy + fit.height / 2),
                    ),
                    scaler: back.scaler,
                  ),
            onSettled: _onBackSettled,
            label: CloudyButton(
              icon: CloudyIcons.chevronLeft,
              label: localizations.backButtonTooltip,
              onPressed: onBack,
              focusNode: _backLabelFocus,
            ),
            // The tip is the chevron's name; a label of its own would read
            // Back twice (Flutter's `IconButton(tooltip:)`).
            chevron: CloudyTooltip(
              message: localizations.backButtonTooltip,
              child: CloudyButton(
                icon: CloudyIcons.chevronLeft,
                semanticLabel: '',
                onPressed: onBack,
                focusNode: _backIconFocus,
              ),
            ),
          ),
          end: false,
        ),
    ];

    // Each cell holds the gap before it, so a control the plan keeps carries
    // its gap and a control it drops leaves only a ghost where it stood.
    final end = <Widget>[];
    final cells = <_EndCell>[];
    var first = true;
    double gapped(double width) {
      final gap = first ? 0.0 : _gap;
      first = false;
      return gap + width;
    }

    // One cell per action, keyed by the item: the ones the list holds, then
    // the ones it dropped that still fade. A cell keeps its element through a
    // fold and a list change, so a fade carries its pose across both.
    for (var i = 0; i < actions.length; i++) {
      final shown = i < fit.shown;
      final key = keys[i];
      final ghost = _actionGhosts[key];
      if (!shown && ghost == null) continue;
      // A control the step left paints the item that stood there, never the
      // live list's control at its index now.
      final item = shown ? actions[i] : ghost?.item;
      if (item == null) continue;
      end.add(
        cell(
          ValueKey<(String, Object)>(('action', key)),
          shown ? gapped(w.actions[i]) : null,
          presence(
            const ValueKey('presence'),
            shown: shown,
            onGone: () => setState(() => _actionGhosts.remove(key)),
            child: scaled(
              shown ? null : ghost?.scaler,
              _button(item, focusNode: shown ? _actionNode(key) : null),
            ),
          ),
          end: true,
        ),
      );
      cells.add(
        shown
            ? (live: true, left: 0, centre: 0)
            : (live: false, left: ghost!.left, centre: ghost.centre),
      );
    }
    for (final MapEntry(:key, value: ghost) in _actionGhosts.entries) {
      if (keys.contains(key)) continue;
      final item = ghost.item;
      if (item == null) continue;
      end.add(
        cell(
          ValueKey<(String, Object)>(('action', key)),
          null,
          presence(
            const ValueKey('presence'),
            shown: false,
            onGone: () => setState(() => _actionGhosts.remove(key)),
            child: scaled(ghost.scaler, _button(item)),
          ),
          end: true,
        ),
      );
      cells.add((live: false, left: ghost.left, centre: ghost.centre));
    }
    if (fit.folds || _moreGhost != null) {
      final folded = [
        ...actions.skip(fit.shown),
        if (cta != null && !fit.ctaShown) cta,
      ];
      final button = CloudyButton(
        icon: CloudyIcons.more,
        semanticLabel: localizations.moreButtonTooltip,
        onPressed: () => setState(() => _menuOpen = !_menuOpen),
        focusNode: fit.folds ? _moreFocus : null,
      );
      final ghost = _moreGhost;
      end.add(
        cell(
          const ValueKey('more'),
          fit.folds ? gapped(w.icon) : null,
          presence(
            const ValueKey('presence'),
            shown: fit.folds,
            onGone: () => setState(() => _moreGhost = null),
            child: scaled(
              fit.folds ? null : ghost?.scaler,
              fit.folds
                  ? CloudyMenu(
                      open: _menuOpen,
                      onOpenChanged: (open) => setState(() => _menuOpen = open),
                      anchor: button,
                      items: [
                        for (final item in folded)
                          CloudyMenuItem(
                            label: item.label,
                            icon: item.icon,
                            onPressed: item.onPressed,
                          ),
                      ],
                    )
                  : button,
            ),
          ),
          end: true,
        ),
      );
      cells.add(
        fit.folds
            ? (live: true, left: 0, centre: 0)
            : (live: false, left: ghost!.left, centre: ghost.centre),
      );
    }
    if (cta != null && (fit.ctaShown || _ctaGhost != null)) {
      final ghost = _ctaGhost;
      final item = fit.ctaShown || ghost?.item == null ? cta : ghost!.item!;
      end.add(
        cell(
          const ValueKey('cta'),
          fit.ctaShown ? gapped(w.cta!) : null,
          presence(
            const ValueKey('presence'),
            shown: fit.ctaShown,
            onGone: () => setState(() => _ctaGhost = null),
            child: scaled(
              fit.ctaShown ? null : ghost?.scaler,
              _button(
                item,
                variant: CloudyButtonVariant.fill,
                focusNode: fit.ctaShown ? _ctaFocus : null,
              ),
            ),
          ),
          end: true,
        ),
      );
      cells.add(
        fit.ctaShown
            ? (live: true, left: 0, centre: 0)
            : (live: false, left: ghost!.left, centre: ghost.centre),
      );
    }

    final title = bar.title;
    final subtitle = bar.subtitle;
    // A line whose form changes fades the old form out where it stood; a
    // line the bar gains has no old form to fade.
    final room = fit.middleRoom;
    bool cut(double? whole) => whole != null && room != null && whole > room;
    final titleCut = cut(w.title);
    final subtitleCut = cut(w.subtitle);
    if (last != null) {
      if (title != null && _titleCut != null && _titleCut != titleCut) {
        _titleGhost = (
          rect: last.titleRect ?? Rect.zero,
          scaler: lastScale.title,
          text: lastTitle!,
        );
      }
      if (subtitle != null &&
          _subtitleCut != null &&
          _subtitleCut != subtitleCut) {
        _subtitleGhost = (
          rect: last.subtitleRect ?? Rect.zero,
          scaler: lastScale.subtitle,
          text: lastSubtitle!,
        );
      }
    }
    _titleCut = title == null ? null : titleCut;
    _subtitleCut = subtitle == null ? null : subtitleCut;
    // The controls and lines the bar drew in this frame: what a ghost of a
    // later frame paints.
    _drawnActions = actions;
    _drawnKeys = keys;
    _drawnCta = cta;
    _drawnTitle = title;
    _drawnSubtitle = subtitle;
    _fitScale = _FitScale.of(scaler);
    // An action the list no longer holds takes its node with it once the
    // frame is drawn: focus has already moved off it, and nothing draws it.
    final left = [
      for (final key in _actionFocus.keys)
        if (!keys.contains(key)) key,
    ];
    if (left.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final key in left) {
          final node = _actionFocus.remove(key);
          if (node == null) continue;
          debugCloudyTopBarActionNodes--;
          node.dispose();
        }
      });
    }
    final titleGhost = _titleGhost;
    final subtitleGhost = _subtitleGhost;
    Offset shift(Rect? was, Rect? now) =>
        was == null || now == null ? Offset.zero : was.topLeft - now.topLeft;
    // The two ends paint before the middle: a ghost the step leaves behind
    // still overlaps what it crossed, but the title and subtitle stay legible
    // over it rather than reading a fading control's ink as their own.
    return CustomMultiChildLayout(
      delegate: _BarLayout(Directionality.of(context), fit.start, fit.end),
      children: [
        if (start.isNotEmpty)
          LayoutId(
            id: _Part.start,
            child: Center(
              widthFactor: 1,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                // The end's `.navbar-actions { gap: 8px }`.
                spacing: _gap,
                children: start,
              ),
            ),
          ),
        if (end.isNotEmpty)
          LayoutId(
            id: _Part.end,
            child: _EndRow(
              textDirection: Directionality.of(context),
              contentWidth: fit.width,
              contentLeft: fit.origin.dx,
              contentTop: fit.origin.dy,
              cells: cells,
              children: end,
            ),
          ),
        if (title != null || subtitle != null)
          LayoutId(
            id: _Part.middle,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (title != null)
                  _MiddleLine(
                    key: const ValueKey('title line'),
                    cut: titleCut,
                    ghostOffset: shift(titleGhost?.rect, fit.titleRect),
                    ghostWidth: titleGhost?.rect.width ?? 0,
                    ghost: titleGhost == null
                        ? null
                        : scaled(
                            titleGhost.scaler,
                            _titleLine(titleGhost.text, p, titleGhost.scaler),
                          ),
                    onSettled: () => setState(() => _titleGhost = null),
                    child: _titleLine(title, p, scaler),
                  ),
                if (subtitle != null)
                  _MiddleLine(
                    key: const ValueKey('subtitle line'),
                    cut: subtitleCut,
                    ghostOffset: shift(subtitleGhost?.rect, fit.subtitleRect),
                    ghostWidth: subtitleGhost?.rect.width ?? 0,
                    ghost: subtitleGhost == null
                        ? null
                        : scaled(
                            subtitleGhost.scaler,
                            _subtitleLine(subtitleGhost.text, p),
                          ),
                    onSettled: () => setState(() => _subtitleGhost = null),
                    child: _subtitleLine(subtitle, p),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bar = widget.bar;
    final p = CloudyTokens.of(context).palette;
    final inset = MediaQuery.paddingOf(context);
    final height = cloudyTopBarHeight(context, bar);
    final pad = _inlinePadding(context);
    final scaler = MediaQuery.textScalerOf(context);
    final menu = CloudyTopBarMenu.maybeOf(context);
    final back = _drawsBack(Theme.of(context).platform) && bar.onBack != null;
    final title = bar.title;
    final subtitle = bar.subtitle;
    final cta = bar.cta;
    final reduce = cloudyReduceMotion(context);
    final move = cloudyMove(
      Theme.of(context).platform,
      CloudyMotion.near,
      CloudyMotion.standard,
      reduce: reduce,
    );
    // A copy of each control whose width the bar weighs, laid out alone: an
    // icon-only button stands for every icon the bar draws.
    Widget probe(Widget child) => ExcludeFocus(
      child: ExcludeSemantics(child: TickerMode(enabled: false, child: child)),
    );
    // Each line's painted height, as the line itself lays it out: the bar's
    // own height rounds a line up, the middle centres the lines' real boxes.
    final defaultStyle = DefaultTextStyle.of(context).style;
    final direction = Directionality.of(context);
    double? lineHeight(String? text, TextStyle style) {
      if (text == null) return null;
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: defaultStyle.merge(CloudyType.scaled(style, scaler)),
        ),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
        ellipsis: '…',
        textAlign: TextAlign.center,
      )..layout();
      final measured = painter.height;
      painter.dispose();
      return measured;
    }

    // The bar's content at the height its box has this frame: the two ends
    // and the middle are laid out on that box, so a kept control is never
    // laid out where the edge cuts it while the height moves.
    Widget content(double shown) => Padding(
      // The content fills the width it is given, and with no limit takes its
      // widest.
      padding: EdgeInsets.fromLTRB(
        inset.left + pad,
        inset.top,
        inset.right + pad,
        // The slab's content box sits above its hairline.
        _hairline,
      ),
      child: CloudyReadingOrder(
        child: _FitBar(
          slots: _Slots(
            menu: menu?.item != null,
            back: back,
            labelledActions: [
              for (final item in bar.actions) item.icon == null,
            ],
            cta: cta == null ? null : cta.icon == null,
            title: title != null,
            subtitle: subtitle != null,
          ),
          height: shown - _hairline,
          origin: Offset(inset.left + pad, inset.top),
          textDirection: direction,
          titleHeight: lineHeight(title, _titleStyle) ?? 0,
          subtitleHeight: lineHeight(subtitle, _subtitleStyle) ?? 0,
          children: [
            _FitContent(builder: _content),
            probe(
              const CloudyButton(
                icon: CloudyIcons.more,
                semanticLabel: '',
                onPressed: _noop,
              ),
            ),
            if (back)
              probe(
                CloudyButton(
                  icon: CloudyIcons.chevronLeft,
                  label: MaterialLocalizations.of(context).backButtonTooltip,
                  onPressed: _noop,
                ),
              ),
            for (final item in bar.actions)
              if (item.icon == null) probe(_button(item)),
            if (cta != null && cta.icon == null)
              probe(_button(cta, variant: CloudyButtonVariant.fill)),
            if (title != null) probe(_titleLine(title, p, scaler)),
            if (subtitle != null) probe(_subtitleLine(subtitle, p)),
          ],
        ),
      ),
    );

    return Listener(
      // The bar is a surface: a press anywhere on it stays off the page.
      behavior: HitTestBehavior.opaque,
      child: TweenAnimationBuilderPreserved<double>(
        // A live text-size change moves the height on the fold steps' clock.
        tween: Tween<double>(begin: height, end: height),
        duration: reduce ? Duration.zero : move.duration,
        curve: move.move,
        builder: (context, shown, child) => SizedBox(
          height: inset.top + shown,
          child: DecoratedBox(
            key: const ValueKey('frame'),
            decoration: BoxDecoration(
              color: p.surface1,
              border: Border(bottom: BorderSide(color: p.lineSoft)),
            ),
            // The middle's lines can outgrow a box the height has not
            // reached: the bar's own edge cuts them, and nothing is laid out
            // on a box the edge has left behind.
            child: ClipRect(child: content(shown)),
          ),
        ),
      ),
    );
  }
}

/// What the drawn bar holds, which sets the order its measuring copies
/// follow its content in: the icon-only button, `< Back` with its label,
/// each label-only action, a label-only CTA, the title, the subtitle.
@immutable
class _Slots {
  /// Constructs the slots.
  // ignore: unnecessary_type_name_in_constructor
  const _Slots({
    required this.menu,
    required this.back,
    required this.labelledActions,
    required this.cta,
    required this.title,
    required this.subtitle,
  });

  /// Whether the start holds a drawer's menu.
  final bool menu;

  /// Whether the start holds `< Back`.
  final bool back;

  /// Per action, whether it shows its label (it has no icon).
  final List<bool> labelledActions;

  /// Whether the CTA shows its label; null for no CTA.
  final bool? cta;

  /// Whether there is a title.
  final bool title;

  /// Whether there is a subtitle.
  final bool subtitle;

  @override
  bool operator ==(Object other) =>
      other is _Slots &&
      other.menu == menu &&
      other.back == back &&
      listEquals(other.labelledActions, labelledActions) &&
      other.cta == cta &&
      other.title == title &&
      other.subtitle == subtitle;

  @override
  int get hashCode => Object.hash(
    menu,
    back,
    Object.hashAll(labelledActions),
    cta,
    title,
    subtitle,
  );
}

/// Each control's own width, measured off its copy: an icon-only button,
/// `< Back` with its label (0 with none), every action, the CTA (null for
/// none), and the whole line of the title and of the subtitle (null for
/// neither).
@immutable
class _Widths {
  /// Constructs the widths.
  // ignore: unnecessary_type_name_in_constructor
  const _Widths({
    required this.icon,
    required this.back,
    required this.actions,
    required this.cta,
    required this.title,
    required this.subtitle,
  });

  final double icon;
  final double back;
  final List<double> actions;
  final double? cta;
  final double? title;
  final double? subtitle;

  /// The widest whole line of the middle; null for no middle.
  double? get middle {
    if (title == null && subtitle == null) return null;
    return math.max(title ?? 0, subtitle ?? 0);
  }

  @override
  bool operator ==(Object other) =>
      other is _Widths &&
      other.icon == icon &&
      other.back == back &&
      listEquals(other.actions, actions) &&
      other.cta == cta &&
      other.title == title &&
      other.subtitle == subtitle;

  @override
  int get hashCode =>
      Object.hash(icon, back, Object.hashAll(actions), cta, title, subtitle);
}

/// A state of the give-way: whether `< Back` keeps its label, how many
/// actions stay on the bar (the first ones), and whether the CTA does.
typedef _Step = ({bool backLabelled, int shown, bool ctaShown});

/// The text scales the bar's last fit was measured at, resolved in that
/// frame: a ghost paints the form it left at the size that frame gave it,
/// read at the sizes its own text draws at. The platform's scaler cannot be
/// kept itself: its every call reads the setting now in force.
@immutable
class _FitScale {
  /// Constructs the scales.
  // ignore: unnecessary_type_name_in_constructor
  const _FitScale({
    required this.title,
    required this.subtitle,
    required this.button,
  });

  /// Resolves [scaler] in this frame.
  // ignore: unnecessary_type_name_in_constructor
  factory _FitScale.of(TextScaler scaler) => _FitScale(
    title: _frozen(scaler, _titleStyle.fontSize!),
    subtitle: _frozen(scaler, _subtitleStyle.fontSize!),
    button: _frozen(scaler, CloudyType.base.fontSize!),
  );

  /// The title line's scale.
  final TextScaler title;

  /// The subtitle line's.
  final TextScaler subtitle;

  /// A bar button's label, drawn at `CloudyType.base`'s size.
  final TextScaler button;

  static TextScaler _frozen(TextScaler scaler, double size) =>
      _FrozenScale(scaler.scale(size) / size);
}

/// A text scale resolved in one frame: the platform's sizes as they were
/// then, kept as numbers. It equals no other scaler, because the framework
/// keeps the scaler already on a painted text when the new one compares equal
/// (`RenderParagraph`'s setter), and the platform's own compares equal to a
/// 1x one while it goes on reading the setting live.
@immutable
class _FrozenScale extends TextScaler {
  /// Constructs the scale.
  // ignore: unnecessary_type_name_in_constructor
  const _FrozenScale(this._factor);

  final double _factor;

  @override
  double scale(double fontSize) => fontSize * _factor;

  @override
  double get textScaleFactor => _factor;
}

/// The give-way state the bar's width settled on, with the widths its
/// controls take, the width the plan laid out in, the room it keeps for each
/// end and the room it keeps for the middle. A step reads where the old plan
/// painted what it leaves: the content box's place in the bar's frame, its
/// height, and each middle line's rect.
@immutable
class _Fit {
  /// Constructs the fit.
  // ignore: unnecessary_type_name_in_constructor
  const _Fit(
    this.step,
    this.widths,
    this.width,
    this.start,
    this.end,
    this.middleRoom,
    this.origin,
    this.height,
    this.titleRect,
    this.subtitleRect,
  );

  final _Step step;
  final _Widths widths;

  /// The content box's width the plan was made in.
  final double width;

  /// The start row's width in this state, the gap inside it included.
  final double start;

  /// The end row's width in this state, the gaps inside it included.
  final double end;

  /// The room the middle is laid out in: what the two ends leave of the bar,
  /// less the space on each side of it; null with no middle.
  final double? middleRoom;

  /// The content box's top-left in the bar's own frame.
  final Offset origin;

  /// The content box's height.
  final double height;

  /// The title line's painted rect in the bar's frame; null with no title.
  final Rect? titleRect;

  /// The subtitle line's painted rect in the bar's frame; null with none.
  final Rect? subtitleRect;

  bool get backLabelled => step.backLabelled;
  int get shown => step.shown;
  bool get ctaShown => widths.cta != null && step.ctaShown;

  /// Whether anything sits in the overflow menu.
  bool get folds =>
      shown < widths.actions.length || (widths.cta != null && !ctaShown);

  @override
  bool operator ==(Object other) =>
      other is _Fit &&
      other.step == step &&
      other.widths == widths &&
      other.width == width &&
      other.start == start &&
      other.end == end &&
      other.middleRoom == middleRoom &&
      other.origin == origin &&
      other.height == height &&
      other.titleRect == titleRect &&
      other.subtitleRect == subtitleRect;

  @override
  int get hashCode => Object.hash(
    step,
    widths,
    width,
    start,
    end,
    middleRoom,
    origin,
    height,
    titleRect,
    subtitleRect,
  );
}

/// The bar's content and, after it, the measuring copies of its controls:
/// laid out alone and never painted, hit or read, they give every width the
/// give-way weighs, the ambient text style and scale included.
class _FitBar extends MultiChildRenderObjectWidget {
  /// Constructs the bar.
  // ignore: unnecessary_type_name_in_constructor
  const _FitBar({
    required this.slots,
    required this.height,
    required this.origin,
    required this.textDirection,
    required this.titleHeight,
    required this.subtitleHeight,
    required super.children,
  });

  final _Slots slots;

  /// The content box's height.
  final double height;

  /// The content box's top-left in the bar's own frame.
  final Offset origin;

  /// The direction the bar lays its content out in.
  final TextDirection textDirection;

  /// The height the title line paints; 0 with no title.
  final double titleHeight;

  /// The height the subtitle line paints; 0 with none.
  final double subtitleHeight;

  @override
  MultiChildRenderObjectElement createElement() => _FitBarElement(this);

  @override
  _RenderFitBar createRenderObject(BuildContext context) => _RenderFitBar(
    slots: slots,
    height: height,
    origin: origin,
    textDirection: textDirection,
    titleHeight: titleHeight,
    subtitleHeight: subtitleHeight,
  );

  @override
  void updateRenderObject(BuildContext context, _RenderFitBar renderObject) {
    renderObject
      ..slots = slots
      ..height = height
      ..origin = origin
      ..textDirection = textDirection
      ..titleHeight = titleHeight
      ..subtitleHeight = subtitleHeight;
  }
}

/// Keeps the measuring copies out of every walk of what is on stage, as
/// `Offstage` keeps its hidden child out.
class _FitBarElement extends MultiChildRenderObjectElement {
  /// Constructs the element.
  // ignore: unnecessary_type_name_in_constructor
  _FitBarElement(_FitBar super.widget);

  @override
  void debugVisitOnstageChildren(ElementVisitor visitor) {
    if (children.isNotEmpty) visitor(children.first);
  }
}

class _FitParentData extends ContainerBoxParentData<RenderBox>;

class _RenderFitBar extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _FitParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _FitParentData> {
  /// Constructs the bar.
  // ignore: unnecessary_type_name_in_constructor
  _RenderFitBar({
    required this._slots,
    required this._height,
    required this._origin,
    required this._textDirection,
    required this._titleHeight,
    required this._subtitleHeight,
  });

  _Slots _slots;
  _Slots get slots => _slots;
  set slots(_Slots value) {
    if (value == _slots) return;
    _slots = value;
    markNeedsLayout();
  }

  double _height;
  double get height => _height;
  set height(double value) {
    if (value == _height) return;
    _height = value;
    markNeedsLayout();
  }

  Offset _origin;
  Offset get origin => _origin;
  set origin(Offset value) {
    if (value == _origin) return;
    _origin = value;
    markNeedsLayout();
  }

  TextDirection _textDirection;
  TextDirection get textDirection => _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  double _titleHeight;
  double get titleHeight => _titleHeight;
  set titleHeight(double value) {
    if (value == _titleHeight) return;
    _titleHeight = value;
    markNeedsLayout();
  }

  double _subtitleHeight;
  double get subtitleHeight => _subtitleHeight;
  set subtitleHeight(double value) {
    if (value == _subtitleHeight) return;
    _subtitleHeight = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _FitParentData) {
      child.parentData = _FitParentData();
    }
  }

  _RenderFitContent get _content => firstChild! as _RenderFitContent;

  /// Each control's width, read off its copy by [width].
  _Widths _measure(double Function(RenderBox copy) width) {
    var copy = childAfter(firstChild!);
    double next() {
      final child = copy!;
      copy = childAfter(child);
      return width(child);
    }

    final icon = next();
    final back = _slots.back ? next() : 0.0;
    final actions = [
      for (final labelled in _slots.labelledActions)
        if (labelled) next() else icon,
    ];
    final cta = switch (_slots.cta) {
      null => null,
      true => next(),
      false => icon,
    };
    final title = _slots.title ? next() : null;
    final subtitle = _slots.subtitle ? next() : null;
    return _Widths(
      icon: icon,
      back: back,
      actions: actions,
      cta: cta,
      title: title,
      subtitle: subtitle,
    );
  }

  _Widths _wet() => _measure((copy) {
    copy.layout(const BoxConstraints(), parentUsesSize: true);
    return copy.size.width;
  });

  _Widths _dry() =>
      _measure((copy) => copy.getMaxIntrinsicWidth(double.infinity));

  /// The give-way's states in order, nothing given way first: `< Back`'s
  /// label, then each action from the last, then the CTA, leaving out a step
  /// that frees no room: it would cost a control its place on the bar for
  /// nothing, while the title cuts as it would anyway.
  List<_Step> _steps(_Widths w) {
    final all = <_Step>[
      (backLabelled: _slots.back, shown: w.actions.length, ctaShown: true),
      if (_slots.back)
        (backLabelled: false, shown: w.actions.length, ctaShown: true),
      for (var k = w.actions.length - 1; k >= 0; k--)
        (backLabelled: false, shown: k, ctaShown: true),
      if (w.cta != null) (backLabelled: false, shown: 0, ctaShown: false),
    ];
    final kept = <_Step>[];
    var least = double.infinity;
    for (final step in all) {
      final need = _need(w, step, w.middle);
      if (kept.isEmpty || need < least - precisionErrorTolerance) {
        kept.add(step);
        least = need;
      }
    }
    return kept;
  }

  static double _row(List<double> widths) => widths.isEmpty
      ? 0
      : widths.reduce((a, b) => a + b) + _gap * (widths.length - 1);

  /// The start's cells in [step], the drawer's menu and `< Back`.
  List<double> _startCells(_Widths w, _Step step) => [
    if (_slots.menu) w.icon,
    if (_slots.back)
      if (step.backLabelled) w.back else w.icon,
  ];

  /// Whether [step] keeps something back for the overflow menu.
  bool _folds(_Widths w, _Step step) =>
      step.shown < w.actions.length || (w.cta != null && !step.ctaShown);

  /// The end's cells in [step], the actions it keeps, the overflow button
  /// and the CTA.
  List<double> _endCells(_Widths w, _Step step) => [
    ...w.actions.take(step.shown),
    if (_folds(w, step)) w.icon,
    if (w.cta != null && step.ctaShown) w.cta!,
  ];

  /// The width [step] takes with a middle [middle] wide (null for none).
  double _need(_Widths w, _Step step, double? middle) {
    final start = _row(_startCells(w, step));
    final end = _row(_endCells(w, step));
    if (middle != null) return start + end + middle + 2 * _middleSpacing;
    return start + end + (start > 0 && end > 0 ? _middleSpacing : 0);
  }

  /// [step]'s fit: its two ends' room measured, the middle's room what they
  /// leave of [room], and each middle line's painted rect in the bar's frame,
  /// placed as `_BarLayout` places it (the bar centres the middle while it
  /// fits between the ends, else against the nearer end).
  _Fit _fit(_Widths w, _Step step, double room) {
    final start = _row(_startCells(w, step));
    final end = _row(_endCells(w, step));
    final middleRoom = w.middle == null
        ? null
        : math.max<double>(room - start - end - _middleSpacing * 2, 0);
    double? painted(double? natural) => natural == null || middleRoom == null
        ? null
        : math.min(natural, middleRoom);
    final titleWidth = painted(w.title);
    final subtitleWidth = painted(w.subtitle);
    final middleWidth = math.max(titleWidth ?? 0.0, subtitleWidth ?? 0.0);
    final titleHeight = w.title == null ? 0.0 : _titleHeight;
    final subtitleHeight = w.subtitle == null ? 0.0 : _subtitleHeight;
    final middleHeight = titleHeight + subtitleHeight;
    var x = (room - middleWidth) / 2;
    if (middleRoom != null) {
      if (x + middleWidth > room - end) {
        x = room - end - middleWidth - _middleSpacing;
      } else if (x < start + _middleSpacing) {
        x = start + _middleSpacing;
      }
    }
    final left =
        _origin.dx +
        (_textDirection == TextDirection.rtl ? room - middleWidth - x : x);
    // A middle taller than a box the height has not reached yet starts at the
    // content's own top and the bar's bottom edge cuts it, never over the OS
    // inset; once it fits, the box centres it.
    final top = _origin.dy + math.max(0, (_height - middleHeight) / 2);
    Rect? rect(double? width, double lineHeight, double below) => width == null
        ? null
        : Rect.fromLTWH(
            left + (middleWidth - width) / 2,
            top + below,
            width,
            lineHeight,
          );
    return _Fit(
      step,
      w,
      room,
      start,
      end,
      middleRoom,
      _origin,
      _height,
      rect(titleWidth, titleHeight, 0),
      rect(subtitleWidth, subtitleHeight, titleHeight),
    );
  }

  /// The first state that fits [room], else the last.
  _Fit _plan(double room, _Widths w) {
    for (final step in _steps(w)) {
      if (_need(w, step, w.middle) <= room + precisionErrorTolerance) {
        return _fit(w, step, room);
      }
    }
    return _fit(w, _steps(w).last, room);
  }

  double _widest(_Widths w) => _need(w, _steps(w).first, w.middle);

  double _narrowest(_Widths w) =>
      _need(w, _steps(w).last, w.middle == null ? null : 0);

  @override
  double computeMinIntrinsicWidth(double height) => _narrowest(_dry());

  @override
  double computeMaxIntrinsicWidth(double height) => _widest(_dry());

  @override
  double computeMinIntrinsicHeight(double width) => _height;

  @override
  double computeMaxIntrinsicHeight(double width) => _height;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final width = constraints.hasBoundedWidth
        ? constraints.maxWidth
        : _widest(_dry());
    return constraints.constrain(Size(width, _height));
  }

  @override
  void performLayout() {
    final widths = _wet();
    final width = constraints.hasBoundedWidth
        ? constraints.maxWidth
        : _widest(widths);
    size = constraints.constrain(Size(width, _height));
    final fit = _plan(size.width, widths);
    final content = _content;
    invokeLayoutCallback<BoxConstraints>((_) => content.fit = fit);
    content.layout(BoxConstraints.tight(size));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    context.paintChild(_content, offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      _content.hitTest(result, position: position);

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    visitor(_content);
  }
}

/// The bar's content, built for the give-way state its parent settles on
/// in layout.
class _FitContent extends AbstractLayoutBuilder<_Fit> {
  /// Constructs the content.
  // ignore: unnecessary_type_name_in_constructor
  const _FitContent({required this.builder});

  @override
  final Widget Function(BuildContext context, _Fit fit) builder;

  @override
  _RenderFitContent createRenderObject(BuildContext context) =>
      _RenderFitContent();
}

class _RenderFitContent extends RenderBox
    with
        RenderObjectWithChildMixin<RenderBox>,
        RenderObjectWithLayoutCallbackMixin,
        RenderAbstractLayoutBuilderMixin<_Fit, RenderBox> {
  _Fit? _fit;

  /// Set by the parent in its layout, before laying this out.
  _Fit get fit => _fit!;
  set fit(_Fit value) {
    if (value == _fit) return;
    _fit = value;
    scheduleLayoutCallback();
  }

  @override
  _Fit get layoutInfo => _fit!;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      constraints.biggest;

  @override
  void performLayout() {
    runLayoutCallback();
    child?.layout(constraints);
    size = constraints.biggest;
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      child?.hitTest(result, position: position) ?? false;

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child != null) context.paintChild(child, offset);
  }
}

/// A middle line (the title or the subtitle) and, while its form changes
/// (whole to cut or back), the form it leaves: the line now draws at its new
/// room from the frame the plan changes, and the old form fades out where it
/// stood while the new one fades in, both on the tint clock. The old form
/// paints unclamped, over what lies beside the line, so the width it had (its
/// own, or the room it was cut in) is the width it fades in.
class _MiddleLine extends StatelessWidget {
  /// Constructs the line.
  // ignore: unnecessary_type_name_in_constructor
  const _MiddleLine({
    required this.cut,
    required this.ghost,
    required this.ghostOffset,
    required this.ghostWidth,
    required this.onSettled,
    required this.child,
    super.key,
  });

  /// Whether the form drawing now is the cut one.
  final bool cut;

  /// The form the line left, painted at the scale it was built at; null while
  /// no form fades out.
  final Widget? ghost;

  /// Where the leaving form's top-left stood, from the line's own.
  final Offset ghostOffset;

  /// The width the leaving form takes: the whole line's own, or the room the
  /// cut one was given.
  final double ghostWidth;

  /// Runs once the leaving form has faded.
  final VoidCallback onSettled;

  /// The line as it draws now.
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilderPreserved<double>(
    // 0: the cut form, 1: the whole one.
    tween: Tween<double>(begin: cut ? 0 : 1, end: cut ? 0 : 1),
    duration: CloudyMotion.tint,
    curve: CloudyMotion.standard,
    onEnd: ghost == null ? null : onSettled,
    builder: (context, whole, child) {
      final old = ghost;
      final line = KeyedSubtree(
        key: const ValueKey('lineNow'),
        child: Opacity(
          // The form drawing now keeps its node from the fade's first frame.
          opacity: old == null ? 1 : (cut ? 1 - whole : whole),
          alwaysIncludeSemantics: true,
          child: child,
        ),
      );
      if (old == null) return line;
      return Stack(
        clipBehavior: Clip.none,
        children: [
          line,
          Positioned(
            left: ghostOffset.dx,
            top: ghostOffset.dy,
            width: ghostWidth,
            child: Opacity(
              key: const ValueKey('lineGhost'),
              opacity: cut ? whole : 1 - whole,
              child: ExcludeSemantics(child: IgnorePointer(child: old)),
            ),
          ),
        ],
      );
    },
    child: child,
  );
}

/// Where a trailing control that left the bar stood: its body's leading edge
/// and the content box's vertical centre in the bar's own frame, the item it
/// painted, and the text scale it was painted at.
typedef _TrailGhost = ({
  CloudyBarItem? item,
  double left,
  double centre,
  TextScaler scaler,
});

/// `< Back`'s form that left the bar: its leading edge and the content box's
/// vertical centre in the bar's frame, the text scale it was painted at, and
/// whether the labelled form (else the chevron) is the one leaving.
typedef _BackGhost = ({
  bool labelled,
  double left,
  double centre,
  TextScaler scaler,
});

/// The form `< Back` leaves as its stack paints it: where its top-left lies
/// from the live form's, and the text scale it was painted at.
typedef _BackGhostForm = ({bool labelled, Offset offset, TextScaler scaler});

/// A middle line's form that left the bar: its painted rect in the bar's
/// frame, the text scale it was painted at, and the string it painted.
typedef _LineGhost = ({Rect rect, TextScaler scaler, String text});

/// A control coming onto the bar or leaving it: its content fades on the tint
/// clock, carried on from the opacity on screen when it turns back, kept
/// under reduced motion as every fade is; once [shown] turns false it takes
/// no tap, no focus and no semantics node, and [onGone] runs when it has
/// faded out.
class _Presence extends StatelessWidget {
  /// Constructs the presence.
  // ignore: unnecessary_type_name_in_constructor
  const _Presence({
    required this.shown,
    required this.appear,
    required this.onGone,
    required this.child,
    super.key,
  });

  final bool shown;
  final bool appear;
  final VoidCallback onGone;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final target = shown ? 1.0 : 0.0;
    return TweenAnimationBuilderPreserved<double>(
      // A control arriving comes on from nothing; one mounting already off
      // the bar still runs out from full, so its fade always ends.
      tween: Tween(begin: !appear ? target : (shown ? 0.0 : 1.0), end: target),
      duration: CloudyMotion.tint,
      curve: CloudyMotion.standard,
      onEnd: shown ? null : onGone,
      builder: (context, opacity, child) =>
          Opacity(opacity: opacity, child: child),
      child: IgnorePointer(
        ignoring: !shown,
        child: ExcludeSemantics(
          excluding: !shown,
          child: ExcludeFocus(excluding: !shown, child: child),
        ),
      ),
    );
  }
}

/// `< Back`'s two forms: each fades on half of the tint clock, the labelled
/// button out before the chevron comes in, so a resize across the label's
/// threshold never draws two chevrons at once. The form on its way out paints
/// whole at the rect it stood in, the bar's frame, whatever the settle gave
/// the other.
class _BackForms extends StatelessWidget {
  /// Constructs the stack.
  // ignore: unnecessary_type_name_in_constructor
  const _BackForms({
    required this.labelled,
    required this.ghost,
    required this.onSettled,
    required this.label,
    required this.chevron,
  });

  /// Whether the labelled button is the settled form.
  final bool labelled;

  /// The form on its way out, and where it paints from; null while the
  /// settle holds.
  final _BackGhostForm? ghost;

  /// Runs once the swap lands.
  final VoidCallback onSettled;

  /// The labelled button.
  final Widget label;

  /// The chevron button, in the tip that names it.
  final Widget chevron;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilderPreserved<double>(
    // 0: the labelled form, 1: the chevron.
    tween: Tween(begin: labelled ? 0 : 1, end: labelled ? 0 : 1),
    duration: CloudyMotion.tint,
    curve: CloudyMotion.standard,
    onEnd: ghost == null ? null : onSettled,
    builder: (context, swap, _) {
      final old = ghost;
      final labelOpacity = math.max<double>(0, 1 - 2 * swap);
      final chevronOpacity = math.max<double>(0, 2 * swap - 1);
      return Stack(
        alignment: AlignmentDirectional.centerStart,
        // The form leaving is wider than the cell the settle gives the other:
        // it fades whole, over what lies beside the cell.
        clipBehavior: Clip.none,
        children: [
          if (labelled)
            _form(const ValueKey('label'), true, labelOpacity, label)
          else
            _form(const ValueKey('chevron'), true, chevronOpacity, chevron),
          if (old != null)
            Positioned(
              left: old.offset.dx,
              top: old.offset.dy,
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: old.scaler),
                child: old.labelled
                    ? _form(const ValueKey('label'), false, labelOpacity, label)
                    : _form(
                        const ValueKey('chevron'),
                        false,
                        chevronOpacity,
                        chevron,
                      ),
              ),
            ),
        ],
      );
    },
  );

  /// [child] painted at [opacity], and, while [shown] is false, out of every
  /// tap, focus walk and semantics tree.
  Widget _form(Key key, bool shown, double opacity, Widget child) =>
      KeyedSubtree(
        key: key,
        child: Opacity(
          opacity: opacity,
          child: IgnorePointer(
            ignoring: !shown,
            child: ExcludeSemantics(
              excluding: !shown,
              child: ExcludeFocus(excluding: !shown, child: child),
            ),
          ),
        ),
      );
}

/// A box [width] wide (null: its child's own width, up to what it is
/// given) holding its child at its own size, centred on the cross axis and
/// against the [end] or the start. It never clips: a control drawing now fits
/// the width the plan gives it, and the form a step leaves paints whole where
/// it stood.
class _Slot extends SingleChildRenderObjectWidget {
  /// Constructs the slot.
  // ignore: unnecessary_type_name_in_constructor
  const _Slot({required this.end, super.child, this.width, super.key});

  final double? width;
  final bool end;

  @override
  _RenderSlot createRenderObject(BuildContext context) => _RenderSlot(
    width: width,
    end: end,
    textDirection: Directionality.of(context),
  );

  @override
  void updateRenderObject(BuildContext context, _RenderSlot renderObject) {
    renderObject
      ..width = width
      ..end = end
      ..textDirection = Directionality.of(context);
  }
}

class _RenderSlot extends RenderShiftedBox {
  /// Constructs the slot.
  // ignore: unnecessary_type_name_in_constructor
  _RenderSlot({
    required this._width,
    required this._end,
    required this._textDirection,
  }) : super(null);

  double? _width;
  double? get width => _width;
  set width(double? value) {
    if (value == _width) return;
    _width = value;
    markNeedsLayout();
  }

  bool _end;
  bool get end => _end;
  set end(bool value) {
    if (value == _end) return;
    _end = value;
    markNeedsLayout();
  }

  TextDirection _textDirection;
  TextDirection get textDirection => _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _width ?? child?.getMinIntrinsicWidth(height) ?? 0;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _width ?? child?.getMaxIntrinsicWidth(height) ?? 0;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final box =
        child?.getDryLayout(BoxConstraints(maxHeight: constraints.maxHeight)) ??
        Size.zero;
    return constraints.constrain(Size(_width ?? box.width, box.height));
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.constrain(Size(_width ?? 0, 0));
      return;
    }
    child.layout(
      BoxConstraints(maxHeight: constraints.maxHeight),
      parentUsesSize: true,
    );
    size = constraints.constrain(
      Size(_width ?? child.size.width, child.size.height),
    );
    final rtl = _textDirection == TextDirection.rtl;
    final right = _end != rtl;
    (child.parentData! as BoxParentData).offset = Offset(
      right ? size.width - child.size.width : 0,
      (size.height - child.size.height) / 2,
    );
  }
}

/// A cell of the end row: one the plan keeps, whose slot holds its width, or
/// the ghost of one the plan dropped, painting where it stood (`left` and
/// `centre`, in the bar's frame) and taking no room.
typedef _EndCell = ({bool live, double left, double centre});

/// The bar's trailing cells, laid from the trailing edge: a cell the give-way
/// keeps stands at the width the plan gives it in this frame, and a control
/// the plan dropped only paints its ghost where it stood, the bar's own edge
/// cutting it if the bar shrank past it.
class _EndRow extends MultiChildRenderObjectWidget {
  /// Constructs the row.
  // ignore: unnecessary_type_name_in_constructor
  const _EndRow({
    required this.textDirection,
    required this.contentWidth,
    required this.contentLeft,
    required this.contentTop,
    required this.cells,
    required super.children,
  });

  /// The direction the cells run in: the first at the row's start.
  final TextDirection textDirection;

  /// The content box's width this frame: the frame a ghost's old place is
  /// measured in.
  final double contentWidth;

  /// The content box's top-left in the bar's frame this frame.
  final double contentLeft;
  final double contentTop;

  /// Per child, its cell: a live one or a ghost at its old place.
  final List<_EndCell> cells;

  @override
  _RenderEndRow createRenderObject(BuildContext context) => _RenderEndRow(
    textDirection: textDirection,
    contentWidth: contentWidth,
    contentLeft: contentLeft,
    contentTop: contentTop,
    cells: cells,
  );

  @override
  void updateRenderObject(BuildContext context, _RenderEndRow renderObject) {
    renderObject
      ..textDirection = textDirection
      ..contentWidth = contentWidth
      ..contentLeft = contentLeft
      ..contentTop = contentTop
      ..cells = cells;
  }
}

class _EndCellParentData extends ContainerBoxParentData<RenderBox>;

class _RenderEndRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _EndCellParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _EndCellParentData> {
  /// Constructs the row.
  // ignore: unnecessary_type_name_in_constructor
  _RenderEndRow({
    required this._textDirection,
    required this._contentWidth,
    required this._contentLeft,
    required this._contentTop,
    required this._cells,
  });

  TextDirection _textDirection;
  TextDirection get textDirection => _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  double _contentWidth;
  double get contentWidth => _contentWidth;
  set contentWidth(double value) {
    if (value == _contentWidth) return;
    _contentWidth = value;
    markNeedsLayout();
  }

  double _contentLeft;
  double get contentLeft => _contentLeft;
  set contentLeft(double value) {
    if (value == _contentLeft) return;
    _contentLeft = value;
    markNeedsLayout();
  }

  double _contentTop;
  double get contentTop => _contentTop;
  set contentTop(double value) {
    if (value == _contentTop) return;
    _contentTop = value;
    markNeedsLayout();
  }

  List<_EndCell> _cells;
  List<_EndCell> get cells => _cells;
  set cells(List<_EndCell> value) {
    if (listEquals(value, _cells)) return;
    _cells = value;
    markNeedsLayout();
  }

  // Rooms wider than the row only if a plan outgrows the bar: the clip keeps
  // such a frame from painting over the bar.
  bool _overflowing = false;
  final LayerHandle<ClipRectLayer> _clip = LayerHandle<ClipRectLayer>();

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _EndCellParentData) {
      child.parentData = _EndCellParentData();
    }
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    var width = 0.0;
    var height = 0.0;
    var i = 0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final box = child.getDryLayout(
        BoxConstraints(maxHeight: constraints.maxHeight),
      );
      if (_cells[i++].live) width += box.width;
      height = math.max(height, box.height);
    }
    return constraints.constrain(Size(width, height));
  }

  @override
  void performLayout() {
    assert(
      _cells.length == childCount,
      'the end row holds ${_cells.length} cells for $childCount children',
    );
    final children = <RenderBox>[];
    var total = 0.0;
    var height = 0.0;
    var i = 0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      child.layout(
        BoxConstraints(maxHeight: constraints.maxHeight),
        parentUsesSize: true,
      );
      children.add(child);
      if (_cells[i++].live) total += child.size.width;
      height = math.max(height, child.size.height);
    }
    final double room = math.max(constraints.maxWidth, 0);
    // The plan gives the row the room its cells need, so a bar wide enough
    // for its narrowest layout always holds them; one narrower still — under
    // the sub-150 dp residual, no live caller — clips at the row's box below
    // rather than taking room from a cell the give-way keeps.
    size = constraints.constrain(Size(math.min(total, room), height));
    final rtl = _textDirection == TextDirection.rtl;
    // The cells run from the row's start; a ghost takes the place its old
    // form stood in the bar's frame, this row's own place taken off.
    final origin = rtl ? 0.0 : _contentWidth - size.width;
    final rowTop = (constraints.maxHeight - size.height) / 2;
    var x = 0.0;
    for (var j = 0; j < children.length; j++) {
      final child = children[j];
      final double left;
      final double top;
      if (_cells[j].live) {
        left = rtl ? size.width - x - child.size.width : x;
        x += child.size.width;
        top = (size.height - child.size.height) / 2;
      } else {
        left = _cells[j].left - _contentLeft - origin;
        top = _cells[j].centre - _contentTop - child.size.height / 2 - rowTop;
      }
      (child.parentData! as _EndCellParentData).offset = Offset(left, top);
    }
    _overflowing = total > size.width + precisionErrorTolerance;
  }

  /// The cells, nothing but the live ones, so a step's overflow clips them.
  void _paintLive(PaintingContext context, Offset offset) {
    var i = 0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      if (_cells[i++].live) {
        context.paintChild(
          child,
          (child.parentData! as _EndCellParentData).offset + offset,
        );
      }
    }
  }

  /// The ghosts fading over the cells, so a control on its way out is seen
  /// out. They paint at the rects they stood in, so no clip the rows keep for
  /// the live cells cuts them; the bar's own edge does.
  void _paintGhosts(PaintingContext context, Offset offset) {
    var i = 0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      if (!_cells[i++].live) {
        context.paintChild(
          child,
          (child.parentData! as _EndCellParentData).offset + offset,
        );
      }
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_overflowing) {
      _clip.layer = context.pushClipRect(
        needsCompositing,
        offset,
        Offset.zero & size,
        _paintLive,
        oldLayer: _clip.layer,
      );
    } else {
      _clip.layer = null;
      _paintLive(context, offset);
    }
    _paintGhosts(context, offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }
}

enum _Part { start, middle, end }

/// `NavigationToolbar`'s placement: the start at the leading edge, the end at
/// the trailing edge, the middle centred on the bar while it fits between
/// them, against the nearer end when it does not. Every frame is laid out
/// against the room the plan gives each part: the middle keeps the plan's
/// room, so a control the step takes off the bar never cuts the title, and
/// the end takes what the middle and the start leave.
class _BarLayout extends MultiChildLayoutDelegate {
  /// Constructs the layout.
  // ignore: unnecessary_type_name_in_constructor
  _BarLayout(this.textDirection, this.planStart, this.planEnd);

  final TextDirection textDirection;

  /// The start row's width in the settled fit.
  final double planStart;

  /// The end row's width in the settled fit.
  final double planEnd;

  @override
  void performLayout(Size size) {
    final rtl = textDirection == TextDirection.rtl;
    Size? middleBox;
    if (hasChild(_Part.middle)) {
      // The middle keeps the room the plan keeps for it, whatever ghosts the
      // two ends still hold, and takes the height its lines need: a line that
      // outgrows a box the bar's height has not reached yet is never
      // squeezed, and the bar's own edge cuts it until the box catches up.
      middleBox = layoutChild(
        _Part.middle,
        BoxConstraints(
          maxWidth: math.max(
            size.width - planStart - planEnd - _middleSpacing * 2,
            0,
          ),
        ),
      );
    }
    var startWidth = 0.0;
    if (hasChild(_Part.start)) {
      startWidth = layoutChild(
        _Part.start,
        BoxConstraints(
          maxWidth: size.width,
          minHeight: size.height,
          maxHeight: size.height,
        ),
      ).width;
      positionChild(_Part.start, Offset(rtl ? size.width - startWidth : 0, 0));
    }
    var endWidth = 0.0;
    if (hasChild(_Part.end)) {
      final middleWidth = middleBox?.width ?? 0;
      final spacing = middleBox != null
          ? _middleSpacing * 2
          : (startWidth > 0 ? _middleSpacing : 0);
      final box = layoutChild(
        _Part.end,
        BoxConstraints(
          maxWidth: math.max(
            size.width - startWidth - middleWidth - spacing,
            0,
          ),
          maxHeight: size.height,
        ),
      );
      endWidth = box.width;
      positionChild(
        _Part.end,
        Offset(rtl ? 0 : size.width - endWidth, (size.height - box.height) / 2),
      );
    }
    if (middleBox != null) {
      final margin = startWidth + _middleSpacing;
      var start = (size.width - middleBox.width) / 2;
      if (start + middleBox.width > size.width - endWidth) {
        start = size.width - endWidth - middleBox.width - _middleSpacing;
      } else if (start < margin) {
        start = margin;
      }
      // A middle taller than the box starts at the content's top, where
      // `_fit` records its lines: the two must agree or a line's ghost lands
      // off the rect it stood in.
      positionChild(
        _Part.middle,
        Offset(
          rtl ? size.width - middleBox.width - start : start,
          math.max(0, (size.height - middleBox.height) / 2),
        ),
      );
    }
  }

  @override
  bool shouldRelayout(_BarLayout oldDelegate) =>
      oldDelegate.textDirection != textDirection ||
      oldDelegate.planStart != planStart ||
      oldDelegate.planEnd != planEnd;
}
