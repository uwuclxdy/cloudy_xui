// CloudyTooltip: the description a trigger carries (components.css
// "---- Tooltip ----", overlays.md §Tooltip, ui.js `initTooltip`). The popover
// shell, opaque on every platform (surface1 plus the float shadow, r2), at
// 5px / 10px padding, 400 12/1.4 in text2, sized to its text and capped at
// 240px. Hover opens it after 300ms of intent, keyboard focus opens it at once,
// a touch opens it on first contact; a press anywhere outside it and its
// trigger, blur, or Escape closes it. Placement is a one-shot read at open (and
// on resize): centred on the trigger, clamped 8px inside the viewport, 8px
// above it, flipped below when the top is too near and the bottom has room;
// after that the tip rides the trigger, as the web's rides its wrapper.
// Entrance out of the trigger's side over --dur-near, decelerating (on
// Android the move on the fast spring); exit back toward it over
// --dur-out-near; reduced motion keeps the fades.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/spring.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// A tooltip on [child].
///
/// ```dart
/// CloudyTooltip(
///   message: 'Copy api key',
///   child: CloudyButton(
///     icon: CloudyIcons.copy,
///     semanticLabel: 'Copy',
///     onPressed: copy,
///   ),
/// )
/// ```
///
/// The trigger keeps its own accessible name; [message] is its description.
class CloudyTooltip extends StatefulWidget {
  /// Constructs a [CloudyTooltip].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyTooltip({required this.message, required this.child, super.key});

  /// The tip's text, and the trigger's description.
  final String message;

  /// The trigger: exactly one control. A child holding two controls that each
  /// build a semantics node of their own (every package control does) fails
  /// in debug while semantics is built (every widget test, and any run with a
  /// screen reader on); wrap each control in its own [CloudyTooltip].
  final Widget child;

  @override
  State<CloudyTooltip> createState() => _CloudyTooltipState();
}

/// Where an open tip sits against its trigger, read once per open.
class _Placement {
  /// Constructs a placement.
  // ignore: unnecessary_type_name_in_constructor
  const _Placement({
    required this.below,
    required this.dx,
    required this.overlay,
  });

  /// The `.below` flip.
  final bool below;

  /// The tip's left edge from the trigger's, whole pixels.
  final double dx;

  /// The viewport the placement was read in; a resize reads it again.
  final Size overlay;
}

