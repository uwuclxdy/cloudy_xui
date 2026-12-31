// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySelect: one of a list, of which only the pick is in sight. It opens as
// a menu does (grown.dart, slide_pick.dart), with the picked one right on the
// trigger: what was read there stays where it is, and the others come out over
// and under it. In a setting row it is the row that opens: the row stays as it
// is and the options come out of its edge, as wide as the row. A new pick is
// seen arriving before they go. On iOS 26+ it is Apple's own
// (native_select.dart).
//
// Focus stays on the trigger and the row the keys stand on is announced, never
// focused. ArrowDown, ArrowUp, Enter and Space open on the picked row; open,
// the arrows walk and wrap past the options that are off, Home and End jump,
// Enter and Space pick and close, Escape closes with no pick, Tab closes and
// moves on. A press outside closes it, and so does Android's back, ahead of the
// page under it (panel_back.dart); one select is open at a time. The select is
// as wide as its longest option, whatever is picked.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/entry.dart';
import 'package:cloudy_xui/src/field.dart';
import 'package:cloudy_xui/src/field_seat.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/grown.dart';
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/moving.dart' show CloudyTurning;
import 'package:cloudy_xui/src/native_control.dart';
import 'package:cloudy_xui/src/native_select.dart';
import 'package:cloudy_xui/src/own_way.dart';
import 'package:cloudy_xui/src/panel_back.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/scroll_fade.dart';
import 'package:cloudy_xui/src/setting_row.dart';
import 'package:cloudy_xui/src/slide_pick.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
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

/// One option of a `CloudySelect` or a `CloudyChoices`: the app's own [value]
/// under the [label] a person reads; a disabled option shows and takes no pick.
@immutable
class CloudySelectOption<T> {
  /// An option named [label].
  const CloudySelectOption({
    required this.value,
    required this.label,
    this.note,
    this.leading,
    this.enabled = true,
    this.semanticLabel,
  });

  /// The app's value for this option.
  final T value;

  /// Its name, sentence case.
  final String label;

  /// What it means, in a few words. Apple's menu on iOS 26+ shows none.
  final String? note;

  /// The drawing before [label] in the list, 18px unless it has a size of its
  /// own. Apple's menu on iOS 26+ shows none.
  final Widget? leading;

  /// Whether the user can pick it.
  final bool enabled;

  /// What a screen reader says for it in a list of ours, where [leading] says
  /// something the words do not; null says [label] and [note].
  final String? semanticLabel;
}

/// A select: the picked option's label in a trigger that grows into the
/// options, the picked one staying where it was; on iOS 26+, Apple's own pop-up
/// menu button.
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
/// [value] is one of the [options] (asserted in debug), or null while nothing
/// is picked: the trigger then says [placeholder]. A pick the app does not take
/// closes the list and changes nothing: the trigger shows [value], always.
///
/// A tap opens it, and so does a finger that rests on it or sets out from it
/// toward the options: the same finger then picks the one it lets go on. As the
/// control of a `CloudySettingRow` it opens the whole row, with room for a note
/// at the end of each option's line.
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
  /// A select of [options] with [value] picked.
  const CloudySelect({
    required this.value,
    required this.options,
    required this.onChanged,
    super.key,
    // PLACEHOLDER(copy)
    this.placeholder = 'Choose',
    this.label,
    this.hint,
    this.error,
    this.done,
    this.focusNode,
    this.autofocus = false,
    this.semanticLabel,
  });

  /// The picked option's value; null while none is picked.
  final T? value;

  /// The options, top to bottom; at least one.
  final List<CloudySelectOption<T>> options;

  /// Invoked with the value of each option the user picks. Null disables the
  /// select.
  final ValueChanged<T>? onChanged;

  /// What the trigger says while no option is picked.
  final String placeholder;

  /// What the select is for over its trigger; names it to a screen reader.
  final String? label;

  /// What helps to pick, under the trigger.
  final String? hint;

  /// What is wrong with the pick; it also takes the danger tone.
  final String? error;

  /// What has just happened, under the trigger.
  final String? done;

  /// The focus node the select's keys run on. One is created and disposed
  /// when null. The select never writes its `canRequestFocus`: a node the
  /// app turns away from focus stays out of it, and a disabled select keeps
  /// focus off it from above.
  final FocusNode? focusNode;

  /// Whether the select requests focus on mount.
  final bool autofocus;

  /// The accessible name (the field label). Defaults to the picked label.
  final String? semanticLabel;

  /// Which of [options] is picked, or -1. Internal.
  @internal
  int get pickedIndex => options.indexWhere((option) => option.value == value);

  @override
  State<CloudySelect<T>> createState() => _CloudySelectState<T>();
}

