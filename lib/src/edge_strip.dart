// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The side menu's edge strip on Android. A page with a side menu claims a
// strip of the drawer's screen edge from the system back gesture, through
// the plugin's `setGestureExclusion` (android/), so a swipe starting there
// reaches the menu's own drag and opens it while the rest of that
// edge still goes back; and while a back swipe runs from that edge, the
// strip glows, so a user who meant to open the drawer sees where to swipe.
//
// Android holds one list of exclusion rects per view, and each call
// replaces it whole, so every strip in the app goes out in one list.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/glass.dart' show cloudyReport;
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/panel_back.dart' show CloudyPanelBack;
import 'package:cloudy_xui/src/theme.dart'
    show CloudyTokens, cloudyPageDragClaimed;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The start menu yields its edge to the open tab's way back. Internal.
class CloudyMenuEdge extends InheritedWidget {
  /// Shares the claim with the menu's strip and the pages inside it.
  const new({required this.claim, required super.child, super.key});

  /// True while a tab has a previous page.
  final ValueNotifier<bool> claim;

  /// The nearest menu's claim.
  static ValueNotifier<bool>? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CloudyMenuEdge>()?.claim;

  @override
  bool updateShouldNotify(CloudyMenuEdge oldWidget) => claim != oldWidget.claim;
}

/// The phone's own back zones, including the iOS route gesture. Internal.
bool cloudyBackEdge(BuildContext context, PointerDownEvent event) {
  if (event.kind == PointerDeviceKind.mouse) return false;
  final media = MediaQuery.maybeOf(context);
  if (media == null) return false;
  final x = event.position.dx;
  final edges = media.systemGestureInsets;
  if (x < edges.left || x >= media.size.width - edges.right) return true;
  if (Theme.of(context).platform != TargetPlatform.iOS ||
      !(ModalRoute.of(context)?.canPop ?? false)) {
    return false;
  }
  return Directionality.of(context) == TextDirection.rtl
      ? x >= media.size.width - cloudyEdgeStripWidth(media.padding.right)
      : x < cloudyEdgeStripWidth(media.padding.left);
}

/// Reject a mostly vertical move before a list below the finger has to compete
/// with a horizontal drag. A cancellation must not commit a swipe. Internal.
mixin CloudySideways on HorizontalDragGestureRecognizer {
  Offset _down = Offset.zero;
  double _vertical = 0;

  /// Where the finger landed, before the drag met the threshold.
  Offset get down => _down;

  /// Whether the system took this finger away.
  bool cancelled = false;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (_pointer != null) return;
    _pointer = event.pointer;
    _down = event.position;
    _vertical = 0;
    cancelled = false;
    super.addAllowedPointer(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent) {
      _vertical = (event.position.dy - _down.dy).abs();
    }
    if (event is PointerCancelEvent) cancelled = true;
    super.handleEvent(event);
  }

  int? _pointer;

  @override
  void didStopTrackingLastPointer(int pointer) {
    _pointer = null;
    super.didStopTrackingLastPointer(pointer);
  }

  /// Whether the motion is mostly sideways.
  bool get sideways => globalDistanceMoved.abs() > _vertical;
}

/// The strip's height: the vertical extent Android honours of a view's
/// exclusions per edge (`View.setSystemGestureExclusionRects`).
const double _stripHeight = 200;

/// How far from the screen's edge a finger takes hold of a menu over
/// everything, before the safe inset.
const double _edgeWidth = 20;

/// The glow's alpha at the strip's edge at its peak.
const double _glowPeak = 0.35;

/// The share of the drag's progress at which the glow reaches its peak.
const double _glowFull = 0.25;

/// The width of the strip at the drawer's edge of a scaffold whose safe
/// inset on that edge is [inset]. Internal.
double cloudyEdgeStripWidth(double inset) => _edgeWidth + inset;

