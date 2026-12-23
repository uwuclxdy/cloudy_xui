// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySelect: the select (components.css "---- Select (custom dropdown)
// ----", ui.js `initSelect`), one whole control taking typed options. On iOS
// 26+ (Liquid Glass, Reduce Transparency or not) it is Apple's pop-up menu
// button, a `select` kind of the native control host (native_control.dart), its
// menu hanging off that UIButton itself. Everywhere else it is the
// `.select-trigger` over the `.select-menu` panel.
//
// The trigger's closed costume is the input's (well fill, 1px line, the focus
// halo); the open costume lifts the fill to surface1, outlines three sides in
// the accent and flattens the corners at the seam, and the caret turns 180
// degrees. One fold value (0 open, 1 closed), the web's `--fold`, drives the
// trigger and the panel alike: `--seal` (corners, border colours, halo, the
// panel's fade) completes in the first 28.6% of the open and returns in the
// last 28.6% of the close, `--lift` (the fill) in the first/last half. The
// panel travels out of the seam while its clip's near edge counter-travels to
// hold station on it; with no room below it fuses to the top edge instead
// (`.select-up`). Reduced motion follows the web's `.select` rule in "----
// Reduced motion: replaces, never removes ----": the fold runs linear, the
// costume tracks it with no window, the panel fades in place, and the caret's
// turn snaps while its colour still fades.
//
// The keys are `initSelect`'s: focus stays on the trigger and the active row
// is announced, never focused. ArrowDown, ArrowUp, Enter and Space open on the
// picked row; open, the arrows walk and wrap past disabled options, Home and
// End jump, Enter and Space pick and close, Escape closes with no pick, Tab
// closes and moves on. A press outside closes it, and so does Android back,
// ahead of the page under it (panel_back.dart); one select is open at a
// time. The select is as wide as its longest option, whatever is picked.
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/menu.dart';
import 'package:cloudy_xui/src/native_control.dart';
import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/panel_back.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/setting_row.dart';
import 'package:cloudy_xui/src/surface.dart' show CloudyLitEdgeDecoration;
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart'
    show
        GestureBinding,
        PointerCancelEvent,
        PointerDeviceKind,
        PointerEvent,
        PointerUpEvent,
        kLongPressTimeout,
        kTouchSlop;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The fold's seal window (components.css `--fade`/`--seal`): 0 open, 1 closed.
double cloudyFoldSeal(double fold) => 1 - ((1 - fold) * 3.5).clamp(0.0, 1.0);

/// The fold's lift window (components.css `--lift`): 0 open, 1 closed.
double cloudyFoldLift(double fold) => ((1 - fold) * 2).clamp(0.0, 1.0);

/// One option of a [CloudySelect]: the app's own [value] under the [label]
/// the select shows; a disabled option shows and takes no pick.
@immutable
class CloudySelectOption<T> {
  /// Constructs an option.
  // ignore: unnecessary_type_name_in_constructor
  const CloudySelectOption({
    required this.value,
    required this.label,
    this.enabled = true,
  });

  /// The app's value for this option.
  final T value;

  /// What the select shows for it, sentence case.
  final String label;

  /// Whether the user can pick it.
  final bool enabled;
}

/// A select: the picked option's label in a trigger that opens the options;
/// on iOS 26+, Apple's own pop-up menu button.
///
/// ```dart
/// CloudySelect<Env>(
///   value: env,
///   options: const [
///     CloudySelectOption(value: Env.production, label: 'Production'),
///     CloudySelectOption(value: Env.staging, label: 'Staging'),
///   ],
///   onChanged: (value) => setState(() => env = value),
///   semanticLabel: 'Environment',
/// )
/// ```
///
/// [value] is always one of the [options] (asserted in debug), as the web's
/// select and Apple's pop-up button always hold one pick: a form that needs a
/// "pick one" state adds an option for it.
///
/// On Android, back (the button, or a committed back gesture) with the
/// options open closes them as a press outside does, with no pick, and
/// leaves the page under it. A screen reader's action on a control outside
/// the options and the trigger is a press outside too. A pop sent from a
/// pick, a screen reader's action on another control (after an await too),
/// or a route pushed over the page leaves the page; any other pop of the
/// select's route while they are open (a timer's, a stream's) closes them
/// the same way instead. A [PopScope] or `WillPopScope` vetoing that route's
/// pop hears back first, and they stay open. While they are open,
/// `Navigator.canPop` reads true on a first route. A select mounted above
/// the app's [Navigator] leaves back to the navigator.
class CloudySelect<T> extends StatefulWidget {
  /// Constructs a [CloudySelect].
  // ignore: unnecessary_type_name_in_constructor
  const CloudySelect({
    required this.value,
    required this.options,
    required this.onChanged,
    super.key,
    this.invalid = false,
    this.focusNode,
    this.autofocus = false,
    this.semanticLabel,
  });

  /// The picked option's value.
  final T value;

  /// The options, top to bottom; at least one.
  final List<CloudySelectOption<T>> options;

  /// Invoked with the value of each option the user picks. Null disables the
  /// select.
  final ValueChanged<T>? onChanged;

  /// Whether the field is invalid: the danger edge, open or shut; on iOS 26+
  /// Apple's button's title and chevrons in the glass danger text colour.
  final bool invalid;

  /// The focus node the select's keys run on. One is created and disposed
  /// when null. The select never writes its `canRequestFocus`: a node the
  /// app turns away from focus stays out of it, and a disabled select keeps
  /// focus off it from above.
  final FocusNode? focusNode;

  /// Whether the select requests focus on mount.
  final bool autofocus;

  /// The accessible name (the field label). Defaults to the picked label.
  final String? semanticLabel;

  @override
  State<CloudySelect<T>> createState() => _CloudySelectState<T>();
}

// The select whose panel is open, so opening another closes it (the web's
// `selectControllers`).
_CloudySelectState<Object?>? _openSelect;

