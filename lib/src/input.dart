// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyInput: the input family (components.css "---- Inputs ----" `.input`,
// `textarea.input`, `.input[type="number"]`, `.input-wrap.has-icon` +
// `.input-icon`). One widget for the single-line, multiline and number forms
// plus a leading icon, on the web's well fill, 1px line border, r1 corners and
// the 3px accent halo on focus. Every colour, height and radius comes from the
// token table; the invalid halo is the web's `color-mix(in srgb, danger 30%,
// transparent)` read as `danger` at 30 percent. A multiline field given a
// line range is a chat composer: one row as tall as the taller of the control
// height and the caret the platform paints (the line plus 2 on Apple, the
// strut's full height elsewhere), growing with its text.
import 'dart:math' as math;

import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/press.dart' show CloudyKeyVerdict;
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/scroll_fade.dart';
import 'package:cloudy_xui/src/setting_row.dart';
import 'package:cloudy_xui/src/spring.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The web input forms. `.input` and `textarea.input` differ by the multiline
/// costume; `.input[type="number"]` adds the mono tabular digits.
enum CloudyInputVariant {
  /// `.input`: single line.
  text,

  /// `textarea.input`: 80px minimum, grows, 1.55 line height.
  multiline,

  /// `.input[type="number"]`: mono, tabular figures.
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

/// The resolved input costume for one state. `border` and `value` are opaque;
/// `halo` is the focus ring (null at rest, hover, invalid and disabled).
typedef CloudyInputColors = ({
  Color border,
  Color? halo,
  Color value,
  Color hint,
});

/// Resolves an input's (border, halo, value, hint) for a state, with the CSS
/// cascade precedence: disabled outranks everything, focus turns the border
/// accent and lifts the 3px halo, invalid turns both danger (the halo
/// `danger` at 30 percent), hover steps the border to surface3 only when
/// neither focused nor invalid.
CloudyInputColors cloudyInputColors(
  CloudyPalette p, {
  required bool focused,
  required bool hovered,
  required bool invalid,
  required bool disabled,
}) {
  if (disabled) {
    return (
      border: p.line,
      halo: null,
      value: p.textDisabled,
      hint: p.textDisabled,
    );
  }
  final halo = focused
      ? (invalid
            ? CloudyMix.tint(p.danger, 0.30, p.glassGround, p)
            : p.accentLine)
      : null;
  final Color border;
  if (focused) {
    border = invalid ? p.danger : p.accent;
  } else if (invalid) {
    border = p.danger;
  } else if (hovered) {
    border = p.surface3;
  } else {
    border = p.line;
  }
  return (border: border, halo: halo, value: p.text, hint: p.textPlaceholder);
}

/// One widget for the input family.
class CloudyInput extends StatefulWidget {
  /// Constructs a [CloudyInput].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyInput({
    super.key,
    this.controller,
    this.onChanged,
    this.placeholder,
    this.variant = CloudyInputVariant.text,
    this.leading,
    this.invalid = false,
    this.enabled = true,
    this.focusNode,
    this.autofocus = false,
    this.semanticLabel,
    this.onSubmitted,
    this.textInputAction,
    this.keyboardType,
    this.autocorrect,
    this.textCapitalization = TextCapitalization.none,
    this.autofillHints = const <String>[],
    this.minLines,
    this.maxLines,
    this.submitOn = CloudySubmitOn.enter,
  });

  /// The text controller. One is created and disposed when null.
  final TextEditingController? controller;

  /// Invoked on every edit.
  final ValueChanged<String>? onChanged;

  /// The hint text inside the control, `textPlaceholder` (or `textDisabled`
  /// when disabled).
  final String? placeholder;

  /// Which web input this is.
  final CloudyInputVariant variant;

  /// A leading glyph (14px, `text4`), the web's `.input-icon`.
  final Widget? leading;

  /// Whether the field is invalid (`aria-invalid`): a danger border, and the
  /// danger halo on focus.
  final bool invalid;

  /// Whether the field is editable. Off dims the value and placeholder only.
  final bool enabled;

  /// The focus node. One is created and disposed when null.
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
  /// [autofillHints], as [EditableText] does.
  final bool? autocorrect;

  /// When the keyboard turns on capitals, as [TextField.textCapitalization].
  final TextCapitalization textCapitalization;

  /// What the platform's autofill may fill in, as [TextField.autofillHints].
  final Iterable<String>? autofillHints;

  /// The fewest lines a [CloudyInputVariant.multiline] field shows. With
  /// [minLines] or [maxLines] set, the field is a composer: one line is the
  /// tallest of the control height and the caret the platform paints (the
  /// line plus 2 on Apple, the strut's full height elsewhere), each further
  /// line of text adds one line, and past [maxLines] the text
  /// scrolls inside under the scroll-edge fade. A user's edit animates the
  /// height; a mount lays out at its content's height. Unset, a multiline
  /// field keeps its 80px minimum and grows. Another variant refuses it: a
  /// debug build reports it.
  final int? minLines;

  /// The most lines a [CloudyInputVariant.multiline] field shows before its
  /// text scrolls; alone, the field rests at that many lines, as
  /// [TextField.maxLines] does. See [minLines].
  final int? maxLines;

  /// Which hardware Enter sends a multiline field with an [onSubmitted]. On
  /// iOS the soft keyboard's return types a newline in both modes; on
  /// Android every Enter types a newline there, because its soft keyboards
  /// can send Enter as a key event and cannot be told from a hardware one.
  final CloudySubmitOn submitOn;

  @override
  State<CloudyInput> createState() => _CloudyInputState();
}

