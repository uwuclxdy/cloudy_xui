// The shared press behaviour every pressable widget reuses. Internal: the
// package exports component widgets, never this plumbing.
//
// Ports the web "---- Press ----" block (components.css): a fine pointer's
// hover grows the control to hoverScale, any pointer down flattens it to
// pressScaleX x pressScaleY, and the press spring settles both over
// press-dur. Only the transform moves on the spring (colour and border ride
// the tint duration in the widget). Disabled = no transform and no callback;
// reduced motion = no transform at all (the colour changes stay). Keyboard
// focus plus Enter/Space activate; semantics carries the role, label and
// enabled state.
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The press state a widget's builder reads to resolve its colours.
typedef CloudyPressBuilder = Widget Function(
  BuildContext context, {
  required bool hovered,
  required bool pressed,
  required bool focused,
});

/// The press curve. X5 swaps it per platform here, so every pressable
/// widget's swap is one line and not a scatter of literal curves.
Curve get cloudyPressCurve => CloudyMotion.pressSpring;

/// A reusable press container: hover grow, pointer squash, spring settle,
/// keyboard activation and the button semantics, nothing else. The widget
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
    this.autofocus = false,
  });

  /// Invoked on a tap release, Enter, or Space. Null means disabled: no
  /// transform, no callback, no focus.
  final VoidCallback? onPressed;

  /// The focus node this press container wires keyboard activation onto.
  final FocusNode focusNode;

  /// The label the semantics node announces.
  final String semanticLabel;

  /// Builds the visual from the current pointer/focus state.
  final CloudyPressBuilder builder;

  /// Whether the control requests focus on mount.
  final bool autofocus;

  @override
  State<CloudyPress> createState() => _CloudyPressState();
}

class _CloudyPressState extends State<CloudyPress> {
  bool _hovered = false;
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null;

  bool get _reduceMotion => MediaQuery.disableAnimationsOf(context);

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

  /// The target transform. Reduced motion and disabled collapse it to
  /// identity; the pressed squash outranks the hover grow (the web's source
  /// order hands a held press the squash).
  Matrix4 get _target {
    if (!_enabled || _reduceMotion) return Matrix4.identity();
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
    if (!_enabled || event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.space) {
      widget.onPressed?.call();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final focused =
        widget.focusNode.hasFocus &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    return Focus(
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      canRequestFocus: _enabled,
      onKeyEvent: _onKeyEvent,
      child: Semantics(
        button: true,
        enabled: _enabled,
        label: widget.semanticLabel,
        // The tap action: screen readers activate the control through it, and
        // the tap-target guideline only measures nodes that expose one.
        onTap: _enabled ? () => widget.onPressed?.call() : null,
        child: ExcludeSemantics(
          child: MouseRegion(
            onEnter: _enabled ? (_) => _setHovered(true) : null,
            onExit: _enabled ? (_) => _setHovered(false) : null,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _enabled ? () => widget.onPressed?.call() : null,
              child: Listener(
                onPointerDown: _enabled ? (_) => _setPressed(true) : null,
                onPointerUp: (_) => _setPressed(false),
                onPointerCancel: (_) => _setPressed(false),
                child: TweenAnimationBuilder<Matrix4>(
                  tween: Matrix4Tween(begin: Matrix4.identity(), end: _target),
                  duration: _reduceMotion ? Duration.zero : CloudyMotion.press,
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
    );
  }
}

/// The focus ring every focusable control shares: a 2px accent outline at a 3px
/// offset over the box's own 1px bg keyline (the web's `:focus-visible`). The
/// ring reserves its space so focus never shifts layout; the keyline is the
/// box's own `BoxShadow(color: bg, spreadRadius: 1)`.
Widget cloudyFocusRing({
  required Widget child,
  required bool focused,
  required Color accent,
  required double radius,
}) {
  return Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      border: Border.all(
        color: focused ? accent : const Color(0x00000000),
        width: 2,
      ),
      borderRadius: BorderRadius.circular(radius + 4),
    ),
    child: child,
  );
}
