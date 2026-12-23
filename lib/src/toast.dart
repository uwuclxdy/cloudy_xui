// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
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
// line, so it sits over every route. Unlike the web's stack (z 1000 over the
// modal's 540), its toasts never cover a surface the package opens: as a
// modal, a sheet, a drawn alert or a command palette opens, every toast fades
// out on the surface's scrim fade in, and stays out, its life waiting and
// taking no tap, until the last such surface closes, when they fade back in
// on its scrim's fade out; one on an offstage tab holds nothing. A toast
// shown while such a surface leaves on screen joins once it is gone. At most
// three show at a time: a fourth sends the oldest out on its exit. It hangs
// 24px up from the bottom of the safe area plus the keyboard, centred, not
// in the web's bottom-right corner: in a window under 600px wide (Material's
// compact window class) the safe area less 24px on each side, from 600px
// 340px wide; newest last, 8px apart; each toast `CloudyToast.show` adds
// leaves after 5000ms. The web has no floating
// tab bar to clear: here each `CloudyScaffold` hands the stack its tab bar
// (`CloudyToastClearance`), and the stack hangs 24px above the top edge of
// every bar the user can see instead, read off the bars' boxes in the lift's
// paint; a bar keeps its taps under a toast still rising over it. Every move
// of the stack (the lift, a descent, an arrival entering one slot below with
// the whole stack rising together, the toasts above a dismissed one closing
// its gap) starts from the pose on screen at the speed it had, a state change
// (`standard`; `near` under 12px, `far` past it, the Android springs through
// `cloudyMove`), and snaps under reduced motion; the web's stack has no such
// moves.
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
import 'package:flutter/gestures.dart' show GestureBinding;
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
  /// leaves on its own after 5000ms. At most three show at a time: a fourth
  /// sends the oldest out through its exit. While a modal, a sheet, a drawn
  /// alert or a command palette the package opens is up, the toasts' 5000ms
  /// wait and the toasts fade out, taking no tap, until the last such surface
  /// closes; a toast shown while one is up joins unseen, and one shown while
  /// such a surface leaves on screen joins once it is gone. A surface on an
  /// offstage tab holds nothing. Apple's alert holds them the same way until
  /// its reply. Returns the early dismiss, which plays the same
  /// exit; a dismiss before the toast has shown removes it with no exit, and
  /// calling it again, or after the toast has left, does nothing. Called
  /// mid-frame (from a page's `dispose`, say), the show and the dismiss each
  /// act once the frame ends; with such a surface up, the show joins at the
  /// next frame's start.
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
/// The toasts hang centred 24px up from the bottom of the safe area, over the
/// keyboard: in a window under 600px wide they span the safe area less 24px on
/// each side, from 600px they are 340px wide. While the user can see a
/// `CloudyScaffold`'s tab bar, they hang 24px above that bar's top edge
/// instead, so no toast covers its taps: the toasts rise over time to clear a
/// bar, the bar keeping its taps under a toast still rising over it, and
/// descend over time when it goes. Every move starts from where the toasts
/// stand: a newer toast enters one slot below the newest, fading in, while
/// the whole stack rises with it, no two toasts ever overlapping; the toasts
/// above a dismissed one drop to close its gap. Over a tab bar the
/// newcomer's first frames sit over the bar while it still fades in, the
/// bar keeping its taps, and it is clear of the bar before it is opaque. An
/// arrival landing while the stack still lags its place by at least what a
/// lone arrival leaves 48ms into its rise (a burst) catches up in fast
/// steps, up to half a slot a frame, so a newcomer never waits more than
/// about a lone arrival's lag below its place; every other arrival, and a
/// tab bar arriving, moves as a lone arrival does. A toast's own height change
/// (a text size change) moves no toast. Only a painted toast takes a tap.
/// Under reduced motion each move snaps and the fades stay.
///
/// At most three toasts show: a fourth arriving sends the oldest out through
/// its exit. While a modal, a sheet, a drawn alert or a command palette the
/// package opens is up, on any navigator, every toast's 5000ms waits, each
/// keeping what it had left; a surface sitting in an offstage subtree (an
/// offstage tab), covered by a page or not, holds nothing while it is
/// hidden, and its tab's flips fade the toasts on the tint's clock. As the
/// first such surface
/// opens, every toast fades out on its scrim's fade in, from the fade on
/// screen; a toast leaving then still plays its exit. They stay out,
/// painting nothing, taking no tap and out of the semantics tree, whatever
/// opens, closes or is pushed over the surfaces, until the last of them
/// closes; then they fade back in where they rest, on that surface's scrim
/// fade out — keeping, through the hold and the fade back in, the tab-bar
/// clearance the first hold opened with, a clearance change owed while held
/// gliding after. A toast shown while a surface is up joins unseen, its life
/// not started, and with no toast shown before it, fades in at its rest
/// place above the bars seen as the last surface closes; one shown while a
/// surface leaves on screen joins once it is gone.
/// Apple's alert fades them out and back in over `CloudyMotion.tint`, around
/// its reply.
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

  /// The toast's slot in the column, which holds the gap under it.
  final GlobalKey<_SlotState> slot = GlobalKey();

  /// The early dismiss [CloudyToast.show] returns.
  late final VoidCallback dismiss;

  /// Set by the first dismiss or the toast's own leaving, so an early dismiss
  /// that lands before the toast mounts still holds.
  bool dismissed = false;

  /// The toast's slot while attached.
  _RenderSlot? box;

  /// The toast's fade where the stack's running fade started.
  double fadeFrom = 1;

  /// The toast's fade as last painted, where a turn of the fade starts: a
  /// turn mid-frame (a palette reopened in a build) comes after this frame's
  /// tick, which no paint has shown yet, and the scrim turns from its last
  /// built share (measured 2026-11-14).
  double shown = 1;

  /// Whether the toast is in the semantics tree.
  bool inSemantics = true;

  /// What is left of the toast's 5000ms.
  Duration _life = _CloudyToastStackState._life;
  Timer? _timer;

  /// Started by each [live], read once its timer is paused.
  late Stopwatch _since;

  bool _left = false;

  /// Runs out the life left, then dismisses; does nothing while it runs or
  /// once dismissed.
  void live() {
    if (dismissed || _timer != null) return;
    // The binding's sampling clock is the one fake time drives under test.
    _since = GestureBinding.instance.samplingClock.stopwatch()..start();
    _timer = Timer(_life, dismiss);
  }

  /// Holds the life left until the next [live].
  void pause() {
    final timer = _timer;
    if (timer == null) return;
    timer.cancel();
    _timer = null;
    final left = _life - _since.elapsed;
    _life = left.isNegative ? Duration.zero : left;
  }

  /// Ends the life for good.
  void stop() {
    _timer?.cancel();
    _timer = null;
  }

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
    with TickerProviderStateMixin {
  /// ui.js `showToast`: `setTimeout(() => removeToast(t), 5000)`.
  static const Duration _life = Duration(milliseconds: 5000);

  /// The window width where Material's compact window class ends: under it a
  /// toast spans the safe area less [CloudySpace.s6] on each side.
  static const double _compactWidth = 600;

  /// A toast's width from [_compactWidth] up, centred in the safe area; a
  /// safe area too narrow to keep [CloudySpace.s6] beside it narrows it.
  static const double _wideToastWidth = 340;

  /// The most toasts that show at a time.
  static const int _most = 3;

  final List<_Entry> _entries = [];

  /// Toasts shown while a surface leaves on screen, oldest first: each joins
  /// once none does.
  final List<_Entry> _waiting = [];

  /// Every toast shown and not yet gone, joined or not.
  final Set<_Entry> _alive = {};

  /// The holds up now, oldest first.
  final List<CloudyToastHold> _holds = [];

  /// Whether the toasts fade out, or stay out: a surface is open.
  bool _hidden = false;

  /// The toasts' fade toward [_hidden], 0 to 1 on the standard curve, as the
  /// scrim it follows runs; kept under the OS remove-animations flag, as the
  /// scrim's is.
  late final AnimationController _fade =
      AnimationController(
          vsync: this,
          value: 1,
          animationBehavior: AnimationBehavior.preserve,
        )
        ..addListener(() => _column?.markNeedsPaint())
        ..addStatusListener(_onFadeStatus);
  final _Clearance _clearance = _Clearance();

  /// Whether the lift holds the bar clearance the first hold opened with:
  /// set as the first hold opens, kept until the fade back in ends, so no
  /// toast moves onto or off a bar while it fades either way, and a
  /// clearance change owed while held plays its glide after.
  bool _liftFrozen = false;
  // The lift keeps its clock under the OS remove-animations flag: reduced
  // motion snaps it instead, as the toast's own fades are kept.
  late final AnimationController _liftClock = AnimationController(
    vsync: this,
    animationBehavior: AnimationBehavior.preserve,
  );
  late final _Glide _lift = _Glide(_liftClock, _moveFor, catchUp: true);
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

    entry.dismiss = () {
      if (entry.dismissed) return;
      entry
        ..dismissed = true
        ..stop();
      _atFrameEnd(leave);
    };
    _alive.add(entry);
    if (_holds.any((hold) => hold._onScreen)) {
      _joinNextFrame(entry);
    } else {
      entry.live();
      _atFrameEnd(() => _join(entry));
    }
    return entry.dismiss;
  }

  /// Joins [entry] at the next frame's start, once the handler that showed
  /// it has run: a surface the same handler closes reads as leaving by then,
  /// whichever came first.
  void _joinNextFrame(_Entry entry) {
    SchedulerBinding.instance.scheduleFrameCallback((_) => _join(entry));
  }

  void _join(_Entry entry) {
    // Dismissed before it joined: the dismiss already took it out unshown.
    if (entry.dismissed) return;
    if (!mounted) {
      entry.stop();
      _alive.remove(entry);
      entry.leave();
      return;
    }
    if (_holds.any((hold) => hold._delays)) {
      _waiting.add(entry);
      return;
    }
    if (_entries.isEmpty) _lift.unplace();
    // A toast joining while a surface is open stays out with the others.
    entry
      ..fadeFrom = _hidden ? 0 : 1
      ..shown = entry.fadeFrom
      ..inSemantics = !_hidden;
    setState(() => _entries.add(entry));
    final up = [
      for (final shown in _entries)
        if (!shown.dismissed) shown,
    ];
    for (var i = 0; i < up.length - _most; i++) {
      up[i].dismiss();
    }
    _track();
  }

  CloudyToastHold _hold({
    required Duration Function() open,
    required Duration Function() close,
    required bool Function()? leaving,
    required bool onScreen,
  }) {
    final hold = CloudyToastHold._(
      this,
      open: open,
      close: close,
      leaving: leaving,
    ).._onScreen = onScreen;
    _holds.add(hold);
    _holdsChanged(hold);
    return hold;
  }

  void _release(CloudyToastHold hold) {
    if (_holds.remove(hold)) _holdsChanged(hold);
  }

  /// A surface came up or went ([by]): the lives run only while no surface
  /// on screen holds the toasts.
  void _holdsChanged(CloudyToastHold by) => _turn(by, scrim: true);

  /// A hold's surface went off screen or came back ([by]): no scrim moving,
  /// the toasts fade on the tint's clock.
  void _screenTurned(CloudyToastHold by) => _turn(by, scrim: false);

  /// A surface came up, went, or turned toward or away from leaving, or its
  /// route left or came back on screen ([by]): the toasts fade out on its
  /// scrim's fade in as the first opens, and back in on its scrim's fade out
  /// as the last stops being open; a hold that turned with its tab, no scrim
  /// moving, fades them on the tint's clock. The lives run only while no
  /// surface on screen holds the toasts, and the waiting ones join once none
  /// leaves on screen.
  void _turn(CloudyToastHold by, {required bool scrim}) {
    if (!mounted) return;
    final lives = _holds.any((hold) => hold._holdsLife);
    for (final entry in _alive) {
      lives ? entry.pause() : entry.live();
    }
    final open = _holds.any((hold) => hold._counts);
    if (open != _hidden) {
      if (open) {
        // The lift keeps the clearance the first hold opened with until the
        // fade back in ends (_onFadeStatus): no toast moves while it fades.
        _liftFrozen = true;
        _clearance.frozen = true;
      }
      _fadeOver(scrim ? (open ? by._open() : by._close()) : CloudyMotion.tint);
    }
    if (_waiting.isEmpty || _holds.any((hold) => hold._delays)) return;
    final waiting = List.of(_waiting);
    _waiting.clear();
    waiting.forEach(_joinNextFrame);
  }

  /// The fade back in ended: the lift reads the bars again, where a
  /// clearance change owed while held plays its glide.
  void _onFadeStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || _hidden || !_liftFrozen) return;
    _liftFrozen = false;
    _clearance.frozen = false;
    _clearance.markLift();
  }

  /// Turns the fade the other way over [duration], each toast from the fade
  /// on screen.
  void _fadeOver(Duration duration) {
    for (final entry in _entries) {
      entry.fadeFrom = entry.shown;
    }
    _hidden = !_hidden;
    for (final entry in _entries) {
      if (entry.inSemantics == !_hidden) continue;
      entry.inSemantics = !_hidden;
      entry.box?.markNeedsSemanticsUpdate();
    }
    _fade
      ..duration = duration
      ..forward(from: 0);
  }

  /// [entry]'s share of its own paint on screen now: 0 paints nothing and
  /// takes no tap.
  double _opacityOf(_Entry entry) {
    final to = _hidden ? 0.0 : 1.0;
    return entry.fadeFrom +
        (to - entry.fadeFrom) * CloudyMotion.standard.transform(_fade.value);
  }

  _RenderToastLift? get _liftBox => _clearance.lift;

  _RenderToastColumn? get _column {
    final column = _liftBox?.child;
    return column is _RenderToastColumn ? column : null;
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
  /// While a hold freezes the clearance the bars are read again only once
  /// the fade back in ends, so no mark while frozen.
  void _track() {
    if (_tracking) return;
    _tracking = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _tracking = false;
      if (!mounted || _entries.isEmpty) return;
      final box = _liftKey.currentContext?.findRenderObject();
      if (box is _RenderToastLift &&
          box.hasSize &&
          !_liftFrozen &&
          box.target() != box.aim) {
        box.markNeedsPaint();
      }
      _track();
    });
  }

  /// Every move of the stack (a lift, a descent, a toast making room or
  /// closing a gap) is a state change of a position: `standard`, over `near`
  /// under [_nearReach] of travel and `far` (a panel's) past it, on Android
  /// the token's spring; null snaps, under reduced motion here or on the
  /// page.
  CloudyMove? _moveFor(double distance) {
    if (_reduce || _clearance.reduce) return null;
    return cloudyMove(
      _platform,
      distance < _nearReach ? CloudyMotion.near : CloudyMotion.far,
      CloudyMotion.standard,
    );
  }

  void _remove(_Entry entry) {
    entry
      ..dismissed = true
      ..stop();
    _alive.remove(entry);
    _waiting.remove(entry);
    if (mounted) {
      _openGap(entry);
      setState(() => _entries.remove(entry));
    }
    entry.leave();
  }

  /// The toasts [entry] held up drop by its slot as it leaves. They hold
  /// their pose this frame and move over time: on the lift when it was the
  /// newest, else in the gap under the toast above it, which opens by the
  /// slot (and whatever gap the leaving toast still held under it).
  void _openGap(_Entry entry) {
    final index = _entries.indexOf(entry);
    if (index <= 0) return;
    final box = entry.slot.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final slot = box.size.height + CloudySpace.s2;
    final above = _entries[index - 1].slot.currentState?._glide;
    if (index == _entries.length - 1) {
      final open = above?.pose ?? 0;
      above?.unplace();
      _lift.shift(slot + open);
    } else {
      above?.shift(slot + (entry.slot.currentState?._glide.pose ?? 0));
    }
  }

  @override
  void dispose() {
    final up = List.of(_alive);
    for (final entry in up) {
      entry.stop();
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
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final insets = MediaQuery.viewInsetsOf(context);
    // The breakpoint reads the window, never the safe area: insets narrow the
    // slot the toast sits in, not the window class.
    final double slot = math.max(
      0,
      size.width - padding.horizontal - 2 * CloudySpace.s6,
    );
    final width = size.width < _compactWidth
        ? slot
        : math.min(_wideToastWidth, slot);
    // Read here for the stack's moves, which start in a paint.
    _platform = Theme.of(context).platform;
    _reduce = cloudyReduceMotion(context);
    return Stack(
      textDirection: TextDirection.ltr,
      children: [
        _ClearanceScope(
          clearance: _clearance,
          stack: this,
          child: widget.child,
        ),
        if (_entries.isNotEmpty)
          Positioned(
            left: padding.left + CloudySpace.s6 + (slot - width) / 2,
            bottom: CloudySpace.s6 + padding.bottom + insets.bottom,
            width: width,
            child: _ToastLift(
              key: _liftKey,
              clearance: _clearance,
              motion: _lift,
              child: _ToastColumn(
                stack: this,
                lift: _lift,
                children: [
                  for (final entry in _entries)
                    _Slot(
                      key: entry.slot,
                      entry: entry,
                      moveFor: _moveFor,
                      child: CloudyToast(
                        key: entry.key,
                        title: entry.title,
                        message: entry.message,
                        variant: entry.variant,
                        dismissLabel: entry.dismissLabel,
                        onDismiss: () => _remove(entry),
                      ),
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

  /// Whether a mounted bar's page reads reduced motion: an app can set the
  /// flag in a `MediaQuery` below the stack, which the stack cannot read.
  /// The reading leaves the tree with its bar.
  bool get reduce => _bars.any((bar) => bar.reduce);

  /// The stack's lift while a toast is up.
  _RenderToastLift? lift;

  /// Whether the lift keeps the bar clearance the first hold opened with:
  /// no toast moves onto or off a bar while it fades, and a clearance change
  /// owed while held plays its glide once the fade back in ends.
  bool frozen = false;

  void report(_CloudyToastClearanceState bar, {required bool mounted}) {
    mounted ? _bars.add(bar) : _bars.remove(bar);
    markLift();
  }

  /// Repaints the lift in this frame, which reads the bars again: a bar that
  /// counts now starts the toasts' move clear of it from this frame's paint.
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
  const _ClearanceScope({
    required this.clearance,
    required this.stack,
    required super.child,
  });

  final _Clearance clearance;

  /// The stack, which a surface holds the toasts of.
  final _CloudyToastStackState stack;

  @override
  bool updateShouldNotify(_ClearanceScope oldWidget) => false;
}

/// Holds the toasts of the [CloudyToastStack] above [context] until the
/// returned hold's release; null with no stack above. Internal: each surface
/// the package opens takes one while it is up.
///
/// While any hold is up the toasts' lives wait. While any hold is open (not
/// [leaving]) the toasts are out: the hold that opens first fades them out
/// over its [open], its scrim's fade in, and the last to stop being open
/// fades them back in over its [close], its scrim's fade out, each on the
/// standard curve the scrim runs. A toast shown while a hold leaves on
/// screen joins once none does. A hold whose surface sits in an offstage
/// subtree (an `IndexedStack` child, a `Visibility`) counts nothing while it
/// is hidden, its lives and its leaving included: its owner reads
/// `Visibility.of` at the surface, passes the read as [onScreen] and reports
/// each flip ([CloudyToastHold.onScreen]), and the flips fade the toasts on
/// the tint's clock, no scrim moving.
CloudyToastHold? cloudyToastHold(
  BuildContext context, {
  required Duration Function() open,
  required Duration Function() close,
  bool Function()? leaving,
  bool onScreen = true,
}) => context.getInheritedWidgetOfExactType<_ClearanceScope>()?.stack._hold(
  open: open,
  close: close,
  leaving: leaving,
  onScreen: onScreen,
);

/// One surface's hold on the toasts ([cloudyToastHold]). Internal.
final class CloudyToastHold {
  /// Constructs the hold on [_stack].
  // ignore: unnecessary_type_name_in_constructor
  CloudyToastHold._(
    this._stack, {
    required this._open,
    required this._close,
    required bool Function()? leaving,
  }) : _leavingOf = leaving;

  final _CloudyToastStackState _stack;
  final Duration Function() _open;
  final Duration Function() _close;
  final bool Function()? _leavingOf;
  bool _released = false;

  /// Whether the surface is on screen now; false only while its owner
  /// reports it inside an offstage subtree.
  bool _onScreen = true;

  bool get _leaving => _leavingOf?.call() ?? false;

  /// Whether the hold keeps the toasts out now: open, not leaving, and on
  /// screen.
  bool get _counts => !_leaving && _onScreen;

  /// Whether the hold keeps the toasts' lives waiting now: on screen. A
  /// surface's exit plays out its leaving while its route is still on
  /// screen, so the lives wait until its release.
  bool get _holdsLife => _onScreen;

  /// Whether a toast shown now waits for the hold's release: its surface
  /// leaves on screen. One leaving off screen may never end its exit (a
  /// hidden tab's tickers stand still), and the user sees the other tab.
  bool get _delays => _leaving && _onScreen;

  /// The surface may have turned toward or away from leaving.
  void changed() {
    if (!_released) _stack._holdsChanged(this);
  }

  /// The surface left the screen or came back: the hold counts
  /// nothing while it is off, and the toasts fade on the tint's clock, no
  /// scrim moving.
  void onScreen({required bool on}) {
    if (_onScreen == on) return;
    _onScreen = on;
    _stack._screenTurned(this);
  }

  /// Lets the toasts go; once only.
  void release() {
    if (_released) return;
    _released = true;
    _stack._release(this);
  }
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

  /// Whether the bar's page reads reduced motion, as its last build read it.
  bool reduce = false;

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
    reduce = cloudyReduceMotion(context);
    return _BarMark(clearance: _clearance, child: widget.child);
  }
}

/// Marks the lift whenever the bar lays out, so a bar growing, arriving or
/// moved by a layout above it is followed from that frame's paint.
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

/// The travel under which a stack move takes `near`, past it `far`.
const double _nearReach = 12;

/// The mean pace of the longest `near` move: its whole reach over its
/// duration, in px/s.
final double _nearPace = _nearReach / _seconds(CloudyMotion.near);

double _seconds(Duration d) =>
    d.inMicroseconds / Duration.microsecondsPerSecond;

/// Three frames: arrivals this close make a burst. A rise landing while the
/// stack still lags at least what a lone arrival leaves this far into its
/// own rise catches up fast ([_Glide.catchUp]).
const Duration _burst = Duration(milliseconds: 48);

/// One offset the stack moves over time: the lift (the whole column's rise
/// over the shown tab bars and the room an arrival needs, or the drop a
/// newest toast leaving leaves), or the gap under one toast while it closes.
/// Each move starts from the pose on screen on [_clock]. A new target
/// mid-move joins the running move on its clock, its added travel eased in
/// from rest over the clock left, while that clock left holds the added
/// travel at the longest `near` move's mean pace or slower; past that, and
/// for a [shift], a fresh move starts from the pose at the speed it had
/// (turning without a stop when the target lies behind it), so a late
/// target never crowds its travel into the last frames, and never runs
/// faster than a lone move of the change that started it, but in a burst of
/// arrivals ([catchUp]).
final class _Glide extends ChangeNotifier {
  /// Constructs the glide on [_clock], timing each move by [_moveFor].
  // ignore: unnecessary_type_name_in_constructor
  _Glide(this._clock, this._moveFor, {this.catchUp = false}) {
    _clock.addListener(notifyListeners);
  }

  final AnimationController _clock;
  final CloudyMove? Function(double distance) _moveFor;

  /// Whether a [shift] rising while the pose still lags its target by at
  /// least what a lone move of that shift leaves [_burst] in catches up on the
  /// shortest move's timing, past the cap: the lift's, so a burst of
  /// arrivals queues no more than about a lone arrival's lag of newcomers
  /// below the stack's edge. A [follow] (a tab bar arriving) never does.
  final bool catchUp;
  double _from = 0;

  /// Where the move's clock started it heading.
  double _base = 0;

  /// Where the move ends: [_base] plus every joined travel.
  double _to = 0;

  /// Each travel a later target added mid-move, with the clock's value it
  /// joined at.
  final List<({double travel, double at})> _joined = [];

  /// The share of [_curve] the move entered at: 0 from rest; past 0 when the
  /// pose was already moving toward the target, where the curve runs at that
  /// speed.
  double _entry = 0;

  /// A speed away from the target the move started with, in px over its
  /// whole clock: it carries on along [_carry], fading out, while the curve
  /// starts from rest.
  double _turn = 0;
  Curve _curve = CloudyMotion.standard;
  bool _placed = false;

  /// Whether the running move is a burst's catch-up ([_bursting]).
  bool _rushing = false;

  /// The offset on screen.
  double get pose => _at(_clock.value, _curve.transform);

  /// Whether a pose is placed: the next [follow] before the first pose, or
  /// after [unplace], holds the target where it stands.
  bool get placed => _placed;

  /// The offset at clock [t], reading the curve through [share].
  double _at(double t, double Function(double) share) {
    final start = share(_entry);
    final run = (share(_entry + t * (1 - _entry)) - start) / (1 - start);
    var offset = _from + (_base - _from) * run + _turn * _carry(t);
    for (final (:travel, :at) in _joined) {
      if (t > at) offset += travel * share((t - at) / (1 - at));
    }
    return offset;
  }

  /// 0 at both ends of the clock, slope 1 at its start and 0 at its end.
  static double _carry(double t) => t * (1 - t) * (1 - t);

  /// The pose's speed now, in px/s; 0 at rest. Read through [_exact]: a
  /// difference over `Cubic.transform` reads its search's noise.
  double get _speed {
    if (!_clock.isAnimating) return 0;
    const h = 1e-4;
    final t = _clock.value;
    final double a = math.max(0, t - h);
    final double b = math.min(1, t + h);
    double share(double s) => _exact(_curve, s);
    return (_at(b, share) - _at(a, share)) /
        (b - a) /
        _seconds(_clock.duration!);
  }

  /// [curve] at [s]. A [Cubic]'s own `transform` stops its search within
  /// 1e-3 of the share, a slope's step a thousand times finer, so a cubic is
  /// solved here to the double's precision; every other curve the stack
  /// moves on (the springs) is closed-form already.
  static double _exact(Curve curve, double s) {
    if (curve is! Cubic) return curve.transform(s);
    double bezier(double p1, double p2, double t) =>
        3 * p1 * (1 - t) * (1 - t) * t + 3 * p2 * (1 - t) * t * t + t * t * t;
    var low = 0.0;
    var high = 1.0;
    for (var i = 0; i < 52; i++) {
      final mid = (low + high) / 2;
      bezier(curve.a, curve.c, mid) < s ? low = mid : high = mid;
    }
    return bezier(curve.b, curve.d, (low + high) / 2);
  }

  /// Forgets the pose: the next toast up shows where it belongs.
  void unplace() {
    _clock.stop();
    _placed = false;
  }

  /// Follows [target], the offset this frame's layout asks for.
  void follow(double target) {
    if (!_placed) return _hold(target);
    if (target == _to) return;
    if (_clock.isAnimating && _join(target)) return;
    _start(pose, target, step: (target - _to).abs());
  }

  /// Moves the pose on screen by [by] at once, keeping the target: the
  /// layout under it moved by the opposite, so what the user sees holds
  /// still, then moves over time to the target. Does nothing before the
  /// first pose is placed.
  void shift(double by) {
    if (!_placed || by == 0) return;
    _start(pose + by, _to, step: by.abs(), rush: _bursting(by));
  }

  /// Whether a [catchUp] glide's rise by [by] lands while the pose still
  /// lags its target, the way it rises, by at least what a lone move of [by]
  /// leaves [_burst] in: an arrival [_burst] or less after a lone one, a
  /// burst, not the tail of one. Both read through [_exact], so an arrival
  /// exactly [_burst] after a lone one compares equal lags. Once a burst's
  /// catch-up runs, a rise landing on it keeps catching up: the catch-up
  /// itself leaves less than that lag, and dropping back to the capped pace
  /// would let the next arrival pile up again.
  bool _bursting(double by) {
    if (!catchUp || by >= 0 || !_clock.isAnimating) return false;
    if (_rushing) return true;
    final lone = _moveFor(by.abs());
    if (lone == null) return false;
    final left =
        1 - _exact(lone.move, _seconds(_burst) / _seconds(lone.duration));
    final lag = _to - _at(_clock.value, (s) => _exact(_curve, s));
    return lag >= by.abs() * left * (1 - 1e-9);
  }

  /// A fresh move from [from] to [target] at the speed the pose has now,
  /// after a change that added [step] of travel. A speed toward the target
  /// enters the curve where it runs at that speed; one away from it carries
  /// on along [_carry] while the curve starts from rest, so the move turns
  /// without a stop. The move never runs faster than a lone move of [step]
  /// on the same token does at its fastest (nor slower than the speed it
  /// has): a batch of changes, travel piling up, stretches the clock. A
  /// [rush] (a burst of arrivals, [_bursting]) is not held to that: it
  /// catches up on the shortest move's timing.
  void _start(
    double from,
    double target, {
    required double step,
    bool rush = false,
  }) {
    final travel = target - from;
    final move = _moveFor(rush ? 0 : travel.abs());
    if (move == null) return _hold(target);
    final speed = _speed;
    final curve = move.move;
    final toward = speed * travel > 0;
    var length = _seconds(move.duration);
    var entry = toward ? _entryFor(curve, length, travel, speed) : 0.0;
    final cap = rush
        ? double.infinity
        : math.max(step * _steepest(curve, 0) / length, speed.abs());
    for (var i = 0; i < 6; i++) {
      final peak =
          travel.abs() *
          _steepest(curve, entry) /
          ((1 - _exact(curve, entry)) * length);
      if (peak <= cap * (1 + 1e-9)) break;
      length *= peak / cap;
      if (toward) entry = _entryFor(curve, length, travel, speed);
    }
    final seconds = length * (1 - entry);
    if (seconds < 1e-3) return _hold(target);
    _joined.clear();
    _curve = curve;
    _entry = entry;
    _turn = toward ? 0 : speed * seconds;
    _rushing = rush;
    _from = from;
    _base = _to = target;
    _clock
      ..duration = Duration(microseconds: (seconds * 1e6).round())
      ..forward(from: 0);
  }

  /// [curve]'s slope at [s], over its share.
  static double _slope(Curve curve, double s) {
    const h = 1e-4;
    final double a = math.max(0, s - h);
    final double b = math.min(1, s + h);
    return (_exact(curve, b) - _exact(curve, a)) / (b - a);
  }

  /// [curve]'s steepest slope from share [from] on.
  static double _steepest(Curve curve, double from) {
    var steepest = _slope(curve, from);
    const steps = 64;
    for (var i = (from * steps).ceil(); i < steps; i++) {
      steepest = math.max(steepest, _slope(curve, i / steps));
    }
    return steepest;
  }

  /// Where on [curve], run over [length] seconds, a move of [travel] already
  /// runs at [speed] (px/s, toward the target): the share `s` where the
  /// curve's slope over the share left, `c'(s) / (1 - c(s))`, meets the
  /// speed over the travel per clock; the first such share before the curve
  /// first reaches its end, which a spring and the standard cubic both
  /// have, the ratio rising without bound toward it.
  static double _entryFor(
    Curve curve,
    double length,
    double travel,
    double speed,
  ) {
    final want = speed * length / travel;
    double excess(double s) => _slope(curve, s) - want * (1 - _exact(curve, s));

    const steps = 64;
    var below = 0.0;
    for (var i = 1; i < steps; i++) {
      final s = i / steps;
      if (_exact(curve, s) >= 1) break;
      if (excess(s) >= 0) {
        var above = s;
        for (var j = 0; j < 24; j++) {
          final mid = (below + above) / 2;
          excess(mid) >= 0 ? above = mid : below = mid;
        }
        return above;
      }
      below = s;
    }
    return below;
  }

  /// Adds the travel to [target] to the running move, ending on its clock,
  /// when the clock left holds it at the longest `near` move's mean pace.
  bool _join(double target) {
    final t = _clock.value;
    final travel = target - _to;
    final left = (1 - t) * _seconds(_clock.duration!);
    if (t >= 1 || travel.abs() > _nearPace * left) return false;
    _joined.add((travel: travel, at: t));
    _to = target;
    return true;
  }

  void _hold(double offset) {
    _clock.stop();
    _joined.clear();
    _from = _base = _to = offset;
    _entry = 0;
    _turn = 0;
    _rushing = false;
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
  final _Glide motion;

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
  final _Glide _motion;

  /// The lift as last painted, which hit tests and semantics follow.
  double _shift = 0;

  /// The target the last paint followed.
  double aim = 0;

  /// Each counted bar's box on screen, as [target] last read it.
  List<Rect> _bars = const [];

  bool _painting = false;

  /// Whether a toast has painted at the pose since it was placed.
  bool _seen = false;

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
    final bars = <Rect>[];
    for (final bar in _clearance.boxes) {
      if (!_painted(bar)) continue;
      final rect = MatrixUtils.transformRect(
        bar.getTransformTo(null),
        Offset.zero & bar.size,
      );
      if (!rect.isFinite || !rect.overlaps(screen)) continue;
      bars.add(rect);
      lift = math.max(lift, bottom - (rect.top - CloudySpace.s6));
    }
    _bars = bars;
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
    // A move starting in this paint resets the clock, which this paint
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
    // Every layout has run by now, the bars' included. While a hold freezes
    // the clearance (_Clearance.frozen), the bars are read again only once
    // the fade back in ends, so no toast moves onto or off a bar while it
    // fades. A pose no toast has painted at yet holds nothing the user saw:
    // under the freeze it follows the bars each paint, snapping, until a
    // toast paints, so toasts that joined while held fade in above the bars
    // seen as the hold ends.
    if (!_motion.placed) _seen = false;
    if (_clearance.frozen && !_seen) _motion.unplace();
    if (!_clearance.frozen || !_motion.placed) {
      aim = target();
    }
    _painting = true;
    _motion.follow(aim);
    _painting = false;
    final shift = _motion.pose;
    if (shift != _shift) {
      _shift = shift;
      markNeedsSemanticsUpdate();
    }
    super.paint(context, offset.translate(0, -_shift));
    if (child case _RenderToastColumn(painted: true)) _seen = true;
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    // A toast still rising over a shown bar leaves the bar its taps.
    final spot = localToGlobal(position);
    if (_bars.any((bar) => bar.contains(spot))) return false;
    return result.addWithPaintOffset(
      offset: Offset(0, -_shift),
      position: position,
      hitTest: (result, position) =>
          child?.hitTest(result, position: position) ?? false,
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    transform.translateByDouble(0, -_shift, 0, 1);
  }
}

/// One toast in the stack's column, holding the glide of the gap under it:
/// when a toast below it leaves, the gap opens by that toast's slot and
/// closes over time, the toasts above dropping with it.
class _Slot extends StatefulWidget {
  /// Constructs the slot.
  // ignore: unnecessary_type_name_in_constructor
  const _Slot({
    required this.entry,
    required this.moveFor,
    required this.child,
    super.key,
  });

  /// The toast's record.
  final _Entry entry;

  /// The stack's timing for a move of a distance.
  final CloudyMove? Function(double distance) moveFor;

  /// The toast.
  final Widget child;

  @override
  State<_Slot> createState() => _SlotState();
}

class _SlotState extends State<_Slot> with SingleTickerProviderStateMixin {
  // As the lift's: the moves keep their clock under the OS remove-animations
  // flag, and reduced motion snaps them instead.
  late final AnimationController _clock = AnimationController(
    vsync: this,
    animationBehavior: AnimationBehavior.preserve,
  );
  late final _Glide _glide = _Glide(_clock, (d) => widget.moveFor(d));

  @override
  void dispose() {
    _glide.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _SlotBox(glide: _glide, entry: widget.entry, child: widget.child);
}

/// Hands the [_ToastColumn] its slot's gap glide and the toast's record.
class _SlotBox extends SingleChildRenderObjectWidget {
  /// Constructs the slot's box.
  // ignore: unnecessary_type_name_in_constructor
  const _SlotBox({
    required this.glide,
    required this.entry,
    required super.child,
  });

  final _Glide glide;
  final _Entry entry;

  @override
  _RenderSlot createRenderObject(BuildContext context) =>
      _RenderSlot(glide, entry);
}

class _RenderSlot extends RenderProxyBox {
  /// Constructs the slot's render object on its [glide].
  // ignore: unnecessary_type_name_in_constructor
  _RenderSlot(this.glide, this.entry);

  /// The space this toast's gap holds past 8px while it closes.
  final _Glide glide;

  /// The toast's record: its fade, whether it is in the semantics tree.
  final _Entry entry;

  // Out of the semantics tree while a surface holds the toasts out, as the
  // page under the surface is.
  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (entry.inSemantics) super.visitChildrenForSemantics(visitor);
  }

  void _moved() {
    final column = parent;
    if (column is _RenderToastColumn && column._painting) return;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    glide.addListener(_moved);
    entry.box = this;
  }

  @override
  void detach() {
    glide.removeListener(_moved);
    if (identical(entry.box, this)) entry.box = null;
    super.detach();
  }
}

/// The stack's column: the toasts oldest first, 8px apart, each painted
/// where its moves stand. A toast's own height change moves no toast: only
/// a toast joining or leaving starts a move. An arrival is one column move
/// on the lift, the newcomer entering one slot below the edge and every
/// toast rising together; a leaving is the stack's (`_openGap`). Only a
/// painted toast takes a tap: the gaps and the column's own box beside them
/// stay the page's.
class _ToastColumn extends MultiChildRenderObjectWidget {
  /// Constructs the column on the stack's [lift].
  // ignore: unnecessary_type_name_in_constructor
  const _ToastColumn({
    required this.stack,
    required this.lift,
    required super.children,
  });

  final _CloudyToastStackState stack;
  final _Glide lift;

  @override
  _RenderToastColumn createRenderObject(BuildContext context) =>
      _RenderToastColumn(lift, stack);
}

class _ToastColumnData extends ContainerBoxParentData<RenderBox> {
  /// Unlaid until the column's first layout with it.
  bool fresh = true;

  /// How far above its laid-out place the toast was last painted.
  double raise = 0;
}

class _RenderToastColumn extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _ToastColumnData> {
  /// Constructs the column on the stack's [_lift].
  // ignore: unnecessary_type_name_in_constructor
  _RenderToastColumn(this._lift, this._stack);

  final _Glide _lift;

  /// The stack, which holds each toast's fade.
  final _CloudyToastStackState _stack;

  static _Entry _entryOf(RenderBox child) => (child as _RenderSlot).entry;

  bool _painting = false;

  /// Whether the last paint painted a toast.
  bool painted = false;

  static const double _gap = CloudySpace.s2;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ToastColumnData) {
      child.parentData = _ToastColumnData();
    }
  }

  _ToastColumnData _data(RenderBox child) =>
      child.parentData! as _ToastColumnData;

  /// The gap glide under [child], or null for a child holding none.
  static _Glide? _gapOf(RenderBox? child) =>
      child is _RenderSlot ? child.glide : null;

  /// The toasts' total height, each sized by [height], 8px apart.
  double _height(double Function(RenderBox child) height) {
    var total = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      total += height(child) + (childAfter(child) == null ? 0 : _gap);
    }
    return total;
  }

  /// The widest toast by [width].
  double _width(double Function(RenderBox child) width) {
    var widest = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      widest = math.max(widest, width(child));
    }
    return widest;
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _width((child) => child.getMinIntrinsicWidth(double.infinity));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _width((child) => child.getMaxIntrinsicWidth(double.infinity));

  @override
  double computeMinIntrinsicHeight(double width) =>
      _height((child) => child.getMinIntrinsicHeight(width));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _height((child) => child.getMaxIntrinsicHeight(width));

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final width = constraints.maxWidth;
    final each = BoxConstraints(minWidth: width, maxWidth: width);
    return constraints.constrain(
      Size(width, _height((child) => child.getDryLayout(each).height)),
    );
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final each = BoxConstraints(minWidth: width, maxWidth: width);
    var y = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      child.layout(each, parentUsesSize: true);
      _data(child).offset = Offset(0, y);
      y += child.size.height + _gap;
    }
    size = constraints.constrain(Size(width, math.max(0, y - _gap)));
    // The newcomers take the bottom slots and lift the column's layout by
    // them: the column holds its pose, so they start that much lower.
    var room = 0.0;
    var child = lastChild;
    while (child != null && _data(child).fresh) {
      room += child.size.height + _gap;
      _data(child).fresh = false;
      child = childBefore(child);
    }
    if (child != null) _lift.shift(-room);
    for (; child != null; child = childBefore(child)) {
      _data(child).fresh = false;
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    // Each toast's raise sums the gaps under it, so it is read newest first;
    // the toasts paint oldest first, as a `Column` and the web's DOM order
    // do, so a toast's float shadow falls behind the newer toast under it.
    _painting = true;
    var raise = 0.0;
    var moved = false;
    for (var child = lastChild; child != null; child = childBefore(child)) {
      if (childAfter(child) != null) {
        final gap = _gapOf(child);
        gap?.follow(0);
        raise += gap?.pose ?? 0;
      }
      final data = _data(child);
      if (data.raise != raise) {
        data.raise = raise;
        moved = true;
      }
    }
    _painting = false;
    painted = false;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final entry = _entryOf(child);
      final opacity = entry.shown = _stack._opacityOf(entry);
      if (opacity <= 0) continue;
      painted = true;
      final data = _data(child);
      final at = offset + data.offset.translate(0, -data.raise);
      final toast = child;
      if (opacity >= 1) {
        context.paintChild(toast, at);
      } else {
        context.pushOpacity(
          at,
          Color.getAlphaFromOpacity(opacity),
          (context, offset) => context.paintChild(toast, offset),
        );
      }
    }
    if (moved) markNeedsSemanticsUpdate();
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    // No check against the column's own box: a toast mid-move paints past
    // it and still takes its taps. Newest first, the reverse of the paint:
    // the toast painted on top takes the tap; a toast faded out takes none.
    for (var child = lastChild; child != null; child = childBefore(child)) {
      if (_stack._opacityOf(_entryOf(child)) <= 0) continue;
      final data = _data(child);
      final hit = result.addWithPaintOffset(
        offset: data.offset.translate(0, -data.raise),
        position: position,
        hitTest: (result, position) =>
            child!.hitTest(result, position: position),
      );
      if (hit) {
        result.add(BoxHitTestEntry(this, position));
        return true;
      }
    }
    return false;
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final data = _data(child);
    transform.translateByDouble(
      data.offset.dx,
      data.offset.dy - data.raise,
      0,
      1,
    );
  }
}
