// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The side menu: a panel that lies past the screen at its top, its bottom and
// its start, so the one edge a person sees is the one that moves. The edge
// bends round the finger that pulls it, straightens when the finger rests, and
// carries a line and a flat shadow that leave the screen with it.
//
// One clock runs every number of it (how far it is open, the bend, the height
// of the bend), and one render object draws from them: a move builds nothing
// and lays nothing out, and a page under it can be scrolled while it closes.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/bar_item.dart';
import 'package:cloudy_xui/src/edge_strip.dart';
import 'package:cloudy_xui/src/glide_sliver.dart' show CloudySwipeRegion;
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/press.dart' show cloudyKeyFiring;
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/sideways.dart';
import 'package:cloudy_xui/src/tap_keeper.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:cloudy_xui/src/top_bar.dart' show CloudyTopBarMenu;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Opens and closes a [CloudySideMenu] from the app's own code, and tells
/// whether it is open.
///
/// Whoever makes one disposes it.
class CloudySideMenuController extends ChangeNotifier {
  CloudySideMenuHostState? _host;
  bool _open = false;

  /// Whether the menu is open or on its way open. Listeners hear every change
  /// of it, whoever made it.
  bool get isOpen => _open;

  /// Opens the menu, from wherever it stands.
  void open() => _host?.go(open: true);

  /// Closes the menu, from wherever it stands.
  void close() => _host?.go(open: false);

  /// Opens a closed menu and closes an open one.
  void toggle() => _open ? close() : open();

  // Whether any of the menu is on the screen, and whether letting go now would
  // leave it open: what the edge strip of its page reads.
  final ValueNotifier<bool> _shown = ValueNotifier(false);
  final ValueNotifier<bool> _claims = ValueNotifier(false);

  /// Whether any of the menu is on the screen. Internal.
  @internal
  ValueListenable<bool> get shown => _shown;

  /// Whether the menu is open, or held where letting go opens it. Internal.
  @internal
  ValueListenable<bool> get claims => _claims;

  /// How far the page stands to the right of its place now. Internal.
  @internal
  double pageShift() => _host?._pageShift ?? 0;

  void _set({required bool open}) {
    if (_open == open) return;
    _open = open;
    notifyListeners();
  }

  @override
  void dispose() {
    _shown.dispose();
    _claims.dispose();
    super.dispose();
  }
}

/// A menu that comes in from the screen's start and lies over [child].
///
/// ```dart
/// CloudySideMenu(
///   menu: const FoldersMenu(),
///   child: CloudyScreen(
///     head: const CloudyTopBar(title: 'Sessions'), // draws the menu button
///     body: sessions,
///   ),
/// )
/// ```
///
/// Any `CloudyTopBar` in [child] shows a menu button, named [label]; a page
/// with a head of its own opens the menu through [controller]. `CloudyScaffold`
/// puts its drawer into one of these by itself.
///
/// A finger opens it from anywhere on a page with nothing to go back to. What
/// scrolls or swipes sideways under the finger keeps the finger, at its end
/// too, and there a 20px strip at the screen's edge opens the menu over
/// everything. Unless [fromAnywhere] says otherwise, only that strip opens it
/// on a page that goes back or while a keyboard is up. Past the first tab of
/// a swipeable `CloudyTabPages`, no drag opens it, even from the strip.
/// A drag to the start anywhere, a tap beside it, Escape and
/// Android's back close it. A mouse opens it by its button alone.
///
/// A sideways drag of the app's own under the finger wins when its recognizer
/// takes the phone's touch slop, as `GestureDetector` does; a
/// `RawGestureDetector` sets `gestureSettings` from
/// `MediaQuery.gestureSettingsOf`, or the menu takes every such drag.
///
/// [menu] is built when it is first needed and kept from then on, out of
/// sight and at rest while the menu is closed. It fills the panel, the status
/// bar and the gesture bar included, and pads itself from
/// `MediaQuery.paddingOf`. A `Navigator.pop` from inside it closes it.
class CloudySideMenu extends StatefulWidget {
  /// Lays [menu] beside [child].
  const CloudySideMenu({
    required this.menu,
    required this.child,
    super.key,
    this.controller,
    this.label = 'Menu',
    this.fromAnywhere,
  });

  /// What the menu holds.
  final Widget menu;

  /// The page.
  final Widget child;

  /// Whether a drag away from the edge can open the menu. By default only
  /// on a page with nothing to go back to and no keyboard in sight.
  final bool? fromAnywhere;

  /// The app's handle on it; it makes its own when null.
  final CloudySideMenuController? controller;

  /// What a screen reader calls the menu and the button that opens it.
  final String label;

  @override
  State<CloudySideMenu> createState() => _CloudySideMenuState();
}

class _CloudySideMenuState extends State<CloudySideMenu> {
  CloudySideMenuController? _own;

  CloudySideMenuController get _controller =>
      widget.controller ?? (_own ??= CloudySideMenuController());

  static final ValueNotifier<bool> _noOther = ValueNotifier(false);

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final safe = MediaQuery.paddingOf(context);
    return CloudySideMenuHost(
      menu: widget.menu,
      controller: _controller,
      fromAnywhere: widget.fromAnywhere,
      label: widget.label,
      button: true,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          widget.child,
          Positioned.fill(
            child: CloudyEdgeStrip(
              top: safe.top + CloudyControls.head,
              bottom: safe.bottom,
              width: cloudyEdgeStripWidth(rtl ? safe.right : safe.left),
              end: rtl,
              drawerShown: _controller.shown,
              endDrawerShown: _noOther,
              drawerOpen: _controller.claims,
              pageShift: _controller.pageShift,
            ),
          ),
        ],
      ),
    );
  }
}

/// The side menu's machine, for either side of the page: `CloudySideMenu` and
/// `CloudyScaffold` build on it. Internal.
class CloudySideMenuHost extends StatefulWidget {
  /// Lays [menu] beside [child].
  const CloudySideMenuHost({
    required this.menu,
    required this.controller,
    required this.label,
    required this.child,
    super.key,
    this.atEnd = false,
    this.fromAnywhere,
    this.button = false,
    this.buttonLabel,
    this.other,
  });

  /// What it holds; null is a page without one.
  final Widget? menu;