// Whether the platform draws a taller caret than its line: Apple's is
// `cursorHeight + 2`, centred on the strut's full height
// (rendering/editable.dart `_computeCaretPrototype`, `getLocalRectForCaret`);
// every other platform draws it `cursorHeight` tall, centred on the same
// strut, so its ends stand half the strut's rounding past the line box.
bool _appleCaret() =>
    defaultTargetPlatform == TargetPlatform.iOS ||
    defaultTargetPlatform == TargetPlatform.macOS;

class _CloudyInputState extends State<CloudyInput>
    with TickerProviderStateMixin {
  late TextEditingController _controller;
  late FocusNode _focusNode;
  bool _hovered = false;

  // The field keeps its state when it becomes a composer or stops being one,
  // which puts the composer's box between it and the input's border.
  final GlobalKey _fieldKey = GlobalKey();

  // The composer's own: the inner field's scroll, which its box keeps on the
  // caret's line, and the height's clock, which keeps its length under the
  // OS remove-animations flag; reduced motion lands the height instead.
  ScrollController? _composerScroll;
  AnimationController? _growClock;

  // The composer's measured line and the strut's full height, for the style
  // and text scale they were measured at.
  (TextStyle, TextScaler, double?)? _lineKey;
  double _line = 0;
  double _full = 0;

  // The refused params last reported, debug only.
  Set<String> _refused = const {};

  // The row slot this field joined as one that needs the width.
  CloudySettingSlotContent? _slot;

  bool get _multiline => widget.variant == CloudyInputVariant.multiline;
  bool get _number => widget.variant == CloudyInputVariant.number;

  bool get _composer =>
      _multiline && (widget.minLines != null || widget.maxLines != null);

  // A multiline field with a send: its hardware Enter follows submitOn, and
  // its keyboard keeps the newline key.
  bool get _sends => _multiline && widget.onSubmitted != null;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? TextEditingController();
    _focusNode = widget.focusNode ?? FocusNode();
    _focusNode.addListener(_handleFocusChange);
    _checkRefused();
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
    super.deactivate();
  }

  @override
  void didUpdateWidget(covariant CloudyInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    _checkRefused();
    if (oldWidget.focusNode != widget.focusNode) {
      _focusNode.removeListener(_handleFocusChange);
      if (oldWidget.focusNode == null) _focusNode.dispose();
      _focusNode = widget.focusNode ?? FocusNode();
      _focusNode.addListener(_handleFocusChange);
      _joinSlot();
    }
    if (oldWidget.controller != widget.controller) {
      if (oldWidget.controller == null) _controller.dispose();
      _controller = widget.controller ?? TextEditingController();
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_handleFocusChange);
    if (widget.focusNode == null) _focusNode.dispose();
    if (widget.controller == null) _controller.dispose();
    _composerScroll?.dispose();
    _growClock?.dispose();
    super.dispose();
  }

  void _handleFocusChange() {
    if (!mounted) return;
    if (_slot != null) _joinSlot();
    setState(() {});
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

  // The composer's line and the strut's full height at [style] under
  // [scaler] (and the reader's line height override), as the field lays it
  // out: the inner field forces its strut to the style's height, and the SDK
  // centres the painted caret on the strut's full box, which rounds to a
  // different figure than the line.
  (double, double) _metricsOf(
    TextStyle style,
    TextScaler scaler,
    double? override,
  ) {
    final key = (style, scaler, override);
    if (key == _lineKey) return (_line, _full);
    final measured = override == null
        ? style
        : style.copyWith(height: override);
    final painter = TextPainter(
      text: TextSpan(text: ' ', style: measured),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      strutStyle: StrutStyle.fromTextStyle(measured, forceStrutHeight: true),
    )..layout();
    _line = painter.preferredLineHeight;
    _full = painter.getFullHeightForCaret(
      const TextPosition(offset: 0),
      Rect.fromLTWH(0, 0, 1, _line),
    );
    painter.dispose();
    _lineKey = key;
    return (_line, _full);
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

  // Whether an Enter the composer does not send is the engine's to type. The
  // platform is the one the app runs on, never the theme's: the engine under
  // an Android phone types the newline whatever theme it wears. On Android a
  // soft keyboard can send Enter as a key event
  // (InputConnectionAdaptor.sendKeyEvent), so a hardware Enter cannot be
  // told from a soft one: every Enter types a newline there, and the
  // framework leaves it unhandled for the engine. Web keeps today's
  // per-platform reading. On iOS the two channels differ (a hardware key is
  // a key event; a soft keyboard's return is text input), so only a
  // hardware Enter reaches here.
  bool _engineEnter(BuildContext context) => kIsWeb
      ? _coarsePointer(context)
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

  void _setHovered(bool value) {
    if (_hovered != value) setState(() => _hovered = value);
  }

  bool _coarsePointer(BuildContext context) {
    final platform = Theme.of(context).platform;
    return platform == TargetPlatform.iOS || platform == TargetPlatform.android;
  }

  TextStyle _valueStyle(CloudyPalette p) {
    final color = widget.enabled ? p.text : p.textDisabled;
    final base = _multiline
        ? CloudyType.base
        : CloudyType.base.copyWith(height: 1.4);
    final resolved = base.copyWith(color: color);
    if (_number) {
      return resolved.copyWith(
        fontFamily: CloudyType.monoFamily,
        fontFeatures: CloudyType.tnum,
      );
    }
    return resolved;
  }

  TextStyle _hintStyle(CloudyPalette p) {
    final color = widget.enabled ? p.textPlaceholder : p.textDisabled;
    final base = _multiline
        ? CloudyType.base
        : CloudyType.base.copyWith(height: 1.4);
    final resolved = base.copyWith(color: color);
    if (_number) {
      return resolved.copyWith(
        fontFamily: CloudyType.monoFamily,
        fontFeatures: CloudyType.tnum,
      );
    }
    return resolved;
  }

  @override
  Widget build(BuildContext context) =>
      CloudyOpaqueGround(child: Builder(builder: _buildOnGround));

  // Everything the opaque ground holds mixes its tints onto that ground.
  Widget _buildOnGround(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final coarse = _coarsePointer(context);
    // 1.4 is the web's `/1.4` line height. A single line on a phone grows
    // past --ctl when the text scale needs it; a desktop box keeps --ctl.
    final line =
        MediaQuery.textScalerOf(context).scale(CloudyType.base.fontSize!) * 1.4;
    final height = _multiline
        ? 80.0
        : (coarse
              ? math.max(CloudyControls.md, line + (_appleCaret() ? 2 : 0))
              : CloudyControls.md);
    final colors = cloudyInputColors(
      p,
      focused: _focusNode.hasFocus,
      hovered: _hovered,
      invalid: widget.invalid,
      disabled: !widget.enabled,
    );

    // The leading icon shifts the text 32px: the web's `.input-icon` at 10px
    // plus its 14px glyph plus the 8px gap.
    final textInset = widget.leading == null ? CloudySpace.s3 : CloudySpace.s8;
    final composer = _composer;
    var full = 0.0;
    final EdgeInsets contentPadding;
    if (composer) {
      // At 1.0x the row is the control height, the `text` variant's; each
      // further line adds one line. The row holds the caret's whole
      // painted height: Apple's line plus 2, and on every other platform the
      // line tall caret centred on the strut's full box, so the row holds the
      // strut there. The strut sits centred in the row, the line with it.
      final (line, strut) = _metricsOf(
        _valueStyle(p),
        MediaQuery.textScalerOf(context),
        MediaQuery.maybeLineHeightScaleFactorOverrideOf(context),
      );
      full = strut;
      const row = CloudyControls.md;
      final caret = line + (_appleCaret() ? 2 : 0);
      final holding = math.max(row, math.max(caret, strut));
      final top = clampDouble((holding - strut) / 2, 0, double.infinity);
      contentPadding = EdgeInsets.fromLTRB(
        textInset,
        top,
        textInset,
        clampDouble(holding - line - top, 0, double.infinity),
      );
    } else if (_multiline) {
      contentPadding = EdgeInsets.symmetric(
        horizontal: textInset,
        vertical: 10,
      );
    } else {
      // Centre the single line with padding: the InputDecorator's own centring
      // targets Material's 48px, taller than the box. The scaler keeps the
      // line centred at 1.3x too.
      final vertical = ((height - line) / 2).clamp(0.0, double.infinity);
      contentPadding = EdgeInsets.symmetric(
        horizontal: textInset,
        vertical: vertical,
      );
    }

    final scroll = composer ? (_composerScroll ??= ScrollController()) : null;
    Widget field = TextField(
      key: _fieldKey,
      controller: _controller,
      focusNode: _focusNode,
      enabled: widget.enabled,
      // The field's own text cursor; disabled, `.input:disabled` takes
      // `pointer-events: none`, so the cursor is whatever sits beneath.
      mouseCursor: widget.enabled ? SystemMouseCursors.text : MouseCursor.defer,
      onChanged: widget.onChanged,
      autofocus: widget.autofocus,
      minLines: composer ? widget.minLines : (_multiline ? null : 1),
      maxLines: composer ? widget.maxLines : (_multiline ? null : 1),
      scrollController: scroll,
      keyboardType:
          widget.keyboardType ??
          (_number
              ? TextInputType.number
              : (_multiline ? TextInputType.multiline : TextInputType.text)),
      textInputAction: _sends
          ? TextInputAction.newline
          : widget.textInputAction,
      onSubmitted: _multiline
          ? (widget.onSubmitted == null ? null : _send)
          : widget.onSubmitted,
      onEditingComplete:
          widget.textInputAction == TextInputAction.send &&
              widget.onSubmitted != null
          ? _keepFocus
          : null,
      autocorrect: widget.autocorrect,
      textCapitalization: widget.textCapitalization,
      autofillHints: widget.autofillHints,
      style: _valueStyle(p),
      decoration: InputDecoration(
        // The composer's rows add up to the control ladder on every
        // platform, whatever the theme's density.
        visualDensity: composer ? VisualDensity.standard : null,
        // The box paints the well, border, radius and halo; the inner field
        // contributes the text editing only. Every border slot is none and the
        // fill is off, so the theme's filled outline never paints a second box.
        filled: false,
        isDense: true,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        disabledBorder: InputBorder.none,
        errorBorder: InputBorder.none,
        focusedErrorBorder: InputBorder.none,
        contentPadding: contentPadding,
        hintText: widget.placeholder,
        hintStyle: _hintStyle(p),
        // An empty composer stays one row: a long placeholder ends in an
        // ellipsis rather than growing the box.
        hintMaxLines: composer ? 1 : null,
      ),
    );
    if (composer) {
      field = _ComposerBox(
        controller: _controller,
        scroll: scroll!,
        clock: _growClock ??= AnimationController(
          vsync: this,
          animationBehavior: AnimationBehavior.preserve,
        ),
        platform: Theme.of(context).platform,
        reduce: cloudyReduceMotion(context),
        full: full,
        child: CloudyScrollFade(axis: Axis.vertical, child: field),
      );
    }
    if (_multiline) {
      field = Focus(
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        onKeyEvent: _onEnter,
        child: field,
      );
    }

    // A single line is the exact ladder height; a textarea starts at 80px and
    // grows; a composer is its own lines' height.
    final BoxConstraints? boxConstraints;
    if (composer) {
      boxConstraints = null;
    } else if (_multiline) {
      boxConstraints = BoxConstraints(minHeight: height);
    } else {
      boxConstraints = BoxConstraints.tightFor(height: height);
    }

    Widget box = AnimatedContainerPreserved(
      key: const ValueKey('cloudyInputBox'),
      duration: CloudyMotion.tint,
      curve: CloudyMotion.standard,
      constraints: boxConstraints,
      // The well, radius and halo live here; the child is clipped to the
      // radius, and the border is a foreground so it does not inset the field
      // (the field must fill the box it taps on, not 34 inside a 1px border).
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: p.well,
        borderRadius: CloudyRadii.all,
        boxShadow: colors.halo == null
            ? null
            : [BoxShadow(color: colors.halo!, spreadRadius: 3)],
      ),
      child: AnimatedContainerPreserved(
        key: const ValueKey('cloudyInputBorder'),
        duration: CloudyMotion.tint,
        curve: CloudyMotion.standard,
        foregroundDecoration: BoxDecoration(
          border: Border.all(color: colors.border),
          borderRadius: CloudyRadii.all,
        ),
        child: field,
      ),
    );

    final leading = widget.leading;
    if (leading != null) {
      box = Stack(
        children: [
          box,
          Positioned(
            left: 10,
            top: 0,
            bottom: 0,
            child: Center(
              child: IconTheme(
                data: IconThemeData(color: p.text4, size: 14),
                child: SizedBox(width: 14, height: 14, child: leading),
              ),
            ),
          ),
        ],
      );
    }

    final label = widget.semanticLabel;
    // The TextField is a Material widget; a transparent sheet gives it the
    // ancestor it requires without painting over the well the box draws.
    final input = Material(
      type: MaterialType.transparency,
      child: MouseRegion(
        onEnter: widget.enabled ? (_) => _setHovered(true) : null,
        onExit: widget.enabled ? (_) => _setHovered(false) : null,
        child: label == null ? box : Semantics(label: label, child: box),
      ),
    );
    // In a setting row the input takes the web's 160px floor beside the text.
    final slot = CloudySettingControlScope.widthOf(context, 160);
    // Drawn under the 44 floor on a phone: the iOS ring keeps its tap area.
    return CloudySmallTargets(
      child: CloudyHitArea(
        child: slot == null ? input : SizedBox(width: slot, child: input),
      ),
    );
  }
}

