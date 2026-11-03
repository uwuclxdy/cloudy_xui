// CloudyToast: the transient notification (components.css "---- Toast ----",
// overlays.md §Toasts, ui.js `showToast` / `removeToast`). Opaque surface1
// plus the float shadow, the one sanctioned place for it, r2, 16px padding, a
// 12px gap: the status glyph at 16px in its semantic colour (no stripe), the
// title over the message, the `.close`. Enter: a fade plus an 8px rise over
// --dur-near, decelerating (on Android the rise on the fast spring); exit: a
// fade plus a 4px sink over --dur-out-near (0.6x), and the node goes once the
// exit has played. Reduced motion keeps both fades and drops both moves.
// Opaque on every platform: the toast is not one of the native glass
// surfaces.
//
// CloudyToastStack is `.toast-stack`: installed by one `MaterialApp.builder`
// line, so it sits over every route and dialog, as the web's stack (z 1000)
// sits over the modal (540). It hangs 24px in from the bottom right of the
// safe area plus the keyboard, min(340, viewport - 32) wide, newest last, 8px
// apart; each toast `CloudyToast.show` adds leaves after 5000ms.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/close.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/spring.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/rendering.dart' show SemanticsRole;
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
  /// same exit; calling it again, or after the toast has left, does nothing.
  static VoidCallback show(
    BuildContext context, {
    required String title,
    required String message,
    CloudyToastVariant variant = CloudyToastVariant.info,
    String dismissLabel = 'Dismiss',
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
    );
  }

  @override
  State<CloudyToast> createState() => _CloudyToastState();
}

class _CloudyToastState extends State<CloudyToast>
    with SingleTickerProviderStateMixin {
  /// The entrance's start pose: the toast's 8px rise.
  static const double _startDy = 8;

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
  // The pose the current phase started from: captured on screen at the
  // dismiss, the entrance's own start pose before it.
  double _fromOpacity = 0;
  double _fromDy = _startDy;
  // The pose the last frame left on screen, read back at the dismiss.
  double _opacity = 0;
  double _dy = _startDy;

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
    _fromOpacity = _opacity;
    _fromDy = _dy;
    setState(() => _closing = true);
    _clock
      ..duration = CloudyMotion.outNear
      ..forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final reduce = cloudyReduceMotion(context);
    final onDismiss = widget.onDismiss;
    final body = Container(
      key: const ValueKey('cloudyToastBody'),
      padding: const EdgeInsets.all(CloudySpace.s4),
      decoration: BoxDecoration(
        color: p.surface1,
        borderRadius: CloudyRadii.allR2,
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
        child: AnimatedBuilder(
          animation: _clock,
          builder: (context, child) {
            final double opacity;
            final double dy;
            if (_closing) {
              final t = CloudyMotion.standard.transform(_clock.value);
              opacity = _fromOpacity * (1 - t);
              dy = reduce ? 0 : _fromDy + (4 - _fromDy) * t;
            } else if (reduce) {
              opacity =
                  _fromOpacity +
                  (1 - _fromOpacity) *
                      CloudyMotion.standard.transform(_clock.value);
              dy = 0;
            } else {
              opacity =
                  _fromOpacity +
                  (1 - _fromOpacity) * _entrance.fade.transform(_clock.value);
              dy = _fromDy * (1 - _entrance.move.transform(_clock.value));
            }
            // Recorded in build: the painted pose is this formula's output, so
            // dismiss reads it back rather than recompute the formula.
            _opacity = opacity;
            _dy = dy;
            return Opacity(
              opacity: opacity,
              child: Transform.translate(offset: Offset(0, dy), child: child),
            );
          },
          child: body,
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
  });

  final String title;
  final String message;
  final CloudyToastVariant variant;
  final String dismissLabel;
  final GlobalKey<_CloudyToastState> key = GlobalKey();
  Timer? timer;
}

class _CloudyToastStackState extends State<CloudyToastStack> {
  /// ui.js `showToast`: `setTimeout(() => removeToast(t), 5000)`.
  static const Duration _life = Duration(milliseconds: 5000);

  final List<_Entry> _entries = [];

  VoidCallback _add({
    required String title,
    required String message,
    required CloudyToastVariant variant,
    required String dismissLabel,
  }) {
    final entry = _Entry(
      title: title,
      message: message,
      variant: variant,
      dismissLabel: dismissLabel,
    );
    void dismiss() {
      entry.timer?.cancel();
      entry.key.currentState?.dismiss();
    }

    entry.timer = Timer(_life, dismiss);
    setState(() => _entries.add(entry));
    return dismiss;
  }

  void _remove(_Entry entry) {
    entry.timer?.cancel();
    if (mounted) setState(() => _entries.remove(entry));
  }

  @override
  void dispose() {
    for (final entry in _entries) {
      entry.timer?.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final insets = MediaQuery.viewInsetsOf(context);
    return Stack(
      textDirection: TextDirection.ltr,
      children: [
        widget.child,
        if (_entries.isNotEmpty)
          Positioned(
            right: CloudySpace.s6 + padding.right,
            bottom: CloudySpace.s6 + padding.bottom + insets.bottom,
            width: math.min(340, size.width - 2 * CloudySpace.s4),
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
      ],
    );
  }
}
