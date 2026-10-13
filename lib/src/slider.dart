// CloudySlider: the range slider (components.css "---- Range slider ----").
// A 4px pill track in surface2, an accent fill, and a 14px accent thumb that
// rides the fill's right edge (the web's real-element slider, not the native
// range input). Drag and tap jump to a position; the keyboard steps by the
// controller's contract (arrows +-1, page +-10, home/end the bounds). The
// focus indication is the web's 2px accent outline at a 4px offset. On iOS
// 26+ the slider is Apple's UISlider (native_control.dart), stepped by the
// same keys.
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/native_control.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// One widget for the range slider: a value between [min] and [max], drag and
/// keyboard.
class CloudySlider extends StatefulWidget {
  /// Constructs a [CloudySlider].
  // ignore: unnecessary_type_name_in_constructor
  const CloudySlider({
    required this.value,
    required this.onChanged,
    super.key,
    this.min = 0.0,
    this.max = 100.0,
    this.focusNode,
    this.autofocus = false,
  }) : assert(min < max, 'CloudySlider: min must be below max');

  /// The current value, clamped to [min]..[max] for painting.
  final double value;

  /// Invoked with the new value on a drag, a tap, or a keyboard step.
  final ValueChanged<double> onChanged;

  /// The lower bound.
  final double min;

  /// The upper bound.
  final double max;

  /// The focus node the slider wires keyboard stepping onto. One is created
  /// and disposed when null.
  final FocusNode? focusNode;

  /// Whether the slider requests focus on mount.
  final bool autofocus;

  @override
  State<CloudySlider> createState() => _CloudySliderState();
}

class _CloudySliderState extends State<CloudySlider> {
  // The web's `.slider` and `.slider-thumb` heights. On coarse the slider
  // keeps this visual and takes the 44px floor (CloudyControls.minTarget)
  // around it; nothing it paints moves.
  static const double _visualHeight = 14;
  static const double _thumbSize = 14;

  late FocusNode _focusNode;
  final GlobalKey _boxKey = GlobalKey();

  double get _clampedValue => widget.value.clamp(widget.min, widget.max);

  double get _t {
    final range = widget.max - widget.min;
    return ((_clampedValue - widget.min) / range).clamp(0.0, 1.0);
  }

  bool _coarsePointer(BuildContext context) {
    final platform = Theme.of(context).platform;
    return platform == TargetPlatform.iOS || platform == TargetPlatform.android;
  }

  bool get _focused =>
      _focusNode.hasFocus &&
      FocusManager.instance.highlightMode == FocusHighlightMode.traditional;

  @override
  void initState() {
    super.initState();
    _focusNode = widget.focusNode ?? FocusNode();
    _focusNode.addListener(_handleFocusChange);
    FocusManager.instance.addHighlightModeListener(_handleHighlightMode);
  }

