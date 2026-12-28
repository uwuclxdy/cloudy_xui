// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The shared press behaviour every pressable widget reuses. Internal: the
// package exports component widgets, never this plumbing.
//
// Ports the web "---- Press ----" block (components.css): a fine pointer's
// hover grows the control to hoverScale, any pointer down flattens it to
// pressScaleX x pressScaleY, and the press spring settles both over
// press-dur. Only the transform moves on the spring (colour and border ride
// the tint duration in the widget). Disabled = no transform and no callback;
// busy = no callback and no new press: the hover grow follows the pointer and
// a press already held keeps its squash until release (the web's
// `.btn-loading`, a `<button>` with no `disabled`, still matches
// `.btn:not(:disabled):hover` and `:active`), and the control keeps focus,
// its ring and its enabled state; reduced motion = no transform at all (the
// colour changes stay). A control the web's press block does not name turns
// the transform off and keeps the rest. Keyboard focus plus Enter or Space
// activate once per key press (a link fires on Enter only;
// [cloudyActivationKey]); semantics carries the role (a button, or the
// control's own state flag), label and enabled state. The pointer shows the
// web's `cursor: pointer` over an enabled or busy control and its `:hover`
// follows the mouse; a disabled one (`cursor: not-allowed; pointer-events:
// none` on the web) takes whatever cursor sits beneath it and hears nothing.
import 'dart:async';

import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/semantics.dart' show SemanticsRole;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The press state a widget's builder reads to resolve its colours.
typedef CloudyPressBuilder = Widget Function(
  BuildContext context, {
  required bool hovered,
  required bool pressed,
  required bool focused,
});

/// The press curve: the web's jelly on every platform, Android included,
/// the one place every pressable reads it.
Curve get cloudyPressCurve => CloudyMotion.pressSpring;

/// The press state a consumer beneath the control paints: the transform the
/// control itself wears this frame, and whether the pointer rests on it.
/// Internal: it travels only through the press's own resolved hook.
typedef CloudyPressResolved = ({Matrix4 transform, bool hovered});

