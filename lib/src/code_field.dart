// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyCodeField: a short fixed-length code typed one character per cell
// (a pairing code, a one-time code). The web has no `.code-field` yet; the
// look is the underline cells: each character in JetBrains Mono 16 over a
// 1px `text4` rule, no box and no fill on whatever ground it sits; the
// current cell's rule 2px `accent` under a 2px `text` caret bar 1.2 lines
// tall standing 5 above it; error turns every rule `danger` and shows the
// message line under the field, and busy puts the small spinner in that
// line's slot. One `EditableText` holds the value, focus, caret, IME and
// autofill beneath the cells, which this file paints from its value and
// selection: a paste lands whole, the IME and autofill meet one field, and a
// screen reader meets one text field. The cells fill the width they are
// given up to `CloudyControls.lg` each and rest at the field's natural width
// past it. A code is code: its cells run left to right whatever the ambient
// direction, as the info table's mono values do.
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:cloudy_xui/src/field.dart'
    show CloudyFieldSemantics, cloudyFieldRecount, cloudyFieldUncount;
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/preserved_clock.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/setting_row.dart'
    show CloudySettingSlotContent, cloudyJoinSlot, cloudyLeaveSlot;
import 'package:cloudy_xui/src/spinner.dart';
import 'package:cloudy_xui/src/spring.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// One cell's rule: its colour and its thickness.
typedef CloudyCodeRule = ({Color color, double width});

/// The rule at rest and under the current cell.
const double _restRule = 1;
const double _currentRule = 2;

/// The caret bar's width, and how far its foot (and the glyphs' line box
/// foot) stands above the current cell's rule.
const double _caretWidth = 2;
const double _caretRise = 5;

/// The space between the caret and the glyph it stands beside.
const double _caretGap = 1;

/// The glyphs' and the caret's line height, in multiples of the font size.
const double _lineHeight = 1.2;

/// Half a blink: the caret shows for this long, then hides for as long.
const Duration _blinkHalf = Duration(milliseconds: 500);

/// The hidden field text's size: the cells draw the code.
const double _hiddenFontSize = 1;

/// The message line's type, as the field's error line (`CloudyField`).
const double _messageHeight = 1.55;

/// The danger glyph's box before the message line.
const double _glyphSize = 14;

/// A short fixed-length code typed one character per cell: a pairing code,
/// a one-time code.
///
/// ```dart
/// CloudyCodeField(
///   length: 8,
///   groups: const [4, 4],
///   normalize: (char) => char == '-' ? '' : char.toUpperCase(),
///   onCompleted: pair,
///   semanticLabel: 'Pairing code',
///   errorText: expired ? 'That code expired. Ask for a new one.' : null,
///   busy: pairing,
/// )
/// ```
///
/// One text field carries the code: typing fills the current cell and moves
/// on, Backspace empties the cell before the caret, the arrows and a tap move
/// the current cell, and a paste or an autofill of the whole code fills every
/// cell. A screen reader meets one text field named [semanticLabel] with the
/// code as its value. The cells share the width the field is given up to
/// `CloudyControls.lg` each, past which the field rests at its natural width,
/// start-aligned, in [groups] split by space; with no width given each cell
/// takes `CloudyControls.md`. The height is the control ladder's 36 on every
/// platform, grown with the text scale so no character is cut; on iOS and
/// Android its ring keeps the 44 floor's tap area. The cells run left to
/// right under right-to-left text.
class CloudyCodeField extends StatefulWidget {
  /// Constructs a [CloudyCodeField].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyCodeField({
    required this.length,
    required this.semanticLabel,
    super.key,
    this.groups,
    this.normalize,
    this.onChanged,
    this.onCompleted,
    this.errorText,
    this.busy = false,
    this.controller,
    this.focusNode,
  }) : assert(length > 0, 'CloudyCodeField: length is at least 1');

  /// How many cells the code fills.
  final int length;

  /// The cells' groups, in order, split by space alone, never a glyph. Null
  /// draws one group of [length]. Sizes that are not each at least 1 or do
  /// not add up to [length] report a `FlutterError` in debug builds, and the
  /// cells draw as one group.
  final List<int>? groups;

  /// Maps each character typed, pasted or autofilled: the string stored for
  /// it (an empty one drops it, as a separator the code ignores), or null to
  /// refuse it, which refuses the whole input it came in, a paste included:
  /// the code and the caret stay. Null stores each character as typed.
  final String? Function(String char)? normalize;

  /// Runs with the code after every edit the user makes.
  final ValueChanged<String>? onChanged;

  /// Runs with the code once an edit fills the last cell, again after an edit
  /// empties a cell and the code fills again, and again when a paste, an
  /// autofill or an IME commit carries a whole code over a full one (an edit
  /// that leaves the same code runs nothing). A code the app sets through
  /// [controller] runs neither callback.
  final ValueChanged<String>? onCompleted;

  /// The field's name to a screen reader.
  final String semanticLabel;

  /// The message under the field. Non-null turns every rule danger and
  /// shows the message with the danger glyph leading its text, centred on the
  /// message block, announced once as an alert when it is new or changes.
  final String? errorText;

  /// Whether the code is being used (the web's busy button, `CloudyButton`'s
  /// `loading`): the characters stay, the field keeps focus, its Tab stop and
  /// the keyboard, and reads enabled; typing, Backspace and paste are
  /// refused, the caret fades out, and the small spinner takes the message
  /// line's slot. Off again, the field takes input with the code as it stood
  /// and the caret comes back.
  final bool busy;

  /// The text controller. One is created and disposed when null. A value
  /// longer than [length] draws its first [length] characters; an edit may
  /// shorten it, never lengthen it.
  final TextEditingController? controller;

  /// The focus node. One is created and disposed when null.
  final FocusNode? focusNode;

  @override
  State<CloudyCodeField> createState() => _CloudyCodeFieldState();
}