/// The strip in a scaffold of [size], in its own coordinates: [width] wide
/// on the drawer's edge (the right one when [end]), 200 tall, centred on the
/// lower half of the body between [top] and [bottom] (the bars' reach from
/// each edge), and moved inside that body where it would leave it; the whole
/// body when that is shorter. Empty when the body has no height.
Rect _stripRect(
  Size size, {
  required double top,
  required double bottom,
  required double width,
  required bool end,
}) {
  final bodyBottom = size.height - bottom;
  final body = bodyBottom - top;
  if (body <= 0 || width <= 0 || size.width <= 0) return Rect.zero;
  final double stripTop;
  final double stripBottom;
  if (body <= _stripHeight) {
    stripTop = top;
    stripBottom = bodyBottom;
  } else {
    final centre = top + body * 3 / 4;
    stripTop = (centre - _stripHeight / 2).clamp(
      top,
      bodyBottom - _stripHeight,
    );
    stripBottom = stripTop + _stripHeight;
  }
  final stripWidth = math.min(width, size.width);
  final left = end ? size.width - stripWidth : 0.0;
  return Rect.fromLTRB(left, stripTop, left + stripWidth, stripBottom);
}

/// Every strip the app claims, sent to Android as one list on each change.
abstract final class _Exclusion {
  static const MethodChannel _channel = MethodChannel('cloudy_xui');
  static final Map<Object, Rect> _claims = {};

  /// Sets [owner]'s strip, in the view's logical pixels, or drops it.
  static void claim(Object owner, Rect? rect) {
    if (rect == null) {
      if (_claims.remove(owner) == null) return;
    } else {
      if (_claims[owner] == rect) return;
      _claims[owner] = rect;
    }
    unawaited(_send([..._claims.values]));
  }

  static Future<void> _send(List<Rect> rects) async {
    try {
      await _channel.invokeMethod<Object?>('setGestureExclusion', {
        'rects': [
          for (final rect in rects)
            [rect.left, rect.top, rect.right, rect.bottom],
        ],
      });
    } on Object catch (error, stack) {
      cloudyReport(
        error,
        stack,
        "while setting the drawer edge strips $rects on Android's view",
      );
    }
  }
}

/// The start of the last gesture whose commit a strip ran the back for: two
/// strips claiming one gesture run one back.
PredictiveBackEvent? _backRunFor;

/// The drawer's edge strip of a scaffold's body, which it fills: claims the
/// strip on Android while the start drawer can open from it, and glows it
/// while a back swipe runs from that edge. [top] and [bottom] are the bars'
/// reach into the body from each edge, [width] the strip's width, [end]
/// whether the drawer's edge is the right one, [drawerShown] whether the
/// start drawer's content is on screen, [endDrawerShown] whether the end
/// drawer's is, and [drawerOpen] whether the start drawer is open or opening
/// past its half. Internal.
class CloudyEdgeStrip extends StatefulWidget {
  /// Constructs the strip.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyEdgeStrip({
    required this.top,
    required this.bottom,
    required this.width,
    required this.end,
    required this.drawerShown,
    required this.endDrawerShown,
    required this.drawerOpen,
    required this.pageShift,
    super.key,
  });

  /// How far the top bar reaches into the body, the OS inset included.
  final double top;

  /// How far the tab bar reaches into the body, the OS inset included.
  final double bottom;

  /// The strip's width.
  final double width;

  /// Whether the drawer's edge is the right one.
  final bool end;

  /// Whether the start drawer's content is on screen: from the open's first
  /// frame until the last of it has left the screen.
  final ValueListenable<bool> drawerShown;

  /// Whether the end drawer's content is on screen: from the open's first
  /// frame until the last of it has left, however it was opened or closed, the
  /// span no swipe can open the start drawer.
  final ValueListenable<bool> endDrawerShown;

  /// Whether the start drawer is open, or held past its half: a drawer one
  /// touch only pulled part way is no open drawer.
  final ValueListenable<bool> drawerOpen;

  /// How far the menu has moved the page sideways now: the strip belongs to
  /// the screen's edge, not to the page's.
  final double Function() pageShift;

  @override
  State<CloudyEdgeStrip> createState() => _CloudyEdgeStripState();
}

