// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// CloudyToast: a short message that rises out from behind the block at the
// bottom of the page, floats over it for some seconds and goes back.
// CloudyToastStack holds them over every page: who comes, how long each stays
// and what sends it away stand here; its look is in toast_capsule.dart, its
// movement in toast_places.dart.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/glass.dart' show cloudyRunAppCallback;
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/toast_capsule.dart';
import 'package:cloudy_xui/src/toast_edge.dart';
import 'package:cloudy_xui/src/toast_hold.dart';
import 'package:cloudy_xui/src/toast_places.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/gestures.dart' show DragStartBehavior, GestureBinding;
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart'
    show CustomSemanticsAction, SemanticsRole;
import 'package:flutter/services.dart' show KeyDownEvent, LogicalKeyboardKey;
import 'package:material_ui/material_ui.dart';

export 'package:cloudy_xui/src/toast_edge.dart' show CloudyToastClearance;
export 'package:cloudy_xui/src/toast_hold.dart'
    show CloudyToastHold, cloudyToastHold;

/// What a toast says by its ground, before a word of it is read.
enum CloudyToastVariant {
  /// Something to know.
  info,

  /// Something has worked.
  success,

  /// Something to look at.
  warning,

  /// Something has failed.
  danger,
}

/// The tones of a toast of [variant]: one step over those of the blocks on a
/// page, or it could not be told from a row of its own tone under it.
CloudyToastTone cloudyToastTone(CloudyPalette p, CloudyToastVariant variant) {
  CloudyToastTone on(Color ground, Color toward, double step, Color sign) {
    final button = CloudyMix.tint(toward, step, ground, p);
    return (
      ground: ground,
      button: button,
      up: CloudyMix.tint(toward, step, button, p),
      sign: sign,
    );
  }

  CloudyToastTone status(Color quiet, Color status) =>
      on(CloudyMix.tint(status, 0.1, quiet, p), status, 0.1, status);

  return switch (variant) {
    CloudyToastVariant.info => on(p.said, p.ink, 0.08, p.text3),
    CloudyToastVariant.success => status(p.successQuiet, p.success),
    CloudyToastVariant.warning => status(p.warningQuiet, p.warning),
    CloudyToastVariant.danger => status(p.dangerQuiet, p.danger),
  };
}

const Map<CloudyToastVariant, CloudyIcons> _signs = {
  CloudyToastVariant.success: CloudyIcons.check,
  CloudyToastVariant.warning: CloudyIcons.warning,
  CloudyToastVariant.danger: CloudyIcons.error,
};

/// The one thing a toast offers to do: "Undo", "Try again".
@immutable
class CloudyToastAction {
  /// A button that says [label].
  const CloudyToastAction({required this.label, required this.onPressed});

  /// One or two words, sentence case.
  final String label;

  /// Runs on a press; the toast leaves with it.
  final VoidCallback onPressed;
}

/// A short message about what has just happened, or about what still runs.
///
/// ```dart
/// MaterialApp(
///   builder: (context, child) => CloudyToastStack(child: child!),
///   home: const HomePage(),
/// );
/// CloudyToast.show(
///   context,
///   title: 'Session deleted',
///   action: CloudyToastAction(label: 'Undo', onPressed: bringBack),
/// );
/// ```
///
/// Something that runs turns into its result in place when both have the same
/// `id`:
///
/// ```dart
/// CloudyToast.show(
///   context,
///   id: 'files',
///   title: 'Sending 3 files',
///   running: true,
///   stays: true,
/// );
/// // once they are there
/// CloudyToast.show(
///   context,
///   id: 'files',
///   title: '3 files sent',
///   variant: CloudyToastVariant.success,
/// );
/// ```
///
/// What a person must not miss is no toast: it goes by itself.
///
/// The widget is the look alone, for a page that wants to show one where it
/// stands: it is as wide as its words, at most as wide as its place. It neither
/// comes nor goes, and turns into other words when it gets some.
class CloudyToast extends StatelessWidget {
  /// Constructs a [CloudyToast].
  const CloudyToast({
    required this.title,
    super.key,
    this.message,
    this.variant = CloudyToastVariant.info,
    this.icon,
    this.action,
    this.running = false,
    this.onDismiss,
    this.dismissLabel = 'Dismiss',
  }) : _show = null,
       _mostLines = null;

