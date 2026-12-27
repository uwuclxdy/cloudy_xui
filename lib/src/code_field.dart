// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The field for a short code: one text field under a box for each sign, so that
// typing, pasting, the phone's own filling in, a hardware keyboard and a screen
// reader meet a field like any other. code_rules.dart says what an edit makes
// of the code, code_cells.dart draws it.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/code_cells.dart';
import 'package:cloudy_xui/src/code_rules.dart';
import 'package:cloudy_xui/src/endless.dart';
import 'package:cloudy_xui/src/field.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/setting_row.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/text_bar.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:cloudy_xui/src/words_light.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/semantics.dart'
    show SemanticsRole, SemanticsValidationResult;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// A short code of a known length, a box for each sign: the one that connects a
/// phone, the one from a message.
///
/// ```dart
/// CloudyCodeField(
///   length: 6,
///   groups: const [3, 3],
///   normalize: (sign) => sign == '-' ? '' : sign.toUpperCase(),
///   onCompleted: connect, // runs once the last sign is in
///   semanticLabel: 'Code from the computer',
///   busy: connecting,
///   errorText: wrong ? 'This code is wrong.' : null,
///   accepted: connected,
/// )
/// ```
///
/// Typing fills the next box, Backspace takes the last sign back, and a tap on
/// a sign picks it, so that the next one typed takes its place. A paste or the
/// phone's own filling in brings the whole code at once, however it is written.
/// While the code is checked a light runs through it; a wrong one gives a
/// nudge, turns red and says why under the boxes, and the next sign typed
/// begins a new one; an accepted one turns into a check.
///
/// A screen reader meets one text field named [semanticLabel]. The boxes share
/// the width they are given, up to 60 each, and start where the text does; they
/// run from left to right in every language and grow with the text size.
class CloudyCodeField extends StatefulWidget {
  /// Constructs a [CloudyCodeField].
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
    this.accepted = false,
    // PLACEHOLDER(copy)
    this.acceptedLabel = 'Code accepted',
    this.keyboardType,
    this.controller,
    this.focusNode,
  }) : assert(length > 0, 'CloudyCodeField: length is at least 1');

  /// How many signs the code has.
  final int length;

  /// The sizes of the groups the boxes stand in, in order, adding up to
  /// [length]; null is one group. Sizes that do not add up report a
  /// `FlutterError` in debug builds, and the boxes stand as one group.
  final List<int>? groups;

  /// What is stored for each sign that is typed, pasted or filled in: another
  /// one, nothing for one that is only how the code is written, or null to
  /// refuse it, which refuses all it came with. Null stores each as it comes.
  /// It is handed one grapheme cluster at a time.
  final String? Function(String char)? normalize;

  /// Runs with the code after every edit a person makes.
  final ValueChanged<String>? onChanged;

  /// Runs with the code once an edit puts in the last sign that was missing, or
  /// a whole code in the place of another, or puts one right that had an
  /// [errorText]. A code the app sets through [controller] runs neither this
  /// nor [onChanged].
  final ValueChanged<String>? onCompleted;

  /// What a screen reader calls the field.
  final String semanticLabel;

  /// Why the code cannot be used: a wrong one, one that has run out. The boxes
  /// turn red and the words unfold under them, and a screen reader says them
  /// once when they are new or change. Take it away with the next edit.
  final String? errorText;

  /// Whether the code is being checked: it stays as it is, with the focus and
  /// the keyboard, and takes no edit.
  final bool busy;

  /// Whether the code was taken: the boxes turn green and a check comes in the
  /// place of the signs. It takes no edit any more.
  final bool accepted;

  /// What a screen reader says once [accepted].
  final String acceptedLabel;

  /// The keyboard; `TextInputType.number` for a code of figures. Null is the
  /// one for letters.
  final TextInputType? keyboardType;

  /// The code. One is made and disposed when null. Of a value longer than
  /// [length] the first signs are drawn; an edit may shorten it, never lengthen
  /// it.
  final TextEditingController? controller;

  /// The focus node. One is made and disposed when null.
  final FocusNode? focusNode;

  @override
  State<CloudyCodeField> createState() => _CloudyCodeFieldState();
}

