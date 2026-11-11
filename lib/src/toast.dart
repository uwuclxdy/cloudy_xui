// CloudyToast: the transient notification (components.css "---- Toast ----",
// overlays.md §Toasts, ui.js `showToast` / `removeToast`). Opaque surface1
// plus the float shadow and its --lit-2 edge, r2, 16px padding, a 12px gap:
// the status glyph at 16px in its semantic colour (no stripe), the title
// over the message, the `.close`.
// Enter: `popover-in` over --dur-near, decelerating (on Android the move on
// the fast spring); exit: `popover-out` over --dur-out-near (0.6x), and the
// node goes once the exit has played.
// Reduced motion keeps both fades and drops both moves. Opaque on every
// platform: the toast is not one of the native glass surfaces.
//
// CloudyToastStack is `.toast-stack`: installed by one `MaterialApp.builder`
// line, so it sits over every route and dialog, as the web's stack (z 1000)
// sits over the modal (540). It hangs 24px in from the bottom right of the
// safe area plus the keyboard, min(340, viewport - 32) wide, newest last, 8px
// apart; each toast `CloudyToast.show` adds leaves after 5000ms. The web has
// no floating tab bar to clear: here each `CloudyScaffold` hands the stack its
// tab bar (`CloudyToastClearance`), and the stack hangs 24px above the top
// edge of every bar the user can see instead, read off the bars' boxes in the
// lift's paint. That edge is a floor: a rise reaches it in the frame a bar
// counts. A descent moves from the pose on screen, a state change
// (`standard`; `near` under 12px, `far` past it, the Android springs through
// `cloudyMove`), and snaps under reduced motion.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/close.dart';
import 'package:cloudy_xui/src/glass.dart' show cloudyRunAppCallback;
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/popover.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/spring.dart';
import 'package:cloudy_xui/src/surface.dart' show CloudyLitEdgeDecoration;
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

/// The toast's level: `showToast`'s four types. [info] folds into the accent.
enum CloudyToastVariant {
  /// `info`, `i-info` in the accent.
  info,

  /// `success`, `i-success`.
  success,

  /// `warning`, `i-warning`.
  warning,

  /// `danger`, `i-error`.
  danger,
}

/// The toast glyph's colour for [variant] (ui.js `toastIconColors`).
Color cloudyToastStatus(CloudyPalette p, CloudyToastVariant variant) =>
    switch (variant) {
      CloudyToastVariant.info => p.accent,
      CloudyToastVariant.success => p.success,
      CloudyToastVariant.warning => p.warning,
      CloudyToastVariant.danger => p.danger,
    };

/// The toast's close: `--text-3` bare at rest; hovered, `.toast .close:hover`
/// lays `--surface-2` under the remove hover's `--danger`.
({Color glyph, Color fill}) cloudyToastCloseColors(
  CloudyPalette p, {
  required bool hovered,
}) => hovered
    ? (glyph: p.danger, fill: p.surface2)
    : (glyph: p.text3, fill: p.surface2.withValues(alpha: 0));

const Map<CloudyToastVariant, CloudyIcons> _glyphs = {
  CloudyToastVariant.info: CloudyIcons.info,
  CloudyToastVariant.success: CloudyIcons.success,
  CloudyToastVariant.warning: CloudyIcons.warning,
  CloudyToastVariant.danger: CloudyIcons.error,
};