  const CloudyToast._up({
    required this.title,
    required this.message,
    required this.variant,
    required this.icon,
    required this.action,
    required this.running,
    required this.onDismiss,
    required this.dismissLabel,
    required this._show,
    required this._mostLines,
  });

  final CloudyToastShow? _show;
  final int? _mostLines;

  /// What happened.
  final String title;

  /// More on it, on a line of its own; null for none.
  final String? message;

  /// The level: the ground and the sign.
  final CloudyToastVariant variant;

  /// The sign before the words. Null is the [variant]'s own, which
  /// [CloudyToastVariant.info] has none of.
  final Widget? icon;

  /// What it offers to do; null for nothing.
  final CloudyToastAction? action;

  /// Whether it speaks of something that still runs: the three dots of a
  /// `CloudySpinner` stand in the place of the sign.
  final bool running;

  /// Runs when a screen reader's dismiss asks for it. Null offers none.
  final VoidCallback? onDismiss;

  /// The name a screen reader has for [onDismiss] where the system has none of
  /// its own.
  final String dismissLabel;

  /// Adds a toast to the [CloudyToastStack] above [context], under those that
  /// are there. It leaves by itself after [CloudyMotion.told], or after
  /// [CloudyMotion.offered] with an [action]; with [stays] only when the
  /// returned callback runs or a finger pushes it off to the side, for as long
  /// as something is [running]. At most three show at a time, and no more than
  /// the screen has room for: one more sends the oldest away.
  ///
  /// Its time waits while a finger is on it or its button has the keyboard's
  /// focus, in which Escape sends it away.
  ///
  /// With an [id], a call while one of the same [id] is up turns that one into
  /// the new words where it stands, with their whole time; the dismiss the
  /// earlier call returned then does nothing any more. The same words again
  /// wake the toast that is there: it starts its time anew and nods, and no
  /// second one comes. Its action is the newest call's either way, and the
  /// [onLeave] of each call runs once the toast is gone.
  ///
  /// While a dialog, a sheet or an alert the package opens
  /// is up, the toasts are out of sight and their time waits. One shown
  /// meanwhile comes once the last of them is gone. A surface on a tab nobody
  /// sees holds nothing.
  ///
  /// Returns the early dismiss. Before the toast has shown it takes it out
  /// unseen, and calling it again, or after the toast has left, does nothing.
  /// Called in the middle of a frame (from a page's `dispose`, say), the show
  /// and the dismiss each act once the frame ends.
  ///
  /// [onLeave] runs once, when the toast is gone: after its way out, whatever
  /// sent it away; inside the dismiss for a toast that never showed; and right
  /// after the frame that removes the stack, for a toast still up then. What it
  /// throws is reported to [FlutterError.onError], never thrown on.
  static VoidCallback show(
    BuildContext context, {
    required String title,
    String? message,
    CloudyToastVariant variant = CloudyToastVariant.info,
    Widget? icon,
    CloudyToastAction? action,
    Object? id,
    bool stays = false,
    bool running = false,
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
      _Message(
        title: title,
        message: message,
        variant: variant,
        icon: icon,
        actionLabel: action?.label,
        stays: stays,
        running: running,
        dismissLabel: dismissLabel,
      ),
      id: id,
      action: action?.onPressed,
      onLeave: onLeave,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final dismiss = onDismiss;
    final sign = _signs[variant];
    // Android names a reader's dismiss itself. Elsewhere it is a gesture, and
    // stands among the actions only by a name.
    final names =
        dismiss != null && Theme.of(context).platform != TargetPlatform.android;
    return Semantics(
      container: true,
      role: SemanticsRole.status,
      onDismiss: dismiss,
      customSemanticsActions: names
          ? {CustomSemanticsAction(label: dismissLabel): dismiss}
          : null,
      child: Semantics(
        container: true,
        liveRegion: true,
        // The stack lies over the navigator, with no page's Material round it.
        child: DefaultTextStyle(
          key: const ValueKey('cloudyToastBody'),
          style: CloudyType.reading.copyWith(color: p.text),
          child: CloudyToastCapsule(
            words: CloudyToastWords(
              title: title,
              message: message,
              sign: icon ?? (sign == null ? null : CloudyIcon(sign)),
              running: running,
              action: action?.label,
              tone: cloudyToastTone(p, variant),
            ),
            onAction: action?.onPressed,
            show: _show,
            mostLines: _mostLines,
          ),
        ),
      ),
    );
  }
}

/// The toasts of an app, installed once above the navigator:
///
/// ```dart
/// MaterialApp(builder: (context, child) => CloudyToastStack(child: child!))
/// ```
///
/// They stand in the middle of the page's column, over the block at the bottom:
/// a `CloudyScreen`'s foot, a typing box, the tabs of a `CloudyScaffold`,
/// whichever the person sees. They come out from behind it, ride on it when it
/// grows or the keyboard lifts it, and glide over when another page brings
/// another block. With none there they come from the screen's lower edge, or
/// the keyboard's.
///
/// The page keeps every touch beside a toast, and the block those on it. Under
/// reduced motion each stands in its place at once and fades.
class CloudyToastStack extends StatefulWidget {
  /// Constructs a [CloudyToastStack].
  const CloudyToastStack({required this.child, super.key});