  /// Its handle.
  final CloudySideMenuController controller;

  /// What a screen reader calls it; null when [menu] names itself.
  final String? label;

  /// Overrides the route's rule for a drag away from the edge.
  final bool? fromAnywhere;

  /// Whether it comes in from the screen's end, and then from the edge alone.
  final bool atEnd;

  /// Whether a top bar under it draws the menu button.
  final bool button;

  /// What a screen reader calls that button; null is [label].
  final String? buttonLabel;

  /// The menu on the other side: while it is on the screen this one stays.
  final CloudySideMenuController? other;

  /// The page.
  final Widget child;

  @override
  State<CloudySideMenuHost> createState() => CloudySideMenuHostState();
}

/// Whether the page at [route] has nothing to go back to, in the navigators
/// round it too.
bool _nothingBack(ModalRoute<Object?>? route) {
  for (var at = route; at != null;) {
    if (!at.isFirst) return false;
    final navigator = at.navigator;
    if (navigator == null || !navigator.mounted) return true;
    at = ModalRoute.of(navigator.context);
  }
  return true;
}

/// The host's state: the finger, the back, the focus. Internal.
class CloudySideMenuHostState extends State<CloudySideMenuHost>
    with SingleTickerProviderStateMixin {
  late final _Edge _edge = _Edge(createTicker, _onEdge);
  final FocusNode _button = FocusNode(debugLabel: 'CloudySideMenu button');
  final FocusScopeNode _scope = FocusScopeNode(debugLabel: 'CloudySideMenu');

  // The menu is built once it is first needed. While none of it is on the
  // screen it keeps the widget it had, so a page that rebuilds costs it
  // nothing.
  Widget? _kept;
  bool _shown = false;
  bool _open = false;

  ModalRoute<Object?>? _route;
  LocalHistoryEntry? _entry;
  final _Poke _poke = _Poke();

  // For the length of a double tap after a tap opened or closed the menu, a
  // second one is no press of what has come under the finger.
  Timer? _echo;
  Offset? _echoAt;

  @override
  void initState() {
    super.initState();
    _join(widget.controller);
  }

  void _join(CloudySideMenuController controller) {
    controller._host = this;
  }

  @override
  void didUpdateWidget(CloudySideMenuHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      if (identical(oldWidget.controller._host, this)) {
        oldWidget.controller._host = null;
      }
      _join(widget.controller);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _tell();
      });
    }
    if (oldWidget.menu != null && widget.menu == null) {
      _leaveHistory();
      _open = _shown = false;
      _hearKeys(on: true);
      _kept = null;
      _edge.reset();
      _recording = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _tell();
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
    // A page that covers this one stands its clock: a menu on its way does not
    // wait for it, or it would go on in sight once the page is back.
    if (_shown && !TickerMode.valuesOf(context).enabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _edge.land();
      });
    }
    if (_returns && (_route?.isCurrent ?? true)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _giveFocusBack());
    }
  }

  @override
  void dispose() {
    if (identical(widget.controller._host, this)) {
      widget.controller._host = null;
    }
    _echo?.cancel();
    _hearKeys(on: true);
    if (_recording) FocusManager.instance.removeListener(_record);
    final entry = _entry;
    _entry = null;
    entry?.remove();
    _tabs.dispose();
    _edge.dispose();
    _button.dispose();
    _scope.dispose();
    super.dispose();
  }

  // MARK: open and shut

  /// Sends the menu [open] or shut: by the hand's [speed] in px a second when
  /// a finger lets go, else at the height [y] of what was pressed. [byKey]
  /// moves the focus to the menu's first control.
  void go({required bool open, double? speed, double? y, bool byKey = false}) {
    if (widget.menu == null || !mounted) return;
    if (open) {
      widget.other?.close();
      _show();
      _askForBack();
    }
    _edge.go(
      open: open,
      speed: speed,
      y: y,
      reduce: cloudyReduceMotion(context),
    );
    if (open != _open) {
      if (open) {
        _takeFocus(intoFirst: byKey);
      }
      setState(() => _open = open);
      _hearKeys(on: open && !_asks);
      if (!open) _leaveHistory();
    }
    _tell();
  }

  /// Puts the menu on the screen, wherever it stands.
  void _show() {
    if (_shown) return;
    setState(() => _shown = true);
  }

  // On its way out the menu keeps the focus until it has left, and nothing in
  // it is pressed any more: an entry that closes it by a pop would pop the page
  // the second time.
  bool _deaf = false;

  void _hearKeys({required bool on}) {
    if (_deaf == !on) return;
    _deaf = !on;
    on
        ? FocusManager.instance.removeEarlyKeyEventHandler(_onKey)
        : FocusManager.instance.addEarlyKeyEventHandler(_onKey);
  }

  KeyEventResult _onKey(KeyEvent event) =>
      !_scope.hasFocus || !_presses.contains(event.logicalKey)
      ? KeyEventResult.ignored
      : KeyEventResult.handled;

  static final Set<LogicalKeyboardKey> _presses = {
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.numpadEnter,
    LogicalKeyboardKey.space,
    LogicalKeyboardKey.gameButtonA,
    LogicalKeyboardKey.select,
  };

  void _onEdge() {
    if (_edge.gone && _shown) {
      _hearKeys(on: true);
      setState(() => _shown = false);
      _lostFocus();
    }
    _tell();
  }

  void _tell() {
    widget.controller
      .._shown.value = _shown
      .._claims.value = _edge.held ? _edge.pastHalf : _open
      .._set(open: _open);
  }

  void _pressed() {
    final byKey = cloudyKeyFiring;
    if (!byKey) _listen(null);
    go(open: true, y: _heightOf(_button), byKey: byKey);
  }

  double? _heightOf(FocusNode node) {
    final at = node.context;
    if (at == null || !at.mounted) return null;
    final box = at.findRenderObject();
    final own = context.findRenderObject();
    if (box is! RenderBox || own is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(box.size.center(Offset.zero), ancestor: own).dy;
  }

  void _listen(Offset? at) {
    _echoAt = at;
    _echo?.cancel();
    _echo = Timer(kDoubleTapTimeout, () => _echo = null);
  }

  // Kept back: that second tap, and one that began on the open menu and ends
  // once something else has closed it.
  bool Function()? _watch(PointerDownEvent event) {
    if (_isEcho(event) || _asks) return () => true;
    return _open ? () => !_open : null;
  }

  bool _isEcho(PointerDownEvent event) {
    if (_echo == null) return false;
    final at = _echoAt;
    if (at == null) return true;
    return (event.position - at).distance <= CloudyControls.hit;
  }

  // MARK: the back

  bool _asks = false;

  // An entry rebuilds the page's route: the menu takes it once its own first
  // frame is out. Until then a pop from inside it would pop the page: nothing
  // in it is pressed.
  void _askForBack() {
    if (_entry != null || _asks) return;
    _asks = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _asks = false;
      if (!mounted || !_open) return;
      _enterHistory();
      _hearKeys(on: true);
    });
  }

  void _enterHistory() {
    final route = _route;
    if (_entry != null || route == null) return;
    final entry = _entry = LocalHistoryEntry(
      onRemove: () {
        if (_entry == null) return;
        _entry = null;
        _hearKeys(on: false);
        // The navigator is popping now; the menu goes once it is done.
        scheduleMicrotask(() {
          if (mounted) go(open: false);
        });
      },
      impliesAppBarDismissal: false,
    );
    route.addLocalHistoryEntry(entry);
    _handOff(route);
  }

  void _leaveHistory() {
    final entry = _entry;
    _entry = null;
    entry?.remove();
    if (_route case final route?) _handOff(route);
  }

  // On a first route the engine takes Android's back for itself until it is
  // told otherwise, and an entry alone tells it nothing: a pop entry that
  // comes and goes has the route send its state again.
  void _handOff(ModalRoute<Object?> route) {
    if (!route.isFirst || !route.isActive) return;
    route
      ..registerPopEntry(_poke)
      ..unregisterPopEntry(_poke);
  }

  // MARK: the focus

  // Opened, the menu takes the focus; once none of it is on the screen the
  // focus goes back to its button, unless the app or the person has put it on
  // another control since.
  FocusNode? _before;
  bool _inside = false;
  bool _returns = false;
  bool _recording = false;

  void _takeFocus({required bool intoFirst}) {
    if (!_recording) {
      _before = FocusManager.instance.primaryFocus;
      _recording = true;
      FocusManager.instance.addListener(_record);
    }
    _returns = false;
    _inside = true;
    FocusScope.of(context).setFirstFocus(_scope);
    if (!intoFirst) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final inMenu = _scope.context;
      if (!mounted || !_open || inMenu == null) return;
      FocusTraversalGroup.maybeOf(inMenu)
          ?.findFirstFocus(_scope, ignoreCurrentFocus: true)
          ?.requestFocus();
    });
  }

  // Whether the focus is the menu's to hand back: inside it, or on no control.
  // A route on its way over the page takes the focus with it, which says
  // nothing about where it was.
  void _record() {
    if (!(_route?.isCurrent ?? true)) return;
    final now = FocusManager.instance.primaryFocus;
    _inside =
        now == null ||
        now == _scope ||
        now.ancestors.contains(_scope) ||
        _button.ancestors.contains(now);
  }

  void _lostFocus() {
    if (!_recording) return;
    _record();
    _recording = false;
    FocusManager.instance.removeListener(_record);
    if (!_inside) {
      _before = null;
      return;
    }
    _returns = true;
    _giveFocusBack();
  }

  void _giveFocusBack() {
    if (!mounted || !_returns || !(_route?.isCurrent ?? true)) return;
    _returns = false;
    final now = FocusManager.instance.primaryFocus;
    final before = _before;
    _before = null;
    final elsewhere =
        now != null &&
        now != before &&
        now is! FocusScopeNode &&
        !now.ancestors.contains(_scope);
    if (elsewhere) return;
    if (_button.context?.mounted ?? false) _button.requestFocus();
  }

  // MARK: the finger

  bool get _mirrored =>
      widget.atEnd != (Directionality.of(context) == TextDirection.rtl);

  double get _pageShift {
    final shift = _shown ? _edge.pageShift : 0.0;
    return _mirrored ? -shift : shift;
  }

  double _logical(Offset at) => _mirrored ? context.size!.width - at.dx : at.dx;

  // Set as the finger lands.
  bool _opensOnly = false;

  Offset _local(Offset global) =>
      (context.findRenderObject()! as RenderBox).globalToLocal(global);

  bool _atEdge(PointerDownEvent event) {
    final media = context.getInheritedWidgetOfExactType<MediaQuery>()!.data;
    final safe = _mirrored ? media.padding.right : media.padding.left;
    return _logical(_local(event.position)) <= cloudyEdgeStripWidth(safe);
  }

  final ValueNotifier<bool> _tabs = ValueNotifier(false);

  bool get _mayOpen =>
      widget.menu != null &&
      !_tabs.value &&
      !(widget.other?._shown.value ?? false);

  // An iPhone's own back swipe has the edge of a page that goes back.
  bool _edgeTakes(PointerDownEvent event) =>
      !_shown &&
      _mayOpen &&
      _atEdge(event) &&
      (Theme.of(context).platform != TargetPlatform.iOS ||
          _nothingBack(_route));

  bool _takes(PointerDownEvent event) {
    _opensOnly = !_shown;
    if (_shown) return true;
    if (!_mayOpen || widget.atEnd || _atEdge(event)) return false;
    final media = context.getInheritedWidgetOfExactType<MediaQuery>()!.data;
    return !cloudyBackEdge(context, event) &&
        (widget.fromAnywhere ??
            (media.viewInsets.bottom == 0 && _nothingBack(_route)));
  }

  double _along(double moved) => _mirrored ? -moved : moved;

  // At the edge the menu is what the finger is for: it asks half the way
  // everything else asks.
  bool _edgeEnough(double moved, double slop) => _along(moved) > slop / 2;

  bool _enough(double moved, double slop) =>
      _opensOnly ? _along(moved) > slop : moved.abs() > slop;

  GestureRecognizerFactory _dragging(
    DeviceGestureSettings? settings, {
    required bool Function(PointerDownEvent event) takes,
    required bool Function(double moved, double slop) enough,
  }) => GestureRecognizerFactoryWithHandlers<_MenuDrag>(
    () => _MenuDrag(host: this, supportedDevices: _hands),
    (drag) => drag
      ..gestureSettings = settings
      ..onlyAcceptDragOnThreshold = true
      ..takes = takes
      ..enough = enough
      ..onStart = _grab
      ..onUpdate = _drag
      ..onEnd = ((details) => _letGo(
        // The system took the finger: it threw nothing.
        drag.cancelled ? 0 : details.primaryVelocity ?? 0,
      ))
      ..onCancel = () => _letGo(0),
  );

  void _grab(DragStartDetails details) {
    _show();
    _edge.grab(details.localPosition.dy, reduce: cloudyReduceMotion(context));
    _tell();
  }

  void _drag(DragUpdateDetails details) {
    final before = _edge.pastHalf;
    final dx = details.primaryDelta!;
    _edge.drag(_mirrored ? -dx : dx, details.localPosition.dy);
    if (_edge.pastHalf != before) cloudySelectionTick(context);
    _tell();
  }

  void _letGo(double speed) {
    if (!_edge.held) return;
    final way = _mirrored ? -speed : speed;
    final open = way.abs() >= _flick ? way > 0 : _edge.pastHalf;
    go(open: open, speed: way);
  }

  /// A finger this fast, in px a second, says itself where the menu goes.
  static const double _flick = 365;

  static const Set<PointerDeviceKind> _hands = {
    PointerDeviceKind.touch,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
    PointerDeviceKind.unknown,
  };

  // The parts an opening changes nothing about are handed back as they were,
  // so it builds none of them.
  (DeviceGestureSettings?, Widget)? _rim;

  Widget _rimFor(DeviceGestureSettings? settings) {
    final rim = _rim;
    if (rim != null && rim.$1 == settings) return rim.$2;
    final built = RawGestureDetector(
      behavior: HitTestBehavior.translucent,
      excludeFromSemantics: true,
      gestures: {
        _MenuDrag: _dragging(settings, takes: _edgeTakes, enough: _edgeEnough),
      },
    );
    _rim = (settings, built);
    return built;
  }

  (Widget, String?, bool, Widget)? _content;

  Widget _contentFor(Widget menu) {
    final label = widget.label;
    final had = _content;
    if (had != null &&
        identical(had.$1, menu) &&
        had.$2 == label &&
        had.$3 == _mirrored) {
      return had.$4;
    }
    final built = FocusScope(
      node: _scope,
      child: Semantics(
        scopesRoute: label != null,
        namesRoute: label != null,
        explicitChildNodes: true,
        label: label,
        child: RepaintBoundary(
          child: _ScreenSide(
            mirrored: _mirrored,
            child: _MenuGround(child: menu),
          ),
        ),
      ),
    );
    _content = (menu, label, _mirrored, built);
    return built;
  }

  @override
  Widget build(BuildContext context) {
    final page = widget.button
        ? CloudyTopBarMenu(
            item: widget.menu == null
                ? null
                : CloudyBarItem(
                    icon: CloudyIcons.menu,
                    label: widget.buttonLabel ?? widget.label!,
                    onPressed: _pressed,
                    focusNode: _button,
                  ),
            child: widget.child,
          )
        : widget.child;
    if (_shown) _kept = widget.menu;
    final kept = _kept;
    final p = CloudyTokens.of(context).palette;
    final gestures = MediaQuery.maybeGestureSettingsOf(context);
    return RawGestureDetector(
      behavior: HitTestBehavior.translucent,
      excludeFromSemantics: true,
      gestures: {
        _MenuDrag: _dragging(gestures, takes: _takes, enough: _enough),
        CloudyTapKeeper: GestureRecognizerFactoryWithHandlers<CloudyTapKeeper>(
          () => CloudyTapKeeper(watch: _watch, debugOwner: this),
          (keeper) => keeper.watch = _watch,
        ),
      },
      child: Actions(
        actions: {DismissIntent: _Dismiss(this)},
        child: _SideMenuBox(
          motion: _edge,
          mirrored: _mirrored,
          shown: _shown,
          open: _open,
          panel: p.surface1,
          line: p.ink,
          cel: p.cel,
          dim: p.backdrop,
          page: RepaintBoundary(
            child: CloudyMenuEdge(
              claim: widget.atEnd ? CloudyMenuEdge.of(context) : _tabs,
              menus: [
                ...CloudyMenuEdge.menusOver(context),
                widget.controller.shown,
              ],
              child: widget.atEnd ? page : CloudySwipeRegion(child: page),
            ),
          ),
          // Over the page, so it hears a finger at the edge before whatever
          // lies there does.
          edge: _rimFor(gestures),
          beside: _open
              ? Semantics(
                  label: MaterialLocalizations.of(context)
                      .modalBarrierDismissLabel,
                  onTap: () => go(open: false),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    excludeFromSemantics: true,
                    onTapUp: (details) {
                      _listen(details.globalPosition);
                      go(open: false, y: details.localPosition.dy);
                    },
                  ),
                )
              : null,
          menu: kept == null
              ? null
              : TickerMode(
                  enabled: _shown,
                  child: ExcludeFocus(
                    excluding: !_shown,
                    child: _contentFor(kept),
                  ),
                ),
        ),
      ),
    );
  }
}