/// The composer's height box: the field's own height, moving to it when the
/// user's text changes it, and keeping the caret's whole drawn rect in view
/// on every frame of the move and of the field's own scroll past its last
/// line.
class _ComposerBox extends SingleChildRenderObjectWidget {
  /// Constructs the box.
  // ignore: unnecessary_type_name_in_constructor
  const _ComposerBox({
    required this.controller,
    required this.scroll,
    required this.clock,
    required this.platform,
    required this.reduce,
    required this.full,
    required super.child,
  });

  final TextEditingController controller;
  final ScrollController scroll;
  final AnimationController clock;
  final TargetPlatform platform;
  final bool reduce;

  /// The strut's full height at the field's style and scaler: the SDK
  /// centres the painted caret on it.
  final double full;

  @override
  _RenderComposerBox createRenderObject(BuildContext context) =>
      _RenderComposerBox(
        clock,
        controller: controller,
        scroll: scroll,
        platform: platform,
        reduce: reduce,
        full: full,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderComposerBox renderObject,
  ) {
    renderObject
      ..controller = controller
      ..scroll = scroll
      ..clock = clock
      ..platform = platform
      ..reduce = reduce
      ..full = full;
  }
}

/// Lays the field out at its own height (its lines between its minLines and
/// maxLines) and sizes itself to that height, or, while a move runs, to the
/// move's pose. The move's target comes from this layout, in the frame the
/// text changed: a change the controller announced moves over time, every
/// other one (a mount, a new controller, a new width or text scale) lands.
/// While the box is shorter than the field it shows the part holding the
/// caret's drawn rect; past the field's last line it scrolls the field's own
/// viewport to that line in the same layout, ahead of the field's own
/// scroll, which runs after the frame.
class _RenderComposerBox extends RenderProxyBox {
  /// Constructs the box.
  // ignore: unnecessary_type_name_in_constructor
  _RenderComposerBox(
    this._clock, {
    required TextEditingController controller,
    required this.scroll,
    required this.platform,
    required this.reduce,
    required this.full,
  }) : _controller = controller,
       _seen = controller.value;

