// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyInput: the text field. One widget for one line, several lines and
// numbers, in a box of its own, low at the end of a row, or with no box inside
// a surface that draws its own. The box, the growing lines and the fade are in
// field_box.dart; this file is the field's text: its keyboard, its Enter, its
// focus and what the app hands in.
import 'dart:async' show scheduleMicrotask;
import 'dart:math' as math;

import 'package:cloudy_xui/src/field.dart';
import 'package:cloudy_xui/src/field_box.dart';
import 'package:cloudy_xui/src/field_seat.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/growing.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/icon.dart' show cloudyIconStrokeWidth;
import 'package:cloudy_xui/src/panel_back.dart' show CloudyPanelBack;
import 'package:cloudy_xui/src/press.dart' show CloudyKeyVerdict;
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/setting_row.dart';
import 'package:cloudy_xui/src/text_bar.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

export 'package:cloudy_xui/src/field_box.dart' show CloudyInputPlace;

part 'secret.dart';

/// What a [CloudyInput] holds.
enum CloudyInputVariant {
  /// One line; a longer one runs on sideways.
  text,

  /// Several lines, growing with the words.
  multiline,

  /// A number: the number pad, and figures that are all equally wide.
  number,
}

/// Which hardware-keyboard Enter sends a multiline [CloudyInput] that has an
/// `onSubmitted`. Ctrl+Enter and Cmd+Enter send in both, and an Enter that
/// commits an IME composition sends nothing.
///
/// On iOS a hardware keyboard follows this setting while the soft keyboard's
/// return still types a newline: they arrive as a key event and as text
/// input. On Android a soft keyboard can send Enter as a key event, so a
/// hardware Enter cannot be told from a soft one there: every Enter types a
/// newline in both modes, and Ctrl+Enter sends.
enum CloudySubmitOn {
  /// Enter sends; Shift+Enter types a newline.
  enter,

  /// Enter types a newline; only Ctrl+Enter (Cmd+Enter on Apple platforms)
  /// sends.
  modifierEnter,
}