/// What the menu's content stands on: the panel's tone, and no ground of its
/// own for a Material `Drawer` in it.
class _MenuGround extends StatelessWidget {
  const _MenuGround({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    const clear = Color(0x00000000);
    return Material(
      type: MaterialType.transparency,
      textStyle: CloudyType.reading.copyWith(color: p.text),
      child: DrawerTheme(
        data: const DrawerThemeData(
          backgroundColor: clear,
          surfaceTintColor: clear,
          shadowColor: clear,
          elevation: 0,
          width: double.infinity,
          shape: RoundedRectangleBorder(),
          endShape: RoundedRectangleBorder(),
        ),
        child: CloudyGround(tone: CloudyTone.plain, child: child),
      ),
    );
  }
}

/// The screen's safe area for what lies in the panel: all of it but the side
/// that faces the page. A keyboard on its way builds this alone.
class _ScreenSide extends StatelessWidget {
  const _ScreenSide({required this.mirrored, required this.child});

  final bool mirrored;
  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery.removePadding(
    context: context,
    removeLeft: mirrored,
    removeRight: !mirrored,
    child: child,
  );
}

/// Escape on an open menu.
class _Dismiss extends DismissAction {
  _Dismiss(this.host);

  final CloudySideMenuHostState host;

  @override
  bool isEnabled(DismissIntent intent) => host._open;