class _CloudyEdgeStripState extends State<CloudyEdgeStrip>
    with WidgetsBindingObserver {
  final GlobalKey _box = GlobalKey();

  /// The gesture this strip holds, from its start to its commit or cancel.
  PredictiveBackEvent? _start;

  /// The strip's glow, while it is on screen.
  _Glow? _glow;

  ModalRoute<Object?>? _route;
  bool _android = false;
  ValueNotifier<bool>? _tabs;
  bool _gestureNavigation = false;
  bool _onScreen = true;
  bool _syncPending = false;

  /// The frame callback re-read on the next frame, or null while none is
  /// armed.
  int? _frame;

  /// [_uncovered] as of the last frame or dependency change.
  bool _lastUncovered = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.drawerShown.addListener(_scheduleSync);
    widget.endDrawerShown.addListener(_scheduleSync);
    _watchFrames();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tabs?.removeListener(_scheduleSync);
    _tabs = CloudyMenuEdge.of(context)?..addListener(_scheduleSync);
    final route = ModalRoute.of(context);
    if (route != _route) {
      _route?.animation?.removeStatusListener(_onRouteStatus);
      _route?.secondaryAnimation?.removeStatusListener(_onRouteStatus);
      _route = route
        ?..animation?.addStatusListener(_onRouteStatus)
        ..secondaryAnimation?.addStatusListener(_onRouteStatus);
    }
    // The OS, where the gesture and its exclusion exist, under a theme of the
    // platforms held in the hand.
    _android =
        !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android &&
        switch (Theme.of(context).platform) {
          TargetPlatform.android ||
          TargetPlatform.iOS ||
          TargetPlatform.fuchsia => true,
          TargetPlatform.macOS ||
          TargetPlatform.linux ||
          TargetPlatform.windows => false,
        };
    _readGestureNavigation();
    _onScreen = TickerMode.valuesOf(context).enabled && Visibility.of(context);
    _lastUncovered = _uncovered;
    _scheduleSync();
  }

  /// Reads gesture navigation from the drawer edge's inset: gesture
  /// navigation reports its back-swipe zone as a side inset, three-button
  /// navigation reports none. While a back swipe this strip holds runs, an
  /// empty inset leaves its claim, because a swipe in flight is no evidence
  /// that the navigation mode changed.
  void _readGestureNavigation() {
    final gestures = MediaQuery.systemGestureInsetsOf(context);
    final inset = widget.end ? gestures.right : gestures.left;
    if (inset > 0 || _start == null) _gestureNavigation = inset > 0;
  }

  @override
  void didUpdateWidget(CloudyEdgeStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.drawerShown != widget.drawerShown) {
      oldWidget.drawerShown.removeListener(_scheduleSync);
      widget.drawerShown.addListener(_scheduleSync);
    }
    if (oldWidget.endDrawerShown != widget.endDrawerShown) {
      oldWidget.endDrawerShown.removeListener(_scheduleSync);
      widget.endDrawerShown.addListener(_scheduleSync);
    }
    if (oldWidget.end != widget.end) _readGestureNavigation();
    _scheduleSync();
  }

  @override
  void activate() {
    super.activate();
    _scheduleSync();
  }

  @override
  void deactivate() {
    _Exclusion.claim(this, null);
    super.deactivate();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tabs?.removeListener(_scheduleSync);
    widget.drawerShown.removeListener(_scheduleSync);
    widget.endDrawerShown.removeListener(_scheduleSync);
    _route?.animation?.removeStatusListener(_onRouteStatus);
    _route?.secondaryAnimation?.removeStatusListener(_onRouteStatus);
    _Exclusion.claim(this, null);
    final frame = _frame;
    _frame = null;
    if (frame != null) {
      SchedulerBinding.instance.cancelFrameCallbackWithId(frame);
    }
    // The binding drops a removed observer from the gesture's claimers, so
    // no commit or cancel comes: the glow fades out on its own.
    _glow?.release();
    super.dispose();
  }

  void _onRouteStatus(AnimationStatus status) => _scheduleSync();

  /// Claims or drops the strip after the frame, once layout has placed it.
  void _scheduleSync() {
    if (_syncPending) return;
    _syncPending = true;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) => _sync())
      ..ensureVisualUpdate();
  }

  void _sync() {
    _syncPending = false;
    if (!mounted) return;
    _Exclusion.claim(this, _claimable ? _onView() : null);
  }

  /// Whether the strip can open the drawer now: on Android under gesture
  /// navigation, its page current and at rest, on screen, neither drawer on
  /// screen, and nothing above the page or ahead of it taking the back.
  bool get _claimable {
    if (!_android || !_gestureNavigation || !_onScreen) return false;
    if (widget.drawerShown.value || widget.endDrawerShown.value) return false;
    if (!_uncovered) return false;
    final route = _route;
    return (route?.animation?.isCompleted ?? true) &&
        (route?.secondaryAnimation?.isDismissed ?? true);
  }

  /// Whether the page is the top of every navigator it sits in and nothing
  /// ahead of it takes the back first: each route from the page's own up to
  /// the root is its navigator's current route, and no open drawn panel
  /// (`CloudyPanelBack`) holds the back on any of them. A local history
  /// entry is no cover itself: an app's own takes one back and leaves the
  /// page.
  bool get _uncovered {
    if (_tabs?.value ?? false) return false;
    for (var route = _route; route != null;) {
      if (!route.isCurrent || CloudyPanelBack.claimsBackOn(route)) {
        return false;
      }
      final navigator = route.navigator;
      if (navigator == null || !navigator.mounted) return true;
      route = ModalRoute.of(navigator.context);
    }
    return true;
  }

  /// Whether the page is still in every navigator it sits in.
  bool get _present {
    for (var route = _route; route != null;) {
      if (!route.isActive) return false;
      final navigator = route.navigator;
      if (navigator == null || !navigator.mounted) return true;
      route = ModalRoute.of(navigator.context);
    }
    return true;
  }

  /// Arms the frame callback that re-reads the claim on the next frame,
  /// without asking for one: no notifier reports a route appearing above the
  /// page's navigator or a local history entry taking the back.
  void _watchFrames() {
    _frame ??= SchedulerBinding.instance.scheduleFrameCallback(
      _onFrame,
      scheduleNewFrame: false,
    );
  }

  void _onFrame(Duration _) {
    _frame = null;
    if (!mounted) return;
    _watchFrames();
    // Where the strip cannot claim, its route chain changes nothing.
    if (!_android || !_gestureNavigation) return;
    final uncovered = _uncovered;
    if (uncovered == _lastUncovered) return;
    _lastUncovered = uncovered;
    _scheduleSync();
  }

  /// The strip in the view's logical pixels, or null when it has no area.
  Rect? _onView() {
    final box = _box.currentContext?.findRenderObject();
    if (box is! _RenderEdgeStrip || !box.attached || !box.hasSize) return null;
    final strip = box.strip;
    if (strip.isEmpty) return null;
    return MatrixUtils.transformRect(box.getTransformTo(null), strip);
  }

  /// Claims a swipe from this strip's edge unless the start drawer is open
  /// (or held past its half) or the end drawer is on screen:
  /// a drawer this touch only pulled part way is no open drawer, so its
  /// swipe glows as any back swipe from the edge does.
  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    _start = null;
    if (!mounted || !_android || !_onScreen || backEvent.isButtonEvent) {
      return false;
    }
    final edge = widget.end ? SwipeEdge.right : SwipeEdge.left;
    if (backEvent.swipeEdge != edge ||
        widget.drawerOpen.value ||
        widget.endDrawerShown.value) {
      return false;
    }
    if (!_uncovered) return false;
    final box = _box.currentContext?.findRenderObject();
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    final ground = overlay?.context.findRenderObject();
    if (box is! _RenderEdgeStrip ||
        !box.hasSize ||
        box.strip.isEmpty ||
        overlay == null ||
        ground == null) {
      return false;
    }
    _start = backEvent;
    // Where the strip is now, on the root overlay: the page's own back drag
    // may move the page, and its pop take it away, while the glow stays on
    // the edge it lights until its fade ends.
    final rect = MatrixUtils.transformRect(
      box.getTransformTo(ground),
      box.strip.translate(-widget.pageShift(), 0),
    );
    final color = CloudyTokens.of(context).palette.accent;
    final glow = _glow;
    // A glow still fading on the same place is picked up, not stacked.
    if (glow != null &&
        glow.onScreen &&
        glow.rect == rect &&
        glow.color == color) {
      glow.follow(_strength(backEvent.progress));
    } else {
      glow?.release();
      _glow = _Glow(rect: rect, color: color, end: widget.end)
        ..show(overlay, _strength(backEvent.progress));
    }
    return true;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) {
    if (_start != null) _glow?.follow(_strength(backEvent.progress));
  }

  @override
  void handleCommitBackGesture() {
    final start = _start;
    if (start == null) return;
    _start = null;
    _glow?.release();
    // A claim of this strip's alone empties the binding's claimers it would
    // otherwise pop on, so the commit runs that back itself: the one the
    // binding runs for a gesture no observer claims. A page's own drag that
    // claimed the gesture pops the page itself.
    if (cloudyPageDragClaimed(start) || identical(_backRunFor, start)) return;
    // A claimer outside the package (Material's own predictive transition)
    // hears the commit ahead of the strip and has popped the page by now.
    if (!_present) return;
    _backRunFor = start;
    // The binding's own back for an unclaimed gesture (`handlePopRoute`):
    // protected, and nothing public runs the same dispatch.
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    unawaited(WidgetsBinding.instance.handlePopRoute());
  }

  @override
  void handleCancelBackGesture() {
    if (_start == null) return;
    _start = null;
    _glow?.release();
  }

  /// The glow's strength at the drag's [progress].
  static double _strength(double progress) =>
      (progress / _glowFull).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) => _StripBox(
    key: _box,
    top: widget.top,
    bottom: widget.bottom,
    width: widget.width,
    end: widget.end,
    onLayout: _scheduleSync,
  );
}