class _CloudySelectState<T> extends State<CloudySelect<T>>
    with TickerProviderStateMixin {
  late FocusNode _focusNode;
  // The trigger's press: its hover, ring and semantics. The select's own node
  // sits inside it, so the press reads focused while the keys stay the
  // select's; it is never a Tab stop of its own.
  final FocusNode _pressNode = FocusNode(
    skipTraversal: true,
    debugLabel: 'CloudySelect trigger',
  );
  // The web keeps the `--fold` and `.select-menu` opacity transitions under
  // reduced motion, so the OS disable-animations flag must not cut either
  // clock to the 5% a normal controller runs under it; cutting one alone
  // desyncs the fold from the fade.
  late final AnimationController _fold = AnimationController(
    vsync: this,
    value: 1,
    animationBehavior: AnimationBehavior.preserve,
  )..addStatusListener(_onFold);
  // The panel's reduced-motion fade, on its own clock so a reversal starts
  // from the opacity on screen, as the web's opacity transition does.
  late final AnimationController _fade = AnimationController(
    vsync: this,
    animationBehavior: AnimationBehavior.preserve,
  );
  OverlayPortalController _portal = OverlayPortalController();
  final ScrollController _scroll = ScrollController();
  final GlobalKey _viewport = GlobalKey();
  final List<GlobalKey> _rowKeys = [];
  late final CloudyPanelBack _back = CloudyPanelBack(_close);
  bool _open = false;
  bool _up = false;
  // The side the panel opened on, decided at its first layout after each
  // open and held through the open and the exit (`ui.js`: "`.select-up`
  // stays"); null until then.
  bool? _side;
  int _active = 0;
  // The active row last announced, reset on each open so a reopen speaks.
  int? _announced;
  ({List<String> labels, TextScaler scaler, TextStyle style, double width})?
  _floor;

  // The web's close curve, written inline beside `.select`'s base
  // `transition: --fold var(--dur-out-near) cubic-bezier(0.55, 0, 1, 0.45)`.
  static const Cubic _foldCloseCurve = Cubic(0.55, 0, 1, 0.45);

  bool get _enabled => widget.onChanged != null;

  // Each touch pressed outside while focused, by pointer, held until its
  // release decides whether it was a tap, or until it ends anywhere else.
  final Map<int, _TouchOutside> _touchesOutside = {};

  int get _picked {
    final at = widget.options.indexWhere((o) => o.value == widget.value);
    return math.max(at, 0);
  }

  @override
  void initState() {
    super.initState();
    _focusNode = widget.focusNode ?? FocusNode();
    _focusNode.addListener(_onFocus);
    _debugCheck();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _back.sync();
  }

  @override
  void didUpdateWidget(covariant CloudySelect<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      _focusNode.removeListener(_onFocus);
      if (oldWidget.focusNode == null) _focusNode.dispose();
      _focusNode = widget.focusNode ?? FocusNode();
      _focusNode.addListener(_onFocus);
    }
    _debugCheck();
    if (_open && !_enabled) {
      // Rebuilding already: the close needs no setState of its own.
      _close(rebuild: false);
    } else if (_active >= widget.options.length) {
      _active = _picked;
    }
  }

  @override
  void dispose() {
    if (identical(_openSelect, this)) _openSelect = null;
    _back.release();
    _focusNode.removeListener(_onFocus);
    if (widget.focusNode == null) _focusNode.dispose();
    _touchesOutside.keys.toList().forEach(_forgetTouch);
    _pressNode.dispose();
    _fold.dispose();
    _fade.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _debugCheck() {
    assert(
      widget.options.isNotEmpty,
      'CloudySelect: a select needs at least one option',
    );
    assert(
      widget.options.any((o) => o.value == widget.value),
      'CloudySelect: value ${widget.value} is none of the options; the value '
      'is always one of them (add an option for a "pick one" state)',
    );
  }

  // The web closes on the trigger's blur.
  void _onFocus() {
    if (!_focusNode.hasFocus && _open) _close();
  }

  void _onFold(AnimationStatus status) {
    if (status == AnimationStatus.completed && !_open && _portal.isShowing) {
      setState(_portal.hide);
    }
  }

  void _driveFold() {
    final target = _open ? 0.0 : 1.0;
    // Reduced motion: the panel fades instead of folding, so the fold runs
    // linear over the fade's own clock (`--dur-near` open, `--dur-out`
    // close) and the costume tracks it with no window.
    if (cloudyReduceMotion(context)) {
      final duration = _open ? CloudyMotion.near : CloudyMotion.outTint;
      _fold.animateTo(target, duration: duration);
      _fade.animateTo(
        1 - target,
        duration: duration,
        curve: CloudyMotion.standard,
      );
      return;
    }
    _fade.value = 1 - target;
    final duration = _open ? CloudyMotion.near : CloudyMotion.outNear;
    final curve = _open ? CloudyMotion.easeOut : _foldCloseCurve;
    _fold.animateTo(target, duration: duration, curve: curve);
  }

  void _show() {
    if (_open || !_enabled) return;
    final other = _openSelect;
    if (other != null && !identical(other, this)) other._close();
    _openSelect = this;
    // A pointer open focuses the select, as the web's click focuses its
    // button, so the keys run from it.
    if (!_focusNode.hasFocus) _focusNode.requestFocus();
    setState(() {
      _open = true;
      _active = _picked;
      _announced = null;
      _side = null;
      if (!_portal.isShowing) _portal = OverlayPortalController()..show();
    });
    _back.hold(context);
    _driveFold();
    _announce();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(_active));
  }

  void _close({bool rebuild = true}) {
    if (!_open) return;
    if (identical(_openSelect, this)) _openSelect = null;
    // Before a pick's onChanged, so a pop it sends reaches the page.
    _back.release();
    if (rebuild) {
      setState(() => _open = false);
    } else {
      _open = false;
    }
    _driveFold();
  }

  // A press anywhere else closes the panel; it blurs the select as a press
  // off a focused web control drops its `:focus`: a mouse or a stylus at
  // once, a touch only once it proves a tap, so a touch scroll keeps focus
  // as the browser and Flutter's own text field keep it.
  void _onPressOutside(PointerDownEvent event) {
    _close();
    if (event.kind == PointerDeviceKind.touch) {
      // Only a focused select has a focus the tap could drop.
      if (_focusNode.hasFocus) _trackTouch(event);
      return;
    }
    if (_focusNode.hasFocus) _focusNode.unfocus();
  }

  // Follows the touch to its end wherever it ends: a cancel, or a release
  // inside the select, never reaches [_onReleaseOutside].
  void _trackTouch(PointerDownEvent event) {
    _forgetTouch(event.pointer);
    _touchesOutside[event.pointer] = _TouchOutside(event.position);
    GestureBinding.instance.pointerRouter.addRoute(event.pointer, _onTouch);
  }

  // The pointer router runs after the tap region, so a release outside is
  // judged before it is forgotten here.
  void _onTouch(PointerEvent event) {
    if (event is PointerUpEvent || event is PointerCancelEvent) {
      _forgetTouch(event.pointer);
    }
  }

  void _forgetTouch(int pointer) {
    final touch = _touchesOutside.remove(pointer);
    if (touch == null) return;
    touch.dispose();
    GestureBinding.instance.pointerRouter.removeRoute(pointer, _onTouch);
  }

  void _onReleaseOutside(PointerUpEvent event) {
    final down = _touchesOutside[event.pointer];
    if (down == null) return;
    _forgetTouch(event.pointer);
    final slop =
        MediaQuery.maybeGestureSettingsOf(context)?.touchSlop ?? kTouchSlop;
    // A tap moves no further than the slop and lifts before a long press;
    // the browser sends no click after either.
    if (down.long || (event.position - down.at).distance > slop) return;
    // The release reaches this region ahead of any tap recognizer, so a
    // control the tap lands on takes focus after the blur.
    if (_focusNode.hasFocus) _focusNode.unfocus();
  }

  void _pick(int index) {
    final option = widget.options[index];
    if (!option.enabled) return;
    _close();
    // The web's pick closes with focus on the trigger, a pointer's too.
    _focusNode.requestFocus();
    widget.onChanged?.call(option.value);
  }

  // The enabled row [step] rows on from the active one, wrapping.
  void _walk(int step) {
    final options = widget.options;
    for (var k = 1; k <= options.length; k++) {
      final at =
          ((_active + step * k) % options.length + options.length) %
          options.length;
      if (options[at].enabled) {
        _activate(at);
        return;
      }
    }
  }

  void _jump({required bool first}) {
    final options = widget.options;
    final enabled = [
      for (final (i, o) in options.indexed)
        if (o.enabled) i,
    ];
    if (enabled.isEmpty) return;
    _activate(first ? enabled.first : enabled.last);
  }

  void _activate(int index, {bool announce = true}) {
    if (index != _active) setState(() => _active = index);
    if (announce) _announce();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(index));
  }

  // The web names the active row through `aria-activedescendant`; Flutter
  // has no such link (the command palette's reading), so it is announced.
  void _announce() {
    if (_announced == _active) return;
    _announced = _active;
    final label = widget.options[_active].label;
    final view = View.of(context);
    final direction = Directionality.of(context);
    // A select gone by the end of the frame has no active row to name.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(SemanticsService.sendAnnouncement(view, label, direction));
    });
  }

  // Keeps the active row inside the panel's own scroller, never scrolling
  // anything outside it (the web's `scrollIntoBox`).
  void _reveal(int index) {
    if (!mounted || !_scroll.hasClients || index >= _rowKeys.length) return;
    final row = _rowKeys[index].currentContext?.findRenderObject();
    final viewport = _viewport.currentContext?.findRenderObject();
    if (row is! RenderBox || viewport is! RenderBox) return;
    final offset = _scroll.offset;
    final top = row.localToGlobal(Offset.zero, ancestor: viewport).dy + offset;
    final bottom = top + row.size.height;
    final height = viewport.size.height;
    if (top < offset) {
      _scroll.jumpTo(top);
    } else if (bottom > offset + height) {
      _scroll.jumpTo(bottom - height);
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (!_enabled || (event is! KeyDownEvent && event is! KeyRepeatEvent)) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final down = event is KeyDownEvent;
    final activates =
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.space;
    if (key == LogicalKeyboardKey.tab) {
      // Tab closes and lets focus move on as it would.
      _close();
      return KeyEventResult.ignored;
    }
    // An Enter or Space press holds its key, so a pick whose onChanged
    // moves focus leaks none of its repeats to the app.
    if (!_open) {
      if (activates && down) return CloudyKeyVerdict.fire.apply(event, _show);
      if (key == LogicalKeyboardKey.arrowDown ||
          key == LogicalKeyboardKey.arrowUp) {
        _show();
        return KeyEventResult.handled;
      }
      return activates ? KeyEventResult.handled : KeyEventResult.ignored;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      _walk(1);
    } else if (key == LogicalKeyboardKey.arrowUp) {
      _walk(-1);
    } else if (key == LogicalKeyboardKey.home) {
      _jump(first: true);
    } else if (key == LogicalKeyboardKey.end) {
      _jump(first: false);
    } else if (activates) {
      if (down) return CloudyKeyVerdict.fire.apply(event, () => _pick(_active));
    } else if (key == LogicalKeyboardKey.escape) {
      if (down) _close();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  // The panel's first layout after an open decides its side; the trigger's
  // seam corners follow on the next frame.
  void _latchSide(bool up) {
    _side = up;
    if (up == _up) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && up != _up) setState(() => _up = up);
    });
  }

  /// The select's width floor: the widest option as the trigger would show
  /// it, so no pick truncates and every pick keeps one width.
  double _measureFloor(BuildContext context) {
    final labels = [for (final o in widget.options) o.label];
    final scaler = MediaQuery.textScalerOf(context);
    // The style the value's Text resolves, the platform's bold text included.
    var style = DefaultTextStyle.of(context).style.merge(_valueStyle);
    if (MediaQuery.boldTextOf(context)) {
      style = style.merge(const TextStyle(fontWeight: FontWeight.bold));
    }
    final cached = _floor;
    if (cached != null &&
        cached.scaler == scaler &&
        cached.style == style &&
        listEquals(cached.labels, labels)) {
      return cached.width;
    }
    var widest = 0.0;
    for (final label in labels) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        textScaler: scaler,
      )..layout();
      widest = math.max(widest, painter.width);
      painter.dispose();
    }
    final width = widest.ceilToDouble() + CloudySelectTrigger.chrome;
    _floor = (labels: labels, scaler: scaler, style: style, width: width);
    return width;
  }

  @override
  Widget build(BuildContext context) => CloudyNativeSwitchover(
    builder: (context, {required native}) =>
        native ? _apple(context) : _drawn(context),
  );

  Widget _apple(BuildContext context) {
    final control = _AppleSelect<T>(select: widget, focusNode: _focusNode);
    // In a setting row the select keeps at least the web's 200px slot
    // beside the text, Apple's button at its own width at the row's end, as
    // UIKit's own rows set it; stacked or outside a row, at its own width at
    // the start. One structure either way, so crossing the 768 rule keeps
    // Apple's button rather than building a new one.
    final slot = CloudySettingControlScope.widthOf(context, 200);
    return ConstrainedBox(
      constraints: BoxConstraints(minWidth: slot ?? 0),
      child: Align(
        alignment: slot == null
            ? AlignmentDirectional.centerStart
            : AlignmentDirectional.centerEnd,
        widthFactor: 1,
        heightFactor: 1,
        child: control,
      ),
    );
  }

  Widget _drawn(BuildContext context) {
    final options = widget.options;
    while (_rowKeys.length < options.length) {
      _rowKeys.add(GlobalKey());
    }
    if (_rowKeys.length > options.length) _rowKeys.length = options.length;
    final floor = _measureFloor(context);
    // In a setting row the select takes the web's 200px beside the text and
    // fills the row stacked; its floor outgrows either for a long option.
    final scope = context
        .dependOnInheritedWidgetOfExactType<CloudySettingControlScope>();
    final width = scope == null
        ? floor
        : scope.beside
        ? math.max<double>(200, floor)
        : double.infinity;
    final picked = options[_picked];
    return TapRegion(
      groupId: this,
      onTapOutside: _onPressOutside,
      onTapUpOutside: _onReleaseOutside,
      child: OverlayPortal.overlayChildLayoutBuilder(
        controller: _portal,
        overlayChildBuilder: _overlay,
        // A screen reader's tap on the open select's trigger is no press
        // outside: the trigger closes it itself.
        child: _back.inside(
          active: _open,
          SizedBox(
            width: width,
            child: CloudySelectTrigger(
              value: picked.label,
              onPressed: _enabled ? (_open ? _close : _show) : null,
              expanded: _open,
              up: _up,
              fold: _fold,
              invalid: widget.invalid,
              pressNode: _pressNode,
              focusNode: _focusNode,
              autofocus: widget.autofocus,
              onKeyEvent: _onKey,
              semanticLabel: widget.semanticLabel,
            ),
          ),
        ),
      ),
    );
  }

  Widget _overlay(BuildContext context, OverlayChildLayoutInfo info) {
    final trigger = MatrixUtils.transformRect(
      info.childPaintTransform,
      Offset.zero & info.childSize,
    );
    final picked = _picked;
    return CustomSingleChildLayout(
      delegate: _PanelLayout(
        trigger: trigger,
        side: _side,
        onDecide: _latchSide,
      ),
      child: _back.inside(
        TapRegion(
          groupId: this,
          child: _Panel(
            fold: _fold,
            fade: _fade,
            open: _open,
            up: _up,
            invalid: widget.invalid,
            scroll: _scroll,
            viewport: _viewport,
            rows: [
              for (final (i, option) in widget.options.indexed)
                KeyedSubtree(
                  key: _rowKeys[i],
                  child: _Option(
                    label: option.label,
                    enabled: option.enabled,
                    picked: i == picked,
                    active: i == _active,
                    onPick: () => _pick(i),
                    onHover: () => _activate(i, announce: false),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One touch pressed outside the select: where it went down, and whether it
/// has been held for a long press, on the long-press recognizer's own
/// timeout.
class _TouchOutside {
  /// Starts the long-press clock for a touch down at [at].
  // ignore: unnecessary_type_name_in_constructor
  _TouchOutside(this.at) {
    _timer = Timer(kLongPressTimeout, () => long = true);
  }

  final Offset at;
  bool long = false;
  late final Timer _timer;

  void dispose() => _timer.cancel();
}

/// The select on iOS 26+: Apple's pop-up menu button in its own platform
/// view, the options as data. Apple's button takes its own touches, draws
/// its menu off itself and checks the picked row, and its own Flutter node
/// reads it and opens the menu; the select keeps its one place in the focus
/// order, and Enter, Space or ArrowDown on it open Apple's menu.
class _AppleSelect<T> extends StatefulWidget {
  /// Constructs the native select.
  // ignore: unnecessary_type_name_in_constructor
  const _AppleSelect({required this.select, required this.focusNode});

  final CloudySelect<T> select;
  final FocusNode focusNode;

  @override
  State<_AppleSelect<T>> createState() => _AppleSelectState<T>();
}

class _AppleSelectState<T> extends State<_AppleSelect<T>> {
  final CloudyNativePrimaryAction _open = CloudyNativePrimaryAction();

  bool get _enabled => widget.select.onChanged != null;

  bool get _focused =>
      widget.focusNode.hasFocus &&
      FocusManager.instance.highlightMode == FocusHighlightMode.traditional;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addHighlightModeListener(_handleHighlightMode);
  }

  @override
  void dispose() {
    FocusManager.instance.removeHighlightModeListener(_handleHighlightMode);
    super.dispose();
  }

  void _handleHighlightMode(FocusHighlightMode mode) {
    if (mounted) setState(() {});
  }

  // Before the view exists a key is left to whatever else wants it, an
  // Enter or Space press with its repeats: only a kept press holds its key.
  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    // ArrowDown opens on its press, held as an Enter press is, so its
    // repeats never reach directional focus behind Apple's menu.
    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      return _enabled && event is KeyDownEvent && _open.run()
          ? CloudyKeyVerdict.fire.apply(event, null)
          : KeyEventResult.ignored;
    }
    final verdict = cloudyActivationKey(event, takes: _enabled);
    if (verdict == CloudyKeyVerdict.fire && !_open.run()) {
      return KeyEventResult.ignored;
    }
    return verdict.apply(event, null);
  }

  void _onChanged(int index) {
    final options = widget.select.options;
    widget.select.onChanged?.call(options[index].value);
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final select = widget.select;
    final options = select.options;
    final picked = math.max(
      options.indexWhere((o) => o.value == select.value),
      0,
    );
    // Disabled vetoes focus as an ancestor, so the app's own node keeps the
    // `canRequestFocus` the app gave it, read live.
    return ExcludeFocus(
      excluding: !_enabled,
      child: Focus(
        focusNode: widget.focusNode,
        autofocus: select.autofocus,
        includeSemantics: false,
        onFocusChange: (_) => setState(() {}),
        onKeyEvent: _onKeyEvent,
        child: CloudyNativeControl<int>(
          kind: CloudyNativeSelect(
            options: [for (final o in options) o.label],
            optionsEnabled: [for (final o in options) o.enabled],
            value: picked,
            enabled: _enabled,
            label: select.semanticLabel,
            // Apple's glass title keeps its label colour; invalid turns the
            // title and the chevrons the danger text a glass surface takes
            // (the web glass block's re-floor): Apple's capsule is glass.
            // Its ground stays native's, so the token is read directly
            // rather than through cloudyGlassPalette.
            invalid: select.invalid,
            tint: select.invalid ? p.glassDangerText : null,
          ),
          onChanged: _enabled ? _onChanged : null,
          focused: _focused,
          primaryAction: _open,
        ),
      ),
    );
  }
}

/// The `.select-trigger`, internal to [CloudySelect]: the closed and open
/// costumes on the select's fold, the select's keys on its own node inside
/// the press. Internal.
class CloudySelectTrigger extends StatelessWidget {
  /// Constructs a [CloudySelectTrigger].
  // ignore: unnecessary_type_name_in_constructor
  const CloudySelectTrigger({
    required this.value,
    required this.onPressed,
    required this.fold,
    required this.pressNode,
    required this.focusNode,
    required this.onKeyEvent,
    super.key,
    this.expanded = false,
    this.up = false,
    this.invalid = false,
    this.autofocus = false,
    this.semanticLabel,
  });

  /// What the trigger lays out beside its value: the 12px text inset, the
  /// 8px gap, the 14px caret and the 10px right inset.
  static const double chrome = CloudySpace.s3 + CloudySpace.s2 + 14 + 10;

  /// The picked option's label.
  final String value;

  /// Invoked on a tap release. Null means disabled.
  final VoidCallback? onPressed;

  /// The select's fold: 0 open, 1 closed.
  final Animation<double> fold;

  /// The press's own node, never a Tab stop.
  final FocusNode pressNode;

  /// The select's node, inside the press: the one Tab stop.
  final FocusNode focusNode;

  /// The select's keys.
  final FocusOnKeyEventCallback onKeyEvent;

  /// Whether the panel is open (the open costume and the caret's 180 turn).
  final bool expanded;

  /// Whether the panel opens upward, so the seam is the top edge.
  final bool up;

  /// Whether the field is invalid: the danger edge, open or shut.
  final bool invalid;

  /// Whether the select requests focus on mount.
  final bool autofocus;

  /// The accessible name (the field label). Defaults to [value].
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final platform = Theme.of(context).platform;
    final coarse =
        platform == TargetPlatform.iOS || platform == TargetPlatform.android;
    // --ctl on every platform; on a phone the value's line grows it when the
    // text scale needs more, as the field does.
    final height = coarse
        ? math.max(
            CloudyControls.md,
            MediaQuery.textScalerOf(context).scale(_valueStyle.fontSize!) *
                _valueStyle.height!,
          )
        : CloudyControls.md;
    final disabled = onPressed == null;
    // No jelly press: the web's press block names `.btn` and `.tab-box`, not
    // the trigger. Hover, focus, keyboard and semantics all stay. Drawn under
    // the 44 floor on a phone: the iOS ring keeps its tap area.
    return CloudySmallTargets(
      child: CloudyPress(
        onPressed: onPressed,
        focusNode: pressNode,
        squash: false,
        expanded: expanded,
        semanticLabel: semanticLabel ?? value,
        // With a field label the picked option is the node's value (the web's
        // combobox reads its button text after its label).
        semanticValue: semanticLabel == null ? null : value,
        builder:
            (context, {required hovered, required pressed, required focused}) {
              final closed = cloudySelectTriggerClosed(
                p,
                // The trigger's focus is the web's `:focus` (any focus), not
                // the `:focus-visible` outline the builder's `focused`
                // tracks.
                focused: pressNode.hasFocus,
                hovered: hovered,
                invalid: invalid,
                disabled: disabled,
              );
              final openEdge = invalid ? p.danger : p.accent;
              final ringColor = invalid
                  ? CloudyMix.tint(p.danger, 0.30, p.glassGround, p)
                  : p.accentLine;
              // Disabled vetoes focus as an ancestor, so the select's node
              // keeps the `canRequestFocus` the app gave it, read live.
              return ExcludeFocus(
                excluding: disabled,
                child: Focus(
                  focusNode: focusNode,
                  autofocus: autofocus,
                  includeSemantics: false,
                  onKeyEvent: onKeyEvent,
                  child: AnimatedBuilder(
                    animation: fold,
                    builder: (context, child) => _ClosedTint(
                      target: (
                        edge: closed.edge,
                        ring: pressNode.hasFocus ? 3 : 0,
                        ringColor: ringColor,
                      ),
                      // `.select:is(.open, .closing) > .select-trigger` sets
                      // `transition: none`: off the shut rest the fold is the
                      // one clock and the target lands on its frame.
                      duration: fold.value == 1 && !expanded
                          ? CloudyMotion.tint
                          : Duration.zero,
                      builder: (context, tint) {
                        final reduce = cloudyReduceMotion(context);
                        final seal = reduce
                            ? fold.value
                            : cloudyFoldSeal(fold.value);
                        final lift = reduce
                            ? 1 - fold.value
                            : cloudyFoldLift(fold.value);
                        final seamCorner = Radius.circular(
                          CloudyRadii.r1 * seal,
                        );
                        const corner = Radius.circular(CloudyRadii.r1);
                        // The web's `0 0 0 calc(var(--seal) * var(--ring))`:
                        // none once the seal has opened or the ring is down.
                        final spread = tint.ring * seal;
                        // The open trigger's `color-mix(in oklab, ...)` on the
                        // fold.
                        Color mix(Color a, Color b, double t) =>
                            cloudyOklabLerp(a, b, t, p.declared);
                        return _body(
                          context,
                          fill: mix(p.well, p.surface1, lift),
                          edge: mix(openEdge, tint.edge, seal),
                          seam: mix(p.line, tint.edge, seal),
                          value: closed.value,
                          caret: closed.caret,
                          radius: up
                              ? BorderRadius.vertical(
                                  top: seamCorner,
                                  bottom: corner,
                                )
                              : BorderRadius.vertical(
                                  top: corner,
                                  bottom: seamCorner,
                                ),
                          halo: spread > 0
                              ? BoxShadow(
                                  color: tint.ringColor,
                                  spreadRadius: spread,
                                )
                              : null,
                          height: height,
                        );
                      },
                    ),
                  ),
                ),
              );
            },
      ),
    );
  }

  Widget _body(
    BuildContext context, {
    required Color fill,
    required Color edge,
    required Color seam,
    required Color value,
    required Color caret,
    required BorderRadius radius,
    required BoxShadow? halo,
    required double height,
  }) {
    final reduce = cloudyReduceMotion(context);
    final caretDuration = reduce
        ? Duration.zero
        : (expanded ? CloudyMotion.near : CloudyMotion.outNear);
    return Container(
      key: const ValueKey('cloudySelectTriggerBox'),
      height: height,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: radius,
        boxShadow: halo == null ? null : [halo],
      ),
      child: CustomPaint(
        key: const ValueKey('cloudySelectTriggerBorder'),
        foregroundPainter: CloudySelectBorderPainter(
          edge: edge,
          seam: seam,
          radius: radius,
          seamTop: up,
        ),
        child: Padding(
          // The web `.input`'s 12px text inset and the trigger's 10px right
          // inset.
          padding: const EdgeInsets.only(left: CloudySpace.s3, right: 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  this.value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _valueStyle.copyWith(color: value),
                ),
              ),
              const SizedBox(width: CloudySpace.s2),
              AnimatedRotationPreserved(
                turns: expanded ? 0.5 : 0,
                duration: caretDuration,
                curve: CloudyMotion.standard,
                child: TweenAnimationBuilderPreserved<Color?>(
                  tween: ColorTween(end: caret),
                  duration: CloudyMotion.tint,
                  curve: CloudyMotion.standard,
                  builder: (context, color, child) => IconTheme(
                    data: IconThemeData(color: color, size: 14),
                    child: child!,
                  ),
                  child: const _SelectCaret(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The shut costume's tinted parts: the edge, and the halo as the web's
/// `--ring` spread at its `--ring-color`.
typedef _Tint = ({Color edge, double ring, Color ringColor});

/// Tints the shut costume toward [target] on the web `.input`'s
/// `border-color` and `box-shadow` transitions, one each.
class _ClosedTint extends ImplicitlyAnimatedWidget {
  /// Constructs the tint.
  // ignore: unnecessary_type_name_in_constructor
  const _ClosedTint({
    required this.target,
    required this.builder,
    required super.duration,
  }) : super(curve: CloudyMotion.standard);

  final _Tint target;

  final Widget Function(BuildContext context, _Tint tint) builder;

  @override
  AnimatedWidgetBaseState<_ClosedTint> createState() => _ClosedTintState();
}

// The web reduces no `.input` transition, so the OS disable-animations flag
// must not cut the tint to the 5% a normal controller runs under it.
class _ClosedTintState extends AnimatedWidgetBaseState<_ClosedTint>
    with PreservedClock<_ClosedTint>, CssTransitionClock<_ClosedTint> {
  late final CssTransition<Color?> _edge;

  // The halo's spread and colour: one `box-shadow`.
  late final CssTransition<(double, Color)> _halo;

  static (double, Color) _haloOf(_Tint t) => (t.ring, t.ringColor);

  @override
  void initState() {
    super.initState();
    _edge = css.color(widget.target.edge);
    _halo = css.add(
      _haloOf(widget.target),
      (a, b, t) => (lerpDouble(a.$1, b.$1, t)!, css.lerpColor(a.$2, b.$2, t)!),
      shortens: true,
    );
  }

  @override
  void didUpdateWidget(_ClosedTint oldWidget) {
    super.didUpdateWidget(oldWidget);
    final edge = widget.target.edge;
    final halo = _haloOf(widget.target);
    // A tint in flight when the fold takes over would keep playing under it,
    // and the fold's first resting frame applies what arrived during the
    // close: `.closing`'s `transition: none` lands both.
    if (widget.duration == Duration.zero ||
        oldWidget.duration == Duration.zero) {
      _edge.land(edge);
      _halo.land(halo);
      return;
    }
    _edge.retarget(edge, widget.duration, widget.curve);
    _halo.retarget(halo, widget.duration, widget.curve);
  }

  @override
  Widget build(BuildContext context) {
    final (ring, ringColor) = _halo.value;
    return widget.builder(context, (
      edge: _edge.value!,
      ring: ring,
      ringColor: ringColor,
    ));
  }
}

// The value's face: 14px 400 at 1.4.
final TextStyle _valueStyle = CloudyType.base.copyWith(height: 1.4);

/// The closed costume's edge, value and caret (the fold's closed target).
({Color edge, Color value, Color caret}) cloudySelectTriggerClosed(
  CloudyPalette p, {
  required bool focused,
  required bool hovered,
  required bool invalid,
  required bool disabled,
}) {
  if (disabled) {
    return (edge: p.line, value: p.textDisabled, caret: p.textDisabled);
  }
  final Color edge;
  if (focused) {
    edge = invalid ? p.danger : p.accent;
  } else if (invalid) {
    edge = p.danger;
  } else if (hovered) {
    edge = p.surface3;
  } else {
    edge = p.line;
  }
  return (edge: edge, value: p.text, caret: hovered ? p.text3 : p.text4);
}

/// The resolved trigger costume for one static state, with the CSS cascade
/// precedence: disabled outranks everything, open is the focus state (three
/// accent sides over a line seam, flat bottom corners), focus rings the closed
/// trigger, invalid turns the edge danger, hover steps the edge to surface3.
typedef CloudySelectTriggerColors = ({
  Color fill,
  Color edge,
  Color seam,
  Color? halo,
  Color value,
  Color caret,
  BorderRadius radius,
});

/// Resolves a trigger's static costume. The caret is `text3` whenever the
/// trigger is hovered and enabled (the web's `.select-trigger:hover
/// .select-caret`), independent of focus, invalid or open.
CloudySelectTriggerColors cloudySelectTriggerColors(
  CloudyPalette p, {
  required bool expanded,
  required bool focused,
  required bool hovered,
  required bool invalid,
  required bool disabled,
}) {
  final closed = cloudySelectTriggerClosed(
    p,
    focused: focused,
    hovered: hovered,
    invalid: invalid,
    disabled: disabled,
  );
  if (disabled) {
    return (
      fill: p.well,
      edge: p.line,
      seam: p.line,
      halo: null,
      value: p.textDisabled,
      caret: p.textDisabled,
      radius: CloudyRadii.all,
    );
  }
  if (expanded) {
    return (
      fill: p.surface1,
      edge: invalid ? p.danger : p.accent,
      seam: p.line,
      halo: null,
      value: p.text,
      caret: closed.caret,
      radius: const BorderRadius.vertical(top: Radius.circular(CloudyRadii.r1)),
    );
  }
  return (
    fill: p.well,
    edge: closed.edge,
    seam: closed.edge,
    halo: focused
        ? (invalid
              ? CloudyMix.tint(p.danger, 0.30, p.glassGround, p)
              : p.accentLine)
        : null,
    value: closed.value,
    caret: closed.caret,
    radius: CloudyRadii.all,
  );
}

/// The `.select-caret`: the sprite's `i-chevron-down` in the 14px box the
/// trigger's IconTheme states.
class _SelectCaret extends StatelessWidget {
  /// Constructs the caret glyph.
  // ignore: unnecessary_type_name_in_constructor
  const _SelectCaret();

  @override
  Widget build(BuildContext context) =>
      const CloudyIcon(CloudyIcons.chevronDown);
}

/// Strokes the trigger's 1px outline on the box's own rounded rect, so the
/// corners carry the line: the edge colour all round, then the seam colour
/// along the run between the seam's corners, the bottom one or, for a panel
/// opening upward, the top one (the web's seam border colour while the fold
/// opens).
class CloudySelectBorderPainter extends CustomPainter {
  /// Constructs the outline painter.
  // ignore: unnecessary_type_name_in_constructor
  const CloudySelectBorderPainter({
    required this.edge,
    required this.seam,
    required this.radius,
    this.seamTop = false,
  });

  /// The edge colour of the three sides off the seam.
  final Color edge;

  /// The seam run's colour.
  final Color seam;

  /// The box's corner radii, shared with the fill.
  final BorderRadius radius;

  /// Whether the seam is the top edge.
  final bool seamTop;

  /// The outline as per-side colours, for reading the costume.
  Border get sides => Border(
    top: BorderSide(color: seamTop ? seam : edge),
    left: BorderSide(color: edge),
    right: BorderSide(color: edge),
    bottom: BorderSide(color: seamTop ? edge : seam),
  );

  @override
  void paint(Canvas canvas, Size size) {
    // The stroke centres half a pixel inside the box, as a 1px CSS border
    // sits inside its border box.
    final rrect = radius.toRRect(Offset.zero & size).deflate(0.5);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = edge;
    canvas.drawRRect(rrect, paint);
    if (seam == edge) return;
    // The run ends inside the side strokes' own pixel columns, so a square
    // seam corner keeps the edge colour, as the web's side border owns it.
    final (start, end, y) = seamTop
        ? (rrect.tlRadiusX, rrect.trRadiusX, rrect.top)
        : (rrect.blRadiusX, rrect.brRadiusX, rrect.bottom);
    canvas.drawLine(
      Offset(rrect.left + math.max(start, 0.5), y),
      Offset(rrect.right - math.max(end, 0.5), y),
      paint..color = seam,
    );
  }

  @override
  bool shouldRepaint(covariant CloudySelectBorderPainter oldDelegate) =>
      oldDelegate.edge != edge ||
      oldDelegate.seam != seam ||
      oldDelegate.radius != radius ||
      oldDelegate.seamTop != seamTop;
}

/// Hangs the panel at the trigger's width off its bottom edge, the seam, or
/// off its top edge when the window has less room below than the panel and
/// more above (`initSelect`'s `select-up` test, with its 8px margin). The
/// side is decided once per open ([side] null) and then held.
class _PanelLayout extends SingleChildLayoutDelegate {
  /// Constructs the layout.
  // ignore: unnecessary_type_name_in_constructor
  const _PanelLayout({
    required this.trigger,
    required this.side,
    required this.onDecide,
  });

  final Rect trigger;
  final bool? side;
  final ValueChanged<bool> onDecide;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.tightFor(width: trigger.width)
          .enforce(constraints.loosen());

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    var up = side;
    if (up == null) {
      final below = size.height - trigger.bottom;
      up = below < childSize.height + 8 && trigger.top > below;
      onDecide(up);
    }
    return Offset(
      trigger.left,
      up ? trigger.top - childSize.height : trigger.bottom,
    );
  }

  @override
  bool shouldRelayout(_PanelLayout oldDelegate) =>
      oldDelegate.trigger != trigger || oldDelegate.side != side;
}

/// The `.select-menu`: surface1 under the open edge on the three sides off
/// the seam, --r-1 on its far corners, --elev-float with its --lit-2 edge
/// inside the outline, the 4px gutter, at most 240 tall and scrolling past
/// it. It travels out of the seam on the fold while its clip's near edge
/// holds station on the seam, fading on the seal's window; its shadow's room
/// closes with the seal. Reduced motion fades it in place on the fold's own
/// clock.
class _Panel extends StatelessWidget {
  /// Constructs the panel.
  // ignore: unnecessary_type_name_in_constructor
  const _Panel({
    required this.fold,
    required this.fade,
    required this.open,
    required this.up,
    required this.invalid,
    required this.scroll,
    required this.viewport,
    required this.rows,
  });

  final Animation<double> fold;
  final Animation<double> fade;
  final bool open;
  final bool up;
  final bool invalid;
  final ScrollController scroll;
  final GlobalKey viewport;
  final List<Widget> rows;

  // The shadow's room past the panel's edge (components.css `--menu-bleed`).
  static const double _bleed = 48;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    const corner = Radius.circular(CloudyRadii.r1);
    // The padding box's corner, inside the 1px outline.
    const inner = Radius.circular(CloudyRadii.r1 - 1);
    final radius = up
        ? const BorderRadius.vertical(top: corner)
        : const BorderRadius.vertical(bottom: corner);
    // The 4px gutter inside the 1px edge on the three outlined sides, as
    // Chrome lays out `padding` inside `border`; the seam side has no border
    // of its own.
    final gutter = up
        ? const EdgeInsets.fromLTRB(5, 5, 5, 4)
        : const EdgeInsets.fromLTRB(5, 4, 5, 5);
    final panel = Semantics(
      key: const ValueKey('cloudySelectMenu'),
      explicitChildNodes: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: p.surface1,
          borderRadius: radius,
          boxShadow: p.elevFloat,
        ),
        child: CustomPaint(
          foregroundPainter: _PanelEdge(
            color: invalid ? p.danger : p.accent,
            radius: radius,
            up: up,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 240),
            child: Stack(
              fit: StackFit.passthrough,
              children: [
                // --elev-float's --lit-2 is an inset shadow: it paints on the
                // padding box, inside the outline and under the rows, and
                // takes no layout.
                Positioned.fill(
                  child: Padding(
                    padding: up
                        ? const EdgeInsets.fromLTRB(1, 1, 1, 0)
                        : const EdgeInsets.fromLTRB(1, 0, 1, 1),
                    child: DecoratedBox(
                      decoration: CloudyLitEdgeDecoration(
                        border: p.litEdge2,
                        borderRadius: up
                            ? const BorderRadius.vertical(top: inner)
                            : const BorderRadius.vertical(bottom: inner),
                      ),
                    ),
                  ),
                ),
                // A row scrolled into the panel's far corner would run past
                // its curve: the rows stop at the gutter line instead, on the
                // corner the rows wear, so a row crossing it reads whole.
                _GutterClip(
                  gutter: gutter,
                  scroll: scroll,
                  child: SingleChildScrollView(
                    key: viewport,
                    controller: scroll,
                    padding: gutter,
                    // The web's `listbox` of `option`s: Flutter's nearest
                    // roles, the list node the rows' own parent.
                    child: Semantics(
                      role: SemanticsRole.list,
                      container: true,
                      explicitChildNodes: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 2,
                        children: rows,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return AnimatedBuilder(
      animation: Listenable.merge([fold, fade]),
      child: panel,
      builder: (context, child) {
        final f = fold.value;
        if (cloudyReduceMotion(context)) {
          return Opacity(opacity: fade.value.clamp(0, 1), child: child);
        }
        final shown = 1 - cloudyFoldSeal(f);
        return FractionalTranslation(
          translation: Offset(0, up ? f : -f),
          child: ClipRect(
            clipper: _FoldClip(fold: f, bleed: _bleed * shown, up: up),
            child: Opacity(opacity: shown, child: child),
          ),
        );
      },
    );
  }
}

/// The panel's clip: the near edge counter-travels the panel's own move so
/// it holds station on the seam, and the other three edges stand [bleed]
/// out for the shadow.
class _FoldClip extends CustomClipper<Rect> {
  /// Constructs the clip.
  // ignore: unnecessary_type_name_in_constructor
  const _FoldClip({required this.fold, required this.bleed, required this.up});

  final double fold;
  final double bleed;
  final bool up;

  @override
  Rect getClip(Size size) => up
      ? Rect.fromLTRB(
          -bleed,
          -bleed,
          size.width + bleed,
          size.height * (1 - fold),
        )
      : Rect.fromLTRB(
          -bleed,
          size.height * fold,
          size.width + bleed,
          size.height + bleed,
        );

  @override
  bool shouldReclip(_FoldClip oldClipper) =>
      oldClipper.fold != fold ||
      oldClipper.bleed != bleed ||
      oldClipper.up != up;
}

/// The rows' clip: the panel's box inside its [gutter], each corner at the
/// rows' own --r-1, so a row scrolled across either end of the list is cut
/// at the gutter line and rounded there, never by the panel's curve. An end
/// with no rows past it in [scroll] takes no clip, as the web's row out of
/// its view timeline takes none, so a row resting on that line keeps its own
/// edge. It clips paint only: a drag starting in the gutter still scrolls
/// the list.
class _GutterClip extends SingleChildRenderObjectWidget {
  /// Constructs the clip.
  // ignore: unnecessary_type_name_in_constructor
  const _GutterClip({
    required this.gutter,
    required this.scroll,
    required super.child,
  });

  final EdgeInsets gutter;
  final ScrollController scroll;

  @override
  _RenderGutterClip createRenderObject(BuildContext context) =>
      _RenderGutterClip(gutter, scroll);

  @override
  void updateRenderObject(BuildContext context, _RenderGutterClip render) {
    render
      ..gutter = gutter
      ..scroll = scroll;
  }
}

class _RenderGutterClip extends RenderProxyBox {
  /// Constructs the render box.
  // ignore: unnecessary_type_name_in_constructor
  _RenderGutterClip(this._gutter, this._scroll);

  // How far an end with nothing past it stands off: clear of any row.
  static const double _open = 100000;

  EdgeInsets _gutter;
  EdgeInsets get gutter => _gutter;
  set gutter(EdgeInsets value) {
    if (value == _gutter) return;
    _gutter = value;
    markNeedsPaint();
  }

  ScrollController _scroll;
  ScrollController get scroll => _scroll;
  set scroll(ScrollController value) {
    if (identical(value, _scroll)) return;
    if (attached) _scroll.removeListener(markNeedsPaint);
    _scroll = value;
    if (attached) _scroll.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  final LayerHandle<ClipRRectLayer> _clip = LayerHandle<ClipRRectLayer>();

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _scroll.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _scroll.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final position = _scroll.hasClients ? _scroll.position : null;
    final measured =
        position != null && position.hasPixels && position.hasContentDimensions;
    final before = measured && position.extentBefore > 0;
    final after = measured && position.extentAfter > 0;
    if (child == null || !(before || after)) {
      _clip.layer = null;
      if (child != null) super.paint(context, offset);
      return;
    }
    final bounds = Rect.fromLTRB(
      _gutter.left,
      before ? _gutter.top : -_open,
      size.width - _gutter.right,
      after ? size.height - _gutter.bottom : size.height + _open,
    );
    _clip.layer = context.pushClipRRect(
      needsCompositing,
      offset,
      bounds,
      RRect.fromRectAndRadius(bounds, const Radius.circular(CloudyRadii.r1)),
      super.paint,
      oldLayer: _clip.layer,
    );
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }
}

/// The panel's 1px outline on its three sides off the seam, whose own line
/// is the trigger's.
class _PanelEdge extends CustomPainter {
  /// Constructs the outline painter.
  // ignore: unnecessary_type_name_in_constructor
  const _PanelEdge({
    required this.color,
    required this.radius,
    required this.up,
  });

  final Color color;
  final BorderRadius radius;
  final bool up;

  @override
  void paint(Canvas canvas, Size size) {
    // The box grown 1px past the seam, so the seam's own run falls outside
    // the clip while the sides run to the seam's last pixel, as the web's
    // sides do beside a `border-top: none`.
    final grown = up
        ? Rect.fromLTRB(0, 0, size.width, size.height + 1)
        : Rect.fromLTRB(0, -1, size.width, size.height);
    final rrect = radius.toRRect(grown).deflate(0.5);
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..drawRRect(
        rrect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = color,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_PanelEdge oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.radius != radius ||
      oldDelegate.up != up;
}

/// One option: a `.menu-item` face, its label under the trigger's value. The
/// picked row carries the accent band (`aria-selected`), the active row the
/// hover band; a pointer over a row makes it the active one. Rows are never
/// focused: the trigger keeps focus. A disabled row reads `textDisabled` and
/// takes no pick. Drawn at 40 on a phone under the 44 floor: the hit area
/// keeps the menu rows' ring (44 on iOS, 48 on Android) and reports it as
/// the row's node.
class _Option extends StatelessWidget {
  /// Constructs an option row.
  // ignore: unnecessary_type_name_in_constructor
  const _Option({
    required this.label,
    required this.enabled,
    required this.picked,
    required this.active,
    required this.onPick,
    required this.onHover,
  });

  final String label;
  final bool enabled;
  final bool picked;
  final bool active;
  final VoidCallback onPick;
  final VoidCallback onHover;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final Color? fill;
    final Color color;
    if (!enabled) {
      fill = null;
      color = p.textDisabled;
    } else if (picked) {
      fill = p.accentQuiet;
      color = CloudyMix.accentLabel(p);
    } else if (active) {
      fill = p.surface2;
      color = p.text;
    } else {
      fill = null;
      color = p.text2;
    }
    return CloudySmallTargets(
      child: CloudyHitArea(
        child: Semantics(
          role: SemanticsRole.listItem,
          selected: picked,
          enabled: enabled,
          label: label,
          onTap: enabled ? onPick : null,
          child: ExcludeSemantics(
            child: MouseRegion(
              cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
              onHover: enabled && !active ? (_) => onHover() : null,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: enabled ? onPick : null,
                // 7 beside the panel's 1px edge and 4px gutter: the label
                // sits 12px in, under the trigger's value.
                child: CloudyMenuRowFace(
                  label: label,
                  fill: fill,
                  color: color,
                  inline: 7,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
