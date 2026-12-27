// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyInput: the text field. One widget for one line, several lines and
// numbers, in a box of its own, low at the end of a row, or with no box inside
// a surface that draws its own. The box, the growing lines and the fade are in
// field_box.dart; this file is the field's text: its keyboard, its Enter, its
// focus and what the app hands in.
import 'dart:async' show scheduleMicrotask;

import 'package:cloudy_xui/src/field_box.dart';
import 'package:cloudy_xui/src/field_seat.dart';
import 'package:cloudy_xui/src/growing.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/press.dart' show CloudyKeyVerdict;
import 'package:cloudy_xui/src/setting_row.dart';
import 'package:cloudy_xui/src/text_bar.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter/semantics.dart' show SemanticsValidationResult;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

export 'package:cloudy_xui/src/field_box.dart' show CloudyInputPlace;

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
    with SingleTickerProviderStateMixin {
  late TextEditingController _controller;
  late FocusNode _focusNode;
  final CloudyFieldScroll _scroll = CloudyFieldScroll();

  // The field keeps its state when its box comes or goes, or a row takes it
  // in: both put something else between it and this widget.
  final GlobalKey _fieldKey = GlobalKey();

  late final CloudyGrowth _growth = CloudyGrowth(context: context, vsync: this);

  // The refused params last reported, debug only.
  Set<String> _refused = const {};

  // The row slot this field joined as one that needs the width.
  CloudySettingSlotContent? _slot;

  // The field this box may show the label and the note of.
  CloudyFieldSeat? _seat;

  bool get _multiline => widget.variant == CloudyInputVariant.multiline;
  bool get _number => widget.variant == CloudyInputVariant.number;

  // A multiline field with a send: its hardware Enter follows submitOn, and
  // its keyboard keeps the newline key.
  bool get _sends => _multiline && widget.onSubmitted != null;

  @override
  void initState() {
    super.initState();
    _controller = (widget.controller ?? TextEditingController())
      ..addListener(_moved);
    _was = _controller.value;
    _focusNode = widget.focusNode ?? FocusNode();
    _focusNode.addListener(_handleFocusChange);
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
    _seat?.leave(this);
    super.deactivate();
  }

  @override
  void didUpdateWidget(covariant CloudyInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    _checkRefused();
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
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_handleFocusChange);
    if (widget.focusNode == null) _focusNode.dispose();
    _controller.removeListener(_moved);
    if (widget.controller == null) _controller.dispose();
    _grips.dispose();
    _scroll.dispose();
    _growth.dispose();
    super.dispose();
  }

  void _handleFocusChange() {
    if (!_focusNode.hasFocus) _grips.value = false;
    if (mounted && _slot != null) _joinSlot();
  }

  // Only a multiline field takes a line range: each refused set reports
  // once, until the refusals change or clear.
  void _checkRefused() {
    assert(() {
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
  Widget build(BuildContext context) =>
      CloudyOpaqueGround(child: Builder(builder: _buildOnGround));

  // Everything the opaque ground holds mixes its tints onto that ground.
  Widget _buildOnGround(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final figures = _number ? CloudyType.tnum : null;
    final style = CloudyType.reading.copyWith(
      color: widget.enabled ? p.text : p.textDisabled,
      fontFeatures: figures,
    );
    final line = CloudyTextLine.of(context, style);
    final place =
        widget.place ??
        (CloudySettingControlScope.inSlot(context)
            ? CloudyInputPlace.inRow
            : CloudyInputPlace.alone);
    final maxLines = _multiline ? widget.maxLines : 1;
    final minLines = _multiline ? widget.minLines ?? widget.maxLines ?? 3 : 1;
    final says = CloudyFieldSay.into(
      context,
      this,
      takes: place == CloudyInputPlace.alone,
    );
    _seat = CloudyFieldSay.seatOf(context);
    final look = CloudyFieldLook.of(
      context,
      place,
      line: line.height,
      single: !_multiline,
      says: says,
    );
    final CloudyInput(:leading, :trailing, :onSubmitted) = widget;
    final hint = widget.placeholder;
    final start = look.inset + (leading == null ? 0 : CloudyFieldBox.leadRoom);
    final end = trailing == null ? look.inset : 0.0;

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
      sideways: !_multiline,
      child: CloudyInkChange(
        change: widget.enabled,
        ink: style.color!,
        child: TextField(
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
          showCursor: widget.showCursor,
          // A field that is off leaves the cursor to whatever is beneath.
          mouseCursor: widget.enabled
              ? SystemMouseCursors.text
              : MouseCursor.defer,
          onChanged: widget.onChanged,
          autofocus: widget.autofocus,
          // The lines above decide the height; the field takes what its words
          // need.
          maxLines: _multiline ? null : 1,
          scrollController: _scroll,
          scrollPadding: widget.scrollPadding,
          cursorColor: p.accent,
          cursorHeight: line.caret,
          keyboardType:
              widget.keyboardType ??
              switch (widget.variant) {
                CloudyInputVariant.text => TextInputType.text,
                CloudyInputVariant.multiline => TextInputType.multiline,
                CloudyInputVariant.number => TextInputType.number,
              },
          textInputAction: _sends
              ? TextInputAction.newline
              : widget.textInputAction,
          onSubmitted: _multiline
              ? (onSubmitted == null ? null : _send)
              : onSubmitted,
          onEditingComplete:
              widget.textInputAction == TextInputAction.send &&
                  onSubmitted != null
              ? _keepFocus
              : null,
          autocorrect: widget.autocorrect,
          enableSuggestions: widget.enableSuggestions,
          textCapitalization: widget.textCapitalization,
          autofillHints: widget.autofillHints,
          inputFormatters: widget.inputFormatters,
          style: style,
          // The box draws all there is, and Flutter's own decoration would be
          // built again with every letter.
          decoration: null,
        ),
      ),
    );

    final field = Semantics(
      key: _fieldKey,
      label: widget.semanticLabel,
      validationResult: widget.invalid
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
                    caret: widget.showCursor ?? !widget.readOnly,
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
              (widget.invalid && look.fill != null) || (says?.wrong ?? false),
          says: says,
          lead: leading,
          end: trailing,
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