  @override
  void invoke(DismissIntent intent) => host.go(open: false);
}

/// Vetoes nothing; see `_handOff`.
final class _Poke extends PopEntry<Object?> {
  @override
  ValueListenable<bool> get canPopNotifier =>
      const AlwaysStoppedAnimation<bool>(true);
}

/// The menu's drag: it asks the host whether it takes a finger, and how far
/// that finger has to go.
class _MenuDrag extends HorizontalDragGestureRecognizer with CloudySideways {
  _MenuDrag({required this.host, super.supportedDevices})
    : super(debugOwner: host);

  final CloudySideMenuHostState host;

  late bool Function(PointerDownEvent event) takes;
  late bool Function(double moved, double slop) enough;

  @override
  bool isPointerAllowed(PointerEvent event) =>
      super.isPointerAllowed(event) &&
      event is PointerDownEvent &&
      takes(event);

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) => begins(
    pointerDeviceKind,
    takes:
        sideways &&
        enough(
          globalDistanceMoved,
          computeHitSlop(pointerDeviceKind, gestureSettings),
        ),
  );

  @override
  ScrollPosition? listAt(Offset place) => cloudyListAt(host.context, place);
}

// MARK: the edge

/// One number on a spring whose goal may move: stepped by the closed form, so
/// a late frame lands where an early one would have.
final class _Run {
  double value = 0;
  double speed = 0;