/// One strip's glow on the root overlay, in an entry of its own so that its
/// fade outlives the page that lit it (a pop under reduced motion takes the
/// page away in a frame). Until [release], it follows the strength the drag
/// asks; then it fades out and leaves the overlay.
final class _Glow extends ChangeNotifier {
  /// Constructs an unshown glow.
  // ignore: unnecessary_type_name_in_constructor
  _Glow({required this.rect, required this.color, required this.end});

  /// The strip on the root overlay.
  final Rect rect;

  /// The accent the strip glows in.
  final Color color;

  /// Whether the lit edge is the right one.
  final bool end;

  /// The strength the drag asks, 0..1 of the peak.
  double get target => _target;
  double _target = 0;

  /// Whether the glow is on the overlay: held or still fading.
  bool get onScreen => _entry != null;
  bool _lit = true;

  OverlayEntry? _entry;

  void show(OverlayState overlay, double strength) {
    _target = strength;
    final entry = _entry = OverlayEntry(
      builder: (context) => _GlowLayer(glow: this),
    );
    overlay.insert(entry);
  }

  void follow(double strength) {
    _lit = true;
    _target = strength;
    notifyListeners();
  }

  void release() {
    if (!_lit) return;
    _lit = false;
    notifyListeners();
  }

  /// The fade has ended: the glow leaves the overlay after the frame, which
  /// may be building the overlay now.
  void _faded() {
    final entry = _entry;
    _entry = null;
    if (entry == null) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (entry.mounted) entry.remove();
      entry.dispose();
    });
  }
}