  /// The app under the stack.
  final Widget child;

  @override
  State<CloudyToastStack> createState() => _CloudyToastStackState();
}

/// What a toast says and how long it does: two that agree in it are the same.
@immutable
class _Message {
  const _Message({
    required this.title,
    required this.message,
    required this.variant,
    required this.icon,
    required this.actionLabel,
    required this.stays,
    required this.running,
    required this.dismissLabel,
  });

  final String title;
  final String? message;
  final CloudyToastVariant variant;
  final Widget? icon;
  final String? actionLabel;
  final bool stays;
  final bool running;
  final String dismissLabel;

  /// How long it stays; null until something takes it away.
  Duration? get life => stays
      ? null
      : actionLabel == null
      ? CloudyMotion.told
      : CloudyMotion.offered;

  // Not its icon: an app may build that anew for every call.
  @override
  bool operator ==(Object other) =>
      other is _Message &&
      other.title == title &&
      other.message == message &&
      other.variant == variant &&
      other.actionLabel == actionLabel &&
      other.stays == stays &&
      other.running == running;

  @override
  int get hashCode =>
      Object.hash(title, message, variant, actionLabel, stays, running);
}

/// The time a toast has, which can wait.
class _Life {
  _Life(this._left, this._end);

  final VoidCallback _end;

  /// What is left; null for one that stays.
  Duration? _left;
  Timer? _timer;
  late Stopwatch _since;

  /// Runs, or waits with what is left.
  void run({required bool on}) {
    final left = _left;
    if (left == null || on == (_timer != null)) return;
    if (on) {
      // The binding's sampling clock is the one fake time drives under test.
      _since = GestureBinding.instance.samplingClock.stopwatch()..start();
      _timer = Timer(left, _end);
    } else {
      stop();
      final now = left - _since.elapsed;
      _left = now.isNegative ? Duration.zero : now;
    }
  }

  /// Begins anew with [life].
  void renew(Duration? life) {
    stop();
    _left = life;
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }
}

/// One toast from its call until it is gone.
class _Up {
  _Up(this.message, {required this.id, required this.place});

  _Message message;
  final Object? id;
  final CloudyToastPlace place;
  final GlobalKey key = GlobalKey();

  late final _Life life;

  /// What its button does: the newest call's.
  VoidCallback? action;

  /// How often it has turned into something else.
  int turns = 0;

  /// Whether it stands among the others, seen or not.
  bool joined = false;
  bool dismissed = false;

  /// Whether a finger is on it, or the focus in it.
  bool touched = false;
  bool focused = false;

  final List<VoidCallback> onLeave = [];