  void stand(double at) {
    value = at;
    speed = 0;
  }

  void step(SpringDescription spring, double to, double dt) {
    if (dt == 0) return;
    final run = SpringSimulation(spring, value, to, speed);
    value = run.x(dt);
    speed = run.dx(dt);
  }

  bool near(double to, double within, double slower) =>
      (value - to).abs() < within && speed.abs() < slower;
}

/// Where the bend comes from now.
enum _Bend {
  /// The drag's own value.
  follows,

  /// A spring to the drag's own value, after it changed sides.
  turns,

  /// On its way straight, or straight, because the finger rests.
  rests,

  /// Back to the drag's own value after a rest.
  returns,

  /// On its way straight after the finger let go.
  settles,

  /// With a menu no finger moves: its button, a tap beside it, a back.
  rides,
}

/// Every number of the menu's edge, on one clock. Lengths in px from the
/// menu's own side of the screen.
final class _Edge extends ChangeNotifier {
  _Edge(Ticker Function(TickerCallback onTick) ticker, this._onChange) {
    _ticker = ticker(_tick);
  }

  late final Ticker _ticker;
  final VoidCallback _onChange;
  Duration _last = Duration.zero;

  /// The menu's width, as laid out.
  double width = CloudyLayout.menu;

  /// The height of the screen, as laid out.
  double height = 0;

  final _Run _way = _Run();
  final _Run _bend = _Run();
  final _Run _at = _Run();
  _Bend _mode = _Bend.settles;

  /// How far the menu is open: 0 to [width], a little over under a finger.
  double get way => _way.value;

  /// How far the page goes with it: a quarter of the way, and nowhere under
  /// reduced motion.
  double get pageShift => _reduce ? 0 : way / 4;

  /// How far the edge hangs back from the finger's height: behind to the start
  /// when over 0, to the end when under.
  double get bend => _bend.value;

  /// The height the bend is round.
  double get at => _at.value;

  /// Whether a finger holds it.
  bool get held => _held;
  bool _held = false;

  bool _open = false;

  /// Whether letting go now, at no speed, would leave it open.
  bool get pastHalf => _way.value > width / 2;

  /// Whether nothing of it is on the screen.
  bool get gone => !_held && !_open && _away;

  bool get _away => _way.value <= 0 && _bend.value == 0 && _fade == null;

  // Under reduced motion nothing travels: the edge stands straight at the
  // finger, and where it stands otherwise it fades. `_fade` runs 0 to 1, over
  // the pose the menu had.
  bool _reduce = false;
  double? _fade;
  double _strength = 1;
  double _left = 0;

  /// How strongly the menu shows: 1 but under reduced motion.
  double get strength => _strength;

  /// Under reduced motion, the pose a finger left it in, which stays in sight
  /// until the menu has faded in over it.
  double get left => _left;

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void reset() {
    _ticker.stop();
    _way.stand(0);
    _bend.stand(0);
    _fade = null;
    _strength = 1;
    _left = 0;
    _held = _open = false;
  }

  /// A screen that turned while the menu stood open: it still stands open.
  void resized() {
    if (_open && !_held && !_ticker.isActive) _way.stand(width);
  }

  /// Stands where it was heading.
  void land() {
    if (_held) return;
    _ticker.stop();
    _way.stand(_open ? width : 0);
    _bend.stand(0);
    _fade = null;
    _strength = 1;
    _left = 0;
    notifyListeners();
    _onChange();
  }

  void _start() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  // MARK: the bend

  /// The bend at its strongest.
  static const double _most = 48;

  /// The bend's share grows until the menu is this far open, then falls.
  static const double _peak = 0.35;

  /// How far a finger comes back before the bend changes sides.
  static const double _back = 16;

  static const SpringDescription _turning = SpringDescription(
    mass: 1,
    stiffness: 300,
    damping: 34.64,
  );
  static const SpringDescription _settling = SpringDescription(
    mass: 1,
    stiffness: 300,
    damping: 31.18,
  );
  static const SpringDescription _riding = SpringDescription(
    mass: 1,
    stiffness: 800,
    damping: 56.57,
  );
  static const SpringDescription _following = SpringDescription(
    mass: 1,
    stiffness: 500,
    damping: 44.72,
  );

  // 1 on the way open, -1 on the way shut.
  int _side = 1;

  /// The bend that belongs to a drag to this side at this place.
  double get _own {
    if (_reduce || width == 0) return 0;
    final from = (_side > 0 ? _way.value : width - _way.value).clamp(
      0.0,
      width,
    );
    final share = from / width;
    final rise = share < _peak ? share / _peak : (1 - share) / (1 - _peak);
    return _side * math.min(_most, 0.9 * from) * rise;
  }

