// The shared press behaviour every pressable widget reuses. Internal: the
// package exports component widgets, never this plumbing.
//
// Ports the web "---- Press ----" block (components.css): a fine pointer's
// hover grows the control to hoverScale, any pointer down flattens it to
// pressScaleX x pressScaleY, and the press spring settles both over
// press-dur. Only the transform moves on the spring (colour and border ride
// the tint duration in the widget). Disabled = no transform and no callback;
// reduced motion = no transform at all (the colour changes stay). A control
// the web's press block does not name turns the transform off and keeps the
// rest. Keyboard focus plus Enter/Space activate; semantics carries the role
// (a button, or the control's own state flag), label and enabled state.
// The pointer shows the web's `cursor: pointer` over an enabled control; a
// disabled one (`cursor: not-allowed; pointer-events: none` on the web)
// takes whatever cursor sits beneath it.
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/tokens.dart';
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

  /// Invoked on a tap release, Enter, or Space. Null means disabled: no
  /// transform, no callback, no focus (unless a [CloudyFocusWhileDisabled]
  /// sits above).
  final VoidCallback? onPressed;

  /// The focus node this press container wires keyboard activation onto.
  final FocusNode focusNode;

  /// The label the semantics node announces.
  final String semanticLabel;

  /// The value the semantics node announces after its label (a select's
  /// picked option); null announces none.
  final String? semanticValue;

  /// Builds the visual from the current pointer/focus state.
  final CloudyPressBuilder builder;

  /// Whether the control requests focus on mount.
  final bool autofocus;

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

  /// The mouse cursor over the enabled control: the click hand, the web's
  /// `cursor: pointer`, unless the control's own web rule names another. A
  /// disabled control always defers to what sits beneath it.
  final MouseCursor cursor;

  /// The node's role where a flag does not carry it (a menu's
  /// [SemanticsRole.menuItem]); it replaces [button].
  final SemanticsRole? role;

  /// How much of the control's outer edge is a finger's alone: the
  /// [CloudyHitArea.touchBand] of a [builder] that insets its look by this to
  /// reach the coarse floor.
  final EdgeInsets touchBand;

  @override
  State<CloudyPress> createState() => _CloudyPressState();
}

class _CloudyPressState extends State<CloudyPress> {
  bool _hovered = false;
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null;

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
    if (_hovered != value) setState(() => _hovered = value);
  }

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  Offset? _downPosition;

  void _onPointerDown(PointerDownEvent event) {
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

  /// The target transform. Reduced motion, disabled and squash off collapse it
  /// to identity; the pressed squash outranks the hover grow (the web's source
  /// order hands a held press the squash).
  Matrix4 get _target {
    if (!_enabled || _reduceMotion || !widget.squash) {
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

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    // A held Space repeats; a browser's checkbox or button swallows the
    // repeats, so none climbs to an ancestor shortcut (page-down on the web).
    // A focused disabled control swallows Enter's repeats too.
    if (event is KeyRepeatEvent) {
      final holds = CloudyFocusWhileDisabled.holds(context);
      final swallows = switch (key) {
        LogicalKeyboardKey.space => _enabled || holds,
        LogicalKeyboardKey.enter => !_enabled && holds,
        _ => false,
      };
      return swallows ? KeyEventResult.handled : KeyEventResult.ignored;
    }
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (key != LogicalKeyboardKey.enter && key != LogicalKeyboardKey.space) {
      return KeyEventResult.ignored;
    }
    if (_enabled) {
      widget.onPressed?.call();
      return KeyEventResult.handled;
    }
    // A focused disabled control refuses the key, as the web refuses the
    // click on an `aria-disabled` one, so no ancestor shortcut acts on it.
    return CloudyFocusWhileDisabled.holds(context)
        ? KeyEventResult.handled
        : KeyEventResult.ignored;
  }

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
        canRequestFocus: _enabled || CloudyFocusWhileDisabled.holds(context),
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
          enabled: _enabled,
          label: widget.semanticLabel,
          value: widget.semanticValue,
          // The tap action: screen readers activate the control through it, and
          // the tap-target guideline only measures nodes that expose one.
          onTap: _enabled ? () => widget.onPressed?.call() : null,
          child: ExcludeSemantics(
            child: MouseRegion(
              cursor: _enabled ? widget.cursor : MouseCursor.defer,
              onEnter: _enabled ? (_) => _setHovered(true) : null,
              onExit: _enabled ? (_) => _setHovered(false) : null,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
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
                    builder: (context, matrix, child) => Transform(
                      transform: matrix,
                      alignment: Alignment.center,
                      child: child,
                    ),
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

/// Keeps a disabled [CloudyPress] under it a keyboard stop, the web's
/// `aria-disabled` control: it takes and holds focus and shows its ring, and
/// refuses Enter and Space with no callback. A `disabled` control on the web
/// drops focus to the page, and a [CloudyPress] with no `onPressed` drops it
/// the same way. Internal: the data table's select-all wears it, so focus
/// resting there survives the page losing its last selectable row.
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

/// The focus ring every focusable control shares: a 2px [accent] outline at
/// an [offset] of 3px over a 1px [keyline] (the web's `:focus-visible`, whose
/// `box-shadow: 0 0 0 1px var(--bg)` keeps the ring readable on an accent
/// fill). Like the web's `outline` it takes no layout: it paints outside
/// [child]'s box, so an ancestor that clips (the web's `overflow: hidden`)
/// clips it too. The keyline is a ring just outside the box, never a
/// `BoxShadow` on it: a Flutter shadow fills the whole spread rect under the
/// box, so a clear or translucent box would show bg through itself, where the
/// web's box-shadow paints only outside the border box.
///
/// The ring's corners follow the box's [radius] as the web's outline does:
/// each of its edges rounds at the radius plus that edge's distance from the
/// box (the inner edge at r + 3, the outer at r + 5 at the 3px offset), and a
/// square box keeps square corners. The slider passes the web's 4px [offset].
/// An [offset] of -2 lays the ring inside the box, painted over its own fill:
/// the web's inset ring for a row whose outside belongs to its neighbours
/// (the disclosure summary, a menu row), and such a row keeps no keyline.
Widget cloudyFocusRing({
  required Widget child,
  required bool focused,
  required Color accent,
  required double radius,
  double offset = 3,
  Color? keyline,
}) {
  final painter = _FocusRingPainter(
    color: focused ? accent : null,
    radius: radius,
    offset: offset,
    keyline: focused ? keyline : null,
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
    required this.radius,
    required this.offset,
    required this.keyline,
  });

  /// The ring colour; null paints no ring.
  final Color? color;

  /// The box's own corner radius.
  final double radius;

  /// The ring's inner edge's distance outside the box; negative lies inside.
  final double offset;

  /// The 1px keyline just outside the box; null paints none.
  final Color? keyline;

  /// The box's rounded rect grown by [by], its corners rounding at the radius
  /// plus [by] and a square corner staying square: a CSS outline's edges and
  /// a 1px spread shadow's (measured on Chrome 155, the outline at -2, 3 and
  /// 4px offsets).
  RRect _grown(Size size, double by) => RRect.fromRectAndRadius(
    (Offset.zero & size).inflate(by),
    Radius.circular(radius == 0 ? 0 : radius + by),
  );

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
      oldDelegate.radius != radius ||
      oldDelegate.offset != offset ||
      oldDelegate.keyline != keyline;
}