  /// The field's controller, whose text and caret changes the box follows.
  TextEditingController get controller => _controller;
  TextEditingController _controller;
  set controller(TextEditingController value) {
    if (identical(value, _controller)) return;
    if (attached) {
      _controller.removeListener(_changed);
      value.addListener(_changed);
    }
    _controller = value;
    // A new controller is a new text, landed as a mount lands it.
    _seen = value.value;
    _edited = false;
    _reveal = false;
    markNeedsLayout();
  }

  /// The field's own scroll, past its last line.
  ScrollController scroll;

  /// The height's clock.
  AnimationController get clock => _clock;
  AnimationController _clock;
  set clock(AnimationController value) {
    if (identical(value, _clock)) return;
    if (attached) {
      _clock.removeListener(_tick);
      value.addListener(_tick);
    }
    _clock = value;
  }

  /// The platform whose move a height change plays.
  TargetPlatform platform;

  /// Whether a height change lands at once.
  bool reduce;

  /// The strut's full height at the field's style and scaler.
  double full;

  // The controller's value at its last change, and what changed since the
  // last layout: the text (the height then moves), or the text or the caret
  // (the caret's line is then brought into view).
  TextEditingValue _seen;
  bool _edited = false;
  bool _reveal = false;

  // The height the field last asked for, where the move toward it started,
  // and the move; null when no move runs.
  double? _target;
  double _from = 0;
  CloudyMove? _move;