// The select whose options are open, so opening another closes it.
_CloudySelectState<Object?>? _openSelect;

class _CloudySelectState<T> extends State<CloudySelect<T>>
    with TickerProviderStateMixin, CloudyNamed {
  late FocusNode _focusNode;
  // The trigger's press: its look and its node for a screen reader. The
  // select's own focus node sits inside it, so the press looks focused while
  // the keys stay the select's; it is never a Tab stop of its own.
  final FocusNode _pressNode = FocusNode(
    skipTraversal: true,
    debugLabel: 'CloudySelect trigger',
  );
  late final CloudyPanelGrowth _growth = CloudyPanelGrowth(
    vsync: this,
    onGone: _onGone,
  );
  late final CloudyPanelBack _back = CloudyPanelBack(_close);
  late final _OutsideTap _outside = _OutsideTap(_blur);
  OverlayPortalController _portal = OverlayPortalController();
  final ScrollController _scroll = ScrollController();
  final GlobalKey _viewport = GlobalKey();
  final List<GlobalKey> _rows = [];
  CloudyFieldSeat? _seat;
  final GlobalKey _bodyKey = GlobalKey();

  bool _open = false;
  // The row the keys stand on, or -1 where every option is off.
  int _active = 0;
  bool get _drawings => _options.any((option) => option.leading != null);
  // The row last announced, reset on each open so a reopen speaks.
  int? _announced;
  // Whether the list has been laid with the picked one on the trigger.
  bool _laid = false;

  bool get _enabled => widget.onChanged != null;

  List<CloudySelectOption<T>> get _options => widget.options;

  // Where the keys begin: on the picked one, else on the first that is on.
  int get _start {
    final picked = widget.pickedIndex;
    return picked < 0 ? _options.indexWhere((o) => o.enabled) : picked;
  }

  @override
  void initState() {
    super.initState();
    _focusNode = widget.focusNode ?? FocusNode();
    _focusNode.addListener(_onFocus);
    _seen = CloudyGlide(vsync: this)..addListener(_onSeen);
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
    if (_open &&
        _seeing == widget.pickedIndex &&
        oldWidget.pickedIndex != widget.pickedIndex) {
      _seen
        ..hold(0)
        ..go(context, 1, moves: false);
    }
    if (_open && !_enabled) {
      // Rebuilding already: the close needs no setState of its own.
      _close(rebuild: false);
    } else if (_active >= _options.length) {
      _active = _start;
    }
  }

  @override
  void deactivate() {
    _growth.deactivate();
    _seat?.leave(this);
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _growth.activate();
  }

  @override
  void dispose() {
    if (identical(_openSelect, this)) _openSelect = null;
    _back.release();
    _outside.dispose();
    _focusNode.removeListener(_onFocus);
    if (widget.focusNode == null) _focusNode.dispose();
    _pressNode.dispose();
    _seen.dispose();
    _growth.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _debugCheck() {
    assert(
      _options.isNotEmpty,
      'CloudySelect: a select needs at least one option',
    );
    assert(
      widget.value == null || widget.pickedIndex >= 0,
      'CloudySelect: value ${widget.value} is none of the options; the value '
      'is one of them, or null while nothing is picked',
    );
  }

  // A select that loses the keys closes.
  void _onFocus() {
    if (!_focusNode.hasFocus && _open) _close();
  }

  void _onGone() {
    if (mounted && _portal.isShowing) setState(_portal.hide);
  }

  // A field being typed in on a phone keeps its keyboard; a mouse and the keys
  // move focus as they do between any two controls.
  bool get _leavesFocus =>
      cloudyTyping &&
      FocusManager.instance.highlightMode == FocusHighlightMode.touch;

  void _takeFocus() {
    if (!_focusNode.hasFocus && !_leavesFocus) _focusNode.requestFocus();
  }

  void _blur() {
    if (_focusNode.hasFocus) _focusNode.unfocus();
  }

  void _show() {
    if (_open || !_enabled) return;
    final other = _openSelect;
    if (other != null && !identical(other, this)) other._close();
    _openSelect = this;
    // So the keys go on from a list a pointer has opened.
    _takeFocus();
    setState(() {
      _open = true;
      _active = _start;
      _announced = null;
      if (!_portal.isShowing) {
        _portal = OverlayPortalController()..show();
        _laid = false;
      }
    });
    _back.hold(context);
    _growth.open(context);
    _announce();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(_active));
  }

  void _close({bool rebuild = true}) {
    if (!_open) return;
    _seeing = null;
    if (identical(_openSelect, this)) _openSelect = null;
    // Before a pick's onChanged, so a pop it sends reaches the page.
    _back.release();
    if (rebuild) {
      setState(() => _open = false);
    } else {
      _open = false;
    }
    _growth.close(context);
  }

  void _pick(int index) {
    if (!_open || !_enabled) return;
    final option = _options[index];
    if (!option.enabled) return;
    final again = index == widget.pickedIndex;
    _takeFocus();
    if (again) {
      _close();
      return widget.onChanged?.call(option.value);
    }
    // The list stays until the pick is seen on it; a pop its onChanged sends,
    // after an await too, reaches the page all the same.
    _seeing = index;
    _back.release();
    widget.onChanged?.call(option.value);
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (!mounted || _seeing != index || _seen.moving) return;
        // The app has not taken it, or not yet: nothing to see.
        _close();
      })
      ..ensureVisualUpdate();
  }

  // The option a person has picked and has not seen picked yet, and how far the
  // light is on its way to it.
  int? _seeing;
  late final CloudyGlide _seen;

  // From here on the light moves by less than four pixels.
  static const double _there = 0.93;

  void _onSeen() {
    if (_seeing != null && _seen.value >= _there) _close();
  }

  void _onPressOutside(PointerDownEvent event) {
    // The second tap of a double tap on the trigger lands beside the options.
    if (_open && !_growth.arrived) return;
    _close();
    // Only a focused select has a focus the press could drop: a mouse or a
    // stylus does at once, a finger only once it proves a tap, so a scroll
    // keeps the focus as it does for a text field.
    if (!_focusNode.hasFocus) return;
    if (event.kind == PointerDeviceKind.touch) {
      _outside.follow(event);
    } else {
      _blur();
    }
  }

  void _activate(int index, {bool announce = true}) {
    if (index < 0) return;
    if (index != _active) setState(() => _active = index);
    if (announce) _announce();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(index));
  }

  // The next row on from the active one that is on, wrapping.
  void _walk(int step) {
    final count = _options.length;
    for (var k = 1; k <= count; k++) {
      final at = (_active + step * k) % count;
      if (_options[at].enabled) return _activate(at);
    }
  }

  // Flutter has no way to name a row that is stood on and not focused, so it is
  // announced.
  void _announce() {
    if (_announced == _active || _active < 0) return;
    _announced = _active;
    final label = _options[_active].label;
    final view = View.of(context);
    final direction = Directionality.of(context);
    // A select gone by the end of the frame has no row to name.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(SemanticsService.sendAnnouncement(view, label, direction));
    });
  }

  // The box of a row, and that of the window its list scrolls in.
  (RenderBox, RenderBox)? _boxesOf(int index) {
    if (!mounted || !_scroll.hasClients) return null;
    if (index < 0 || index >= _rows.length) return null;
    final row = _rows[index].currentContext?.findRenderObject();
    final window = _viewport.currentContext?.findRenderObject();
    return row is RenderBox && window is RenderBox ? (row, window) : null;
  }

  // Keeps a row in sight, never scrolling anything outside the list.
  void _reveal(int index) {
    final boxes = _boxesOf(index);
    if (boxes == null) return;
    final (row, window) = boxes;
    final top = row.localToGlobal(Offset.zero, ancestor: window).dy;
    final under = top + row.size.height - window.size.height;
    if (top < 0) {
      _scroll.jumpTo(_scroll.offset + top);
    } else if (under > 0) {
      _scroll.jumpTo(_scroll.offset + under);
    }
  }

  // Where the picked row stands in the panel, and how far its words stand
  // past the trigger's own. A list longer than the panel is first moved so
  // that it can stand on the trigger.
  CloudyLies? _lies() {
    final boxes = _boxesOf(widget.pickedIndex);
    if (boxes == null) return null;
    final (row, window) = boxes;
    double middle() =>
        row.localToGlobal(row.size.center(Offset.zero), ancestor: window).dy;
    if (!_laid) {
      _laid = true;
      final position = _scroll.position;
      // Read while the panel is about to be painted, when nothing may be told
      // of a scroll.
      position.correctPixels(
        (position.pixels + middle() - window.size.height / 2).clamp(
          position.minScrollExtent,
          position.maxScrollExtent,
        ),
      );
    }
    final picked = widget.pickedIndex;
    final says = picked < 0 ? widget.placeholder : _options[picked].label;
    final box = _growth.press?.box;
    final word = _firstWord(row, says);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    double inset(RenderBox frame, RenderParagraph at) {
      final left = at.localToGlobal(Offset.zero, ancestor: frame).dx;
      final width = frame.size.width;
      return rtl ? width - left - at.size.width : left;
    }

    var across = 0.0;
    if (box != null &&
        box.hasSize &&
        word != null &&
        word.hasSize &&
        window.hasSize) {
      final own = _firstWord(box, says);
      if (own != null && own.hasSize) {
        across = inset(window, word) - inset(box, own);
      }
    }
    return (row: middle(), across: across);
  }

  // The first word under [root] that says [says], or the first word there.
  static RenderParagraph? _firstWord(RenderObject root, String says) {
    RenderParagraph? first;
    RenderParagraph? named;
    void look(RenderObject at) {
      if (at is RenderParagraph) {
        final words = at.text.toPlainText();
        if (words == says) named ??= at;
        if (words.isNotEmpty) first ??= at;
      }
      at.visitChildren(look);
    }

    look(root);
    return named ?? first;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (!_enabled || event is KeyUpEvent) return KeyEventResult.ignored;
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
    if (activates) {
      if (!down) return KeyEventResult.handled;
      return CloudyKeyVerdict.fire.apply(event, () {
        if (!_open) return _show();
        if (_active < 0 || !_options[_active].enabled) return;
        if (_active != widget.pickedIndex) cloudySelectionTick(context);
        _pick(_active);
      });
    }
    final arrow =
        key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.arrowUp;
    if (!_open) {
      if (arrow) _show();
      return arrow ? KeyEventResult.handled : KeyEventResult.ignored;
    }
    switch (key) {
      case LogicalKeyboardKey.arrowDown:
        _walk(1);
      case LogicalKeyboardKey.arrowUp:
        _walk(-1);
      case LogicalKeyboardKey.home:
        _activate(_options.indexWhere((o) => o.enabled));
      case LogicalKeyboardKey.end:
        _activate(_options.lastIndexWhere((o) => o.enabled));
      case LogicalKeyboardKey.escape:
        if (down) _close();
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  ({List<String> words, TextScaler scaler, TextStyle style, double width})?
  _measured;
  // Whether it has ever stood with none picked.
  bool _blank = false;

  /// The width of the widest thing the trigger says, so no pick is cut and
  /// every pick keeps one width, the first one too.
  double _measure(BuildContext context) {
    _blank |= widget.pickedIndex < 0;
    final words = [
      if (_blank) widget.placeholder,
      for (final option in _options) option.label,
    ];
    final scaler = MediaQuery.textScalerOf(context);
    // The style the trigger's words resolve, the platform's bold text included.
    var style = DefaultTextStyle.of(context).style.merge(_triggerStyle);
    if (MediaQuery.boldTextOf(context)) {
      style = style.merge(const TextStyle(fontWeight: FontWeight.bold));
    }
    if (_measured case final last?
        when last.scaler == scaler &&
            last.style == style &&
            listEquals(last.words, words)) {
      return last.width;
    }
    var widest = 0.0;
    for (final word in words) {
      final painter = TextPainter(
        text: TextSpan(text: word, style: style),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        textScaler: scaler,
      )..layout();
      widest = math.max(widest, painter.width);
      painter.dispose();
    }
    final width = widest.ceilToDouble() + CloudySelectTrigger.chrome;
    _measured = (words: words, scaler: scaler, style: style, width: width);
    return width;
  }

  @override
  Widget build(BuildContext context) {
    final field = CloudyFieldSay.of(context);
    final named =
        '${widget.label ?? ''}${widget.semanticLabel ?? ''}'.isNotEmpty;
    cloudyCheckName(
      'CloudySelect: this select',
      named: named || (field?.words.label?.trim().isNotEmpty ?? false),
    );
    // A field's own wrapper around the select leaves the field's words to it.
    final outer = field != null && identical(field.child, widget)
        ? field
        : null;
    if (field != null && outer == null) {
      CloudyFieldSay.into(context, this, takes: false);
    }
    return CloudyNativeSwitchover(
      builder: (context, {required native}) => _fielded(
        context,
        outer,
        native
            ? CloudyAppleSelect<T>(
                select: widget,
                focusNode: _focusNode,
                key: _bodyKey,
              )
            : _drawn(context),
      ),
    );
  }

  Widget _fielded(BuildContext context, CloudyFieldSay? outer, Widget control) {
    final says = outer == null ? null : CloudyFieldSay.into(context, this);
    _seat = CloudyFieldSay.seatOf(context);
    if (outer != null && says == null) return control;
    final w = outer?.words;
    final label = w?.label ?? widget.label;
    final hint = w?.hint ?? widget.hint;
    final error = w?.error ?? widget.error;
    final done = w?.done ?? widget.done;
    if ((label ?? hint ?? error ?? done) == null) return control;
    return CloudyField(
      label: label,
      hint: hint,
      error: error,
      done: done,
      errorIcon: w?.error != null ? w?.errorIcon : null,
      child: control,
    );
  }

  Widget _drawn(BuildContext context) {
    while (_rows.length < _options.length) {
      _rows.add(GlobalKey());
    }
    if (_rows.length > _options.length) _rows.length = _options.length;
    final least = _measure(context);
    // Under a setting row's text it fills the row.
    final scope = context
        .dependOnInheritedWidgetOfExactType<CloudySettingControlScope>();
    final beside = scope == null || scope.beside;
    final picked = widget.pickedIndex;
    return TapRegion(
      key: _bodyKey,
      groupId: this,
      onTapOutside: _onPressOutside,
      onTapUpOutside: _outside.lifted,
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: _overlay,
        // A screen reader's tap on the open select's trigger is no press
        // outside: the trigger closes it itself.
        child: _back.inside(
          active: _open,
          CloudySlideOpener(
            slide: _growth.slide,
            onOpen: _open || !_enabled ? null : _show,
            child: CloudyPanelAnchor(
              growth: _growth,
              hosted: true,
              child: SizedBox(
                width: beside ? least : double.infinity,
                child: CloudySelectTrigger(
                  value: picked < 0 ? null : _options[picked].label,
                  placeholder: widget.placeholder,
                  onPressed: _enabled ? (_open ? _close : _show) : null,
                  expanded: _open,
                  invalid: widget.error != null,
                  pressNode: _pressNode,
                  focusNode: _focusNode,
                  autofocus: widget.autofocus,
                  onKeyEvent: _onKey,
                  semanticLabel: widget.semanticLabel,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _overlay(BuildContext context) {
    final drawings = _drawings;
    final beside = _notesBeside(context, drawings: drawings);
    final picked = _options.indexWhere(
      (option) => option.enabled && option.value == widget.value,
    );
    return CloudyGrownPanel(
      growth: _growth,
      // A tap on the options while they close.
      onReopen: _show,
      lies: _lies,
      child: _back.inside(
        TapRegion(
          groupId: this,
          child: Semantics(
            key: const ValueKey('cloudySelectMenu'),
            explicitChildNodes: true,
            // The trigger keeps focus: the options are never focused.
            child: ExcludeFocus(
              child: CloudyScrollFade(
                axis: Axis.vertical,
                child: SingleChildScrollView(
                  key: _viewport,
                  controller: _scroll,
                  primary: false,
                  padding: const EdgeInsets.all(CloudySpace.nested),
                  child: Semantics(
                    role: SemanticsRole.list,
                    container: true,
                    explicitChildNodes: true,
                    child: CloudyEntries(
                      picked: picked < 0 ? null : picked,
                      ids: [for (final o in _options) (o.value, o.enabled)],
                      children: [
                        for (final (i, option) in _options.indexed)
                          _row(i, option, beside: beside, drawings: drawings),
                      ],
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

  // Whether every option has room for what it means at the end of its line,
  // which it has in a list as wide as a row: all stand alike, or all under
  // their names.
  bool _notesBeside(BuildContext context, {required bool drawings}) {
    final wide = _growth.hostWidth;
    if (wide == null) return false;
    final scaler = MediaQuery.textScalerOf(context);
    double width(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        textScaler: scaler,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    final style = DefaultTextStyle.of(context).style;
    return _options.every((option) {
      final note = option.note;
      if (note == null) return true;
      final needs =
          2 * (CloudySpace.nested + CloudySpace.handle) +
          (drawings ? CloudyEntry.drawing + CloudySpace.inset : 0) +
          width(option.label, style.merge(CloudyType.row)) +
          CloudySpace.inset +
          width(note, style.merge(CloudyType.note));
      return needs <= wide;
    });
  }

  Widget _row(
    int i,
    CloudySelectOption<T> option, {
    required bool beside,
    required bool drawings,
  }) {
    final picked = i == widget.pickedIndex;
    final keys =
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    return MouseRegion(
      key: _rows[i],
      onHover: option.enabled && i != _active
          ? (_) => _activate(i, announce: false)
          : null,
      child: CloudyEntry(
        label: option.label,
        note: option.note,
        noteAtEnd: beside,
        leading: drawings ? option.leading ?? const SizedBox.shrink() : null,
        semanticLabel: option.semanticLabel,
        picked: picked,
        spot: i,
        active: keys && i == _active,
        onPressed: option.enabled ? () => _pick(i) : null,
        role: SemanticsRole.listItem,
        button: false,
        selected: picked,
      ),
    );
  }
}

/// Tells whether a finger that went down beside the select has tapped there: it
/// went no further than a tap does and was up before a long press.
class _OutsideTap {
  _OutsideTap(this._onTap);

  final VoidCallback _onTap;
  final Map<int, (Offset, Timer)> _down = {};

  /// Follows the finger of [event] to its end, wherever it ends: a cancel, or a
  /// release inside the select, is no release outside it.
  void follow(PointerDownEvent event) {
    _forget(event.pointer);
    _down[event.pointer] = (event.position, Timer(kLongPressTimeout, () {}));
    GestureBinding.instance.pointerRouter.addRoute(event.pointer, _onEvent);
  }

  // The pointer router runs after the tap region, so a release outside is
  // judged before it is forgotten here.
  void _onEvent(PointerEvent event) {
    if (event is PointerUpEvent || event is PointerCancelEvent) {
      _forget(event.pointer);
    }
  }

  void _forget(int pointer) {
    final finger = _down.remove(pointer);
    if (finger == null) return;
    finger.$2.cancel();
    GestureBinding.instance.pointerRouter.removeRoute(pointer, _onEvent);
  }

  /// A finger is up beside the select. This comes ahead of any tap recognizer,
  /// so a control the tap lands on takes focus after the select has let go.
  void lifted(PointerUpEvent event) {
    final finger = _down[event.pointer];
    if (finger == null) return;
    final (at, short) = finger;
    final still = (event.position - at).distance <= kTouchSlop;
    final tapped = still && short.isActive;
    _forget(event.pointer);
    if (tapped) _onTap();
  }

  void dispose() => _down.keys.toList().forEach(_forget);
}

/// The control at rest: the picked label and an arrow, a tone above the row
/// it lies in or on a block of its own on the page. The select's keys run on
/// its own node inside the press. Internal.
class CloudySelectTrigger extends StatelessWidget {
  /// A trigger that says [value].
  const CloudySelectTrigger({
    required this.value,
    required this.onPressed,
    required this.pressNode,
    required this.focusNode,
    required this.onKeyEvent,
    super.key,
    this.placeholder = '',
    this.expanded = false,
    this.invalid = false,
    this.autofocus = false,
    this.semanticLabel,
  });

  /// What the trigger lays out beside its value: the space before it, the
  /// space to the arrow, the arrow, and the space after it.
  static const double chrome =
      CloudySpace.inset + CloudySpace.nested + _arrow + CloudySpace.inset;

  static const double _arrow = 16;

  /// The picked option's label; null while none is picked.
  final String? value;

  /// What stands there instead, one step quieter.
  final String placeholder;

  /// Invoked on a tap release. Null means disabled.
  final VoidCallback? onPressed;

  /// The press's own node, never a Tab stop.
  final FocusNode pressNode;

  /// The select's node, inside the press: the one Tab stop.
  final FocusNode focusNode;

  /// The select's keys.
  final FocusOnKeyEventCallback onKeyEvent;

  /// Whether the options are open.
  final bool expanded;

  /// Whether the pick is wrong.
  final bool invalid;

  /// Whether the select requests focus on mount.
  final bool autofocus;

  /// The accessible name (the field label). Defaults to what it says.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final inRow = CloudyGround.maybeOf(context) != null;
    final off = onPressed == null;
    final wrong = invalid && !off;
    final fill = wrong
        ? p.dangerQuiet
        : inRow
        ? CloudyGround.up(context, p)
        : p.surface1;
    final value = this.value;
    final says = value ?? placeholder;
    return CloudyPressable(
      onPressed: onPressed,
      focusNode: pressNode,
      expanded: expanded,
      semanticLabel: semanticLabel ?? says,
      // With a field label the picked option is the node's value.
      semanticValue: semanticLabel == null ? null : says,
      fill: fill,
      pressedFill: wrong
          ? cloudyOneUp(fill, p.danger, p)
          : cloudyOneUp(fill, p.ink, p),
      corners: inRow ? CloudyRadii.allPill : CloudyRadii.allNested,
      // Disabled vetoes focus as an ancestor, so the select's node keeps the
      // `canRequestFocus` the app gave it, read live.
      child: ExcludeFocus(
        excluding: off,
        child: Focus(
          focusNode: focusNode,
          autofocus: autofocus,
          includeSemantics: false,
          onKeyEvent: onKeyEvent,
          child: ConstrainedBox(
            key: const ValueKey('cloudySelectTriggerBox'),
            constraints: BoxConstraints(
              minHeight: inRow ? CloudyControls.inRow : CloudyControls.button,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: CloudySpace.inset,
                vertical: CloudySpace.nested,
              ),
              child: Row(
                spacing: CloudySpace.nested,
                children: [
                  Expanded(
                    child: CloudySwap(
                      state: says,
                      inTurn: true,
                      focus: false,
                      child: CloudyOwnWay(
                        says,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _triggerStyle.copyWith(
                          color: off
                              ? p.textDisabled
                              : value == null
                              ? p.text4
                              : p.text,
                        ),
                      ),
                    ),
                  ),
                  IconTheme(
                    data: IconThemeData(
                      color: off ? p.textDisabled : p.text4,
                      size: _arrow,
                    ),
                    child: CloudyTurning(
                      turned: expanded,
                      child: const CloudyIcon(CloudyIcons.chevronDown),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const TextStyle _triggerStyle = CloudyType.reading;