  // MARK: a finger

  /// A finger rests while it stays this near one spot,
  static const double _spotSize = 3;

  /// this long, in seconds.
  static const double _wait = 0.16;
  static const double _resting = 0.5;
  static const double _returning = 0.25;

  // What a finger pulls past full open: 100px of it give 12, and never 20.
  static const double _give = 20;
  static const double _giveAt = 200 / 3;

  double _finger = 0;
  double _turnedAt = 0;
  double _fingerY = 0;
  Offset _spot = Offset.zero;
  double _still = 0;
  double _from = 0;
  double _fromSpeed = 0;
  double _clock = 0;
  bool _fresh = false;
  bool _fromShut = false;

  void grab(double y, {required bool reduce}) {
    _reduce = reduce;
    final over = _way.value - width;
    _finger = over <= 0
        ? math.max(0, _way.value)
        : width + _giveAt * over / math.max(0.01, _give - over);
    _way.speed = 0;
    _turnedAt = _finger;
    _fingerY = y;
    _fromShut = _away;
    if (_fromShut) _at.stand(y);
    _spot = Offset(_finger, y);
    _still = 0;
    _held = true;
    _fresh = true;
    _fade = null;
    _strength = 1;
    _left = 0;
    // The finger's first move says which side the bend is on.
    if (_reduce) _bend.stand(0);
    _start();
  }

  void drag(double dx, double y) {
    if (!_held) return;
    _fingerY = y;
    _finger = math.max(0, _finger + dx);
    final over = _finger - width;
    _way.value = over <= 0 ? _finger : width + _give * over / (over + _giveAt);
    if (_fresh && dx != 0) {
      _fresh = false;
      _side = dx > 0 ? 1 : -1;
      _mode = _fromShut ? _Bend.follows : _Bend.turns;
      _bend.speed = 0;
    }
    _side > 0
        ? _turnedAt = math.max(_turnedAt, _finger)
        : _turnedAt = math.min(_turnedAt, _finger);
    final spot = Offset(_finger, y);
    if ((spot - _spot).distance > _spotSize) {
      final gone = _finger - _spot.dx;
      _spot = spot;
      _still = 0;
      if (_mode == _Bend.rests) {
        if (gone != 0 && gone.sign != _side) {
          _side = -_side;
          _turnedAt = _finger;
        }
        _mode = _Bend.returns;
        _from = _bend.value;
        _clock = 0;
      }
    }
    if ((_turnedAt - _finger) * _side > _back) {
      _side = -_side;
      _turnedAt = _finger;
      _mode = _Bend.turns;
      _bend.speed = 0;
    }
    if (_mode == _Bend.follows) _bend.value = _own;
    _start();
    notifyListeners();
  }

  // Even at both ends, half way at half time.
  static double _smooth(double t) {
    final u = t.clamp(0.0, 1.0);
    return u * u * u * (u * (6 * u - 15) + 10);
  }

  // A bend that is still moving when the finger comes to rest goes on a little
  // before it turns back: this long, in seconds.
  static const double _carry = 0.08;

  void _rest() {
    _mode = _Bend.rests;
    _clock = 0;
    _from = _bend.value;
    final most = _from.abs() * math.e / _carry;
    _fromSpeed = _bend.speed.clamp(-most, most);
    _bend.speed = 0;
  }

  double get _relaxed {
    final carried = _fromSpeed * _clock * math.exp(-_clock / _carry);
    return (1 - _smooth(_clock / _resting)) * (_from + carried);
  }

  // MARK: letting go

  void go({
    required bool open,
    required bool reduce,
    double? speed,
    double? y,
  }) {
    final wasHeld = _held;
    final wasOpen = _open;
    _held = false;
    _open = open;
    _reduce = reduce;
    if (reduce) {
      _bend.stand(0);
      if (open) {
        if (_way.value < width) {
          if (_way.value > 0 && _strength == 1) _left = _way.value;
          _strength = 0;
        }
        _way.stand(width);
      }
      _way.speed = 0;
      _fade = _strength;
    } else {
      _fade = null;
      _strength = 1;
      _left = 0;
      if (speed != null) _way.speed = speed;
      if (wasHeld) {
        _mode = _Bend.settles;
        // Speed that points past straight is dropped: it comes to rest there.
        if (_bend.value * _bend.speed < 0) _bend.speed = 0;
      } else if (open != wasOpen || _away) {
        _side = open ? 1 : -1;
        _mode = _Bend.rides;
        if (_away) _at.stand(y ?? height / 2);
        _fingerY = y ?? _at.value;
      }
    }
    _start();
    notifyListeners();
  }

  void _tick(Duration elapsed) {
    final dt =
        (elapsed - _last).inMicroseconds / Duration.microsecondsPerSecond;
    _last = elapsed;
    if (_fade != null) {
      _runFade(dt);
    } else {
      _at.step(_following, _fingerY, dt);
      _held ? _runHeld(dt) : _runFree(dt);
    }
    notifyListeners();
    _onChange();
  }

  void _runFade(double dt) {
    final step =
        dt * Duration.microsecondsPerSecond / CloudyMotion.still.inMicroseconds;
    _strength = (_strength + (_open ? step : -step)).clamp(0.0, 1.0);
    _fade = _strength;
    if (_strength != (_open ? 1 : 0)) return;
    _fade = null;
    _strength = 1;
    _left = 0;
    if (!_open) _way.stand(0);
    _ticker.stop();
  }

  void _runHeld(double dt) {
    if (_reduce) {
      _ticker.stop();
      return;
    }
    switch (_mode) {
      case _Bend.follows:
        _bend.value = _own;
      case _Bend.turns:
        _bend.step(_turning, _own, dt);
        if (_bend.near(_own, 0.2, 8)) _mode = _Bend.follows;
      case _Bend.returns:
        _clock += dt;
        final share = _smooth(_clock / _returning);
        _bend.value = _from + (_own - _from) * share;
        if (_clock >= _returning) _mode = _Bend.follows;
      case _Bend.rests:
        _clock += dt;
        _bend.value = _relaxed;
        if (_clock >= _resting) {
          _bend.stand(0);
          if (_at.near(_fingerY, 0.2, 8)) _ticker.stop();
        }
        return;
      case _Bend.settles || _Bend.rides:
        _bend.step(_settling, 0, dt);
    }
    _still += dt;
    if (_still >= _wait && !_fresh) _rest();
    if (_still >= _wait && _fresh) _bendAway(dt);
  }