  // How far up the field is shown while the box is shorter than it.
  double _shift = 0;

  // The height laid out last, the caret's line floor included.
  double _laid = 0;

  bool _laying = false;
  final LayerHandle<ClipRectLayer> _clip = LayerHandle<ClipRectLayer>();

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _controller.addListener(_changed);
    _clock.addListener(_tick);
  }

  @override
  void detach() {
    _controller.removeListener(_changed);
    _clock.removeListener(_tick);
    super.detach();
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  void _changed() {
    final value = _controller.value;
    final text = value.text != _seen.text;
    final caret = value.selection != _seen.selection;
    _seen = value;
    if (!text && !caret) return;
    _edited |= text;
    _reveal = true;
    markNeedsLayout();
  }

  void _tick() {
    if (!_laying) markNeedsLayout();
  }

  bool get _moving => _move != null && _clock.isAnimating;

  /// The height on screen now.
  double get _pose {
    final move = _move;
    final target = _target ?? 0;
    if (move == null || !_clock.isAnimating) return target;
    return _from + (target - _from) * move.move.transform(_clock.value);
  }

  // Duration follows distance, as the toast stack's moves: `near` under
  // 12px of travel, a panel's `far` past it, on the standard curve; on
  // Android the token's spring.
  CloudyMove _moveFor(double distance) => cloudyMove(
    platform,
    distance < 12 ? CloudyMotion.near : CloudyMotion.far,
    CloudyMotion.standard,
  );

  void _land(double height) {
    _clock.stop();
    _move = null;
    _target = height;
    _from = height;
  }

  // The field's height under [constraints]: its own lines, never stretched
  // to a taller slot.
  static BoxConstraints _fieldConstraints(BoxConstraints constraints) =>
      constraints.copyWith(minHeight: 0);

  @override
  void performLayout() {
    final child = this.child!;
    _laying = true;
    try {
      child.layout(_fieldConstraints(constraints), parentUsesSize: true);
      final natural = child.size.height;
      final target = _target;
      if (target == null) {
        _land(natural);
      } else if (natural != target) {
        final pose = _pose;
        if (_edited && !reduce) {
          final move = _moveFor((natural - pose).abs());
          _from = pose;
          _target = natural;
          _move = move;
          _clock
            ..duration = move.duration
            ..forward(from: 0);
        } else {
          _land(natural);
        }
      }
      _edited = false;
      final reveal = _reveal;
      _reveal = false;

      final editable = _editableIn(child);
      Rect? line;
      var floor = 0.0;
      if (editable != null) {
        _keepInRange(editable, reveal: reveal);
        floor = editable.preferredLineHeight;
        final span = editable.hasFocus ? _caretSpan(editable) : null;
        if (span != null) {
          floor = span.height;
          line = MatrixUtils.transformRect(
            editable.getTransformTo(child),
            span,
          );
        }
      }
      _laid = math.max(_pose, math.min(floor, natural));
      size = constraints.constrain(Size(child.size.width, _laid));
      final room = math.max(0, natural - size.height).toDouble();
      var shift = clampDouble(_shift, 0, room);
      if (line != null) {
        final least = line.bottom - size.height;
        if (shift < least) shift = least;
        if (shift > line.top) shift = line.top;
        shift = clampDouble(shift, 0, room);
      }
      _shift = shift;
    } finally {
      _laying = false;
    }
  }

  /// The caret's painted rect in [editable]'s own box, read off its selection
  /// endpoint (the line's bottom), which needs no access to the editable's
  /// size from this layout: the caret (`cursorHeight`, plus 2 on Apple)
  /// centred on the strut's full height, as the SDK draws it.
  Rect? _caretSpan(RenderEditable editable) {
    final selection = editable.selection;
    if (selection == null || !selection.isValid) return null;
    final extent = TextSelection.collapsed(
      offset: selection.extentOffset,
      affinity: selection.affinity,
    );
    final bottom = editable.getEndpointsForSelection(extent).first.point;
    final height = editable.cursorHeight + (_appleCaret() ? 2.0 : 0.0);
    final top = bottom.dy - editable.preferredLineHeight + (full - height) / 2;
    return Rect.fromLTRB(bottom.dx, top, bottom.dx, top + height);
  }

  /// The caret's line in [editable]'s own box, off its selection endpoint
  /// (the line's bottom).
  static Rect _caretLine(RenderEditable editable) {
    final selection = editable.selection!;
    final point = editable
        .getEndpointsForSelection(
          TextSelection.collapsed(
            offset: selection.extentOffset,
            affinity: selection.affinity,
          ),
        )
        .first
        .point;
    return Rect.fromLTRB(
      point.dx,
      point.dy - editable.preferredLineHeight,
      point.dx,
      point.dy,
    );
  }

  // Past its last line the field scrolls inside. After the controller's
  // change, with the caret shown, the field's viewport moves to the caret's
  // line in this layout, holding it a scroll-edge fade's length from an
  // edge with more beyond it where the viewport has the room; the field's
  // own reveal after the frame then finds it shown and stays. A text that
  // shrank under the scroll is brought back into range at once.
  void _keepInRange(RenderEditable editable, {required bool reveal}) {
    if (!scroll.hasClients) return;
    final position = scroll.position;
    var target = position.pixels;
    final span = reveal && editable.hasFocus ? _caretSpan(editable) : null;
    if (span != null &&
        position.allowImplicitScrolling &&
        position.hasViewportDimension) {
      // The editable's own height, as it handed it to its scroll.
      final view = position.viewportDimension;
      if (span.height >= view) {
        target += span.center.dy - view / 2;
      } else {
        // The fade clears the text's line; the caret may stand past it.
        final line = _caretLine(editable);
        final margin = clampDouble(
          (view - line.height) / 2,
          0,
          cloudyScrollFadeLength(platform),
        );
        if (line.top - margin < 0) {
          target += line.top - margin;
        } else if (line.bottom + margin > view) {
          target += line.bottom + margin - view;
        }
      }
    }
    target = clampDouble(
      target,
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (target == position.pixels) return;
    // A viewport's own correction: no scroll notification fires inside a
    // layout. Reapplying the dimensions sends the new metrics once the frame
    // is done (the scroll-edge fade follows them), and the editable paints
    // at the new offset this frame.
    position
      ..correctBy(target - position.pixels)
      ..applyContentDimensions(
        position.minScrollExtent,
        position.maxScrollExtent,
      );
    editable.markNeedsPaint();
  }

  static RenderEditable? _editableIn(RenderObject node) {
    if (node is RenderEditable) return node;
    RenderEditable? found;
    node.visitChildren((child) => found ??= _editableIn(child));
    return found;
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final child = this.child;
    if (child == null) return constraints.smallest;
    final field = child.getDryLayout(_fieldConstraints(constraints));
    return constraints.constrain(
      Size(field.width, _moving ? _laid : field.height),
    );
  }

  // The height for a width is the dry layout's at that width, the move's
  // pose while one runs.
  double _heightFor(double width) {
    if (_moving) return _laid;
    final child = this.child;
    if (child == null) return 0;
    if (!width.isFinite) return child.getMaxIntrinsicHeight(width);
    return child.getDryLayout(BoxConstraints.tightFor(width: width)).height;
  }

  @override
  double computeMinIntrinsicHeight(double width) => _heightFor(width);

  @override
  double computeMaxIntrinsicHeight(double width) => _heightFor(width);

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final distance = super.computeDistanceToActualBaseline(baseline);
    return distance == null ? null : distance - _shift;
  }

  bool get _overflows => child != null && child!.size.height > size.height;

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    final at = Offset(0, -_shift);
    if (_overflows) {
      _clip.layer = context.pushClipRect(
        needsCompositing,
        offset,
        Offset.zero & size,
        (context, offset) => context.paintChild(child, offset + at),
        oldLayer: _clip.layer,
      );
    } else {
      _clip.layer = null;
      context.paintChild(child, offset + at);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final child = this.child;
    if (child == null) return false;
    return result.addWithPaintOffset(
      offset: Offset(0, -_shift),
      position: position,
      hitTest: (result, position) => child.hitTest(result, position: position),
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    transform.translateByDouble(0, -_shift, 0, 1);
  }

  @override
  Rect? describeApproximatePaintClip(RenderObject child) =>
      _overflows ? Offset.zero & size : null;
}