class _GlowLayer extends StatefulWidget {
  /// Constructs the glow's layer.
  // ignore: unnecessary_type_name_in_constructor
  const _GlowLayer({required this.glow});

  final _Glow glow;

  @override
  State<_GlowLayer> createState() => _GlowLayerState();
}

class _GlowLayerState extends State<_GlowLayer>
    with SingleTickerProviderStateMixin {
  late final CloudyGlide _strength = CloudyGlide(
    vsync: this,
    value: widget.glow.target,
  )..addListener(_onStrength);

  @override
  void initState() {
    super.initState();
    widget.glow.addListener(_onGlow);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Released before its first frame: the fade starts now.
    if (!widget.glow._lit) _onGlow();
  }

  @override
  void dispose() {
    widget.glow.removeListener(_onGlow);
    _strength.dispose();
    super.dispose();
  }

  void _onGlow() {
    final glow = widget.glow;
    if (!glow._lit) {
      _strength.go(context, 0, moves: false);
      _onStrength();
      return;
    }
    // A fade still running from the last gesture runs on until the new
    // drag's glow passes it; a re-swipe held below it lets the fade end.
    if (_strength.moving && glow.target < _strength.value) return;
    _strength.hold(glow.target);
  }

  void _onStrength() {
    if (widget.glow._lit || _strength.moving || _strength.value > 0) return;
    widget.glow._faded();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      key: const ValueKey('cloudyScaffoldEdgeGlow'),
      child: CustomPaint(
        size: Size.infinite,
        painter: _GlowPainter(
          glow: _strength,
          rect: widget.glow.rect,
          color: widget.glow.color,
          end: widget.glow.end,
        ),
      ),
    ),
  );
}