/// A reusable press container: hover grow, pointer squash, spring settle,
/// keyboard activation, the control's semantics and its Android hit area
/// ([CloudyHitArea]), nothing else. The widget
/// decides how `hovered`/`pressed`/`focused` paint.
class CloudyPress extends StatefulWidget {
  /// Constructs a [CloudyPress].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyPress({
    required this.onPressed,
    required this.focusNode,
    required this.semanticLabel,
    required this.builder,
    super.key,
    this.semanticValue,
    this.autofocus = false,
    this.busy = false,
    this.squash = true,
    this.button = true,
    this.toggled,
    this.checked,
    this.mixed,
    this.selected,
    this.expanded,
    this.inMutuallyExclusiveGroup = false,
    this.link = false,
    this.cursor = SystemMouseCursors.click,
    this.role,
    this.touchBand = EdgeInsets.zero,
    this.resolved,
  }) : assert(
         button ||
             role != null ||
             link ||
             toggled != null ||
             checked != null ||
             mixed != null ||
             selected != null,
         'CloudyPress: a control that is not a button names its own role',
       );

  /// Invoked on a tap release, Enter, or Space (Enter alone for a [link]),
  /// once per key press, never while [busy]. Null means disabled: no
  /// transform, no callback, no focus (unless [busy], or a
  /// [CloudyFocusWhileDisabled] sits above).
  final VoidCallback? onPressed;

  /// The focus node this press container wires keyboard activation onto.
  final FocusNode focusNode;

  /// The label the semantics node announces; null lets what the control holds
  /// speak for itself, a live region or a control in it on a node of its own.
  final String? semanticLabel;

  /// The value the semantics node announces after its label (a select's
  /// picked option); null announces none.
  final String? semanticValue;

  /// Builds the visual from the current pointer/focus state.
  final CloudyPressBuilder builder;

  /// Whether the control requests focus on mount.
  final bool autofocus;

  /// Whether the control is busy (the web's `.btn-loading`, a `<button>`
  /// with no `disabled`): it runs nothing on a tap, a click, Enter, Space or
  /// a screen reader's tap, and a new press neither squashes nor fires, yet
  /// it keeps keyboard focus, its ring and its enabled state, so a keyboard
  /// user keeps their place and Tab goes on to the control after it. Its
  /// Enter and Space are its own, firing nothing. The pointer stays live
  /// over it: the click cursor and the hover grow and tint follow the
  /// mouse, and a press already held when it turns busy keeps its squash
  /// until release, which fires nothing (the web's `.btn-loading` still
  /// matches `.btn:not(:disabled):hover` and `:active`). Outranks a null
  /// [onPressed].
  final bool busy;

  /// Whether hover grows and a press squashes the control. Off for a control
  /// the web's press block does not name (a switch, a checkbox, a field
  /// trigger): the hover, focus, keyboard and semantics stay.
  final bool squash;

  /// Whether the semantics node is a button. Off for a control whose own
  /// state flag carries its role (a switch, a checkbox, a radio, a tab) and
  /// for a [link].
  final bool button;

  /// The switch state, announced as toggled.
  final bool? toggled;

  /// The checkbox or radio state.
  final bool? checked;

  /// A checkbox's partial state; announced over [checked].
  final bool? mixed;

  /// A tab's or a segment's selection.
  final bool? selected;

  /// A trigger's open state.
  final bool? expanded;

  /// Whether the control is one of a set where one is on (a radio).
  final bool inMutuallyExclusiveGroup;

  /// Whether the control is a link (the web's `<a>`): announced as a link,
  /// with [button] off.
  final bool link;

  /// The mouse cursor over an enabled or busy control: the click hand, the
  /// web's `cursor: pointer`, unless the control's own web rule names
  /// another. A disabled control always defers to what sits beneath it.
  final MouseCursor cursor;

  /// The node's role where a flag does not carry it (a menu's
  /// [SemanticsRole.menuItem]); it replaces [button].
  final SemanticsRole? role;

  /// How much of the control's outer edge is a finger's alone: the
  /// [CloudyHitArea.touchBand] of a [builder] that insets its look by this to
  /// reach the coarse floor.
  final EdgeInsets touchBand;

  /// A consumer that paints this control's own state beneath it (the tab
  /// bar's hover fill) passes a notifier here: the press reports its
  /// resolved transform and hover state on every change, once per animation
  /// frame while the transform moves, so the consumer wears the exact
  /// transform the control wears — hover grow, press squash, release spring
  /// and a press dragged off past the slop — from the one source, its
  /// colour included. Optional and internal: only the tab bar passes one;
  /// every other consumer leaves it null and the press reports nothing.
  final ValueNotifier<CloudyPressResolved>? resolved;

  @override
  State<CloudyPress> createState() => _CloudyPressState();
}

class _CloudyPressState extends State<CloudyPress> {
  bool _hovered = false;
  bool _pressed = false;

  // The transform as last resolved by the tween builder: what [resolved]
  // reports between frames, and what a hover change reports with (the
  // pointer event fires before the next build retargets the tween).
  Matrix4 _lastMatrix = Matrix4.identity();

  bool get _enabled => widget.onPressed != null && !widget.busy;

  // The pointer lives over a busy control as over an enabled one: the web's
  // `.btn-loading` keeps `cursor: pointer`, its `:hover` and a held
  // `:active`. A disabled control defers to what sits beneath it and hears
  // nothing.
  bool get _pointerLive => _enabled || widget.busy;

  // Whether the control is a keyboard stop that takes its own activation
  // keys: live, busy, or a disabled one held focusable.
  bool get _focusable =>
      _enabled || widget.busy || CloudyFocusWhileDisabled.holds(context);