  // Caught and held still from the first: the bend it had goes straight.
  void _bendAway(double dt) {
    if (_bend.near(0, 0.2, 8)) {
      _bend.stand(0);
      _ticker.stop();
    }
  }

  void _runFree(double dt) {
    final goal = _open ? width : 0.0;
    _way.step(
      _open ? CloudyMotion.menuOpens : CloudyMotion.menuCloses,
      goal,
      dt,
    );
    if (_way.value < 0) _way.stand(0);
    final before = _bend.value;
    if (_mode == _Bend.rides) {
      _bend.step(_riding, _own, dt);
    } else {
      _bend.step(_settling, 0, dt);
      // Straight is where it ends: it never bends the other way.
      if (before * _bend.value < 0) _bend.stand(0);
    }
    // On its way out it is done once its shadow has left the screen: nobody
    // sees the rest of the way, and a tap would wait for it.
    final there = _open ? _way.near(goal, 0.1, 8) : _way.value < 0.5;
    if (there) _way.stand(goal);
    if (_bend.near(0, 0.2, 8) && (there || _mode != _Bend.rides)) {
      _bend.stand(0);
    }
    if (there && _bend.value == 0) _ticker.stop();
  }
}

// MARK: the drawing

enum _Place { page, edge, beside, menu }

/// Where the menu under the page [box] draws stands now, and where its edge is
/// at the height [y], from the menu's own side. Internal.
@visibleForTesting
({double way, double edge}) debugCloudyMenuEdge(RenderObject box, double y) {
  final menu = box as _RenderSideMenu;
  return (way: menu._edge.way, edge: menu._edgeX(menu._edge.way, y));
}

/// Finds what [debugCloudyMenuEdge] reads. Internal.
@visibleForTesting
bool debugCloudyIsMenuBox(Widget widget) => widget is _SideMenuBox;

class _SideMenuBox
    extends SlottedMultiChildRenderObjectWidget<_Place, RenderBox> {
  const _SideMenuBox({
    required this.motion,
    required this.mirrored,
    required this.shown,
    required this.open,
    required this.panel,
    required this.line,
    required this.cel,
    required this.dim,
    required this.page,
    required this.edge,
    required this.beside,
    required this.menu,
  });

  final _Edge motion;
  final bool mirrored;
  final bool shown;
  final bool open;
  final Color panel;
  final Color line;
  final Color cel;
  final Color dim;
  final Widget page;
  final Widget edge;
  final Widget? beside;
  final Widget? menu;

  @override
  Iterable<_Place> get slots => _Place.values;

  @override
  Widget? childForSlot(_Place slot) => switch (slot) {
    _Place.page => page,
    _Place.edge => edge,
    _Place.beside => beside,
    _Place.menu => menu,
  };

  @override
  SlottedRenderObjectElement<_Place, RenderBox> createElement() =>
      _SideMenuElement(this);

  @override
  _RenderSideMenu createRenderObject(BuildContext context) =>
      _RenderSideMenu(motion)..take(this);

  @override
  void updateRenderObject(BuildContext context, _RenderSideMenu renderObject) =>
      renderObject.take(this);
}

/// A closed menu is off the stage, as a widget in an `Offstage` is.
class _SideMenuElement extends SlottedRenderObjectElement<_Place, RenderBox> {
  _SideMenuElement(_SideMenuBox super.widget);

  @override
  void debugVisitOnstageChildren(ElementVisitor visitor) {
    final box = widget as _SideMenuBox;
    visitChildren((child) {
      if (child.slot == _Place.menu && !box.shown) return;
      visitor(child);
    });
  }
}