/// The glow on [rect]: [color] at its peak alpha along the lit edge, fading
/// to nothing across the strip and toward both ends, at the strength [glow]
/// holds.
class _GlowPainter extends CustomPainter {
  /// Constructs the painter.
  // ignore: unnecessary_type_name_in_constructor
  _GlowPainter({
    required this.glow,
    required this.rect,
    required this.color,
    required this.end,
  }) : super(repaint: glow);

  final ValueListenable<double> glow;
  final Rect rect;
  final Color color;
  final bool end;

  @override
  void paint(Canvas canvas, Size size) {
    final strength = glow.value;
    if (strength <= 0 || rect.isEmpty) return;
    canvas.saveLayer(rect, Paint()..color = Color.fromRGBO(0, 0, 0, strength));
    final peak = color.withValues(alpha: _glowPeak);
    canvas
      ..drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: end ? Alignment.centerRight : Alignment.centerLeft,
            end: end ? Alignment.centerLeft : Alignment.centerRight,
            colors: [peak, peak, color.withValues(alpha: 0)],
            stops: const [0, 0.4, 1],
          ).createShader(rect),
      )
      ..drawRect(
        rect,
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0x00000000),
              Color(0xFF000000),
              Color(0xFF000000),
              Color(0x00000000),
            ],
            stops: [0, 0.25, 0.75, 1],
          ).createShader(rect),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_GlowPainter oldDelegate) =>
      oldDelegate.glow != glow ||
      oldDelegate.rect != rect ||
      oldDelegate.color != color ||
      oldDelegate.end != end;
}

/// Fills the body and lays the strip out in it; paints nothing and takes no
/// hit.
class _StripBox extends LeafRenderObjectWidget {
  /// Constructs the strip's box widget.
  // ignore: unnecessary_type_name_in_constructor
  const _StripBox({
    required this.top,
    required this.bottom,
    required this.width,
    required this.end,
    required this.onLayout,
    super.key,
  });

  final double top;
  final double bottom;
  final double width;
  final bool end;
  final VoidCallback onLayout;

  @override
  _RenderEdgeStrip createRenderObject(BuildContext context) => _RenderEdgeStrip(
    top: top,
    bottom: bottom,
    width: width,
    end: end,
    onLayout: onLayout,
  );

  @override
  void updateRenderObject(BuildContext context, _RenderEdgeStrip renderObject) {
    renderObject
      ..top = top
      ..bottom = bottom
      ..width = width
      ..end = end
      ..onLayout = onLayout;
  }
}

class _RenderEdgeStrip extends RenderBox {
  /// Constructs the strip's box.
  // ignore: unnecessary_type_name_in_constructor
  _RenderEdgeStrip({
    required this._top,
    required this._bottom,
    required this._width,
    required this._end,
    required this.onLayout,
  });

  /// Runs after each layout: the strip may have moved.
  VoidCallback onLayout;

  /// The strip in this box's coordinates, as of the last layout.
  Rect get strip => _strip;
  Rect _strip = Rect.zero;

  double get top => _top;
  double _top;
  set top(double value) {
    if (value == _top) return;
    _top = value;
    markNeedsLayout();
  }

  double get bottom => _bottom;
  double _bottom;
  set bottom(double value) {
    if (value == _bottom) return;
    _bottom = value;
    markNeedsLayout();
  }

  double get width => _width;
  double _width;
  set width(double value) {
    if (value == _width) return;
    _width = value;
    markNeedsLayout();
  }

  bool get end => _end;
  bool _end;
  set end(bool value) {
    if (value == _end) return;
    _end = value;
    markNeedsLayout();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      constraints.biggest;

  @override
  void performLayout() {
    _strip = _stripRect(
      size,
      top: _top,
      bottom: _bottom,
      width: _width,
      end: _end,
    );
    onLayout();
  }
}