/// One toast.
///
/// ```dart
/// MaterialApp(
///   builder: (context, child) => CloudyToastStack(child: child!),
///   ...
/// );
/// CloudyToast.show(
///   context,
///   variant: CloudyToastVariant.success,
///   title: 'Deploy complete',
///   message: 'Production updated to v3.2.1.',
/// );
/// ```
///
/// The widget itself is the static form: it plays its entrance on mount, and
/// its close plays the exit and then calls [onDismiss]. A toast is a status
/// over a live region, so a screen reader announces it as it arrives.
class CloudyToast extends StatefulWidget {
  /// Constructs a [CloudyToast].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyToast({
    required this.title,
    required this.message,
    super.key,
    this.variant = CloudyToastVariant.info,
    this.onDismiss,
    this.dismissLabel = 'Dismiss',
  });

  /// What happened.
  final String title;

  /// The detail, under the title.
  final String message;

  /// The level: the glyph and its colour.
  final CloudyToastVariant variant;

  /// Called once the exit has played. Null drops the close.
  final VoidCallback? onDismiss;

  /// The close's accessible name.
  final String dismissLabel;

  /// Adds a toast to the [CloudyToastStack] above [context], newest last; it
  /// leaves on its own after 5000ms. Returns the early dismiss, which plays the
  /// same exit; a dismiss before the toast has shown removes it with no exit,
  /// and calling it again, or after the toast has left, does nothing. Called
  /// mid-frame (from a page's `dispose`, say), the show and the dismiss each
  /// act once the frame ends.
  ///
  /// [onLeave] runs once, when the toast is gone: after its exit has played,
  /// whether its 5000ms ran out, its close was pressed or the dismiss was
  /// called; inside the dismiss for a toast that never showed; and right
  /// after the frame that removes the stack, for a toast still up then. What
  /// it throws is reported to [FlutterError.onError], never thrown on.
  static VoidCallback show(
    BuildContext context, {
    required String title,
    required String message,
    CloudyToastVariant variant = CloudyToastVariant.info,
    String dismissLabel = 'Dismiss',
    VoidCallback? onLeave,
  }) {
    final stack = context.findAncestorStateOfType<_CloudyToastStackState>();
    if (stack == null) {
      throw FlutterError.fromParts([
        ErrorSummary('CloudyToast.show found no CloudyToastStack above it.'),
        ErrorHint(
          'Install the stack once, above the navigator: '
          'MaterialApp(builder: (context, child) => '
          'CloudyToastStack(child: child!))',
        ),
      ]);
    }
    return stack._add(
      title: title,
      message: message,
      variant: variant,
      dismissLabel: dismissLabel,
      onLeave: onLeave,
    );
  }

  @override
  State<CloudyToast> createState() => _CloudyToastState();
}

class _CloudyToastState extends State<CloudyToast>
    with SingleTickerProviderStateMixin {
  // One clock per phase: 0 to 1 over the entrance, then again over the exit.
  // The web keeps `.toast`'s fades under reduced motion, so the OS
  // disable-animations flag must not cut them to the 5% a normal controller
  // runs under it.
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: CloudyMotion.near,
    animationBehavior: AnimationBehavior.preserve,
  );
  bool _closing = false;
  bool _started = false;
  late CloudyMove _entrance;

  @override
  void initState() {
    super.initState();
    _clock.addStatusListener(_onStatus);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The entrance reads the platform and reduced motion, which initState
    // cannot.
    if (_started) return;
    _started = true;
    _entrance = cloudyMove(
      Theme.of(context).platform,
      CloudyMotion.near,
      CloudyMotion.easeOut,
      reduce: cloudyReduceMotion(context),
    );
    _clock
      ..duration = _entrance.duration
      ..forward();
  }

  // The node goes when the exit's own clock completes, never on a timer.
  void _onStatus(AnimationStatus status) {
    if (_closing && status == AnimationStatus.completed) {
      widget.onDismiss?.call();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  /// Plays the exit, then calls back. The exit starts from the pose on
  /// screen at the dismiss, whatever of the entrance it interrupts, and runs
  /// its full duration to the toast's own end.
  void dismiss() {
    if (_closing) return;
    setState(() => _closing = true);
    _clock
      ..duration = CloudyMotion.outNear
      ..forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final onDismiss = widget.onDismiss;
    final body = Container(
      key: const ValueKey('cloudyToastBody'),
      padding: const EdgeInsets.all(CloudySpace.s4),
      decoration: CloudyLitEdgeDecoration(
        color: p.surface1,
        borderRadius: CloudyRadii.allR2,
        border: p.litEdge2,
        boxShadow: p.elevFloat,
      ),
      child: Row(
        spacing: CloudySpace.s3,
        children: [
          IconTheme(
            data: IconThemeData(
              color: cloudyToastStatus(p, widget.variant),
              size: 16,
            ),
            child: SizedBox.square(
              dimension: 16,
              child: CloudyIcon(_glyphs[widget.variant]!),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.title,
                  style: CloudyType.base.copyWith(
                    fontWeight: CloudyType.w500,
                    height: 1.3,
                    color: p.text,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  widget.message,
                  // `.toast-msg` sets the size only; the line is the body's.
                  style: CloudyType.sm.copyWith(height: 1.55, color: p.text3),
                ),
              ],
            ),
          ),
          if (onDismiss != null)
            CloudyClose(
              label: widget.dismissLabel,
              onPressed: dismiss,
              colors: cloudyToastCloseColors,
              boxKey: const ValueKey('cloudyToastClose'),
            ),
        ],
      ),
    );
    return Semantics(
      container: true,
      role: SemanticsRole.status,
      child: Semantics(
        container: true,
        liveRegion: true,
        child: cloudyPanelMotion(
          clock: _clock,
          closing: _closing,
          reduce: cloudyReduceMotion(context),
          entrance: _entrance,
          enter: CloudyPanelMove.popover,
          exit: CloudyPanelMove.popover,
          origin: Alignment.center,
          // The stack sits above the navigator, so no route's Material
          // encloses the toast.
          child: Material(type: MaterialType.transparency, child: body),
        ),
      ),
    );
  }
}