class _CloudyCodeFieldState extends State<CloudyCodeField>
    with TickerProviderStateMixin {
  final GlobalKey<EditableTextState> _editable = GlobalKey();
  final GlobalKey _boxes = GlobalKey();
  late TextEditingController _code;
  late FocusNode _focus;

  late final CloudyCodeMoves _moves = CloudyCodeMoves(this);
  late final CloudyGlide _wrong = CloudyGlide(
    vsync: this,
    value: widget.errorText == null ? 0 : 1,
  );
  late final CloudyGlide _taken = CloudyGlide(
    vsync: this,
    value: widget.accepted ? 1 : 0,
  );
  late final CloudyGlide _busy = CloudyGlide(
    vsync: this,
    value: widget.busy ? 1 : 0,
  );
  late final CloudyGlide _caret = CloudyGlide(vsync: this);
  late final CloudyGlide _nudge = CloudyGlide(
    vsync: this,
    spring: CloudyMotion.fingerUp,
  );
  final CloudyBlink _blink = CloudyBlink();
  late final CloudyCodeStand _stand = (
    wrong: _wrong,
    taken: _taken,
    busy: _busy,
    nudge: _nudge,
    caret: _caret,
  );
  bool _still = false;

  // Whether the edit that is under way hands the code on.
  bool _completes = false;

  // The fields round this one keep its words apart from their own while it is
  // among them, and a row it stands in is lit while it is typed in.
  List<CloudyFieldSemantics> _fields = const [];
  CloudySettingSlotContent? _slot;

  // The groups reported last, so that each is reported once.
  (int, List<int>)? _reported;

  bool get _closed => widget.busy || widget.accepted;

  @override
  void initState() {
    super.initState();
    _code = widget.controller ?? TextEditingController();
    _code.addListener(_changed);
    _focus = widget.focusNode ?? FocusNode();
    _focus.addListener(_focused);
    _moves.stand(_code.text.characters.toList());
    _checkGroups();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = cloudyReduceMotion(context);
    _join();
    _follow();
  }

  @override
  void activate() {
    super.activate();
    _join();
  }

  @override
  void deactivate() {
    _fields = cloudyFieldUncount(_fields);
    cloudyLeaveSlot(this, _slot);
    _slot = null;
    super.deactivate();
  }

  void _join() {
    _fields = cloudyFieldRecount(context, _fields);
    _slot = cloudyJoinSlot(
      context,
      this,
      _slot,
      wide: true,
      typing: _focus.hasFocus,
    );
  }

  @override
  void didUpdateWidget(CloudyCodeField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      final stood = _code.value;
      _code.removeListener(_changed);
      if (oldWidget.controller == null) _code.dispose();
      _code = widget.controller ?? TextEditingController.fromValue(stood);
      _code.addListener(_changed);
    }
    if (oldWidget.focusNode != widget.focusNode) {
      final had = _focus.hasFocus;
      _focus.removeListener(_focused);
      if (oldWidget.focusNode == null) _focus.dispose();
      _focus = widget.focusNode ?? FocusNode();
      _focus.addListener(_focused);
      if (had) _focus.requestFocus();
      _join();
    }
    _checkGroups();
    _answer(oldWidget);
    _follow(anew: oldWidget.busy != widget.busy);
  }

  // The finger that handed the code in feels how it went.
  void _answer(CloudyCodeField before) {
    final CloudyCodeField(:busy, :accepted, :errorText) = widget;
    if (accepted && !before.accepted) {
      cloudyAnswerTick(context, taken: true);
    } else if (!busy &&
        errorText != null &&
        (before.busy || before.errorText != errorText)) {
      cloudyAnswerTick(context, taken: false);
      // A nudge: it sets out to the side and comes back.
      _nudge.go(context, 0, speed: 300);
    }
  }

  @override
  void dispose() {
    _code.removeListener(_changed);
    if (widget.controller == null) _code.dispose();
    _focus.removeListener(_focused);
    if (widget.focusNode == null) _focus.dispose();
    _moves.dispose();
    _blink.dispose();
    for (final glide in [_wrong, _taken, _busy, _caret, _nudge]) {
      glide.dispose();
    }
    super.dispose();
  }

  void _changed() => _follow(anew: true);

  void _focused() {
    if (_slot != null) _join();
    _follow(anew: true);
  }

  // The signs from and to which the code is selected; both the same for a
  // caret.
  (int, int) get _selected {
    final TextEditingValue(:text, :selection) = _code.value;
    if (!selection.isValid) {
      final end = text.characters.length;
      return (end, end);
    }
    return (
      cloudySignsBefore(text, selection.start),
      cloudySignsBefore(text, selection.end),
    );
  }

  /// Sends all that moves to where the code, the focus and the widget have it.
  /// The caret shows at once in a place that is [anew].
  void _follow({bool anew = false}) {
    void go(
      CloudyGlide glide, {
      required bool on,
      SpringDescription spring = CloudyMotion.travel,
    }) {
      final to = on ? 1.0 : 0.0;
      if (glide.goal == to) return;
      glide.go(context, to, spring: spring, moves: false);
    }

    final signs = _code.text.characters.toList();
    final more = signs.length > _moves.length;
    final (from, to) = _selected;
    final typed = _focus.hasFocus && !_closed;
    final writes = typed && from == to;
    final box = math.min(from, widget.length - 1);
    _moves
      ..take(signs, still: _still)
      ..lights.go(
        !typed
            ? const {}
            : writes
            ? {box}
            : {for (var i = from; i < to; i++) i},
        spring: CloudyMotion.fingerDown,
      );
    if (writes) {
      _moves.caretTo(
        box,
        side: from > box
            ? 1
            : from < signs.length
            ? -1
            : 0,
        // It runs ahead of the signs that come. Anywhere else it does not run
        // through those that stand there, nor out of sight.
        still:
            _still ||
            _caret.value <= 0 ||
            (!more && (box - _moves.caret).abs() > 1.5),
      );
    }
    go(_caret, on: writes, spring: CloudyMotion.fingerDown);
    go(_wrong, on: widget.errorText != null && !widget.accepted);
    go(_taken, on: widget.accepted);
    go(_busy, on: widget.busy && !widget.accepted);
    if (!writes || _still || !TickerMode.valuesOf(context).enabled) {
      _blink.rest();
    } else if (anew || !_blink.runs) {
      _blink.start();
    }
  }

  late final TextInputFormatter _edits = TextInputFormatter.withFunction((
    before,
    now,
  ) {
    _completes = false;
    if (before.text == now.text) return now;
    if (_closed) return before;
    final edit = cloudyCodeEdit(
      before,
      now,
      length: widget.length,
      normalize: widget.normalize,
      refused: widget.errorText != null,
    );
    _completes = edit.completes;
    return edit.value;
  });

  void _edited(String code) {
    final completes = _completes;
    widget.onChanged?.call(code);
    if (completes) widget.onCompleted?.call(code);
  }

  List<int> get _groups => switch (widget.groups) {
    final groups? when _addUp(groups) => groups,
    _ => [widget.length],
  };

  bool _addUp(List<int> groups) =>
      groups.every((size) => size > 0) &&
      groups.fold(0, (sum, size) => sum + size) == widget.length;

  void _checkGroups() {
    assert(() {
      final CloudyCodeField(:groups, :length) = widget;
      if (groups == null || _addUp(groups)) {
        _reported = null;
        return true;
      }
      if (_reported case (final of, final last)
          when of == length && listEquals(last, groups)) {
        return true;
      }
      _reported = (length, [...groups]);
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: FlutterError(
            'CloudyCodeField: groups $groups do not add up to length $length; '
            'pass sizes of at least 1 that do, or null for one group',
          ),
          stack: StackTrace.current,
          library: 'cloudy_xui',
        ),
      );
      return true;
    }(), 'checks the groups in debug builds only');
  }

  RenderCloudyCodeCells get _cells =>
      _boxes.currentContext!.findRenderObject()! as RenderCloudyCodeCells;

  // On a sign it picks that one, so that the next one typed takes its place;
  // past the last one it goes on writing.
  void _tapped(TapUpDetails tap) {
    final text = _code.text;
    final box = _cells.cellAt(_cells.globalToLocal(tap.globalPosition).dx);
    _editable.currentState!
      ..hideToolbar()
      ..requestKeyboard()
      ..userUpdateTextEditingValue(
        _code.value.copyWith(
          selection: TextSelection(
            baseOffset: cloudyOffsetOfSign(text, box),
            extentOffset: cloudyOffsetOfSign(text, box + 1),
          ),
        ),
        SelectionChangedCause.tap,
      );
  }

  void _menu() {
    _writeOn(SelectionChangedCause.longPress);
    _editable.currentState!.showToolbar();
  }

  // Takes the keyboard, with the caret where it was or after the last sign.
  void _writeOn([SelectionChangedCause? cause]) {
    final stands = _code.selection.isValid;
    _editable.currentState!
      ..requestKeyboard()
      ..userUpdateTextEditingValue(
        stands
            ? _code.value
            : _code.value.copyWith(
                selection: TextSelection.collapsed(offset: _code.text.length),
              ),
        cause,
      );
  }

  Widget _toolbar(BuildContext context, EditableTextState editable) {
    final box = _cells.cellRect(math.min(_selected.$1, widget.length - 1));
    return CloudyTextBar(
      child: AdaptiveTextSelectionToolbar.buttonItems(
        anchors: TextSelectionToolbarAnchors(
          primaryAnchor: _cells.localToGlobal(box.topCenter),
          secondaryAnchor: _cells.localToGlobal(box.bottomCenter),
        ),
        buttonItems: editable.contextMenuButtonItems,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final inside =
        CloudyGround.maybeOf(context) != null || CloudyCardGround.of(context);
    final plain = inside
        ? CloudyToneFills.groove(p)
        : CloudyToneFills.of(CloudyTone.plain, p, nested: false);
    final stopped = CloudyToneFills.of(CloudyTone.stopped, p, nested: false);
    final inks = (
      rest: plain.rest,
      // One tone up from a groove would be the block it is sunk into.
      lit: !inside
          ? plain.up
          : plain.rest == p.surface2
          ? p.surface3
          : p.surface2,
      wrong: stopped.rest,
      wrongLit: stopped.up,
      taken: p.successQuiet,
      sign: p.text,
      // Far enough back for the light that runs through them to be seen, and
      // opaque: it never makes them stronger than they are.
      quiet: Color.alphaBlend(p.text.withValues(alpha: 0.42), plain.rest),
      caret: p.accent,
      check: p.success,
      declared: p.declared,
    );
    final scaler = MediaQuery.textScalerOf(context);
    final groups = _groups;
    final boxes = CloudyCodeCells(
      key: const ValueKey('cloudyCodeCells'),
      groups: groups,
      scaler: scaler,
      moves: _moves,
      stand: _stand,
      blink: _blink,
      inks: inks,
      child: CloudyLightSweep(
        active: widget.busy && !widget.accepted,
        child: CloudyCodeSigns(
          groups: groups,
          scaler: scaler,
          bold: MediaQuery.boldTextOf(context),
          still: _still,
          moves: _moves,
          stand: _stand,
          inks: inks,
        ),
      ),
    );
    final field = CloudyHitArea(
      key: const ValueKey('cloudyCodeBox'),
      child: Semantics(
        label: widget.semanticLabel,
        enabled: true,
        validationResult: widget.errorText == null
            ? SemanticsValidationResult.none
            : SemanticsValidationResult.invalid,
        onTap: _writeOn,
        child: TextFieldTapRegion(
          child: MouseRegion(
            cursor: SystemMouseCursors.text,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTapUp: _tapped,
              onLongPress: _menu,
              onSecondaryTapUp: (_) => _menu(),
              child: Stack(
                children: [
                  Positioned.fill(child: _text()),
                  RepaintBoundary(
                    child: KeyedSubtree(key: _boxes, child: boxes),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final most = CloudyCodeShape(
      double.maxFinite,
      groups: groups,
      scaler: scaler,
    ).size.width;
    return Align(
      alignment: AlignmentDirectional.topStart,
      widthFactor: 1,
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: most),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Low on a phone at the smallest sizes: a finger keeps its room.
            CloudySmallTargets(child: field),
            CloudyNoteTap(onTap: _writeOn, child: _note(p)),
          ],
        ),
      ),
    );
  }

  // The text itself, a pixel high and clear: the boxes over it draw the code.
  Widget _text() => EditableText(
    key: _editable,
    controller: _code,
    focusNode: _focus,
    style: CloudyType.cell.copyWith(
      inherit: false,
      color: const Color(0x00000000),
      fontSize: 1,
    ),
    textScaler: TextScaler.noScaling,
    cursorColor: const Color(0x00000000),
    backgroundCursorColor: const Color(0x00000000),
    showCursor: false,
    selectAllOnFocus: false,
    textDirection: TextDirection.ltr,
    keyboardType: widget.keyboardType,
    textCapitalization: TextCapitalization.characters,
    autocorrect: false,
    enableSuggestions: false,
    autofillHints: const [AutofillHints.oneTimeCode],
    inputFormatters: [_edits],
    onChanged: _edited,
    rendererIgnoresPointer: true,
    scrollPhysics: const NeverScrollableScrollPhysics(),
    contextMenuBuilder: _toolbar,
  );

  // What is said stays said while the code is checked again, so that the end of
  // the check says nothing twice. The role and the live region are two nodes,
  // because the framework refuses both on one.
  Widget _note(CloudyPalette p) {
    final CloudyCodeField(:accepted, :acceptedLabel, :busy) = widget;
    final error = accepted ? null : widget.errorText;
    final said = accepted ? acceptedLabel : error;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ExcludeSemantics(
          child: DefaultTextStyle(
            style: const TextStyle(),
            child: CloudySwap(
              room: CloudySwapRoom.glides,
              inTurn: true,
              child: error == null || busy
                  ? null
                  : CloudyNoteLine(
                      error,
                      key: ValueKey(error),
                      color: p.dangerText,
                      mark: CloudyNoteLine.wrong,
                    ),
            ),
          ),
        ),
        // A pixel over the words: a node with no size is dropped, and what it
        // says while no words are drawn would never be heard.
        Positioned(
          top: -1,
          bottom: 0,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: Semantics(
              container: said != null,
              role: error == null ? null : SemanticsRole.alert,
              child: Semantics(
                container: said != null,
                liveRegion: said != null,
                label: said,
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