  /// Tells its callers that it is gone. Each throw is the app's own and stops
  /// none of the others.
  void left() {
    for (final callback in onLeave) {
      cloudyRunAppCallback(
        'while running a CloudyToast.show onLeave',
        callback,
      );
    }
    onLeave.clear();
  }
}

class _CloudyToastStackState extends State<CloudyToastStack>
    with TickerProviderStateMixin {
  /// The most that show at a time.
  static const int _most = 3;

  /// Every toast from its call until it is gone, in the order of the calls.
  final List<_Up> _all = [];

  late final CloudyToastHolds _holds = CloudyToastHolds(_turn);
  final CloudyToastEdges _edges = CloudyToastEdges();
  final GlobalKey _places = GlobalKey();

  bool _hidden = false;

  /// How much of them is in sight: they fade while a surface is open.
  late final CloudyGlide _sight = CloudyGlide(vsync: this, value: 1);

  List<_Up> get _joined => [
    for (final up in _all)
      if (up.joined) up,
  ];

  // ---- who comes and goes ----

  VoidCallback _add(
    _Message message, {
    required Object? id,
    required VoidCallback? action,
    required VoidCallback? onLeave,
  }) {
    final there = _all
        .where(
          (up) =>
              !up.dismissed &&
              (id == null ? up.message == message : up.id == id),
        )
        .firstOrNull;
    final up = (there ?? _new(message, id))..action = action;
    if (onLeave != null) up.onLeave.add(onLeave);
    if (there == null) {
      _all.add(up);
      _atFrameEnd(_come);
    } else {
      final same = there.message == message;
      if (!same) up.turns++;
      up
        ..message = message
        ..life.renew(message.life);
      _clock(up);
      _atFrameEnd(() {
        if (!mounted || up.dismissed || !up.joined) return;
        if (same) return up.place.nod(context);
        setState(() {});
      });
    }
    final turn = up.turns;
    return () {
      if (up.turns == turn) _dismiss(up);
    };
  }

  _Up _new(_Message message, Object? id) {
    late final _Up up;
    up = _Up(message, id: id, place: CloudyToastPlace(this, () => _moved(up)));
    return up..life = _Life(message.life, () => _dismiss(up));
  }

  /// Lets those that wait come, once no surface is up.
  void _come() {
    if (!mounted || _holds.wait) return;
    final coming = [
      for (final up in _all)
        if (!up.joined) up,
    ];
    if (coming.isEmpty) return;
    for (final up in _joined) {
      if (up.dismissed) up.place.fade();
    }
    final here = _joined.isEmpty;
    setState(() {
      for (final up in coming) {
        up.joined = true;
      }
    });
    if (here) _watch();
    for (final up in coming) {
      up.place.come(context);
      _clock(up);
    }
    _shed(_most);
  }

  /// Sends the oldest away until [most] are left.
  void _shed(int most) {
    final up = [
      for (final up in _joined)
        if (!up.dismissed) up,
    ];
    for (var i = 0; i < up.length - most; i++) {
      _dismiss(up[i]);
    }
  }

  void _dismiss(_Up up) {
    if (up.dismissed) return;
    up
      ..dismissed = true
      ..life.stop();
    _atFrameEnd(() {
      if (!mounted || !_all.contains(up)) return;
      // Nobody has seen it: it goes without a way out.
      if (!up.place.seen) return _remove(up);
      up.place.leave(context, under: !identical(up, _joined.last));
      setState(() {});
      _moved(up);
    });
  }

  void _moved(_Up up) {
    _box?.markNeedsPaint();
    // The clock that moved it still counts this step out.
    if (up.place.gone) scheduleMicrotask(() => _remove(up));
  }

  void _remove(_Up up) {
    // The stack went first, and took every toast along.
    if (!mounted || !_all.contains(up)) return;
    setState(() => _all.remove(up));
    up
      ..place.dispose()
      ..left();
  }

  // ---- what holds them ----

  void _turn() {
    if (!mounted) return;
    _all.forEach(_clock);
    final hidden = _holds.hide;
    if (hidden != _hidden) {
      _hidden = hidden;
      _sight.go(context, hidden ? 0 : 1, moves: false);
      _atFrameEnd(() {
        if (mounted) setState(() {});
      });
    }
    _atFrameEnd(_come);
  }

  void _clock(_Up up) => up.life.run(
    on:
        up.joined &&
        !up.dismissed &&
        !up.touched &&
        !up.focused &&
        !_holds.wait,
  );

  // ---- their place over the page ----

  RenderCloudyToastPlaces? get _box =>
      _places.currentContext?.findRenderObject() as RenderCloudyToastPlaces?;

  // Something can move the block under them and lay nothing out, as a page that
  // a finger turns does. It is looked at after every frame there is, and asks
  // for none.
  void _watch() {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _joined.isEmpty) return;
      final box = _box;
      if (box != null && box.hasSize && box.stale) box.markNeedsPaint();
      _watch();
    });
  }

  /// Runs [action] now, or once the frame ends when there is one: the tree can
  /// be locked then.
  void _atFrameEnd(VoidCallback action) {
    final scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      scheduler.addPostFrameCallback((_) => action());
    } else {
      action();
    }
  }

  @override
  void dispose() {
    final up = [..._all];
    _all.clear();
    for (final one in up) {
      one.life.stop();
      one.place.dispose();
    }
    // The tree is locked while the stack leaves it: what the app does then may
    // build something.
    scheduleMicrotask(() {
      for (final one in up) {
        one.left();
      }
    });
    _sight.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final joined = _joined;
    return Stack(
      fit: StackFit.passthrough,
      textDirection: TextDirection.ltr,
      children: [
        CloudyToastScope(holds: _holds, edges: _edges, child: widget.child),
        if (joined.isNotEmpty)
          Positioned.fill(
            child: Builder(builder: (context) => _over(context, joined)),
          ),
      ],
    );
  }

  Widget _over(BuildContext context, List<_Up> joined) {
    final media = MediaQuery.of(context);
    // The keyboard takes the safe area under it back as it comes, which is not
    // to move a toast down first.
    final safe = media.padding.copyWith(
      bottom: math.max(media.padding.bottom, media.viewPadding.bottom),
    );
    final line =
        media.textScaler.scale(CloudyType.reading.fontSize!) *
        CloudyType.reading.height!;
    final lines = (media.size.height - safe.vertical) * 0.4 ~/ line;
    return CloudyToastPlaces(
      key: _places,
      places: [for (final up in joined) up.place],
      edges: _edges,
      sight: _sight,
      still: cloudyReduceMotion(context),
      safe: safe,
      keyboard: media.viewInsets.bottom,
      onCrowded: () {
        final up = joined.where((up) => !up.dismissed).length;
        if (mounted && up > 1) _shed(up - 1);
      },
      children: [
        for (final up in joined)
          ExcludeSemantics(
            key: up.key,
            excluding: _hidden,
            child: ExcludeFocus(
              excluding: _hidden || up.dismissed,
              child: _Held(
                up: up,
                onHeld: () => _clock(up),
                onLeave: () => _dismiss(up),
                child: _toast(up, lines),
              ),
            ),
          ),
      ],
    );
  }

  Widget _toast(_Up up, int lines) {
    final _Message(
      :title,
      :message,
      :variant,
      :icon,
      :actionLabel,
      :running,
      :dismissLabel,
    ) = up.message;
    return CloudyToast._up(
      title: title,
      message: message,
      variant: variant,
      icon: icon,
      running: running,
      onDismiss: () => _dismiss(up),
      dismissLabel: dismissLabel,
      show: up.place.show,
      mostLines: math.max(1, message == null ? lines : lines ~/ 2),
      action: actionLabel == null
          ? null
          : CloudyToastAction(
              label: actionLabel,
              onPressed: () {
                // On its way out it is pressed no more.
                if (up.dismissed) return;
                _dismiss(up);
                up.action?.call();
              },
            ),
    );
  }
}