/// The toast stack, installed once above the navigator:
///
/// ```dart
/// MaterialApp(builder: (context, child) => CloudyToastStack(child: child!))
/// ```
///
/// It paints nothing where no toast is, so the page under it keeps its taps.
/// The toasts hang 24px in from the bottom right of the safe area, over the
/// keyboard; while the user can see a `CloudyScaffold`'s tab bar, 24px above
/// that bar's top edge instead, so no toast covers its taps: the toasts rise
/// at once to clear a bar, and descend over time from where they stand when
/// it goes.
class CloudyToastStack extends StatefulWidget {
  /// Constructs a [CloudyToastStack].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyToastStack({required this.child, super.key});

  /// The app under the stack.
  final Widget child;

  @override
  State<CloudyToastStack> createState() => _CloudyToastStackState();
}

class _Entry {
  /// Constructs one stacked toast's record.
  // ignore: unnecessary_type_name_in_constructor
  _Entry({
    required this.title,
    required this.message,
    required this.variant,
    required this.dismissLabel,
    required this.onLeave,
  });

  final String title;
  final String message;
  final CloudyToastVariant variant;
  final String dismissLabel;
  final VoidCallback? onLeave;
  final GlobalKey<_CloudyToastState> key = GlobalKey();
  Timer? timer;

  /// Set by the first dismiss or the toast's own leaving, so an early dismiss
  /// that lands before the toast mounts still holds.
  bool dismissed = false;

  bool _left = false;

  /// Runs [onLeave], the first time only.
  void leave() {
    if (_left) return;
    _left = true;
    final onLeave = this.onLeave;
    // Its callers (an exit's status listener, the app's own dismiss, the
    // stack's teardown) would each surface a throw another way; reported
    // here it reads as the app's, and the stack's list stays whole.
    if (onLeave != null) {
      cloudyRunAppCallback('while running a CloudyToast.show onLeave', onLeave);
    }
  }
}