/// The grapheme index the UTF-16 [offset] falls at in [text], a grapheme it
/// splits counted as passed.
int _cellAt(String text, int offset) {
  var cells = 0;
  var at = 0;
  for (final char in text.characters) {
    if (at >= offset) break;
    at += char.length;
    cells++;
  }
  return cells;
}

/// The UTF-16 offset where grapheme [cell] of [text] starts.
int _offsetOf(String text, int cell) =>
    text.characters.take(cell).fold(0, (at, char) => at + char.length);

/// The space [groups] take between their cells: s1 inside a group, s3
/// between groups.
double _gapsOf(List<int> groups) {
  var gaps = 0.0;
  for (final size in groups) {
    gaps += (size - 1) * CloudySpace.s1;
  }
  return gaps + (groups.length - 1) * CloudySpace.s3;
}

class _CodeFormatter extends TextInputFormatter {
  /// Formats through [_state]'s rule.
  // ignore: unnecessary_type_name_in_constructor
  _CodeFormatter(this._state);

  final _CloudyCodeFieldState _state;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) => _state._format(oldValue, newValue);
}

class _CloudyCodeFieldState extends State<CloudyCodeField>
    with TickerProviderStateMixin {
  final GlobalKey<EditableTextState> _editableKey = GlobalKey();
  final GlobalKey _cellsKey = GlobalKey();
  late final _CodeFormatter _formatter = _CodeFormatter(this);
  late TextEditingController _controller;
  late FocusNode _focusNode;

  // The blink's own fade: a preserved clock, so the OS flag never cuts it.
  late final AnimationController _blink = AnimationController(
    vsync: this,
    value: 1,
    duration: CloudyMotion.tint,
    animationBehavior: AnimationBehavior.preserve,
  );

  // The message line's height: a new message runs its slot from the height
  // it had to the one its text now needs on the package's height motion, and
  // snaps under reduced motion, which keeps the fade.
  late final AnimationController _message = AnimationController(
    vsync: this,
    value: 1,
    duration: CloudyMotion.near,
    animationBehavior: AnimationBehavior.preserve,
  );
  Timer? _blinkTimer;
  bool _reduceMotion = false;

  // The controller's text now, and the text it held before the change that
  // landed last: an edit runs onCompleted only when it fills the code from a
  // value that was not full, so a code the app sets fires nothing.
  String _text = '';
  String _before = '';

  // Whether the change that landed last inserted a whole code of its own: a
  // paste, an autofill or an IME commit over a full code replaces it whole and
  // completes, where one character typed over a selection does not.
  bool _wholeCodeRun = false;

  // The fields above this one, counted on while it is mounted: each keeps its
  // label, hint and error nodes unmerged, as a merge would fold this field's
  // message live region into them.
  List<CloudyFieldSemantics> _fields = const [];
  CloudySettingSlotContent? _slot;

  // The message and the spinner stay mounted while they fade out.
  String? _shownError;
  bool _spinnerShown = false;

  // The last refused groups reported, so each refusal reports once.
  (int, List<int>)? _reported;

  bool get _collapsed {
    final selection = _controller.selection;
    return !selection.isValid || selection.isCollapsed;
  }

  bool _isFull(String text) => text.characters.length >= widget.length;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? TextEditingController();
    _controller.addListener(_onValue);
    _focusNode = widget.focusNode ?? FocusNode();
    _focusNode.addListener(_onFocus);
    _text = _before = _controller.text;
    _shownError = widget.errorText;
    _spinnerShown = widget.busy;
    _checkGroups();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _fields = cloudyFieldRecount(context, _fields);
    _joinSlot();
    _reduceMotion = cloudyReduceMotion(context);
    _message.duration = _reduceMotion
        ? Duration.zero
        : cloudyMove(
            Theme.of(context).platform,
            CloudyMotion.near,
            CloudyMotion.standard,
          ).duration;
    _syncBlink();
  }

  @override
  void activate() {
    super.activate();
    _fields = cloudyFieldRecount(context, _fields);
    _joinSlot();
  }

  @override
  void deactivate() {
    _fields = cloudyFieldUncount(_fields);
    cloudyLeaveSlot(this, _slot);
    _slot = null;
    super.deactivate();
  }

  @override
  void didUpdateWidget(covariant CloudyCodeField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _controller.removeListener(_onValue);
      if (oldWidget.controller == null) _controller.dispose();
      _controller = widget.controller ?? TextEditingController();
      _controller.addListener(_onValue);
      _text = _before = _controller.text;
    }
    if (oldWidget.focusNode != widget.focusNode) {
      _focusNode.removeListener(_onFocus);
      if (oldWidget.focusNode == null) _focusNode.dispose();
      _focusNode = widget.focusNode ?? FocusNode();
      _focusNode.addListener(_onFocus);
      _joinSlot();
    }
    if (widget.errorText != null) {
      _shownError = widget.errorText;
    } else if (oldWidget.errorText != null && oldWidget.busy) {
      // The message was hidden behind the spinner when the app cleared it, so
      // no fade will end to release it.
      _shownError = null;
    }
    if (widget.busy) _spinnerShown = true;
    _checkGroups();
    // Leaving busy shows the caret at once, as a fresh edit does.
    _syncBlink(restart: widget.busy != oldWidget.busy);
  }

  @override
  void dispose() {
    _blinkTimer?.cancel();
    _blink.dispose();
    _message.dispose();
    _controller.removeListener(_onValue);
    if (widget.controller == null) _controller.dispose();
    _focusNode.removeListener(_onFocus);
    if (widget.focusNode == null) _focusNode.dispose();
    super.dispose();
  }

  void _onValue() {
    _before = _text;
    _text = _controller.text;
    _syncBlink(restart: true);
    setState(() {});
  }

  void _onFocus() {
    if (_slot != null) _joinSlot();
    _syncBlink(restart: true);
    setState(() {});
  }

  // A row lights its band while this field holds the keyboard focus.
  void _joinSlot() => _slot = cloudyJoinSlot(
    context,
    this,
    _slot,
    wide: true,
    typing: _focusNode.hasFocus,
  );

  // The caret blinks while the field holds focus with no selection and is not
  // busy, and rests shown under reduced motion. A restart (an edit, a caret
  // move, focus arriving, busy leaving) shows it at once, as the platform's
  // text caret does.
  void _syncBlink({bool restart = false}) {
    final blinks =
        _focusNode.hasFocus && _collapsed && !_reduceMotion && !widget.busy;
    if (!blinks) {
      _blinkTimer?.cancel();
      _blinkTimer = null;
      _blink.value = 1;
      return;
    }
    if (_blinkTimer != null && !restart) return;
    _blinkTimer?.cancel();
    _blink.value = 1;
    var shown = true;
    _blinkTimer = Timer.periodic(_blinkHalf, (_) {
      shown = !shown;
      _blink.animateTo(shown ? 1 : 0, curve: CloudyMotion.standard);
    });
  }

  // The one input rule: the inserted run of graphemes goes through
  // `normalize` one by one (null refuses the whole edit, an empty string
  // drops the character), a code longer than the length is refused unless
  // the run alone is a whole code, which then replaces the value, and busy
  // refuses every edit.
  TextEditingValue _format(TextEditingValue old, TextEditingValue value) {
    if (old.text == value.text) return value;
    if (widget.busy) return old;
    final before = old.text.characters.toList();
    final after = value.text.characters.toList();
    final selection = old.selection;
    var prefixCap = math.min(before.length, after.length);
    var suffixCap = prefixCap;
    if (selection.isValid) {
      prefixCap = math.min(prefixCap, _cellAt(old.text, selection.start));
    }
    var prefix = 0;
    while (prefix < prefixCap && before[prefix] == after[prefix]) {
      prefix++;
    }
    suffixCap -= prefix;
    if (selection.isValid) {
      suffixCap = math.min(
        suffixCap,
        before.length - _cellAt(old.text, selection.end),
      );
    }
    var suffix = 0;
    while (suffix < suffixCap &&
        before[before.length - 1 - suffix] ==
            after[after.length - 1 - suffix]) {
      suffix++;
    }
    final normalize = widget.normalize;
    final mapped = <String>[];
    var asTyped = true;
    for (final char in after.sublist(prefix, after.length - suffix)) {
      final stored = normalize == null ? char : normalize(char);
      if (stored == null) return old;
      if (stored != char) asTyped = false;
      mapped.addAll(stored.characters);
    }
    _wholeCodeRun = mapped.length == widget.length;
    final kept = [
      ...before.sublist(0, prefix),
      ...mapped,
      ...before.sublist(before.length - suffix),
    ];
    if (kept.length > widget.length) {
      if (mapped.length == widget.length) {
        final code = mapped.join();
        return TextEditingValue(
          text: code,
          selection: TextSelection.collapsed(offset: code.length),
        );
      }
      if (kept.length >= before.length) return old;
    }
    if (asTyped) return value;
    return TextEditingValue(
      text: kept.join(),
      selection: TextSelection.collapsed(
        offset: [...before.sublist(0, prefix), ...mapped].join().length,
      ),
    );
  }

  void _userChanged(String text) {
    widget.onChanged?.call(text);
    if (!_isFull(text)) return;
    // A full code the app set is no fill: an edit completes when it fills the
    // code from a shorter one, or leaves another whole code where a full one
    // stood.
    if (!_isFull(_before) || _wholeCodeRun) {
      widget.onCompleted?.call(text);
    }
  }

  List<int> get _groups {
    final groups = widget.groups;
    if (groups == null || !_validGroups(groups, widget.length)) {
      return [widget.length];
    }
    return groups;
  }

  // The widest the field draws: each cell at the lg rung.
  double get _capWidth => _gapsOf(_groups) + widget.length * CloudyControls.lg;

  static bool _validGroups(List<int> groups, int length) =>
      groups.isNotEmpty &&
      groups.every((size) => size > 0) &&
      groups.fold<int>(0, (sum, size) => sum + size) == length;

  void _checkGroups() {
    assert(() {
      final groups = widget.groups;
      if (groups == null || _validGroups(groups, widget.length)) {
        _reported = null;
        return true;
      }
      final reported = _reported;
      if (reported != null &&
          reported.$1 == widget.length &&
          listEquals(reported.$2, groups)) {
        return true;
      }
      _reported = (widget.length, List.of(groups));
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: FlutterError.fromParts([
            ErrorSummary(
              'CloudyCodeField: groups $groups do not add up to length '
              '${widget.length}.',
            ),
            ErrorDescription(
              'The cells draw as one group of ${widget.length}.',
            ),
            ErrorHint(
              'Pass groups whose sizes, each at least 1, add up to length, '
              'or leave groups null for one group.',
            ),
          ]),
          stack: StackTrace.current,
          library: 'cloudy_xui',
        ),
      );
      return true;
    }(), 'checks the groups in debug builds only');
  }

  RenderCloudyCodeCells? get _cells {
    final render = _cellsKey.currentContext?.findRenderObject();
    return render is RenderCloudyCodeCells && render.hasSize ? render : null;
  }

  // The cell the caret stands in, the last one once the code is full.
  int get _currentCell {
    final value = _controller.value;
    final caret = value.selection.isValid
        ? _cellAt(value.text, value.selection.extentOffset)
        : value.text.characters.length;
    return math.min(caret, widget.length - 1);
  }

  void _onTapUp(TapUpDetails details) {
    final editable = _editableKey.currentState;
    final cells = _cells;
    if (editable == null || cells == null) return;
    final text = _controller.text;
    final cell = cells.cellAt(cells.globalToLocal(details.globalPosition).dx);
    editable
      ..hideToolbar()
      ..requestKeyboard()
      ..userUpdateTextEditingValue(
        _controller.value.copyWith(
          selection: TextSelection.collapsed(offset: _offsetOf(text, cell)),
        ),
        SelectionChangedCause.tap,
      );
  }

  // The field's own text sits hidden under the cells, so a long press shows
  // the toolbar alone (paste, select all), anchored on the current cell.
  void _showToolbar() {
    final editable = _editableKey.currentState;
    if (editable == null) return;
    final value = _controller.value;
    final selection = value.selection.isValid
        ? value.selection
        : TextSelection.collapsed(offset: value.text.length);
    editable
      ..requestKeyboard()
      ..userUpdateTextEditingValue(
        value.copyWith(selection: selection),
        SelectionChangedCause.longPress,
      )
      ..showToolbar();
  }

  void _onSemanticTap() {
    if (!_controller.selection.isValid) {
      _controller.selection = TextSelection.collapsed(
        offset: _controller.text.length,
      );
    }
    _editableKey.currentState?.requestKeyboard();
  }

  Widget _contextMenu(BuildContext context, EditableTextState editable) {
    final cells = _cells;
    final TextSelectionToolbarAnchors anchors;
    if (cells == null) {
      anchors = editable.contextMenuAnchors;
    } else {
      final cell = cells.cellRect(_currentCell);
      anchors = TextSelectionToolbarAnchors(
        primaryAnchor: cells.localToGlobal(cell.topCenter),
        secondaryAnchor: cells.localToGlobal(cell.bottomCenter),
      );
    }
    return AdaptiveTextSelectionToolbar.buttonItems(
      anchors: anchors,
      buttonItems: editable.contextMenuButtonItems,
    );
  }

  void _messageFaded() {
    if (mounted && widget.errorText == null && _shownError != null) {
      setState(() => _shownError = null);
    }
  }

  void _spinnerFaded() {
    if (mounted && !widget.busy && _spinnerShown) {
      setState(() => _spinnerShown = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final platform = Theme.of(context).platform;
    final glyph = TextStyle(
      inherit: false,
      color: p.text,
      fontFamily: CloudyType.monoFamily,
      fontSize: CloudyType.md.fontSize,
      fontWeight: MediaQuery.boldTextOf(context)
          ? FontWeight.bold
          : CloudyType.w500,
      fontFeatures: CloudyType.tnum,
      height: _lineHeight,
    );
    final value = _controller.value;
    final chars = value.text.characters.toList();
    final focused = _focusNode.hasFocus;
    final selection = value.selection;
    final current = _currentCell;
    final (int, int) lit;
    if (!focused) {
      lit = (0, 0);
    } else if (_collapsed) {
      lit = (current, current + 1);
    } else {
      lit = (
        _cellAt(value.text, selection.start),
        _cellAt(value.text, selection.end),
      );
    }
    final error = widget.errorText != null;
    final rules = <CloudyCodeRule>[
      for (var i = 0; i < widget.length; i++)
        (
          color: error
              ? p.danger
              : (i >= lit.$1 && i < lit.$2 ? p.accent : p.text4),
          width: i >= lit.$1 && i < lit.$2 ? _currentRule : _restRule,
        ),
    ];
    final caretShown = focused && _collapsed && !widget.busy;
    final caretIndex = value.selection.isValid
        ? _cellAt(value.text, value.selection.extentOffset)
        : chars.length;
    final groups = _groups;
    final scaler = MediaQuery.textScalerOf(context);

    final cells = TweenAnimationBuilderPreserved<List<CloudyCodeRule>>(
      tween: _RulesTween(end: rules),
      duration: CloudyMotion.tint,
      curve: CloudyMotion.standard,
      builder: (context, rules, _) => TweenAnimationBuilderPreserved<Color?>(
        tween: ColorTween(end: p.text),
        duration: CloudyMotion.tint,
        curve: CloudyMotion.standard,
        builder: (context, caretColor, _) =>
            TweenAnimationBuilderPreserved<double>(
              tween: Tween<double>(end: caretShown ? 1 : 0),
              duration: CloudyMotion.tint,
              curve: CloudyMotion.standard,
              builder: (context, shown, _) => AnimatedBuilder(
                animation: _blink,
                builder: (context, _) => _CodeCells(
                  key: const ValueKey('cloudyCodeCells'),
                  chars: chars,
                  length: widget.length,
                  groups: groups,
                  style: glyph,
                  textScaler: scaler,
                  minHeight: CloudyControls.md,
                  rules: rules,
                  caretIndex: shown > 0 ? caretIndex : null,
                  caretOpacity: shown * _blink.value,
                  caretColor: caretColor ?? p.text,
                ),
              ),
            ),
      ),
    );

    final editable = EditableText(
      key: _editableKey,
      controller: _controller,
      focusNode: _focusNode,
      // The field's own text runs a pixel tall and clear under the cells: a
      // paint that ignores colour (a CI golden's blocked text) draws a speck
      // at the top corner, never a block over the cells.
      style: glyph.copyWith(
        color: const Color(0x00000000),
        fontSize: _hiddenFontSize,
      ),
      textScaler: TextScaler.noScaling,
      cursorColor: const Color(0x00000000),
      backgroundCursorColor: const Color(0x00000000),
      showCursor: false,
      selectAllOnFocus: false,
      textDirection: TextDirection.ltr,
      textCapitalization: TextCapitalization.characters,
      autocorrect: false,
      enableSuggestions: false,
      autofillHints: const [AutofillHints.oneTimeCode],
      inputFormatters: [_formatter],
      onChanged: _userChanged,
      rendererIgnoresPointer: true,
      scrollPhysics: const NeverScrollableScrollPhysics(),
      contextMenuBuilder: _contextMenu,
    );

    final box = CloudyHitArea(
      key: const ValueKey('cloudyCodeBox'),
      child: Semantics(
        label: widget.semanticLabel,
        enabled: true,
        onTap: _onSemanticTap,
        child: TextFieldTapRegion(
          child: MouseRegion(
            cursor: SystemMouseCursors.text,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTapUp: _onTapUp,
              onLongPress: _showToolbar,
              onSecondaryTapUp: (_) => _showToolbar(),
              child: Stack(
                children: [
                  Positioned.fill(child: editable),
                  KeyedSubtree(key: _cellsKey, child: cells),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    // The message line takes its width from the cells, the field's own, and
    // its new height runs on the package's height motion.
    return _CodeFieldBody(
      grow: _message,
      curve: _reduceMotion
          ? Curves.linear
          : cloudyMove(platform, CloudyMotion.near, CloudyMotion.standard).move,
      textDirection: Directionality.of(context),
      children: [
        // Drawn under the 44 floor on a phone: the iOS ring keeps its tap
        // area.
        CloudySmallTargets(child: box),
        // The message never widens the field past its cells' own cap.
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: _capWidth),
          child: _messageSlot(p, scaler),
        ),
      ],
    );
  }

  // One line under the field, kept whether or not it holds anything, so a
  // message or the spinner arriving moves nothing below it. Each arrives and
  // leaves on its own kept fade. The message keeps its live region in the
  // tree while busy hides it behind the spinner, so leaving busy announces
  // nothing new; the body grows the slot to a wrapping message's height.
  Widget _messageSlot(CloudyPalette p, TextScaler scaler) {
    final line = scaler.scale(CloudyType.sm.fontSize!) * _messageHeight;
    final errorShown = widget.errorText != null && !widget.busy;
    final error = _shownError;
    final busy = widget.busy;
    return Padding(
      padding: const EdgeInsets.only(top: CloudySpace.s2),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: line),
        // A reset ground: an app's text style never reaches the line.
        child: DefaultTextStyle(
          style: const TextStyle(),
          child: Stack(
            children: [
              AnimatedOpacityPreserved(
                opacity: errorShown ? 1 : 0,
                duration: errorShown ? CloudyMotion.tint : CloudyMotion.outTint,
                curve: errorShown
                    ? CloudyMotion.easeOut
                    : CloudyMotion.standard,
                alwaysIncludeSemantics: true,
                onEnd: _messageFaded,
                child: error == null
                    ? const SizedBox.shrink()
                    : _errorLine(p, error),
              ),
              AnimatedOpacityPreserved(
                opacity: busy ? 1 : 0,
                duration: busy ? CloudyMotion.tint : CloudyMotion.outTint,
                curve: busy ? CloudyMotion.easeOut : CloudyMotion.standard,
                onEnd: _spinnerFaded,
                child: _spinnerShown
                    ? SizedBox(
                        height: line,
                        child: const Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: CloudySpinner(),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // The alert role wraps the live region, as a page notice's does: the
  // framework rejects both on one node, and only the live region announces.
  // The glyph is centred on the message's text block, as `CloudyField`'s error
  // line and `CloudyCallout` centre theirs, so a message that wraps keeps it
  // beside the text's middle.
  Widget _errorLine(CloudyPalette p, String error) => Semantics(
    container: true,
    role: SemanticsRole.alert,
    child: Semantics(
      container: true,
      liveRegion: true,
      child: Row(
        children: [
          ExcludeSemantics(
            child: IconTheme(
              data: IconThemeData(color: p.danger, size: _glyphSize),
              child: const SizedBox.square(
                dimension: _glyphSize,
                child: CloudyIcon(CloudyIcons.error),
              ),
            ),
          ),
          const SizedBox(width: CloudySpace.s1),
          Expanded(
            child: Text(
              error,
              style: CloudyType.sm.copyWith(
                color: p.danger,
                height: _messageHeight,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// The field's two slots: the cells, then the message line under them. The
/// message is laid out at the cells' width, the field's own, and its height
/// runs from the height the slot had to the one its content now needs. Both
/// slots sit at the field's start, the right under right-to-left text.
class _CodeFieldBody extends MultiChildRenderObjectWidget {
  /// Constructs the body.
  // ignore: unnecessary_type_name_in_constructor
  const _CodeFieldBody({
    required this.grow,
    required this.curve,
    required this.textDirection,
    required super.children,
  });

  /// The message height's clock.
  final AnimationController grow;

  /// The motion's curve over [grow].
  final Curve curve;

  /// The ambient text direction: the fields' start side.
  final TextDirection textDirection;

  @override
  RenderCloudyCodeFieldBody createRenderObject(BuildContext context) =>
      RenderCloudyCodeFieldBody(
        grow: grow,
        curve: curve,
        textDirection: textDirection,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyCodeFieldBody renderObject,
  ) => renderObject
    ..grow = grow
    ..curve = curve
    ..textDirection = textDirection;
}

class _BodyParentData extends ContainerBoxParentData<RenderBox>;

/// Lays the cells out over the message line and sizes the field: the message
/// takes the cells' width, and its slot grows from the old message height to
/// the new one on [grow]'s preserved clock, so a message that wraps takes its
/// room instead of cutting the page below it. A child taller than its slot is
/// clipped to it. Internal: tests read the geometry it lays out.
class RenderCloudyCodeFieldBody extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _BodyParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _BodyParentData> {
  /// Constructs the body.
  // ignore: unnecessary_type_name_in_constructor
  RenderCloudyCodeFieldBody({
    required this._grow,
    required this._curve,
    required this._textDirection,
  }) {
    _grow.addListener(_onTick);
  }

  AnimationController _grow;

  TextDirection _textDirection;

  /// The ambient text direction: the slots' start side.
  TextDirection get textDirection => _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  /// The message height's clock: 0 at the height it had, 1 at the new one.
  AnimationController get grow => _grow;
  set grow(AnimationController value) {
    if (identical(value, _grow)) return;
    _grow.removeListener(_onTick);
    _grow = value..addListener(_onTick);
    markNeedsLayout();
  }

  Curve _curve;

  /// The motion's curve over [grow].
  Curve get curve => _curve;
  set curve(Curve value) {
    if (value == _curve) return;
    _curve = value;
    markNeedsLayout();
  }

  // The clock's value at the layout that read it, so the listener skips the
  // value a restart sets during layout: only the ticks after it lay out again.
  double _lastValue = 0;

  void _onTick() {
    if (_grow.value != _lastValue) markNeedsLayout();
  }

  // The message's height on screen; negative until the first layout rests.
  double _shown = -1;
  double _from = 0;
  double _to = 0;
  final LayerHandle<ClipRectLayer> _clip = LayerHandle<ClipRectLayer>();

  RenderBox get _cells => firstChild!;
  RenderBox get _message => lastChild!;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _BodyParentData) {
      child.parentData = _BodyParentData();
    }
  }

  @override
  void dispose() {
    _grow.removeListener(_onTick);
    _clip.layer = null;
    super.dispose();
  }

  Size _layout(
    BoxConstraints constraints, {
    required bool dry,
    bool position = false,
  }) {
    final cells = _cells;
    final message = _message;
    final cellsConstraints = BoxConstraints(
      maxWidth: constraints.maxWidth,
      maxHeight: constraints.maxHeight,
    );
    final cellsSize = dry
        ? cells.getDryLayout(cellsConstraints)
        : (cells..layout(cellsConstraints, parentUsesSize: true)).size;
    final width = constraints.constrainWidth(cellsSize.width);
    // The message is the cells' width, the field's own, wherever the slot is
    // wider than the field.
    final messageConstraints = BoxConstraints(
      maxWidth: cellsSize.width,
      maxHeight: constraints.maxHeight,
    );
    final messageSize = dry
        ? message.getDryLayout(messageConstraints)
        : (message..layout(messageConstraints, parentUsesSize: true)).size;
    if (!dry) {
      _lastValue = _grow.value;
      if (_shown < 0) {
        _shown = _from = _to = messageSize.height;
      } else if (messageSize.height != _to) {
        _from = _shown;
        _to = messageSize.height;
        if (_grow.duration == Duration.zero) {
          _lastValue = 1;
          _grow.value = 1;
        } else {
          _lastValue = 0;
          _grow.forward(from: 0);
        }
      }
      _shown = _from + (_to - _from) * _curve.transform(_grow.value);
      if (position) {
        final start = _textDirection == TextDirection.rtl
            ? width - cellsSize.width
            : 0.0;
        (cells.parentData! as BoxParentData).offset = Offset(start, 0);
        (message.parentData! as BoxParentData).offset = Offset(
          start,
          cellsSize.height,
        );
      }
    }
    return constraints.constrain(
      Size(width, cellsSize.height + (dry ? messageSize.height : _shown)),
    );
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _layout(constraints, dry: true);

  @override
  void performLayout() {
    size = _layout(constraints, dry: false, position: true);
  }

  @override
  double computeMinIntrinsicWidth(double height) => math.max(
    firstChild!.getMinIntrinsicWidth(height),
    lastChild!.getMinIntrinsicWidth(height),
  );

  @override
  double computeMaxIntrinsicWidth(double height) => math.max(
    firstChild!.getMaxIntrinsicWidth(height),
    lastChild!.getMaxIntrinsicWidth(height),
  );

  @override
  double computeMinIntrinsicHeight(double width) =>
      firstChild!.getMinIntrinsicHeight(width) +
      lastChild!.getMinIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      firstChild!.getMaxIntrinsicHeight(width) +
      lastChild!.getMaxIntrinsicHeight(width);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) {
    final cells = _cells;
    final message = _message;
    context.paintChild(
      cells,
      offset + (cells.parentData! as BoxParentData).offset,
    );
    final at = offset + (message.parentData! as BoxParentData).offset;
    final shown = size.height - cells.size.height;
    if (shown >= message.size.height) {
      _clip.layer = null;
      context.paintChild(message, at);
      return;
    }
    _clip.layer = context.pushClipRect(
      needsCompositing,
      at,
      Rect.fromLTWH(0, 0, size.width, math.max(0, shown)),
      (context, offset) => context.paintChild(message, offset),
      oldLayer: _clip.layer,
    );
  }

  @override
  Rect? describeApproximatePaintClip(RenderObject child) {
    if (!identical(child, _message)) return null;
    if (size.height - _cells.size.height >= _message.size.height) return null;
    return Offset.zero & size;
  }
}

/// Each cell's rule its own pair of transitions, colour and thickness, on
/// the one tint clock: a current cell moving on never restarts a rule still
/// fading. A cell new to the field lands on its rule.
class _RulesTween extends CssTween<List<CloudyCodeRule>> {
  /// Constructs the tween.
  // ignore: unnecessary_type_name_in_constructor
  _RulesTween({required super.end});

  @override
  CssProperty<List<CloudyCodeRule>> property(
    CssClock clock,
    List<CloudyCodeRule> value,
  ) => _Rules(clock, value);
}

class _Rules implements CssProperty<List<CloudyCodeRule>> {
  /// Rests at [value].
  // ignore: unnecessary_type_name_in_constructor
  _Rules(this._clock, List<CloudyCodeRule> value) {
    value.forEach(_add);
  }

  final CssClock _clock;
  final List<CssTransition<Color?>> _colors = [];
  final List<CssTransition<double>> _widths = [];

  void _add(CloudyCodeRule rule) {
    _colors.add(_clock.color(rule.color));
    _widths.add(_clock.add(rule.width, (a, b, t) => lerpDouble(a, b, t)!));
  }

  @override
  List<CloudyCodeRule> get value => [
    for (var i = 0; i < _colors.length; i++)
      (color: _colors[i].value!, width: _widths[i].value),
  ];

  @override
  void retarget(List<CloudyCodeRule> target, Duration duration, Curve curve) {
    while (_colors.length > target.length) {
      _clock
        ..remove(_colors.removeLast())
        ..remove(_widths.removeLast());
    }
    for (var i = 0; i < target.length; i++) {
      if (i >= _colors.length) {
        _add(target[i]);
        continue;
      }
      _colors[i].retarget(target[i].color, duration, curve);
      _widths[i].retarget(target[i].width, duration, curve);
    }
  }
}

class _CodeCells extends LeafRenderObjectWidget {
  /// Constructs the painted cells.
  // ignore: unnecessary_type_name_in_constructor
  const _CodeCells({
    required this.chars,
    required this.length,
    required this.groups,
    required this.style,
    required this.textScaler,
    required this.minHeight,
    required this.rules,
    required this.caretIndex,
    required this.caretOpacity,
    required this.caretColor,
    super.key,
  });

  final List<String> chars;
  final int length;
  final List<int> groups;
  final TextStyle style;
  final TextScaler textScaler;
  final double minHeight;
  final List<CloudyCodeRule> rules;
  final int? caretIndex;
  final double caretOpacity;
  final Color caretColor;

  @override
  RenderCloudyCodeCells createRenderObject(BuildContext context) =>
      RenderCloudyCodeCells(
        chars: chars,
        length: length,
        groups: groups,
        style: style,
        textScaler: textScaler,
        minHeight: minHeight,
        rules: rules,
        caretIndex: caretIndex,
        caretOpacity: caretOpacity,
        caretColor: caretColor,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyCodeCells renderObject,
  ) {
    renderObject
      ..chars = chars
      ..length = length
      ..groups = groups
      ..style = style
      ..textScaler = textScaler
      ..minHeight = minHeight
      ..rules = rules
      ..caretIndex = caretIndex
      ..caretOpacity = caretOpacity
      ..caretColor = caretColor;
  }
}

/// The painted cells: a rule under each, the glyphs over them, the caret
/// bar. The cells share the width given in their groups, 4 apart inside a
/// group and 12 between; a glyph wider than its cell shrinks to fit, so no
/// character is cut. Internal: tests read the geometry it paints.
class RenderCloudyCodeCells extends RenderBox {
  /// Constructs the render box.
  // ignore: unnecessary_type_name_in_constructor
  RenderCloudyCodeCells({
    required this._chars,
    required this._length,
    required this._groups,
    required this._style,
    required this._textScaler,
    required this._minHeight,
    required this._rules,
    required this._caretIndex,
    required this._caretOpacity,
    required this._caretColor,
  });

  List<String> _chars;
  int _length;
  List<int> _groups;
  TextStyle _style;
  TextScaler _textScaler;
  double _minHeight;
  List<CloudyCodeRule> _rules;
  int? _caretIndex;
  double _caretOpacity;
  Color _caretColor;

  /// The code's characters, one per cell.
  List<String> get chars => _chars;
  set chars(List<String> value) {
    if (listEquals(value, _chars)) return;
    _chars = value;
    markNeedsLayout();
  }

  /// How many cells there are.
  int get length => _length;
  set length(int value) {
    if (value == _length) return;
    _length = value;
    markNeedsLayout();
  }

  /// The cells' group sizes, adding up to [length].
  List<int> get groups => _groups;
  set groups(List<int> value) {
    if (listEquals(value, _groups)) return;
    _groups = value;
    markNeedsLayout();
  }

  /// The glyphs' style at text scale 1.0.
  TextStyle get style => _style;
  set style(TextStyle value) {
    if (value == _style) return;
    _style = value;
    _measured = null;
    markNeedsLayout();
  }

  /// The reader's text scale.
  TextScaler get textScaler => _textScaler;
  set textScaler(TextScaler value) {
    if (value == _textScaler) return;
    _textScaler = value;
    _measured = null;
    markNeedsLayout();
  }

  /// The control ladder's height, the least the cells stand.
  double get minHeight => _minHeight;
  set minHeight(double value) {
    if (value == _minHeight) return;
    _minHeight = value;
    markNeedsLayout();
  }

  /// Each cell's rule, in order.
  List<CloudyCodeRule> get rules => _rules;
  set rules(List<CloudyCodeRule> value) {
    if (listEquals(value, _rules)) return;
    _rules = value;
    markNeedsPaint();
  }

  /// The grapheme index the caret stands at; null draws none.
  int? get caretIndex => _caretIndex;
  set caretIndex(int? value) {
    if (value == _caretIndex) return;
    _caretIndex = value;
    markNeedsPaint();
  }

  /// The caret's opacity now: its focus fade times its blink.
  double get caretOpacity => _caretOpacity;
  set caretOpacity(double value) {
    if (value == _caretOpacity) return;
    _caretOpacity = value;
    markNeedsPaint();
  }

  /// The caret bar's colour.
  Color get caretColor => _caretColor;
  set caretColor(Color value) {
    if (value == _caretColor) return;
    _caretColor = value;
    markNeedsPaint();
  }

  // Laid out by performLayout.
  double _cellWidth = 0;
  List<double> _lefts = const [];
  final List<TextPainter> _glyphs = [];

  double get _fontSize => _textScaler.scale(_style.fontSize!);

  double get _line => _fontSize * _lineHeight;

  // One character at the scaled size: its advance, the width a cell needs to
  // draw it whole, and its line box as the engine lays it out, which can
  // round past the line's own height (the test engine laid a 57.6 line out
  // 58.0 at 3.0x, measured 2026-11-25). Kept until the style or scale moves.
  ({double advance, double box})? _measured;
  ({double advance, double box}) get _measure {
    final cached = _measured;
    if (cached != null) return cached;
    final painter = _painter('0', _fontSize);
    final measured = (advance: painter.width, box: painter.height);
    painter.dispose();
    return _measured = measured;
  }

  // Tall enough for the glyphs' line box over the current rule and the
  // caret's rise, and never under the control ladder.
  double get _height => math.max(
    _minHeight,
    math.max(_line, _measure.box) + _currentRule + _caretRise,
  );

  double get _gaps => _gapsOf(_groups);

  // With no width given, each cell takes the control ladder's rung.
  double get _naturalWidth =>
      _gaps + _length * math.max(CloudyControls.md, _measure.advance);

  // The widest each cell grows: past it a bounded field rests at this width,
  // start-aligned in its slot.
  double get _capWidth => _gaps + _length * CloudyControls.lg;

  TextPainter _painter(String char, double fontSize) => TextPainter(
    text: TextSpan(
      text: char,
      style: _style.copyWith(fontSize: fontSize),
    ),
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout();

  Size _sizeFor(BoxConstraints constraints) => constraints.constrain(
    Size(
      constraints.hasBoundedWidth
          ? math.min(constraints.maxWidth, _capWidth)
          : _naturalWidth,
      _height,
    ),
  );

  @override
  double computeMinIntrinsicWidth(double height) =>
      _gaps + _length * _measure.advance;

  @override
  double computeMaxIntrinsicWidth(double height) => _naturalWidth;

  @override
  double computeMinIntrinsicHeight(double width) => _height;

  @override
  double computeMaxIntrinsicHeight(double width) => _height;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _sizeFor(constraints);

  @override
  void performLayout() {
    size = _sizeFor(constraints);
    _cellWidth = math.max(0, (size.width - _gaps) / _length);
    final lefts = <double>[];
    var x = 0.0;
    for (final (g, groupSize) in _groups.indexed) {
      for (var j = 0; j < groupSize; j++) {
        lefts.add(x);
        x += _cellWidth + (j < groupSize - 1 ? CloudySpace.s1 : 0);
      }
      if (g < _groups.length - 1) x += CloudySpace.s3;
    }
    _lefts = lefts;
    _disposeGlyphs();
    for (final char in _chars.take(_length)) {
      var fontSize = _fontSize;
      var painter = _painter(char, fontSize);
      // A glyph wider than its cell shrinks until it fits; a rounding step
      // can leave it a hair over, so the fit runs again.
      for (var step = 0; step < 3 && painter.width > _cellWidth; step++) {
        fontSize *= _cellWidth / painter.width;
        painter.dispose();
        painter = _painter(char, fontSize * 0.999);
      }
      _glyphs.add(painter);
    }
  }

  void _disposeGlyphs() {
    for (final painter in _glyphs) {
      painter.dispose();
    }
    _glyphs.clear();
  }

  @override
  void dispose() {
    _disposeGlyphs();
    super.dispose();
  }

  // The glyphs' and the caret's line box foot: above the current rule.
  double get _foot => size.height - _currentRule - _caretRise;

  /// Cell [i]'s box: its column, the field's full height.
  Rect cellRect(int i) => Rect.fromLTWH(_lefts[i], 0, _cellWidth, size.height);

  /// Cell [i]'s rule as painted.
  CloudyCodeRule rule(int i) => _rules[i];

  /// The cell a point [dx] from the left edge falls in, a gap split between
  /// its two cells.
  int cellAt(double dx) {
    for (var i = 0; i < _length - 1; i++) {
      if (dx < (_lefts[i] + _cellWidth + _lefts[i + 1]) / 2) return i;
    }
    return _length - 1;
  }

  /// The style glyph [i] lays out in, its fitted size included; null for a
  /// cell with no character.
  TextStyle? glyphStyle(int i) =>
      i < _glyphs.length ? _glyphs[i].text!.style : null;

  /// Glyph [i]'s line box as painted; null for a cell with no character.
  Rect? glyphRect(int i) {
    if (i >= _glyphs.length) return null;
    final painter = _glyphs[i];
    return Rect.fromLTWH(
      _lefts[i] + (_cellWidth - painter.width) / 2,
      _foot - painter.height,
      painter.width,
      painter.height,
    );
  }

  /// The caret bar's box: in the current cell, left of its glyph, centred
  /// in an empty one, right of the last glyph once the code is full. Null
  /// with no caret; it holds its box while the blink hides it.
  Rect? get caretRect {
    final index = _caretIndex;
    if (index == null || _lefts.isEmpty) return null;
    final double x;
    if (index >= _length) {
      final last = glyphRect(_length - 1);
      x = last == null
          ? _lefts[_length - 1] + (_cellWidth - _caretWidth) / 2
          : last.right + _caretGap;
    } else if (index < _glyphs.length) {
      x = glyphRect(index)!.left - _caretGap - _caretWidth;
    } else {
      x = _lefts[index] + (_cellWidth - _caretWidth) / 2;
    }
    return Rect.fromLTWH(
      clampDouble(x, 0, math.max(0, size.width - _caretWidth)),
      _foot - _line,
      _caretWidth,
      _line,
    );
  }

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    final canvas = context.canvas;
    for (var i = 0; i < _length && i < _rules.length; i++) {
      final rule = _rules[i];
      canvas.drawRect(
        Rect.fromLTWH(
          _lefts[i],
          size.height - rule.width,
          _cellWidth,
          rule.width,
        ).shift(offset),
        Paint()..color = rule.color,
      );
    }
    for (var i = 0; i < _glyphs.length; i++) {
      _glyphs[i].paint(canvas, glyphRect(i)!.topLeft + offset);
    }
    final caret = caretRect;
    if (caret != null && _caretOpacity > 0) {
      canvas.drawRect(
        caret.shift(offset),
        Paint()
          ..color = _caretColor.withValues(
            alpha: _caretColor.a * _caretOpacity,
          ),
      );
    }
  }
}