  @override
  void didUpdateWidget(covariant CloudySlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      if (oldWidget.focusNode == null) _focusNode.dispose();
      _focusNode = widget.focusNode ?? FocusNode();
      _focusNode.addListener(_handleFocusChange);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_handleFocusChange);
    FocusManager.instance.removeHighlightModeListener(_handleHighlightMode);
    if (widget.focusNode == null) _focusNode.dispose();
    super.dispose();
  }

  void _handleFocusChange() {
    if (mounted) setState(() {});
  }

  void _handleHighlightMode(FocusHighlightMode mode) {
    if (mounted) setState(() {});
  }

  double _clamp(double v) => v.clamp(widget.min, widget.max);

  // The web reads the value as its plain number; whole values drop the
  // fraction so a screen reader says "50", not "50.0".
  String _fmt(double v) {
    final clamped = _clamp(v);
    return clamped == clamped.roundToDouble()
        ? clamped.round().toString()
        : clamped.toString();
  }

  // The web slider jumps immediately on pointerdown, before any movement.
  void _onPointerDown(PointerDownEvent event) {
    _focusNode.requestFocus();
    _updateFromX(event.localPosition.dx);
  }

  // The drag claims the pointer (capture), so the slide keeps tracking a
  // pointer that drifts off the track vertically.
  void _onDragUpdate(DragUpdateDetails details) {
    _updateFromX(details.localPosition.dx);
  }

  void _updateFromX(double x) {
    final width = _boxKey.currentContext?.size?.width ?? 0;
    if (width <= 0) return;
    final t = (x / width).clamp(0.0, 1.0);
    final next = widget.min + t * (widget.max - widget.min);
    if (next != widget.value) widget.onChanged(next);
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.home) {
      if (widget.value != widget.min) widget.onChanged(widget.min);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.end) {
      if (widget.value != widget.max) widget.onChanged(widget.max);
      return KeyEventResult.handled;
    }
    final step = switch (key) {
      LogicalKeyboardKey.arrowUp || LogicalKeyboardKey.arrowRight => 1.0,
      LogicalKeyboardKey.arrowDown || LogicalKeyboardKey.arrowLeft => -1.0,
      LogicalKeyboardKey.pageUp => 10.0,
      LogicalKeyboardKey.pageDown => -10.0,
      _ => 0.0,
    };
    if (step == 0) return KeyEventResult.ignored;
    final next = _clamp(widget.value + step);
    if (next != widget.value) widget.onChanged(next);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => CloudyNativeSwitchover(
    builder: (context, {required native}) =>
        native ? _apple() : _drawn(context),
  );

  // Apple's slider takes its own drag and is its own screen-reader element;
  // the slider keeps its place in the focus order and its keys, and a touch
  // focuses it as on the drawn one (the listener joins no gesture, so the
  // drag stays Apple's).
  Widget _apple() => Focus(
    focusNode: _focusNode,
    autofocus: widget.autofocus,
    onKeyEvent: _onKeyEvent,
    includeSemantics: false,
    child: Listener(
      onPointerDown: (_) => _focusNode.requestFocus(),
      child: CloudyNativeControl<double>(
        kind: CloudyNativeSlider(
          value: _clampedValue,
          min: widget.min,
          max: widget.max,
          enabled: true,
        ),
        onChanged: widget.onChanged,
        focused: _focused,
      ),
    ),
  );

  Widget _drawn(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final height = _coarsePointer(context)
        ? CloudyControls.minTarget
        : _visualHeight;
    final atMin = widget.value <= widget.min;
    final atMax = widget.value >= widget.max;
    return CloudyHitArea(
      child: Focus(
        focusNode: _focusNode,
        autofocus: widget.autofocus,
        onKeyEvent: _onKeyEvent,
        child: Semantics(
          slider: true,
          value: _fmt(widget.value),
          increasedValue: atMax ? null : _fmt(widget.value + 1),
          decreasedValue: atMin ? null : _fmt(widget.value - 1),
          // The step action and its announced value are a pair: both, or
          // neither.
          onIncrease: atMax ? null : () => _step(1),
          onDecrease: atMin ? null : () => _step(-1),
          // The tap action: screen readers activate the slider through it (the
          // web's pointerdown focuses the slider), and the tap-target guideline
          // only measures nodes that expose one.
          onTap: () => _focusNode.requestFocus(),
          // `.slider { cursor: pointer }`.
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: _onPointerDown,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragUpdate: _onDragUpdate,
                child: SizedBox(
                  key: _boxKey,
                  height: height,
                  width: double.infinity,
                  child: Align(
                    child: _focusOverlay(
                      p,
                      focused: _focused,
                      child: SizedBox(
                        height: _visualHeight,
                        width: double.infinity,
                        child: _visual(p, _t),
                      ),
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

  void _step(double step) {
    final next = _clamp(widget.value + step);
    if (next != widget.value) widget.onChanged(next);
  }

  // The web geometry: the thumb centre rides the fill's right edge (the
  // web's `right: -7px`), so it hangs half off each end at the bounds and one
  // fraction drives both the fill width and the thumb centre.
  Widget _visual(CloudyPalette p, double t) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Align(
          child: SizedBox(height: 4, width: double.infinity, child: _track(p)),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: t,
            child: SizedBox(height: 4, child: _fill(p)),
          ),
        ),
        // Align alone centres the thumb inside the track; the translate shifts
        // it the remaining half-thumb so its centre lands on t*width.
        Align(
          alignment: Alignment(-1 + 2 * t, 0),
          child: Transform.translate(
            offset: Offset(_thumbSize * t - _thumbSize / 2, 0),
            child: SizedBox(
              width: _thumbSize,
              height: _thumbSize,
              child: _thumb(p),
            ),
          ),
        ),
      ],
    );
  }

  Widget _track(CloudyPalette p) {
    return Container(
      key: const ValueKey('cloudySliderTrack'),
      decoration: BoxDecoration(
        color: p.surface2,
        borderRadius: CloudyRadii.pillAll,
      ),
    );
  }

  Widget _fill(CloudyPalette p) {
    return Container(
      key: const ValueKey('cloudySliderFill'),
      decoration: BoxDecoration(
        color: p.accent,
        borderRadius: CloudyRadii.pillAll,
      ),
    );
  }

  Widget _thumb(CloudyPalette p) {
    return Container(
      key: const ValueKey('cloudySliderThumb'),
      decoration: BoxDecoration(color: p.accent, shape: BoxShape.circle),
    );
  }

  // The focus indication: the web's `.slider:focus-visible` 2px accent outline
  // at a 4px offset, plus the shared `:focus-visible` 1px bg keyline. It
  // overlays (an outline reserves no space on the web).
  Widget _focusOverlay(
    CloudyPalette p, {
    required bool focused,
    required Widget child,
  }) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // The keyline alone: the outline below sits at the slider's own 4px
        // offset with square corners.
        cloudyFocusRing(
          focused: focused,
          accent: null,
          radius: 0,
          keyline: p.bg,
          child: child,
        ),
        if (focused)
          Positioned(
            left: -6,
            top: -6,
            right: -6,
            bottom: -6,
            child: IgnorePointer(
              child: DecoratedBox(
                key: const ValueKey('cloudySliderFocusRing'),
                decoration: BoxDecoration(
                  border: Border.all(color: p.accent, width: 2),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