/// A text field.
///
/// It draws its own ground: a groove inside a block, a block of its own on the
/// page, and a low, round one in a setting row. With [CloudyInputPlace.none] it
/// is the words alone, for a surface that holds more than the field:
///
/// ```dart
/// CloudyBlock(
///   children: [
///     CloudyBlockRow(
///       child: CloudyInput(
///         controller: message,
///         semanticLabel: 'Message',
///         place: CloudyInputPlace.none,
///         variant: CloudyInputVariant.multiline,
///         minLines: 1,
///         maxLines: open ? 10 : 1,
///         placeholder: 'Message',
///       ),
///     ),
///   ],
/// )
/// ```
///
/// Its height follows the words with a movement, a line at a time or ten at
/// once, and keeps the caret in sight in every frame of it. Changing
/// [maxLines] or the room it is given opens and closes it with everything
/// still there: the words, the selection and the focus are the field's as long
/// as it stays in the tree, whatever moves, grows or is rebuilt around it. A
/// field that changes its parent keeps them with a [GlobalKey]; words that
/// have to outlive the field live in a [controller] of the app's.
class CloudyInput extends StatefulWidget {
  /// Constructs a [CloudyInput].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyInput({
    super.key,
    this.controller,
    this.onChanged,
    this.placeholder,
    this.label,
    this.hint,
    this.error,
    this.done,
    this.secret = false,
    this.variant = CloudyInputVariant.text,
    this.place,
    this.leading,
    this.trailing,
    this.invalid = false,
    this.enabled = true,
    this.readOnly = false,
    this.showCursor,
    this.focusNode,
    this.autofocus = false,
    this.semanticLabel,
    this.onSubmitted,
    this.textInputAction,
    this.keyboardType,
    this.autocorrect,
    this.enableSuggestions = true,
    this.textCapitalization = TextCapitalization.none,
    this.autofillHints = const <String>[],
    this.inputFormatters,
    this.minLines,
    this.maxLines,
    this.submitOn = CloudySubmitOn.enter,
    this.scrollPadding = const EdgeInsets.all(20),
  });

  /// The text controller. One is created and disposed when null. A field whose
  /// controller is taken away goes on with the words it held.
  final TextEditingController? controller;

  /// Invoked on every edit.
  final ValueChanged<String>? onChanged;

  /// What stands in the field while it is empty.
  final String? placeholder;

  /// What the field is for, over its words; names it to a screen reader.
  final String? label;

  /// What helps to fill it in, under its words.
  final String? hint;

  /// What is wrong with it, under its words.
  final String? error;

  /// What has just happened, under its words.
  final String? done;

  /// Whether the words are a secret: one line of dots with an eye that shows
  /// them and hides them again, never suggested, learned or copied while
  /// hidden; it hides again off the page. [autofillHints] is a password's
  /// unless the app gives its own.
  final bool secret;

  /// What the field holds.
  final CloudyInputVariant variant;

  /// Where it stands. Null reads it off what is round it:
  /// [CloudyInputPlace.inRow] in a setting row, [CloudyInputPlace.alone]
  /// everywhere else.
  final CloudyInputPlace? place;

  /// A mark at the start, 18px: a magnifier. A finger on it lands in the field.
  final Widget? leading;

  /// A control at the end, beside the last line, at most
  /// [CloudyControls.button] tall ([CloudyControls.inRow] in a row): a
  /// microphone, a button that clears. A press on it leaves the field its
  /// focus and its keyboard. It fades as it comes and goes, and one gives way
  /// to the next; two of the same type are told apart by their keys.
  final Widget? trailing;

  /// Whether what it holds is wrong: the ground takes the tone of what has
  /// stopped, and a screen reader hears that it is invalid.
  final bool invalid;

  /// Whether the field is in use. Off dims the words and takes the focus away;
  /// a field that only must not change for now is [readOnly].
  final bool enabled;

  /// Whether the words can be read and selected but not changed, as
  /// [TextField.readOnly]: the field keeps its focus and its selection while
  /// this changes.
  final bool readOnly;

  /// Whether the caret shows, as [TextField.showCursor]. Null shows it in a
  /// field that can be typed in.
  final bool? showCursor;

  /// The focus node. One is created and disposed when null. Focus passes to
  /// the next node when an app swaps it.
  final FocusNode? focusNode;

  /// Whether the input requests focus on mount.
  final bool autofocus;

  /// The accessible name announced for the field.
  final String? semanticLabel;

  /// Invoked with the field's text when the user sends it: the keyboard's
  /// action key on a single line, and on [CloudyInputVariant.multiline] the
  /// hardware Enter [submitOn] names. A multiline field sends no blank or
  /// whitespace-only text. With [TextInputAction.send] the field keeps focus
  /// and the keyboard stays up after a send; an app that wants it closed
  /// unfocuses the field itself. An app's own send button outside the field
  /// sits in a [TextFieldTapRegion], because a press outside the field drops
  /// its focus: a mouse or stylus press on every platform, and a touch on a
  /// desktop or the web:
  ///
  /// ```dart
  /// TextFieldTapRegion(child: CloudyButton(label: 'Send', onPressed: send))
  /// ```
  final ValueChanged<String>? onSubmitted;

  /// The keyboard's action key, as [TextField.textInputAction]. A multiline
  /// field with an [onSubmitted] keeps the keyboard's newline key whatever
  /// this says: a soft keyboard's Enter types a newline there.
  final TextInputAction? textInputAction;

  /// The keyboard, as [TextField.keyboardType]. Null keeps the variant's own:
  /// text, multiline, or the number pad.
  final TextInputType? keyboardType;

  /// Whether to autocorrect, as [TextField.autocorrect]. Null infers it from
  /// [autofillHints], as [EditableText] does. Off for an address or a code.
  final bool? autocorrect;

  /// Whether the keyboard offers words, as [TextField.enableSuggestions]. Off
  /// for an address or a code.
  final bool enableSuggestions;

  /// When the keyboard turns on capitals, as [TextField.textCapitalization].
  final TextCapitalization textCapitalization;

  /// What the platform's autofill may fill in, as [TextField.autofillHints].
  final Iterable<String>? autofillHints;

  /// What may be typed, as [TextField.inputFormatters].
  final List<TextInputFormatter>? inputFormatters;

  /// The fewest lines a [CloudyInputVariant.multiline] field shows. Null is
  /// [maxLines], and 3 without one. Another variant refuses it: a debug build
  /// reports it.
  final int? minLines;

  /// The most lines a [CloudyInputVariant.multiline] field shows before its
  /// words scroll inside; null for no end. Less room than that is less lines:
  /// the field never grows past the height it is given.
  ///
  /// It can change at any time, and the height follows with a movement. A
  /// field closed to one line without the keyboard shows the start of its
  /// words.
  final int? maxLines;

  /// Which hardware Enter sends a multiline field with an [onSubmitted]. On
  /// iOS the soft keyboard's return types a newline in both modes; on
  /// Android every Enter types a newline there, because its soft keyboards
  /// can send Enter as a key event and cannot be told from a hardware one.
  final CloudySubmitOn submitOn;

  /// How much of what is around the caret a list keeps in sight with it, as
  /// [TextField.scrollPadding]: more under it for a button the person needs
  /// next.
  final EdgeInsets scrollPadding;

  @override
  State<CloudyInput> createState() => _CloudyInputState();
}