class _CloudyTooltipState extends State<CloudyTooltip>
    with SingleTickerProviderStateMixin {
  /// ui.js: "hover intent: 300ms, so a scan across the toolbar does not
  /// flicker".
  static const Duration _intent = Duration(milliseconds: 300);

  /// `--space-2` between the trigger and the tip.
  static const double _gap = CloudySpace.s2;

  /// The viewport inset the tip is clamped to.
  static const double _inset = 8;

  final OverlayPortalController _portal = OverlayPortalController();
  // A native trigger (iOS 26+) takes the message as its own hint.
  final CloudyNativeChildren _natives = CloudyNativeChildren();
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: CloudyMotion.near,
  )..addStatusListener(_onStatus);

  bool _hovering = false;
  bool _focused = false;
  bool _closing = false;
  CloudyMove _entrance = const CloudyMove(
    CloudyMotion.near,
    CloudyMotion.easeOut,
    CloudyMotion.easeOut,
  );
  Timer? _hoverTimer;
  _Placement? _placement;

  @override
  void dispose() {
    _hoverTimer?.cancel();
    _clock.dispose();
    _natives.dispose();
    super.dispose();
  }

  // The tip leaves the overlay when the exit's own clock completes.
  void _onStatus(AnimationStatus status) {
    if (_closing && status == AnimationStatus.completed) {
      _portal.hide();
      setState(() => _closing = false);
    }
  }

  void _open() {
    _hoverTimer?.cancel();
    // Every open reads the placement again.
    _placement = null;
    if (_portal.isShowing && !_closing) {
      setState(() {});
      return;
    }
    // A reopen mid-exit restarts the entrance, as dropping `.closing` does.
    setState(() => _closing = false);
    _portal.show();
    _entrance = cloudyMove(
      Theme.of(context).platform,
      CloudyMotion.near,
      CloudyMotion.easeOut,
      reduce: MediaQuery.disableAnimationsOf(context),
    );
    _clock
      ..duration = _entrance.duration
      ..forward(from: 0);
  }

  void _close() {
    if (!_portal.isShowing || _closing) return;
    setState(() => _closing = true);
    _clock
      ..duration = CloudyMotion.outNear
      ..forward(from: 0);
  }

  void _maybeClose() {
    if (!_hovering && !_focused) _close();
  }

  void _onEnter(PointerEnterEvent event) {
    if (event.kind != PointerDeviceKind.mouse) return;
    _hovering = true;
    _hoverTimer?.cancel();
    _hoverTimer = Timer(_intent, _open);
  }

  void _onExit(PointerExitEvent event) {
    if (event.kind != PointerDeviceKind.mouse) return;
    _hovering = false;
    _hoverTimer?.cancel();
    _maybeClose();
  }

  // Touch has no hover: the first contact shows it.
  void _onDown(PointerDownEvent event) {
    if (event.kind != PointerDeviceKind.mouse) _open();
  }

  // A pointer focus is not the show condition; keyboard focus is (the web's
  // `:focus-visible`).
  void _onFocusChange(bool hasFocus) {
    _focused =
        hasFocus &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    if (_focused) {
      _open();
    } else {
      _maybeClose();
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      _close();
    }
    return KeyEventResult.ignored;
  }

  /// ui.js `place()`: below when the top has no room for the tip and the
  /// bottom does; centred, clamped [_inset] inside the viewport, rounded the
  /// way `Math.round` rounds.
  _Placement _place(Rect trigger, Size overlay, Size tip) {
    final held = _placement;
    if (held != null && held.overlay == overlay) return held;
    final below =
        trigger.top < tip.height + 12 &&
        overlay.height - trigger.bottom > tip.height + 12;
    var x = (trigger.width - tip.width) / 2;
    x = math.max(
      _inset - trigger.left,
      math.min(x, overlay.width - _inset - tip.width - trigger.left),
    );
    return _placement = _Placement(
      below: below,
      dx: (x + 0.5).floorToDouble(),
      overlay: overlay,
    );
  }

  Widget _tip(BuildContext context, OverlayChildLayoutInfo info) {
    final p = CloudyTokens.of(context).palette;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final trigger = MatrixUtils.transformRect(
      info.childPaintTransform,
      Offset.zero & info.childSize,
    );
    final box = Container(
      key: const ValueKey('cloudyTooltip'),
      constraints: const BoxConstraints(maxWidth: 240),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: p.surface1,
        borderRadius: CloudyRadii.allR2,
        boxShadow: p.elevFloat,
      ),
      child: Text(
        widget.message,
        style: CloudyType.sm.copyWith(height: 1.4, color: p.text2),
      ),
    );
    return CustomSingleChildLayout(
      delegate: _TipLayout(
        trigger: trigger,
        place: _place,
        clock: _clock,
        closing: _closing,
        reduce: reduce,
        move: _entrance.move,
      ),
      child: TapRegion(
        groupId: this,
        // The trigger carries the description; the tip adds no second read.
        child: ExcludeSemantics(
          child: AnimatedBuilder(
            animation: _clock,
            builder: (context, child) {
              final double opacity;
              final double scale;
              if (_closing) {
                final e = CloudyMotion.standard.transform(_clock.value);
                opacity = 1 - e;
                scale = reduce ? 1 : 1 - 0.01 * e;
              } else if (reduce) {
                opacity = CloudyMotion.standard.transform(_clock.value);
                scale = 1;
              } else {
                opacity = _entrance.fade.transform(_clock.value);
                scale = 0.98 + 0.02 * _entrance.move.transform(_clock.value);
              }
              return Opacity(
                opacity: opacity,
                child: Transform.scale(scale: scale, child: child),
              );
            },
            child: box,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return TapRegion(
      groupId: this,
      onTapOutside: (_) => _close(),
      child: OverlayPortal.overlayChildLayoutBuilder(
        controller: _portal,
        overlayChildBuilder: _tip,
        child: _TooltipSemantics(
          tooltip: widget.message,
          natives: _natives,
          child: Focus(
            canRequestFocus: false,
            skipTraversal: true,
            includeSemantics: false,
            onFocusChange: _onFocusChange,
            onKeyEvent: _onKey,
            child: MouseRegion(
              onEnter: _onEnter,
              onExit: _onExit,
              child: Listener(
                behavior: HitTestBehavior.translucent,
                onPointerDown: _onDown,
                child: CloudyMergedAdditions(
                  natives: _natives,
                  hint: widget.message,
                  child: widget.child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One semantics node for the trigger: its own label, role and actions, with
/// the tip as its description (the web's `aria-describedby`). A native
/// trigger is its own node, the tip its hint.
class _TooltipSemantics extends SingleChildRenderObjectWidget {
  /// Constructs the node.
  // ignore: unnecessary_type_name_in_constructor
  const _TooltipSemantics({
    required this.tooltip,
    required this.natives,
    required Widget super.child,
  });

  final String tooltip;
  final CloudyNativeChildren natives;

  @override
  _RenderTooltipSemantics createRenderObject(BuildContext context) =>
      _RenderTooltipSemantics(tooltip)..natives = natives;

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderTooltipSemantics renderObject,
  ) {
    renderObject
      ..tooltip = tooltip
      ..natives = natives;
  }
}

class _RenderTooltipSemantics extends RenderCloudyMergedControl {
  /// Constructs the render box.
  // ignore: unnecessary_type_name_in_constructor
  _RenderTooltipSemantics(this._tooltip);

  String _tooltip;
  String get tooltip => _tooltip;
  set tooltip(String value) {
    if (value == _tooltip) return;
    _tooltip = value;
    markNeedsSemanticsUpdate();
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    if (mergesControl) config.tooltip = _tooltip;
  }

  @override
  List<DiagnosticsNode> describeExtraControls(int controls) => [
    ErrorSummary('CloudyTooltip wraps exactly one trigger.'),
    ErrorDescription(
      'Its child holds $controls controls, which would merge into one '
      'node under one description.',
    ),
    ErrorHint('Wrap each control in its own CloudyTooltip.'),
  ];
}

/// Lays the tip against its trigger: the placement read once per open, the
/// trigger's live position, and the move toward or away from the trigger the
/// clock is at.
class _TipLayout extends SingleChildLayoutDelegate {
  /// Constructs the layout; it lays out again on every tick of [clock].
  // ignore: unnecessary_type_name_in_constructor
  _TipLayout({
    required this.trigger,
    required this.place,
    required this.clock,
    required this.closing,
    required this.reduce,
    required this.move,
  }) : super(relayout: clock);

  final Rect trigger;
  final _Placement Function(Rect trigger, Size overlay, Size tip) place;
  final Animation<double> clock;
  final bool closing;
  final bool reduce;

  /// The entrance's move curve.
  final Curve move;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final placement = place(trigger, size, childSize);
    // The move runs toward the trigger: an above tip enters from 4px low and
    // leaves 4px low, a below tip the other way (`tooltip-in-top`,
    // `tooltip-in-below`, `tooltip-out-top`, `lift-out`).
    final double travel;
    if (reduce) {
      travel = 0;
    } else if (closing) {
      travel = 4 * CloudyMotion.standard.transform(clock.value);
    } else {
      travel = 4 * (1 - move.transform(clock.value));
    }
    final top = placement.below
        ? trigger.bottom + _CloudyTooltipState._gap - travel
        : trigger.top - _CloudyTooltipState._gap - childSize.height + travel;
    return Offset(trigger.left + placement.dx, top);
  }

  @override
  bool shouldRelayout(_TipLayout oldDelegate) =>
      oldDelegate.trigger != trigger ||
      oldDelegate.closing != closing ||
      oldDelegate.reduce != reduce ||
      oldDelegate.move != move ||
      oldDelegate.clock != clock;
}