class _CloudyToastStackState extends State<CloudyToastStack>
    with SingleTickerProviderStateMixin {
  /// ui.js `showToast`: `setTimeout(() => removeToast(t), 5000)`.
  static const Duration _life = Duration(milliseconds: 5000);

  final List<_Entry> _entries = [];
  final _Clearance _clearance = _Clearance();
  // The lift keeps its clock under the OS remove-animations flag: reduced
  // motion snaps it instead, as the toast's own fades are kept.
  late final AnimationController _liftClock = AnimationController(
    vsync: this,
    animationBehavior: AnimationBehavior.preserve,
  );
  late final _LiftMotion _lift = _LiftMotion(_liftClock, _moveFor);
  final GlobalKey _liftKey = GlobalKey();
  bool _tracking = false;
  TargetPlatform _platform = TargetPlatform.android;
  bool _reduce = false;

  VoidCallback _add({
    required String title,
    required String message,
    required CloudyToastVariant variant,
    required String dismissLabel,
    required VoidCallback? onLeave,
  }) {
    final entry = _Entry(
      title: title,
      message: message,
      variant: variant,
      dismissLabel: dismissLabel,
      onLeave: onLeave,
    );
    void leave() {
      // Before the stack's next frame the toast has no state to play an exit
      // on: it leaves the list unshown.
      final toast = entry.key.currentState;
      if (toast == null) {
        _remove(entry);
      } else {
        toast.dismiss();
      }
    }

    void dismiss() {
      if (entry.dismissed) return;
      entry
        ..dismissed = true
        ..timer?.cancel();
      _atFrameEnd(leave);
    }

    void add() {
      // Dismissed before it joined: the dismiss already took it out unshown.
      if (entry.dismissed) return;
      if (!mounted) {
        entry.timer?.cancel();
        entry.leave();
        return;
      }
      if (_entries.isEmpty) _lift.unplace();
      setState(() => _entries.add(entry));
      _track();
    }

    entry.timer = Timer(_life, dismiss);
    _atFrameEnd(add);
    return dismiss;
  }

  /// Runs [action] now, or mid-frame (a page's dispose, a build, a layout)
  /// once the frame ends: the tree may be locked against its setState.
  void _atFrameEnd(VoidCallback action) {
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => action());
    } else {
      action();
    }
  }

  /// Checks the bars after each frame while a toast is up. A bar moved by a
  /// transform alone (a page transition, a swipe) lays nothing out, so no
  /// bar marks the lift for that frame; this repaints it on the next one.
  void _track() {
    if (_tracking) return;
    _tracking = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _tracking = false;
      if (!mounted || _entries.isEmpty) return;
      final box = _liftKey.currentContext?.findRenderObject();
      if (box is _RenderToastLift && box.hasSize && box.target() != box.aim) {
        box.markNeedsPaint();
      }
      _track();
    });
  }

  /// A descent is a state change of the stack's position: `standard`, over
  /// `near` under 12px of travel and `far` (a panel's) past it, on Android
  /// the token's spring; null snaps, under reduced motion here or on the
  /// page.
  CloudyMove? _moveFor(double distance) {
    if (_reduce || _clearance.reduce) return null;
    return cloudyMove(
      _platform,
      distance < 12 ? CloudyMotion.near : CloudyMotion.far,
      CloudyMotion.standard,
    );
  }

  void _remove(_Entry entry) {
    entry
      ..dismissed = true
      ..timer?.cancel();
    if (mounted) setState(() => _entries.remove(entry));
    entry.leave();
  }

  @override
  void dispose() {
    final up = List.of(_entries);
    for (final entry in up) {
      entry.timer?.cancel();
    }
    // The tree is locked while the stack unmounts, so an onLeave that sets
    // state would throw here: each toast still up leaves once it unlocks.
    if (up.any((entry) => entry.onLeave != null)) {
      scheduleMicrotask(() {
        for (final entry in up) {
          entry.leave();
        }
      });
    }
    _lift.dispose();
    _liftClock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final insets = MediaQuery.viewInsetsOf(context);
    // Read here for the lift's descents, which start in a paint.
    _platform = Theme.of(context).platform;
    _reduce = cloudyReduceMotion(context);
    return Stack(
      textDirection: TextDirection.ltr,
      children: [
        _ClearanceScope(clearance: _clearance, child: widget.child),
        if (_entries.isNotEmpty)
          Positioned(
            right: CloudySpace.s6 + padding.right,
            bottom: CloudySpace.s6 + padding.bottom + insets.bottom,
            width: math.min(340, size.width - 2 * CloudySpace.s4),
            child: _ToastLift(
              key: _liftKey,
              clearance: _clearance,
              motion: _lift,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: CloudySpace.s2,
                children: [
                  for (final entry in _entries)
                    CloudyToast(
                      key: entry.key,
                      title: entry.title,
                      message: entry.message,
                      variant: entry.variant,
                      dismissLabel: entry.dismissLabel,
                      onDismiss: () => _remove(entry),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// The tab bars the user can see now, as each [CloudyToastClearance] reports
/// its own.
final class _Clearance {
  final Set<_CloudyToastClearanceState> _bars = {};

  /// The last reduced-motion reading a bar's page made: an app can set the
  /// flag in a `MediaQuery` below the stack, which the stack cannot read.
  bool reduce = false;

  /// The stack's lift while a toast is up.
  _RenderToastLift? lift;

  void report(_CloudyToastClearanceState bar, {required bool mounted}) {
    mounted ? _bars.add(bar) : _bars.remove(bar);
    markLift();
  }

  /// Repaints the lift in this frame, which reads the bars again: a bar that
  /// counts now must hold the toasts clear from this frame's paint on.
  void markLift() => lift?.markNeedsPaint();

  /// Each shown bar's box, as last laid out.
  Iterable<RenderBox> get boxes sync* {
    for (final bar in _bars) {
      if (!bar.shown) continue;
      final box = bar.context.findRenderObject();
      if (box is RenderBox && box.attached && box.hasSize) yield box;
    }
  }
}

class _ClearanceScope extends InheritedWidget {
  /// Constructs the scope.
  // ignore: unnecessary_type_name_in_constructor
  const _ClearanceScope({required this.clearance, required super.child});

  final _Clearance clearance;

  @override
  bool updateShouldNotify(_ClearanceScope oldWidget) => false;
}

/// Hands the [CloudyToastStack] above the tab bar [child], whose top edge on
/// screen the toasts then hang 24px above. A bar counts only while the user
/// can see it: its route is the current one or a push over it still plays,
/// its tickers run (a navigator covering it, nested or not), its
/// [Visibility] holds (an offstage `IndexedStack` child), everything above
/// it paints it (a kept-alive `PageView` page scrolled away) and it overlaps
/// the screen. Internal: `CloudyScaffold` wraps its tab bar in one.
class CloudyToastClearance extends StatefulWidget {
  /// Constructs a [CloudyToastClearance].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyToastClearance({required this.child, super.key});

  /// The tab bar.
  final Widget child;

  @override
  State<CloudyToastClearance> createState() => _CloudyToastClearanceState();
}

class _CloudyToastClearanceState extends State<CloudyToastClearance> {
  _Clearance? _clearance;
  ModalRoute<Object?>? _route;
  bool _onstage = true;

  /// Whether the user sees the bar now. A route covered by a push keeps its
  /// bar while the push plays, as the bar stays on screen until then; read
  /// in the lift's paint, when the route's state is that frame's.
  bool get shown {
    if (!_onstage) return false;
    final route = _route;
    return route == null ||
        route.isCurrent ||
        (route.secondaryAnimation?.isAnimating ?? false);
  }

  void _onSecondary(AnimationStatus _) => _clearance?.markLift();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final clearance = context
        .getInheritedWidgetOfExactType<_ClearanceScope>()
        ?.clearance;
    if (clearance != _clearance) {
      _clearance?.report(this, mounted: false);
      _clearance = clearance;
    }
    final route = ModalRoute.of(context);
    if (route != _route) {
      _route?.secondaryAnimation?.removeStatusListener(_onSecondary);
      _route = route?..secondaryAnimation?.addStatusListener(_onSecondary);
    }
    _onstage = TickerMode.valuesOf(context).enabled && Visibility.of(context);
    _clearance?.report(this, mounted: true);
  }

  @override
  void activate() {
    super.activate();
    _clearance?.report(this, mounted: true);
  }

  @override
  void deactivate() {
    _clearance?.report(this, mounted: false);
    super.deactivate();
  }

  @override
  void dispose() {
    _route?.secondaryAnimation?.removeStatusListener(_onSecondary);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The reader rebuilds on a Reduce Motion flip, which no dependency
    // change reports.
    _clearance?.reduce = cloudyReduceMotion(context);
    return _BarMark(clearance: _clearance, child: widget.child);
  }
}

/// Marks the lift whenever the bar lays out, so a bar growing, arriving or
/// moved by a layout above it is cleared in that frame's paint.
class _BarMark extends SingleChildRenderObjectWidget {
  /// Constructs the mark.
  // ignore: unnecessary_type_name_in_constructor
  const _BarMark({required this.clearance, required super.child});

  final _Clearance? clearance;

  @override
  _RenderBarMark createRenderObject(BuildContext context) =>
      _RenderBarMark()..clearance = clearance;

  @override
  void updateRenderObject(BuildContext context, _RenderBarMark renderObject) {
    renderObject.clearance = clearance;
  }
}

class _RenderBarMark extends RenderProxyBox {
  _Clearance? clearance;

  @override
  void performLayout() {
    super.performLayout();
    // Allowed mid-layout: a repaint mark, never a layout mark.
    clearance?.markLift();
  }
}

/// The lift's pose. The shown bars' tops are a floor: a rise reaches it at
/// once, from wherever the toasts stand, so no frame shows a toast over a
/// bar that takes taps. Only a descent moves over time, from the pose on
/// screen on the stack's clock; a new target mid-descent bends the running
/// move rather than restarting its clock.
final class _LiftMotion extends ChangeNotifier {
  /// Constructs the motion on [_clock], timing a descent by [_moveFor].
  // ignore: unnecessary_type_name_in_constructor
  _LiftMotion(this._clock, this._moveFor) {
    _clock.addListener(notifyListeners);
  }

  final AnimationController _clock;
  final CloudyMove? Function(double distance) _moveFor;
  double _from = 0;
  double _to = 0;
  Curve _curve = CloudyMotion.standard;
  bool _placed = false;

  /// The lift on screen.
  double get pose => _from + (_to - _from) * _curve.transform(_clock.value);

  /// Forgets the pose: the next toast up shows where it belongs.
  void unplace() {
    _clock.stop();
    _placed = false;
  }

  /// Follows [target], the lift this frame's bars ask for.
  void follow(double target) {
    final pose = this.pose;
    if (!_placed || target >= pose) return _hold(target);
    if (target == _to) return;
    if (_clock.isAnimating) {
      // Keep the pose and the clock: only the end moves, `pose` solved for
      // the new start at the curve's current share.
      final share = _curve.transform(_clock.value);
      if (share < 1) {
        _from = (pose - target * share) / (1 - share);
        _to = target;
        return;
      }
    }
    final move = _moveFor(pose - target);
    if (move == null) return _hold(target);
    _from = pose;
    _to = target;
    _curve = move.move;
    _clock
      ..duration = move.duration
      ..forward(from: 0);
  }

  void _hold(double lift) {
    _clock.stop();
    _from = _to = lift;
    _placed = true;
  }

  @override
  void dispose() {
    _clock.removeListener(notifyListeners);
    super.dispose();
  }
}

/// Lifts the toasts clear of the shown tab bars by a paint offset, never a
/// layout input: a bar can change inside another subtree's layout (a
/// `LayoutBuilder` above its scaffold), where marking the stack's layout
/// dirty asserts.
class _ToastLift extends SingleChildRenderObjectWidget {
  /// Constructs the lift.
  // ignore: unnecessary_type_name_in_constructor
  const _ToastLift({
    required this.clearance,
    required this.motion,
    required super.child,
    super.key,
  });

  final _Clearance clearance;
  final _LiftMotion motion;

  @override
  _RenderToastLift createRenderObject(BuildContext context) =>
      _RenderToastLift(clearance: clearance, motion: motion);
}

class _RenderToastLift extends RenderProxyBox {
  /// Constructs the lift's render object, on the stack's one clearance and
  /// motion.
  // ignore: unnecessary_type_name_in_constructor
  _RenderToastLift({required this._clearance, required this._motion});

  final _Clearance _clearance;
  final _LiftMotion _motion;

  /// The lift as last painted, which hit tests and semantics follow.
  double _shift = 0;

  /// The target the last paint followed.
  double aim = 0;

  bool _painting = false;

  /// How far the toasts must rise for their bottom to sit 24px above the top
  /// of every shown bar overlapping the screen; 0 with none.
  double target() {
    final stack = parent! as RenderBox;
    final screen = MatrixUtils.transformRect(
      stack.getTransformTo(null),
      Offset.zero & stack.size,
    );
    final bottom = localToGlobal(size.bottomLeft(Offset.zero)).dy;
    var lift = 0.0;
    for (final bar in _clearance.boxes) {
      if (!_painted(bar)) continue;
      final rect = MatrixUtils.transformRect(
        bar.getTransformTo(null),
        Offset.zero & bar.size,
      );
      if (!rect.isFinite || !rect.overlaps(screen)) continue;
      lift = math.max(lift, bottom - (rect.top - CloudySpace.s6));
    }
    return lift;
  }

  /// Whether every render object above [bar] paints it: a kept-alive sliver
  /// child scrolled away, an `Offstage` and a zero opacity do not.
  static bool _painted(RenderObject bar) {
    for (var child = bar, parent = bar.parent; parent != null;) {
      if (!parent.paintsChild(child)) return false;
      child = parent;
      parent = parent.parent;
    }
    return true;
  }

  void _moved() {
    // A descent starting in this paint resets the clock, which this paint
    // already follows.
    if (_painting) return;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _motion.addListener(_moved);
    _clearance.lift = this;
  }

  @override
  void detach() {
    _motion.removeListener(_moved);
    if (identical(_clearance.lift, this)) _clearance.lift = null;
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    // Every layout has run by now, the bars' included.
    aim = target();
    _painting = true;
    _motion.follow(aim);
    _painting = false;
    final shift = _motion.pose;
    if (shift != _shift) {
      _shift = shift;
      markNeedsSemanticsUpdate();
    }
    super.paint(context, offset.translate(0, -_shift));
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintOffset(
        offset: Offset(0, -_shift),
        position: position,
        hitTest: (result, position) =>
            child?.hitTest(result, position: position) ?? false,
      );

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    transform.translateByDouble(0, -_shift, 0, 1);
  }
}