/// A toast under a finger, which can push it off to either side, and under the
/// keys.
class _Held extends StatelessWidget {
  const _Held({
    required this.up,
    required this.onHeld,
    required this.onLeave,
    required this.child,
  });

  final _Up up;

  /// Runs when a finger or the focus came to it or left it.
  final VoidCallback onHeld;
  final VoidCallback onLeave;
  final Widget child;

  void _touch({required bool on}) {
    up.touched = on;
    onHeld();
  }

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onFocusChange: (on) {
      up.focused = on;
      onHeld();
    },
    onKeyEvent: (_, event) {
      if (event is! KeyDownEvent ||
          event.logicalKey != LogicalKeyboardKey.escape) {
        return KeyEventResult.ignored;
      }
      onLeave();
      return KeyEventResult.handled;
    },
    child: Listener(
      onPointerDown: (_) => _touch(on: true),
      onPointerUp: (_) => _touch(on: false),
      onPointerCancel: (_) => _touch(on: false),
      child: GestureDetector(
        // A screen reader has its dismiss.
        excludeFromSemantics: true,
        dragStartBehavior: DragStartBehavior.down,
        onHorizontalDragUpdate: (details) {
          if (!up.dismissed) up.place.drag(details.primaryDelta!);
        },
        onHorizontalDragEnd: (details) {
          if (up.dismissed) return;
          if (up.place.letGo(context, details.primaryVelocity ?? 0)) onLeave();
        },
        onHorizontalDragCancel: () {
          if (!up.dismissed) up.place.letGo(context, 0);
        },
        child: child,
      ),
    ),
  );
}