class _CloudyInputState extends State<CloudyInput>
    with TickerProviderStateMixin, WidgetsBindingObserver, CloudyNamed {
  late TextEditingController _controller;
  late FocusNode _focusNode;
  final CloudyFieldScroll _scroll = CloudyFieldScroll();

  // The field keeps its state when its box comes or goes, or a row takes it
  // in: both put something else between it and this widget.
  final GlobalKey _fieldKey = GlobalKey();
  final GlobalKey _boxKey = GlobalKey();
  final GlobalKey _textKey = GlobalKey();

  late final CloudyGrowth _growth = CloudyGrowth(context: context, vsync: this);

  // Whether a secret is shown, and how far its dots and its eye are open.
  bool _revealed = false;
  bool _turning = false;
  late final CloudyGlide _open = CloudyGlide(vsync: this)..addListener(_opened);
  bool get _hasCaret => widget.showCursor ?? !widget.readOnly;

  // The refused params last reported, debug only.
  Set<String> _refused = const {};

  // The row slot this field joined as one that needs the width.
  CloudySettingSlotContent? _slot;

  List<CloudyFieldSeat> _seats = const [];
  List<CloudyFieldSemantics> _fields = const [];

  bool get _multiline => widget.variant == CloudyInputVariant.multiline;
  bool get _number => widget.variant == CloudyInputVariant.number;

  // An end control of its own keeps its node: the field does not merge.
  bool get _carries => widget.secret || widget.trailing != null;

  // A multiline field with a send: its hardware Enter follows submitOn, and
  // its keyboard keeps the newline key.
  bool get _sends => _multiline && !widget.secret && widget.onSubmitted != null;

  @override
  void initState() {
    super.initState();
    _controller = (widget.controller ?? TextEditingController())
      ..addListener(_moved);
    _was = _controller.value;
    _focusNode = widget.focusNode ?? FocusNode();
    _focusNode.addListener(_handleFocusChange);
    WidgetsBinding.instance.addObserver(this);
    FocusManager.instance.addListener(_lostPage);
    CloudyPanelBack.opened.addListener(_covered);
    _checkRefused();
  }

  // Android hangs a handle from the caret on every tap into words, over what
  // stands under the field. A tap that only begins to write has no use for it:
  // it comes once a finger holds the field or moves the caret in it.
  final ValueNotifier<bool> _grips = ValueNotifier(false);
  late final TextSelectionControls _handles = _CaretHandles(_grips);
  late TextEditingValue _was;
  bool _touched = false;
  Duration _since = Duration.zero;

  void _moved() {
    final (was, now) = (_was, _controller.value);
    _was = now;
    if (was.text != now.text) {
      _grips.value = false;
    } else if (_touched && was.selection != now.selection) {
      _grips.value = true;
    }
  }

  void _land(PointerDownEvent event) {
    _touched = _focusNode.hasFocus;
    _since = event.timeStamp;
  }

  // The field moves the caret after it has told of the finger.
  void _lift(PointerEvent event) {
    if (event.timeStamp - _since >= kLongPressTimeout) _grips.value = true;
    scheduleMicrotask(() => _touched = false);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _joinSlot();
    _watchPage();
  }

  // A secret loses its page when another route covers it or its page goes.
  void _watchPage() {
    if (widget.secret &&
        (!(ModalRoute.of(context)?.isCurrent ?? true) ||
            !TickerMode.valuesOf(context).enabled)) {
      _conceal(rebuild: false);
    }
  }

  @override
  void activate() {
    super.activate();
    _joinSlot();
  }

  // A row lights its band while this field holds the keyboard focus.
  void _joinSlot() => _slot = cloudyJoinSlot(
    context,
    this,
    _slot,
    wide: true,
    typing: _focusNode.hasFocus,
  );

  @override
  void deactivate() {
    cloudyLeaveSlot(this, _slot);
    _slot = null;
    for (final seat in _seats) {
      seat
        ..leave(this)
        ..focus = null
        ..carried = false;
    }
    _seats = const [];
    _fields = cloudyFieldUncount(_fields);
    _conceal(rebuild: false);
    super.deactivate();
  }

  @override
  void didUpdateWidget(covariant CloudyInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    _checkRefused();
    if ((oldWidget.secret || oldWidget.trailing != null) != _carries) {
      _fields = cloudyFieldUncount(_fields);
    }
    if (widget.secret != oldWidget.secret ||
        widget.enabled != oldWidget.enabled) {
      _conceal(rebuild: false);
    }
    _watchPage();
    if (oldWidget.focusNode != widget.focusNode) {
      final focused = _focusNode.hasFocus;
      _focusNode.removeListener(_handleFocusChange);
      if (oldWidget.focusNode == null) _focusNode.dispose();
      _focusNode = widget.focusNode ?? FocusNode();
      _focusNode.addListener(_handleFocusChange);
      if (focused) _focusNode.requestFocus();
      _joinSlot();
    }
    if (oldWidget.controller != widget.controller) {
      final words = _controller.value;
      _controller.removeListener(_moved);
      if (oldWidget.controller == null) _controller.dispose();
      _controller =
          (widget.controller ?? TextEditingController.fromValue(words))
            ..addListener(_moved);
      _was = _controller.value;
      _conceal(rebuild: false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    FocusManager.instance.removeListener(_lostPage);
    CloudyPanelBack.opened.removeListener(_covered);
    _focusNode.removeListener(_handleFocusChange);
    if (widget.focusNode == null) _focusNode.dispose();
    _controller.removeListener(_moved);
    if (widget.controller == null) _controller.dispose();
    _grips.dispose();
    _scroll.dispose();
    _growth.dispose();
    _open.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _conceal();
  }

  // A shown secret hides at once, with no move, when the app leaves the
  // screen or something lies over the field's page.
  void _conceal({bool rebuild = true}) {
    if (!_revealed && !_turning) return;
    _revealed = _turning = false;
    _open.hold(0);
    // Its bar would go on handing out what is hidden now.
    cloudyOutOfBuild(ContextMenuController.removeAny);
    if (rebuild && mounted) setState(() {});
  }

  void _covered() => cloudyOutOfBuild(_conceal);

  // A dialog over a page in a navigator of its own takes the focus out of the
  // page, which is told of nothing else.
  void _lostPage() {
    final scope = FocusManager.instance.primaryFocus?.nearestScope;
    if (scope != null && !_focusNode.ancestors.contains(scope)) _covered();
  }

  void _toggle() {
    _revealed = !_revealed;
    setState(() => _turning = true);
    // It would go on offering to copy what is hidden now.
    ContextMenuController.removeAny();
    // Hiding is quicker than showing. Either sets out at once.
    const shuts = SpringDescription(mass: 1, stiffness: 900, damping: 60);
    final (to, spring) = _revealed ? (1.0, CloudyMotion.travel) : (0.0, shuts);
    final speed = _open.moving ? null : 14 * to - 7;
    _open.go(context, to, spring: spring, speed: speed, moves: false);
  }

  // The caret of the way hands over to the field's own.
  void _opened() {
    if (_turning && !_open.moving && _open.value == _open.goal) {
      setState(() => _turning = false);
    }
  }

  Widget _eyeBox(CloudyPalette p, bool low) => CloudyPressable(
    onPressed: widget.enabled ? _toggle : null,
    corners: low ? CloudyRadii.allNested : CloudyRadii.allCell,
    groundInset: const EdgeInsets.all(CloudySpace.loose),
    // PLACEHOLDER(copy)
    semanticLabel: _revealed ? 'Hide password' : 'Show password',
    child: SizedBox.square(
      dimension: low ? CloudyControls.inRow : CloudyControls.button,
      child: Center(
        child: CustomPaint(
          size: const Size.square(20),
          painter: _EyePainter(
            _open,
            widget.enabled ? p.text2 : p.textDisabled,
            still: cloudyReduceMotion(context),
          ),
        ),
      ),
    ),
  );

  void _handleFocusChange() {
    if (!_focusNode.hasFocus) _grips.value = false;
    if (mounted && _slot != null) _joinSlot();
  }

  // Only a multiline field takes a line range: each refused set reports
  // once, until the refusals change or clear.
  void _checkRefused() {
    assert(() {
      if (widget.secret) {
        final refused = {
          if (widget.variant == CloudyInputVariant.multiline) 'multiline',
          if (widget.minLines != null) 'minLines',
          if (widget.maxLines != null) 'maxLines',
          if (widget.submitOn != CloudySubmitOn.enter) 'submitOn',
          if (widget.autofillHints?.contains(AutofillHints.oneTimeCode) ??
              false)
            'oneTimeCode',
        };
        if (!setEquals(refused, _refused)) {
          _refused = refused;
          if (refused.isNotEmpty) {
            FlutterError.reportError(
              FlutterErrorDetails(
                exception: FlutterError(
                  'CloudyInput: secret refuses ${refused.join(' and ')}.',
                ),
                stack: StackTrace.current,
                library: 'cloudy_xui',
              ),
            );
          }
        }
        return true;
      }
      final refused = _multiline
          ? const <String>{}
          : {
              if (widget.minLines != null) 'minLines',
              if (widget.maxLines != null) 'maxLines',
            };
      if (refused.isEmpty) {
        _refused = const {};
      } else if (!setEquals(refused, _refused)) {
        _refused = refused;
        final names = refused.join(' and ');
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: FlutterError.fromParts([
              ErrorSummary(
                'CloudyInput: the ${widget.variant.name} variant refuses '
                '$names.',
              ),
              ErrorDescription(
                'A line range belongs to the multiline variant, whose box '
                'grows with its text; this one stays one line and draws '
                'without $names.',
              ),
              ErrorHint(
                'Drop $names, or pass variant: CloudyInputVariant.multiline.',
              ),
            ]),
            stack: StackTrace.current,
            library: 'cloudy_xui',
          ),
        );
      }
      return true;
    }(), 'checks the refused params in debug builds only');
  }

  // A multiline send skips blank and whitespace-only text.
  void _send(String text) {
    if (text.trim().isEmpty) return;
    widget.onSubmitted?.call(text);
  }

  // The SDK's default unfocuses on a send action; a field with a wired send
  // stays ready for the next message. Only the default's other half is kept.
  void _keepFocus() => _controller.clearComposing();

  // A hardware Enter on a multiline field with a send. Ctrl or Cmd with it
  // always sends. On Android every other Enter stays the keyboard's (see
  // [_engineEnter]); elsewhere Shift (or Alt) types a newline, and a plain
  // Enter does what submitOn says. An Enter committing an IME composition
  // is the IME's. A sending press holds its key (CloudyKeyVerdict.apply), so
  // its repeats never reach here: a repeat here is a held newline.
  KeyEventResult _onEnter(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    if (!_sends ||
        event is KeyUpEvent ||
        (key != LogicalKeyboardKey.enter &&
            key != LogicalKeyboardKey.numpadEnter)) {
      return KeyEventResult.ignored;
    }
    final value = _controller.value;
    if (value.isComposingRangeValid || !value.selection.isValid) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    final command = keyboard.isControlPressed || keyboard.isMetaPressed;
    final engineEnter = _engineEnter(context);
    if (event is KeyRepeatEvent) {
      return command || engineEnter ? KeyEventResult.ignored : _typeNewline();
    }
    if (command) {
      return CloudyKeyVerdict.fire.apply(event, () => _send(_controller.text));
    }
    if (engineEnter) return KeyEventResult.ignored;
    final newline =
        keyboard.isShiftPressed ||
        keyboard.isAltPressed ||
        widget.submitOn == CloudySubmitOn.modifierEnter;
    if (newline) return _typeNewline();
    return CloudyKeyVerdict.fire.apply(event, () => _send(_controller.text));
  }

  // Whether an Enter the field does not send is the engine's to type. The
  // platform is the one the app runs on, never the theme's: the engine under
  // an Android phone types the newline whatever theme it wears. On Android a
  // soft keyboard can send Enter as a key event
  // (InputConnectionAdaptor.sendKeyEvent), so a hardware Enter cannot be
  // told from a soft one: every Enter types a newline there, and the
  // framework leaves it unhandled for the engine. Web reads the theme's
  // platform. On iOS the two channels differ (a hardware key is a key event;
  // a soft keyboard's return is text input), so only a hardware Enter reaches
  // here.
  bool _engineEnter(BuildContext context) => kIsWeb
      ? switch (Theme.of(context).platform) {
          TargetPlatform.iOS || TargetPlatform.android => true,
          _ => false,
        }
      : defaultTargetPlatform == TargetPlatform.android;

  // Types a newline through the field's own text action, as a typed
  // character goes: the user's edit, so onChanged, undo and the caret's
  // reveal follow. A newline replacing a selection takes the caret after
  // itself, as a typed character does; `replaced` keeps it selected.
  KeyEventResult _typeNewline() {
    final field = _focusNode.context;
    if (field == null) return KeyEventResult.ignored;
    final value = _controller.value;
    final intent = ReplaceTextIntent(
      value,
      '\n',
      value.selection,
      SelectionChangedCause.keyboard,
    );
    final action = Actions.maybeFind<ReplaceTextIntent>(field, intent: intent);
    if (action == null) return KeyEventResult.ignored;
    Actions.invoke(field, intent);
    final after = TextSelection.collapsed(offset: value.selection.start + 1);
    if (_controller.selection != after) _controller.selection = after;
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final outer = CloudyFieldSay.of(context);
    final named =
        '${widget.label ?? ''}${widget.semanticLabel ?? ''}'.isNotEmpty;
    cloudyCheckName(
      'CloudyInput: this field',
      named: named || (outer?.words.label?.trim().isNotEmpty ?? false),
    );
    final box = CloudyOpaqueGround(
      key: _boxKey,
      child: Builder(builder: _buildOnGround),
    );
    final CloudyInput(:hint, :error, :done) = widget;
    // A box that takes none of the field's words says its own; the field's
    // label stays the one over it.
    final takes = _placeIn(context) == CloudyInputPlace.alone;
    final label = takes || outer?.words.label == null ? widget.label : null;
    if (!takes && outer != null) {
      CloudyFieldSay.into(context, this, takes: false);
      if (!_seats.contains(outer.seat)) _seats = [..._seats, outer.seat];
    }
    if (outer?.words case final w?
        when takes &&
            (w.label != null ||
                w.hint != null ||
                w.error != null ||
                w.done != null)) {
      return CloudyFieldSay(
        seat: outer!.seat,
        words: (
          label: w.label ?? label,
          hint: w.hint ?? hint,
          error: w.error ?? error,
          done: w.done ?? done,
          errorIcon: w.error != null ? w.errorIcon : null,
        ),
        child: box,
      );
    }
    if (label == null && hint == null && error == null && done == null) {
      return box;
    }
    return CloudyField(
      label: label,
      hint: hint,
      error: error,
      done: done,
      child: box,
    );
  }

  CloudyInputPlace _placeIn(BuildContext context) =>
      widget.place ??
      (CloudySettingControlScope.inSlot(context)
          ? CloudyInputPlace.inRow
          : CloudyInputPlace.alone);

  // Everything the opaque ground holds mixes its tints onto that ground.
  Widget _buildOnGround(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final secret = widget.secret;
    final hidden = secret && !_revealed;
    final figures = _number ? CloudyType.tnum : null;
    final style = CloudyType.reading.copyWith(
      color: widget.enabled ? p.text : p.textDisabled,
      fontFeatures: figures,
    );
    final line = CloudyTextLine.of(context, style);
    final place = _placeIn(context);
    final single = !_multiline || secret;
    final maxLines = single ? 1 : widget.maxLines;
    final minLines = single ? 1 : widget.minLines ?? widget.maxLines ?? 3;
    final seat = CloudyFieldSay.seatOf(context);
    final says = CloudyFieldSay.into(
      context,
      this,
      takes: place == CloudyInputPlace.alone,
    );
    if (seat != null && !_seats.contains(seat)) _seats = [..._seats, seat];
    for (final other in _seats) {
      if (other != seat) other.carried = false;
    }
    if (_carries) _fields = cloudyFieldRecount(context, _fields);
    if (says == null &&
        seat != null &&
        seat.shared &&
        (widget.label ?? widget.hint ?? widget.error ?? widget.done) != null) {
      return CloudyField(
        label: widget.label,
        hint: widget.hint,
        error: widget.error,
        done: widget.done,
        child: Builder(builder: _buildOnGround),
      );
    }
    final sole = !(seat?.shared ?? false);
    if (sole) seat?.carried = _carries;
    seat?.focus = _focusNode;
    final words = _carries && sole
        ? (says ?? CloudyFieldSay.of(context))?.words
        : null;
    final look = CloudyFieldLook.of(
      context,
      place,
      line: line.height,
      single: single,
      says: says,
    );
    final CloudyInput(:leading, :trailing, :onSubmitted) = widget;
    final hint = widget.placeholder;
    final start = look.inset + (leading == null ? 0 : CloudyFieldBox.leadRoom);
    final eye = secret ? _eyeBox(p, place == CloudyInputPlace.inRow) : null;
    final endWidget = eye == null
        ? trailing
        : Row(
            mainAxisSize: MainAxisSize.min,
            spacing: CloudySpace.loose,
            children: [?trailing, eye],
          );
    final end = endWidget == null ? look.inset : 0.0;
    // The dots of a word would tell its direction: they run one way, from the
    // side the field reads from.
    final fromRight = secret && Directionality.of(context) == TextDirection.rtl;
    final Widget text = TextField(
      key: _textKey,
      controller: _controller,
      focusNode: _focusNode,
      // Every other platform's own has no handle there.
      selectionControls: switch (Theme.of(context).platform) {
        TargetPlatform.android || TargetPlatform.fuchsia => _handles,
        _ => null,
      },
      contextMenuBuilder: CloudyTextBar.ofField,
      enabled: widget.enabled,
      readOnly: widget.readOnly,
      obscureText: hidden,
      showCursor: _turning ? false : widget.showCursor,
      // A field that is off leaves the cursor to whatever is beneath.
      mouseCursor: widget.enabled ? SystemMouseCursors.text : MouseCursor.defer,
      onChanged: widget.onChanged,
      autofocus: widget.autofocus,
      // The lines above decide the height; the field takes what its words
      // need.
      maxLines: secret || !_multiline ? 1 : null,
      scrollController: _scroll,
      scrollPadding: widget.scrollPadding,
      cursorColor: p.accent,
      cursorHeight: line.caret,
      keyboardType:
          widget.keyboardType ??
          (secret
              ? TextInputType.visiblePassword
              : switch (widget.variant) {
                  CloudyInputVariant.text => TextInputType.text,
                  CloudyInputVariant.multiline => TextInputType.multiline,
                  CloudyInputVariant.number => TextInputType.number,
                }),
      textInputAction: _sends
          ? TextInputAction.newline
          : widget.textInputAction,
      onSubmitted: _multiline
          ? (onSubmitted == null ? null : _send)
          : onSubmitted,
      onEditingComplete:
          widget.textInputAction == TextInputAction.send && onSubmitted != null
          ? _keepFocus
          : null,
      autocorrect: secret ? false : widget.autocorrect,
      // A shown password is still typed sign by sign.
      smartDashesType: secret ? SmartDashesType.disabled : null,
      smartQuotesType: secret ? SmartQuotesType.disabled : null,
      enableSuggestions: !secret && widget.enableSuggestions,
      enableIMEPersonalizedLearning: !secret,
      textCapitalization: widget.textCapitalization,
      autofillHints: secret && (widget.autofillHints?.isEmpty ?? true)
          ? const [AutofillHints.password]
          : widget.autofillHints,
      inputFormatters: widget.inputFormatters,
      style: hidden ? _hides(context, style) : style,
      textDirection: secret ? TextDirection.ltr : null,
      textAlign: fromRight ? TextAlign.right : TextAlign.start,
      // The box draws all there is, and Flutter's own decoration would be
      // built again with every letter.
      decoration: null,
    );
    final lines = CloudyTextLines(
      growth: _growth,
      controller: _controller,
      scroll: _scroll,
      line: line.height,
      pad: EdgeInsetsDirectional.fromSTEB(
        start,
        look.above,
        end,
        look.above,
      ).resolve(Directionality.of(context)),
      minLines: minLines,
      maxLines: maxLines,
      sideways: !_multiline || secret,
      child: CloudyInkChange(
        change: widget.enabled,
        ink: style.color!,
        child: secret ? _SecretWords(this, style.color!, child: text) : text,
      ),
    );

    final field = Semantics(
      key: _fieldKey,
      label: _carries ? _carriedLabel(words) : widget.semanticLabel,
      validationResult:
          widget.invalid || widget.error != null || (says?.words.error != null)
          ? SemanticsValidationResult.invalid
          : SemanticsValidationResult.none,
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        onKeyEvent: _onEnter,
        child: Listener(
          onPointerDown: _land,
          onPointerUp: _lift,
          onPointerCancel: _lift,
          child: Stack(
            fit: StackFit.passthrough,
            clipBehavior: Clip.none,
            children: [
              if (hint != null)
                PositionedDirectional(
                  start: start,
                  end: end,
                  top: look.above,
                  child: CloudyFieldHint(
                    controller: _controller,
                    focusNode: _focusNode,
                    caret: _hasCaret,
                    // A hint that is the field's name as well is said once.
                    child: ExcludeSemantics(
                      excluding: hint == widget.semanticLabel,
                      child: Text(
                        hint,
                        style: style.copyWith(color: p.textDisabled),
                        // One line, so a long hint never makes an empty field
                        // grow.
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
              lines,
            ],
          ),
        ),
      ),
    );

    // The field needs a Material above it; a transparent one paints nothing.
    Widget input = Material(
      type: MaterialType.transparency,
      child: TextFieldTapRegion(
        child: CloudyFieldBox(
          key: const ValueKey('cloudyInputBox'),
          look: look,
          wrong:
              ((widget.invalid || widget.error != null) && look.fill != null) ||
              (says?.words.error != null),
          carried: _carries,
          says: says,
          lead: leading,
          end: endWidget,
          field: look.fill == null ? field : CloudyHitArea(child: field),
        ),
      ),
    );
    // In a setting row the input takes a floor of its own beside the text.
    final slot = CloudySettingControlScope.widthOf(context, 160);
    if (slot != null) input = SizedBox(width: slot, child: input);
    // Low in a row: the ring keeps the finger's room.
    return look.fill == null ? input : CloudySmallTargets(child: input);
  }

  // What the field's node says when its words are not merged into it.
  String? _carriedLabel(CloudySay? words) {
    final parts = <String>[];
    void add(String? said) {
      if (said != null && said.isNotEmpty && !parts.contains(said)) {
        parts.add(said);
      }
    }

    add(words?.label ?? CloudyFieldSay.of(context)?.words.label);
    add(widget.semanticLabel);
    add(words?.error ?? words?.done ?? words?.hint);
    return parts.isEmpty ? null : parts.join('\n');
  }
}

/// Android's handles, the one under a lone caret only while [grips].
class _CaretHandles extends MaterialTextSelectionControls
    with TextSelectionHandleControls {
  // The spelling the rest of the package has.
  // ignore: unnecessary_type_name_in_constructor
  _CaretHandles(this.grips);

  final ValueListenable<bool> grips;

  @override
  Widget buildHandle(
    BuildContext context,
    TextSelectionHandleType type,
    double textHeight, [
    VoidCallback? onTap,
  ]) {
    final handle = super.buildHandle(context, type, textHeight, onTap);
    if (type != TextSelectionHandleType.collapsed) return handle;
    return ValueListenableBuilder<bool>(
      valueListenable: grips,
      builder: (context, grips, handle) =>
          grips ? handle! : const SizedBox.shrink(),
      child: handle,
    );
  }
}