class _RenderSideMenu extends RenderBox
    with SlottedContainerRenderObjectMixin<_Place, RenderBox> {
  _RenderSideMenu(this._edge);

  final _Edge _edge;
  bool _mirrored = false;
  bool _shown = false;
  bool _open = false;
  Color _panel = const Color(0x00000000);
  Color _line = const Color(0x00000000);
  Color _cel = const Color(0x00000000);
  Color _dim = const Color(0x00000000);

  void take(_SideMenuBox box) {
    if (_shown != box.shown || _mirrored != box.mirrored) markNeedsLayout();
    if (_open != box.open) markNeedsSemanticsUpdate();
    _mirrored = box.mirrored;
    _shown = box.shown;
    _open = box.open;
    _panel = box.panel;
    _line = box.line;
    _cel = box.cel;
    _dim = box.dim;
    markNeedsPaint();
  }

  RenderBox get _page => childForSlot(_Place.page)!;
  RenderBox get _rim => childForSlot(_Place.edge)!;
  RenderBox? get _beside => childForSlot(_Place.beside);
  RenderBox? get _menu => _shown ? childForSlot(_Place.menu) : null;

  @override
  Iterable<RenderBox> get children => [
    for (final place in _Place.values) ?childForSlot(place),
  ];

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _edge.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _edge.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    size = constraints.biggest;
    _edge
      ..width = math.min(
        CloudyLayout.menu,
        math.max(0, size.width - CloudyLayout.besideMenu),
      )
      ..height = size.height
      ..resized();
    _page.layout(BoxConstraints.tight(size));
    _rim.layout(BoxConstraints.tight(size));
    _beside?.layout(BoxConstraints.tight(size));
    // A closed menu is not laid out: a page that turns or resizes costs it
    // nothing.
    _menu?.layout(BoxConstraints.tight(Size(_edge.width, size.height)));
  }

  double get _pageShift => _mirrored ? -_edge.pageShift : _edge.pageShift;

  Offset get _menuAt => Offset(_mirrored ? size.width - _edge.width : 0, 0);

  /// How far past the edge its line and its shadow reach, and a hair more.
  static const double _reach = 8;

  /// Over this much of the way in, the edge catches up with the finger: at the
  /// start it lies off the screen with all it carries.
  static const double _catchUp = 32;

  // The bell round the finger's height: half as deep 170px above and below it.
  static const double _wide = 144.39;

  double _edgeX(double way, double y) {
    final short = 1 - (way / _catchUp).clamp(0.0, 1.0);
    final straight = way - _reach * short * short;
    final bend = _edge.bend;
    if (bend == 0) return straight;
    final off = (y - _edge.at) / _wide;
    return straight - bend * (1 - math.exp(-0.5 * off * off));
  }

  /// The edge at [way], top to bottom and past both ends.
  Path _edgeLine(double way, {double dx = 0, double dy = 0}) {
    double x(double y) {
      final at = _edgeX(way, y - dy) + dx;
      return _mirrored ? size.width - at : at;
    }

    const past = 16.0;
    final path = Path()..moveTo(x(-past), -past);
    if (_edge.bend != 0) {
      for (var y = -past + _step; y < size.height + past; y += _step) {
        path.lineTo(x(y), y);
      }
    }
    return path..lineTo(x(size.height + past), size.height + past);
  }

  static const double _step = 8;

  Path _within(Path edge) {
    const past = 16.0;
    final far = _mirrored ? size.width + 64 : -64.0;
    return Path.from(edge)
      ..lineTo(far, size.height + past)
      ..lineTo(far, -past)
      ..close();
  }

  static const double _shadow = 6;
  static const double _lineWidth = 2;

  // The scrim at its strongest: under half of a dialog's, since the page
  // stays part of what a person looks at.
  static const double _dimmest = 0.45;

  void _paintPanel(Canvas canvas, Offset offset, double way) {
    canvas
      ..save()
      ..translate(offset.dx, offset.dy)
      ..drawPath(
        _within(_edgeLine(way, dx: _shadow, dy: _shadow)),
        Paint()..color = _cel,
      )
      ..drawPath(_within(_edgeLine(way)), Paint()..color = _panel)
      ..restore();
  }

  void _paintLine(Canvas canvas, Offset offset, double way) {
    canvas
      ..save()
      ..translate(offset.dx, offset.dy)
      ..drawPath(
        _edgeLine(way),
        Paint()
          ..color = _line
          ..style = PaintingStyle.stroke
          ..strokeWidth = _lineWidth
          ..strokeJoin = StrokeJoin.round,
      )
      ..restore();
  }

  final LayerHandle<ClipPathLayer> _clip = LayerHandle<ClipPathLayer>();
  final LayerHandle<OpacityLayer> _faded = LayerHandle<OpacityLayer>();
  final LayerHandle<ClipRectLayer> _window = LayerHandle<ClipRectLayer>();

  @override
  void dispose() {
    _clip.layer = null;
    _faded.layer = null;
    _window.layer = null;
    super.dispose();
  }

  void _paintMenu(PaintingContext context, Offset offset, double way) {
    final menu = _menu;
    _paintPanel(context.canvas, offset, way);
    if (menu != null) {
      _clip.layer = context.pushClipPath(
        true,
        offset,
        Offset.zero & size,
        _within(_edgeLine(way)),
        (context, offset) => context.paintChild(menu, offset + _menuAt),
        oldLayer: _clip.layer,
      );
    }
    _paintLine(context.canvas, offset, way);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_shown || _edge.gone) {
      _clip.layer = null;
      _faded.layer = null;
      _window.layer = null;
      context.paintChild(_page, offset);
      return;
    }
    // A page on its way reaches past the screen, and what the edge draws does.
    _window.layer = context.pushClipRect(
      true,
      offset,
      Offset.zero & size,
      _paintOpen,
      oldLayer: _window.layer,
    );
  }

  void _paintOpen(PaintingContext context, Offset offset) {
    context.paintChild(_page, offset + Offset(_pageShift, 0));
    final strength = _edge.strength;
    final width = math.max<double>(1, _edge.width);
    final left = (_edge.left / width).clamp(0.0, 1.0);
    final now = (_edge.way / width).clamp(0.0, 1.0);
    final dim = left + (now - left) * strength;
    if (dim > 0) {
      context.canvas.drawRect(
        offset & size,
        Paint()..color = _dim.withValues(alpha: _dim.a * _dimmest * dim),
      );
    }
    if (strength == 1) {
      _faded.layer = null;
      _paintMenu(context, offset, _edge.way);
      return;
    }
    if (_edge.left > 0) {
      _paintPanel(context.canvas, offset, _edge.left);
      _paintLine(context.canvas, offset, _edge.left);
    }
    _faded.layer = context.pushOpacity(
      offset,
      (strength * 255).round(),
      (context, offset) => _paintMenu(context, offset, _edge.way),
      oldLayer: _faded.layer,
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (identical(child, _page)) {
      if (_shown) transform.translateByDouble(_pageShift, 0, 0, 1);
    } else if (identical(child, childForSlot(_Place.menu))) {
      transform.translateByDouble(_menuAt.dx, _menuAt.dy, 0, 1);
    }
  }

  @override
  bool paintsChild(RenderBox child) =>
      _shown || !identical(child, childForSlot(_Place.menu));

  @override
  bool hitTestSelf(Offset position) => false;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    if (_shown && !_edge.gone) {
      final x = _mirrored ? size.width - position.dx : position.dx;
      if (x < _edgeX(_edge.way, position.dy)) {
        // On its way out nothing in it takes a tap: an entry that closes the
        // menu by a pop would pop the page the second time.
        final menu = _edge._open ? _menu : null;
        if (menu != null) {
          result.addWithPaintOffset(
            offset: _menuAt,
            position: position,
            hitTest: (result, at) => menu.hitTest(result, position: at),
          );
        }
        // Nothing under the panel is reached through it.
        result.add(BoxHitTestEntry(this, position));
        return true;
      }
    }
    if (_beside case final beside?) {
      return result.addWithPaintOffset(
        offset: Offset.zero,
        position: position,
        hitTest: (result, at) => beside.hitTest(result, position: at),
      );
    }
    _rim.hitTest(result, position: position);
    return result.addWithPaintOffset(
      offset: Offset(_shown ? _pageShift : 0, 0),
      position: position,
      hitTest: (result, at) => _page.hitTest(result, position: at),
    );
  }

  // Open, the menu and the way out of it are all a screen reader finds.
  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (!_open) {
      visitor(_page);
      return;
    }
    if (_menu case final menu?) visitor(menu);
    if (_beside case final beside?) visitor(beside);
  }
}