  bool get _reduceMotion => cloudyReduceMotion(context);

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_handleFocusChange);
    FocusManager.instance.addHighlightModeListener(_handleHighlightMode);
  }

  @override
  void didUpdateWidget(covariant CloudyPress oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode.removeListener(_handleFocusChange);
      widget.focusNode.addListener(_handleFocusChange);
    }
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_handleFocusChange);
    FocusManager.instance.removeHighlightModeListener(_handleHighlightMode);
    super.dispose();
  }

  void _handleFocusChange() {
    if (mounted) setState(() {});
  }

  void _handleHighlightMode(FocusHighlightMode mode) {
    if (mounted) setState(() {});
  }

  void _setHovered(bool value) {
    if (_hovered == value) return;
    setState(() {
      _hovered = value;
      // The hover reports from the pointer event itself, so a consumer may
      // rebuild on it; the transform it reports is the one on screen, which
      // the next build's tween retarget takes over from.
      widget.resolved?.value = (transform: _lastMatrix, hovered: value);
    });
  }

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  Offset? _downPosition;

  void _onPointerDown(PointerDownEvent event) {
    if (event.pointer == cloudyTakenPointer) return;
    _downPosition = event.position;
    _setPressed(true);
  }

  // A raw Listener hears no cancel when a scrollable wins the pointer, so the
  // press lets go at the slop past which the tap itself gives up: the tap
  // recognizer's touch slop for every pointer kind, a mouse included.
  //
  // A held pointer's hit path keeps this Listener after the press leaves the
  // tree, so its move, up and cancel can land on a disposed state.
  void _onPointerMove(PointerMoveEvent event) {
    final down = _downPosition;
    if (!mounted || down == null || !_pressed) return;
    final slop =
        MediaQuery.maybeGestureSettingsOf(context)?.touchSlop ?? kTouchSlop;
    if ((event.position - down).distance > slop) _setPressed(false);
  }

  void _onPointerEnd(PointerEvent event) {
    _downPosition = null;
    if (mounted) _setPressed(false);
  }

  /// The target transform. Reduced motion, a disabled control and squash off
  /// collapse it to identity; the pressed squash outranks the hover grow (the
  /// web's source order hands a held press the squash). A busy control keeps
  /// the hover grow and a press already held, as the web's `.btn-loading`
  /// still matches `:hover` and `:active`; no new pointer down lands on it.
  Matrix4 get _target {
    if (!_pointerLive || _reduceMotion || !widget.squash) {
      return Matrix4.identity();
    }
    if (_pressed) {
      return Matrix4.diagonal3Values(
        CloudyMotion.pressScaleX,
        CloudyMotion.pressScaleY,
        1,
      );
    }
    if (_hovered) {
      return Matrix4.diagonal3Values(
        CloudyMotion.hoverScale,
        CloudyMotion.hoverScale,
        1,
      );
    }
    return Matrix4.identity();
  }

  // A focused busy or disabled control takes its keys and fires nothing, as
  // the web refuses the click on an `aria-disabled` one, so no ancestor
  // shortcut acts on it.
  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) =>
      cloudyActivationKey(
        event,
        takes: _focusable,
        link: widget.link,
      ).apply(event, _enabled ? widget.onPressed : null);

  @override
  Widget build(BuildContext context) {
    final focused =
        widget.focusNode.hasFocus &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    return CloudyHitArea(
      touchBand: widget.touchBand,
      child: Focus(
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        canRequestFocus: _focusable,
        onKeyEvent: _onKeyEvent,
        child: Semantics(
          role: widget.role,
          button: widget.button,
          link: widget.link,
          toggled: widget.toggled,
          checked: widget.checked,
          mixed: widget.mixed,
          selected: widget.selected,
          expanded: widget.expanded,
          inMutuallyExclusiveGroup: widget.inMutuallyExclusiveGroup,
          enabled: _enabled || widget.busy,
          label: widget.semanticLabel,
          value: widget.semanticValue,
          // The tap action: screen readers activate the control through it, and
          // the tap-target guideline only measures nodes that expose one.
          onTap: cloudyReaderTap(
            _enabled ? () => widget.onPressed?.call() : null,
          ),
          child: ExcludeSemantics(
            excluding: widget.semanticLabel != null,
            child: MouseRegion(
              cursor: _pointerLive ? widget.cursor : MouseCursor.defer,
              onEnter: _pointerLive ? (_) => _setHovered(true) : null,
              onExit: _pointerLive ? (_) => _setHovered(false) : null,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                // The node above carries the tap.
                excludeFromSemantics: true,
                onTap: _enabled ? () => widget.onPressed?.call() : null,
                child: Listener(
                  // Opaque like the tap above it: a press landing on an
                  // unpainted part of the control (the gap beside a checkbox's
                  // box) still shows the pressed state the tap will fire.
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: _enabled ? _onPointerDown : null,
                  onPointerMove: _onPointerMove,
                  onPointerUp: _onPointerEnd,
                  onPointerCancel: _onPointerEnd,
                  child: TweenAnimationBuilderPreserved<Matrix4>(
                    tween: Matrix4Tween(
                      begin: Matrix4.identity(),
                      end: _target,
                    ),
                    duration: _reduceMotion
                        ? Duration.zero
                        : CloudyMotion.press,
                    curve: _reduceMotion ? Curves.linear : cloudyPressCurve,
                    builder: (context, matrix, child) {
                      _lastMatrix = matrix;
                      widget.resolved?.value = (
                        transform: matrix,
                        hovered: _hovered,
                      );
                      return Transform(
                        transform: matrix,
                        alignment: Alignment.center,
                        child: child,
                      );
                    },
                    child: widget.builder(
                      context,
                      hovered: _hovered,
                      pressed: _pressed,
                      focused: focused,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The finger whose tap something that lies over the page has taken, a page
/// closing into its row. What lies under it can be scrolled by that finger and
/// shows no press. Internal: the openings set it.
int? cloudyTakenPointer;

bool _readerTaken = false;

/// Takes the screen reader's tap that is about to run, which a listener of its
/// actions hears first: an open menu does, for one beside it. Internal.
void cloudyTakeReaderTap() {
  _readerTaken = true;
  scheduleMicrotask(() => _readerTaken = false);
}

/// [run] as a part gives it to a screen reader: nothing on a tap that was
/// taken. Internal.
VoidCallback? cloudyReaderTap(VoidCallback? run) => run == null
    ? null
    : () {
        if (!_readerTaken) run();
      };

/// Keeps a disabled [CloudyPress] under it a keyboard stop, the web's
/// `aria-disabled` control: it takes and holds focus and shows its ring, and
/// refuses Enter and Space with no callback. A `disabled` control on the web
/// drops focus to the page, and a [CloudyPress] with no `onPressed` and not
/// busy drops it the same way. Internal: the data table's select-all wears
/// it, so focus resting there survives the page losing its last selectable
/// row.
class CloudyFocusWhileDisabled extends InheritedWidget {
  /// Constructs the marker.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyFocusWhileDisabled({required super.child, super.key});

  /// Whether a [CloudyFocusWhileDisabled] sits above [context]. Registers no
  /// dependency: the marker never changes under a mounted press.
  static bool holds(BuildContext context) =>
      context.getInheritedWidgetOfExactType<CloudyFocusWhileDisabled>() != null;

  @override
  bool updateShouldNotify(CloudyFocusWhileDisabled oldWidget) => false;
}

/// What a focused control does with one key event: [fire] its action,
/// [swallow] the event, or [pass] it up to an ancestor.
enum CloudyKeyVerdict {
  /// Run the control's action and keep the event.
  fire,

  /// Keep the event and run nothing.
  swallow,

  /// Leave the event to an ancestor.
  pass;

  /// Runs [onFire] on [fire] and returns the focus result: only [pass]
  /// leaves the event to an ancestor. A press this keeps holds its key
  /// until the key's release: every repeat of it is swallowed wherever
  /// focus sits by then, so a press that turns the control busy or moves
  /// focus (the control leaves the tree, opens an alert) leaks none of its
  /// repeats to the app. A null [onFire] fires nothing and still keeps the
  /// event: a focused busy or disabled control's refusal. A handler that
  /// acts on a key of its own outside [cloudyActivationKey] (a select opening
  /// on ArrowDown) holds it the same way, through
  /// `CloudyKeyVerdict.fire.apply` on the keydown.
  ///
  /// The hold stops the focus tree: every [Shortcuts], [Actions] and
  /// `Focus.onKeyEvent` above wherever focus moved. It never stops an
  /// app's own [FocusManager.addEarlyKeyEventHandler] or [HardwareKeyboard]
  /// handler: Flutter runs every early handler, so those still see each
  /// repeat. It sits on [FocusManager.instance], so a tree built on its own
  /// [FocusManager] gets no hold.
  KeyEventResult apply(KeyEvent event, VoidCallback? onFire) {
    if (this == pass) return KeyEventResult.ignored;
    if (event is KeyDownEvent) _holdKey(event.physicalKey);
    if (this == fire && onFire != null) {
      final outer = _keyFiring;
      _keyFiring = true;
      try {
        onFire();
      } finally {
        _keyFiring = outer;
      }
    }
    return KeyEventResult.handled;
  }
}

/// The one activation-key rule every control's key handler follows. A
/// control that [takes] its keys (enabled, busy, or a disabled one that holds
/// focus) fires once on an Enter (the keypad's included) or Space press and
/// swallows that press's repeats ([CloudyKeyVerdict.apply]), so a held key
/// fires once and none of it reaches an ancestor shortcut; a browser repeats
/// a held Enter on a button, the package does not. A [link] fires on Enter
/// only and keeps its Space, firing nothing, so no Space on a focused
/// control reaches the app. A release, every other key, and every key of a
/// control that does not take keys pass up.
CloudyKeyVerdict cloudyActivationKey(
  KeyEvent event, {
  required bool takes,
  bool link = false,
}) {
  final key = event.logicalKey;
  final space = key == LogicalKeyboardKey.space;
  final activates =
      space ||
      key == LogicalKeyboardKey.enter ||
      key == LogicalKeyboardKey.numpadEnter;
  if (!takes || !activates) return CloudyKeyVerdict.pass;
  return switch (event) {
    KeyDownEvent() when link && space => CloudyKeyVerdict.swallow,
    KeyDownEvent() => CloudyKeyVerdict.fire,
    // A kept press's repeats never get here: its hold swallows them first,
    // so a repeat here belongs to a press no control kept.
    _ => CloudyKeyVerdict.pass,
  };
}

// The keys whose press a control kept, held until their release, and the
// focus manager whose early handler swallows their repeats. The handler is
// installed while a key is held and removed with the last release; a focus
// manager replaced under a held key (a test's tear-down) takes the hold
// with it.
final Set<PhysicalKeyboardKey> _heldKeys = {};
FocusManager? _holdManager;

bool _keyFiring = false;

@internal
/// Whether the action running now was fired by a key: true only inside the
/// call [CloudyKeyVerdict.apply] makes, so an action tells Enter or Space
/// from a tap, a click or a screen reader's tap, whatever keys are held.
bool get cloudyKeyFiring => _keyFiring;

void _holdKey(PhysicalKeyboardKey key) {
  final manager = FocusManager.instance;
  if (!identical(_holdManager, manager)) {
    _holdManager?.removeEarlyKeyEventHandler(_onHeldKey);
    _heldKeys.clear();
    _holdManager = manager..addEarlyKeyEventHandler(_onHeldKey);
  }
  _heldKeys.add(key);
}

// Runs before the focused node sees the event. A fresh press of a held key
// (its release was lost) ends the hold and goes on to the focused control.
KeyEventResult _onHeldKey(KeyEvent event) {
  final key = event.physicalKey;
  if (!_heldKeys.contains(key)) return KeyEventResult.ignored;
  if (event is KeyRepeatEvent) return KeyEventResult.handled;
  _heldKeys.remove(key);
  if (_heldKeys.isEmpty) {
    _holdManager?.removeEarlyKeyEventHandler(_onHeldKey);
    _holdManager = null;
  }
  return KeyEventResult.ignored;
}

/// The focus ring every focusable control shares: a 2px outline in [color], the
/// palette's `focusRing`, at an [offset] of 3px over a 1px [keyline] (the web's
/// `:focus-visible`, whose `box-shadow: 0 0 0 1px var(--bg)` keeps the ring
/// readable on an accent fill). Like the web's `outline` it takes no layout: it
/// paints outside [child]'s box, so an ancestor that clips (the web's
/// `overflow: hidden`) clips it too. The keyline is a ring just outside the
/// box, never a `BoxShadow` on it: a Flutter shadow fills the whole spread rect
/// under the box, so a clear or translucent box would show bg through itself,
/// where the web's box-shadow paints only outside the border box.
///
/// The ring's corners follow the box's [radius] as the web's outline does:
/// each of its edges rounds at the radius plus that edge's distance from the
/// box (the inner edge at r + 3, the outer at r + 5 at the 3px offset), and a
/// square box keeps square corners. A box whose corners differ passes them
/// as [corners], which then stand in for [radius] corner by corner. The slider
/// draws the same ring round its knob itself.
/// An [offset] of -2 lays the ring inside the box, painted over its own fill:
/// the web's inset ring for a row whose outside belongs to its neighbours
/// (the disclosure summary, a menu row), and such a row keeps no keyline. A
/// ground that lies [inset] inside the box has the ring round itself.
Widget cloudyFocusRing({
  required Widget child,
  required bool focused,
  required Color color,
  required double radius,
  BorderRadius? corners,
  BorderRadius Function()? cornersAtPaint,
  double offset = 3,
  Color? keyline,
  EdgeInsets inset = EdgeInsets.zero,
}) {
  final painter = _FocusRingPainter(
    color: focused ? color : null,
    corners: corners ?? BorderRadius.circular(radius),
    cornersAtPaint: cornersAtPaint,
    offset: offset,
    keyline: focused ? keyline : null,
    inset: inset,
  );
  // A ring inside the box lies over the box's own fill, as the web's outline
  // paints over its background; an outside one never meets the box.
  final inside = offset < 0;
  return CustomPaint(
    painter: inside ? null : painter,
    foregroundPainter: inside ? painter : null,
    child: child,
  );
}

class _FocusRingPainter extends CustomPainter {
  /// Constructs the painter.
  // ignore: unnecessary_type_name_in_constructor
  const _FocusRingPainter({
    required this.color,
    required this.corners,
    required this.offset,
    required this.keyline,
    required this.inset,
    required this.cornersAtPaint,
  });

  final BorderRadius Function()? cornersAtPaint;

  /// How far inside the box lies what the ring goes round.
  final EdgeInsets inset;

  /// The ring colour; null paints no ring.
  final Color? color;

  /// The box's own corner radii.
  final BorderRadius corners;

  /// The ring's inner edge's distance outside the box; negative lies inside.
  final double offset;

  /// The 1px keyline just outside the box; null paints none.
  final Color? keyline;

  /// The box's rounded rect grown by [by], each corner rounding at its radius
  /// plus [by] and a square corner staying square: a CSS outline's edges and
  /// a 1px spread shadow's (measured on Chrome 155, the outline at -2, 3 and
  /// 4px offsets).
  RRect _grown(Size size, double by) {
    final corners = cornersAtPaint?.call() ?? this.corners;
    Radius grow(Radius r) => r.x == 0 ? Radius.zero : Radius.circular(r.x + by);
    return RRect.fromRectAndCorners(
      inset.deflateRect(Offset.zero & size).inflate(by),
      topLeft: grow(corners.topLeft),
      topRight: grow(corners.topRight),
      bottomLeft: grow(corners.bottomLeft),
      bottomRight: grow(corners.bottomRight),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final line = keyline;
    if (line != null) {
      canvas.drawDRRect(
        _grown(size, 1),
        _grown(size, 0),
        Paint()..color = line,
      );
    }
    final ring = color;
    if (ring == null) return;
    final outer = _grown(size, offset + 2);
    canvas.drawDRRect(outer, outer.deflate(2), Paint()..color = ring);
  }

  // Paint only: the ring is never a hit target.
  @override
  bool hitTest(Offset position) => false;

  @override
  bool shouldRepaint(_FocusRingPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.corners != corners ||
      oldDelegate.cornersAtPaint != cornersAtPaint ||
      oldDelegate.offset != offset ||
      oldDelegate.keyline != keyline ||
      oldDelegate.inset != inset;
}
