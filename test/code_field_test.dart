// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyCodeField input pins: typing through the app's normalize, pastes in
// every written form, the keys and taps that move the current cell, the
// callbacks, the soft keyboard's configuration, busy, the IME, autofill, a
// hardware keyboard and a controller the app owns.
import 'dart:ui' show Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/code_cells.dart' show RenderCloudyCodeCells;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/haptics.dart' show recordHaptics;

final RegExp _crockford = RegExp(r'^[0-9A-HJKMNP-TV-Z]$');
final RegExp _space = RegExp(r'\s');

/// The pairing code rule run over the runes of one character: `-` and
/// whitespace runes skipped, any other non-ASCII rune refused, case folded,
/// `O` as `0`, `I` and `L` as `1`, anything else outside Crockford's base32
/// refused; the mapped runes join.
String? pairingCodeChar(String char) {
  final code = StringBuffer();
  for (final rune in char.runes) {
    final raw = String.fromCharCode(rune);
    if (raw == '-' || _space.hasMatch(raw)) continue;
    if (rune > 0x7f) return null;
    final upper = raw.toUpperCase();
    final mapped = switch (upper) {
      'O' => '0',
      'I' || 'L' => '1',
      _ => upper,
    };
    if (!_crockford.hasMatch(mapped)) return null;
    code.write(mapped);
  }
  return code.toString();
}

const String _code = 'K7M4Q9TX';

Widget _app(
  Widget field, {
  TargetPlatform platform = TargetPlatform.macOS,
  Widget? before,
}) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: platform),
  home: Scaffold(
    body: Center(
      child: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [?before, field],
        ),
      ),
    ),
  ),
);

CloudyCodeField _field(
  TextEditingController controller, {
  String? Function(String char)? normalize = pairingCodeChar,
  ValueChanged<String>? onChanged,
  ValueChanged<String>? onCompleted,
  bool busy = false,
  bool accepted = false,
  String? errorText,
  FocusNode? focusNode,
  int length = 8,
  List<int>? groups = const [4, 4],
}) => CloudyCodeField(
  accepted: accepted,
  errorText: errorText,
  length: length,
  groups: groups,
  normalize: normalize,
  onChanged: onChanged,
  onCompleted: onCompleted,
  semanticLabel: 'Pairing code',
  busy: busy,
  controller: controller,
  focusNode: focusNode,
);

TextEditingController _controller(WidgetTester tester, [String text = '']) {
  final controller = TextEditingController(text: text);
  addTearDown(controller.dispose);
  return controller;
}

Finder get _cells => find.byKey(const ValueKey('cloudyCodeCells'));

RenderCloudyCodeCells _render(WidgetTester tester) =>
    tester.renderObject<RenderCloudyCodeCells>(_cells);

Future<void> _focus(WidgetTester tester) async {
  await tester.showKeyboard(find.byType(CloudyCodeField));
  await tester.pump();
}

/// Types [chars] one at a time through the IME, as a soft keyboard does:
/// each replaces the selection and lands the caret after it.
Future<void> _type(
  WidgetTester tester,
  TextEditingController controller,
  String chars,
) async {
  for (final char in chars.characters) {
    final value = controller.value;
    final selection = value.selection.isValid
        ? value.selection
        : TextSelection.collapsed(offset: value.text.length);
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: value.text.replaceRange(selection.start, selection.end, char),
        selection: TextSelection.collapsed(
          offset: selection.start + char.length,
        ),
      ),
    );
    await tester.pump();
  }
}

void _clipboard(WidgetTester tester, String text) {
  final messenger = tester.binding.defaultBinaryMessenger
    ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
      switch (call.method) {
        case 'Clipboard.getData':
          return <String, Object?>{'text': text};
        case 'Clipboard.hasStrings':
          return <String, Object?>{'value': true};
      }
      return null;
    });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
}

/// Ctrl+V, the paste shortcut on Android, Linux and Windows. The clipboard
/// read resolves on the next frames; a busy field's spinner never settles.
Future<void> _paste(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

/// A selection from [base] to [extent], whatever its affinity: a key that
/// moves to a line's end lands upstream.
Matcher _range(int base, int extent) => isA<TextSelection>()
    .having((s) => s.baseOffset, 'baseOffset', base)
    .having((s) => s.extentOffset, 'extentOffset', extent);

/// A caret at [offset], whatever its affinity.
Matcher _at(int offset) => _range(offset, offset);

void main() {
  group('typing', () {
    testWidgets('a character normalize maps fills the current cell and '
        'advances', (tester) async {
      final c = _controller(tester);
      await tester.pumpWidget(_app(_field(c)));
      await _focus(tester);
      await _type(tester, c, 'k');
      expect(c.text, 'K');
      expect(c.selection, _at(1));
      await _type(tester, c, 'o');
      expect(c.text, 'K0');
      expect(c.selection, _at(2));
    });

    testWidgets('a character normalize refuses leaves the value and the '
        'caret', (tester) async {
      final c = _controller(tester, 'K7');
      await tester.pumpWidget(_app(_field(c)));
      await _focus(tester);
      expect(c.selection, _at(2));
      await _type(tester, c, 'u');
      expect(c.text, 'K7');
      expect(c.selection, _at(2));
    });

    testWidgets('a character normalize empties is dropped', (tester) async {
      final c = _controller(tester, 'K');
      await tester.pumpWidget(_app(_field(c)));
      await _focus(tester);
      await _type(tester, c, '-');
      expect(c.text, 'K');
      expect(c.selection, _at(1));
    });

    testWidgets('with no normalize each character stays as typed', (
      tester,
    ) async {
      final c = _controller(tester);
      await tester.pumpWidget(_app(_field(c, normalize: null)));
      await _focus(tester);
      await _type(tester, c, 'a-');
      expect(c.text, 'a-');
    });

    testWidgets('typing past the length is refused', (tester) async {
      final c = _controller(tester);
      await tester.pumpWidget(_app(_field(c)));
      await _focus(tester);
      await _type(tester, c, _code);
      expect(c.text, _code);
      await _type(tester, c, 'a');
      expect(c.text, _code);
      expect(c.selection, _at(8));
    });

    testWidgets('typing into a full code mid-string is refused', (
      tester,
    ) async {
      final c = _controller(tester, _code);
      await tester.pumpWidget(_app(_field(c)));
      await _focus(tester);
      c.selection = const TextSelection.collapsed(offset: 3);
      await tester.pump();
      await _type(tester, c, 'a');
      expect(c.text, _code);
      expect(c.selection, _at(3));
    });
  });

  group('paste', () {
    for (final written in ['abcd-efgh', 'ABCDEFGH', ' abcd efgh ']) {
      testWidgets('a paste of "$written" fills every cell', (tester) async {
        final c = _controller(tester);
        _clipboard(tester, written);
        await tester.pumpWidget(_app(_field(c)));
        await _focus(tester);
        await _paste(tester);
        expect(c.text, 'ABCDEFGH');
        expect(c.selection, _at(8));
      });
    }

    testWidgets('a paste holding a refused character changes nothing', (
      tester,
    ) async {
      final c = _controller(tester, 'K7');
      _clipboard(tester, 'abcd-efgu');
      await tester.pumpWidget(_app(_field(c)));
      await _focus(tester);
      await _paste(tester);
      expect(c.text, 'K7');
      expect(c.selection, _at(2));
    });

    testWidgets('a short paste holding a refused character changes nothing', (
      tester,
    ) async {
      final c = _controller(tester, 'K7');
      _clipboard(tester, 'abcu');
      await tester.pumpWidget(_app(_field(c)));
      await _focus(tester);
      await _paste(tester);
      expect(c.text, 'K7');
      expect(c.selection, _at(2));
    });

    testWidgets('a paste holding a space beside a combining mark changes '
        'nothing', (tester) async {
      final c = _controller(tester);
      _clipboard(tester, ' \u{301}abcd-efgh');
      await tester.pumpWidget(_app(_field(c)));
      await _focus(tester);
      await _paste(tester);
      expect(c.text, '');
    });

    testWidgets('a whole code pasted over a selection that repeats its head '
        'replaces the value', (tester) async {
      final c = _controller(tester, 'K7M4');
      _clipboard(tester, 'K7M4');
      await tester.pumpWidget(_app(_field(c, length: 4, groups: [4])));
      await _focus(tester);
      c.selection = const TextSelection(baseOffset: 0, extentOffset: 1);
      await tester.pump();
      await _paste(tester);
      expect(c.text, 'K7M4');
      expect(c.selection, _at(4));
    });

    testWidgets('a mapped paste over a selection lands the caret after the '
        'whole run', (tester) async {
      final c = _controller(tester, 'K7M4X9TX');
      _clipboard(tester, 'q9');
      await tester.pumpWidget(_app(_field(c)));
      await _focus(tester);
      c.selection = const TextSelection(baseOffset: 4, extentOffset: 6);
      await tester.pump();
      await _paste(tester);
      expect(c.text, 'K7M4Q9TX');
      expect(c.selection, _at(6));
    });

    testWidgets('a whole code pasted into a partly typed code replaces it', (
      tester,
    ) async {
      final c = _controller(tester, 'K7');
      _clipboard(tester, 'abcd-efgh');
      await tester.pumpWidget(_app(_field(c)));
      await _focus(tester);
      await _paste(tester);
      expect(c.text, 'ABCDEFGH');
      expect(c.selection, _at(8));
    });

    testWidgets('a keyboard setting the whole value fills every cell', (
      tester,
    ) async {
      final c = _controller(tester);
      await tester.pumpWidget(_app(_field(c)));
      await tester.enterText(find.byType(CloudyCodeField), 'abcd-efgh');
      await tester.pump();
      expect(c.text, 'ABCDEFGH');
    });
  });

  group('keys and taps', () {
    testWidgets('Backspace empties the previous cell', (tester) async {
      final c = _controller(tester, 'K7M');
      await tester.pumpWidget(_app(_field(c)));
      await _focus(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();
      expect(c.text, 'K7');
      expect(c.selection, _at(2));
    });

    testWidgets('ArrowLeft and ArrowRight move the current cell', (
      tester,
    ) async {
      final c = _controller(tester, 'K7M');
      await tester.pumpWidget(_app(_field(c)));
      await _focus(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(c.selection, _at(2));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(c.selection, _at(1));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(c.selection, _at(2));
    });

    testWidgets('a tap picks a sign, and the next one typed takes its place, '
        'in a full code too; past the last one it writes on', (tester) async {
      final c = _controller(tester, _code);
      final completed = <String>[];
      final node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        _app(_field(c, focusNode: node, onCompleted: completed.add)),
      );
      final box = tester.getRect(_cells);
      Offset cell(int i) => box.topLeft + _render(tester).cellRect(i).center;
      await tester.tapAt(cell(1));
      await tester.pump();
      expect(node.hasFocus, isTrue);
      expect(c.selection, _range(1, 2));
      await _type(tester, c, 'b');
      expect(c.text, 'KBM4Q9TX');
      expect(c.selection, _at(2));
      // Nothing was wrong with it: the person hands it on.
      expect(completed, isEmpty);
      await tester.tapAt(cell(1));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();
      expect(c.text, 'KM4Q9TX');
      await tester.tapAt(cell(7));
      await tester.pump();
      expect(c.selection, _at(7));
    });

    testWidgets('a held Backspace repeats as the text field does', (
      tester,
    ) async {
      final c = _controller(tester, _code);
      await tester.pumpWidget(_app(_field(c)));
      await _focus(tester);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.backspace);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.backspace);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.backspace);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.backspace);
      await tester.pump();
      expect(c.text, 'K7M4Q');
      expect(c.selection, _at(5));
    });

    testWidgets('a held ArrowLeft repeats as the text field does', (
      tester,
    ) async {
      final c = _controller(tester, _code);
      await tester.pumpWidget(_app(_field(c)));
      await _focus(tester);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(c.selection, _at(5));
    });

    testWidgets('Tab focuses the field with the caret at the end of the code', (
      tester,
    ) async {
      final c = _controller(tester, 'K7M');
      final before = FocusNode();
      final node = FocusNode();
      addTearDown(before.dispose);
      addTearDown(node.dispose);
      await tester.pumpWidget(
        _app(
          _field(c, focusNode: node),
          before: Focus(
            focusNode: before,
            child: const SizedBox(width: 10, height: 10),
          ),
        ),
      );
      before.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(node.hasFocus, isTrue);
      expect(c.selection, _at(3));
    });

    testWidgets('a long press shows the toolbar with Paste and draws no '
        'selection handles', (tester) async {
      final c = _controller(tester, 'K7');
      _clipboard(tester, 'abcd-efgh');
      await tester.pumpWidget(
        _app(_field(c), platform: TargetPlatform.android),
      );
      await tester.longPress(_cells);
      await tester.pumpAndSettle();
      expect(find.text('Paste'), findsOneWidget);
      // The toolbar anchors on the current cell, not on the hidden editable's
      // corner at the field's top left.
      final render = _render(tester);
      final cells = tester.getTopLeft(_cells);
      final anchors = tester
          .widget<AdaptiveTextSelectionToolbar>(
            find.byType(AdaptiveTextSelectionToolbar),
          )
          .anchors;
      expect(anchors.primaryAnchor, cells + render.cellRect(2).topCenter);
      expect(anchors.secondaryAnchor, cells + render.cellRect(2).bottomCenter);
      final editable = tester.state<EditableTextState>(
        find.byType(EditableText),
      );
      expect(editable.selectionOverlay?.handlesAreVisible, isNot(isTrue));
      await tester.tap(find.text('Paste'));
      await tester.pumpAndSettle();
      expect(c.text, 'ABCDEFGH');
    });
  });

  group('callbacks', () {
    testWidgets('onChanged runs with the code on every change', (tester) async {
      final c = _controller(tester);
      final changes = <String>[];
      await tester.pumpWidget(_app(_field(c, onChanged: changes.add)));
      await _focus(tester);
      await _type(tester, c, 'k7');
      await _type(tester, c, 'u');
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();
      expect(changes, ['K', 'K7', 'K']);
    });

    testWidgets('onCompleted runs once when the last cell fills and again '
        'after an edit empties a cell and the code fills again', (
      tester,
    ) async {
      final c = _controller(tester);
      final completed = <String>[];
      await tester.pumpWidget(_app(_field(c, onCompleted: completed.add)));
      await _focus(tester);
      await _type(tester, c, 'K7M4Q9T');
      expect(completed, isEmpty);
      await _type(tester, c, 'X');
      expect(completed, [_code]);
      await _type(tester, c, 'a');
      expect(completed, [_code]);
      c.selection = const TextSelection(baseOffset: 7, extentOffset: 8);
      await tester.pump();
      await _type(tester, c, 'Z');
      expect(c.text, 'K7M4Q9TZ');
      expect(completed, [_code]);
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();
      await _type(tester, c, 'X');
      expect(completed, [_code, _code]);
    });

    testWidgets('a live length change that fills the code runs onCompleted '
        'only after an edit empties a cell and it fills again', (tester) async {
      final c = _controller(tester, 'K7M4Q9');
      final completed = <String>[];
      await tester.pumpWidget(_app(_field(c, onCompleted: completed.add)));
      await _focus(tester);
      await tester.pumpWidget(
        _app(
          _field(
            c,
            onCompleted: completed.add,
            length: 6,
            groups: const [3, 3],
          ),
        ),
      );
      await tester.pump();
      // The code is full from the length change alone: replacing its last
      // cell is not a fill.
      c.selection = const TextSelection(baseOffset: 5, extentOffset: 6);
      await tester.pump();
      await _type(tester, c, 'X');
      expect(c.text, 'K7M4QX');
      expect(completed, isEmpty);
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();
      await _type(tester, c, 'X');
      expect(c.text, 'K7M4QX');
      expect(completed, ['K7M4QX']);
    });

    testWidgets('a code the app sets runs neither callback', (tester) async {
      final c = _controller(tester);
      final changes = <String>[];
      await tester.pumpWidget(
        _app(_field(c, onChanged: changes.add, onCompleted: changes.add)),
      );
      c.text = _code;
      await tester.pump();
      expect(changes, isEmpty);
    });

    testWidgets('a field mounted with a full code runs no onCompleted on the '
        'first edit', (tester) async {
      // The selection comes in with the controller: a selection written after
      // mount refreshes the pre-change text itself, so the mount's own seed
      // would go unseen.
      final c = TextEditingController.fromValue(
        const TextEditingValue(
          text: _code,
          selection: TextSelection(baseOffset: 7, extentOffset: 8),
        ),
      );
      addTearDown(c.dispose);
      final completed = <String>[];
      await tester.pumpWidget(_app(_field(c, onCompleted: completed.add)));
      await _focus(tester);
      await _type(tester, c, 'a');
      expect(c.text, 'K7M4Q9TA');
      expect(completed, isEmpty);
    });

    testWidgets('a full controller swapped in runs no onCompleted on the '
        'first edit', (tester) async {
      final old = _controller(tester, 'K7');
      final next = TextEditingController.fromValue(
        const TextEditingValue(
          text: _code,
          selection: TextSelection(baseOffset: 7, extentOffset: 8),
        ),
      );
      addTearDown(next.dispose);
      final completed = <String>[];
      await tester.pumpWidget(_app(_field(old, onCompleted: completed.add)));
      await tester.pumpWidget(_app(_field(next, onCompleted: completed.add)));
      await _focus(tester);
      await _type(tester, next, 'a');
      expect(next.text, 'K7M4Q9TA');
      expect(completed, isEmpty);
    });

    testWidgets('a full code the app sets runs no onCompleted on the first '
        'edit, which did not fill it', (tester) async {
      final c = _controller(tester, 'K7');
      final completed = <String>[];
      await tester.pumpWidget(_app(_field(c, onCompleted: completed.add)));
      c.text = _code;
      await tester.pump();
      await _focus(tester);
      c.selection = const TextSelection(baseOffset: 7, extentOffset: 8);
      await tester.pump();
      await _type(tester, c, 'a');
      expect(c.text, 'K7M4Q9TA');
      expect(completed, isEmpty);
      // Emptying a cell and filling it again does complete.
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();
      await _type(tester, c, 'a');
      expect(completed, ['K7M4Q9TA']);
    });

    testWidgets('a paste replacing a full code with another whole code runs '
        'onCompleted', (tester) async {
      final c = _controller(tester, _code);
      _clipboard(tester, 'abcd-efgh');
      final completed = <String>[];
      await tester.pumpWidget(_app(_field(c, onCompleted: completed.add)));
      await _focus(tester);
      await _paste(tester);
      expect(c.text, 'ABCDEFGH');
      expect(completed, ['ABCDEFGH']);
    });

    testWidgets('an autofill replacing a full code with another whole code '
        'runs onCompleted', (tester) async {
      final c = _controller(tester, _code);
      final completed = <String>[];
      await tester.pumpWidget(_app(_field(c, onCompleted: completed.add)));
      await _focus(tester);
      tester
          .state<EditableTextState>(find.byType(EditableText))
          .autofill(
            const TextEditingValue(
              text: 'w8n2-4k7q',
              selection: TextSelection.collapsed(offset: 9),
            ),
          );
      await tester.pump();
      expect(c.text, 'W8N24K7Q');
      expect(completed, ['W8N24K7Q']);
    });

    testWidgets('the keyboard committing a whole code over a full one runs '
        'onCompleted', (tester) async {
      final c = _controller(tester, _code);
      final completed = <String>[];
      await tester.pumpWidget(_app(_field(c, onCompleted: completed.add)));
      await _focus(tester);
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'q9tx-k7m4',
          selection: TextSelection.collapsed(offset: 9),
        ),
      );
      await tester.pump();
      expect(c.text, 'Q9TXK7M4');
      expect(completed, ['Q9TXK7M4']);
    });

    testWidgets('a replacement leaving the same full code runs nothing', (
      tester,
    ) async {
      final c = _controller(tester, _code);
      _clipboard(tester, _code);
      final completed = <String>[];
      await tester.pumpWidget(_app(_field(c, onCompleted: completed.add)));
      await _focus(tester);
      tester
          .state<EditableTextState>(find.byType(EditableText))
          .autofill(
            const TextEditingValue(
              text: 'k7m4-q9tx',
              selection: TextSelection.collapsed(offset: 9),
            ),
          );
      await tester.pump();
      expect(c.text, _code);
      await _paste(tester);
      expect(c.text, _code);
      expect(completed, isEmpty);
    });

    testWidgets('an app setting another full code through the controller runs '
        'neither callback', (tester) async {
      final c = _controller(tester, _code);
      final changes = <String>[];
      await tester.pumpWidget(
        _app(_field(c, onChanged: changes.add, onCompleted: changes.add)),
      );
      c.text = 'ABCDEFGH';
      await tester.pump();
      expect(changes, isEmpty);
    });

    testWidgets('at length 1 a typed character over the cell replaces the '
        'code and runs onCompleted, and the same character runs neither '
        'callback', (tester) async {
      final c = _controller(tester, 'A');
      final changes = <String>[];
      final completed = <String>[];
      await tester.pumpWidget(
        _app(
          _field(
            c,
            length: 1,
            groups: const [1],
            onChanged: changes.add,
            onCompleted: completed.add,
          ),
        ),
      );
      await _focus(tester);
      await _type(tester, c, 'A');
      expect(c.text, 'A');
      expect(changes, isEmpty);
      expect(completed, isEmpty);
      await _type(tester, c, 'B');
      expect(c.text, 'B');
      expect(changes, ['B']);
      expect(completed, ['B']);
    });

    testWidgets('at length 1 a one-character paste over the cell replaces the '
        'code and runs onCompleted', (tester) async {
      final c = _controller(tester, 'A');
      _clipboard(tester, 'b');
      final changes = <String>[];
      final completed = <String>[];
      await tester.pumpWidget(
        _app(
          _field(
            c,
            length: 1,
            groups: const [1],
            onChanged: changes.add,
            onCompleted: completed.add,
          ),
        ),
      );
      await _focus(tester);
      await _paste(tester);
      expect(c.text, 'B');
      expect(changes, ['B']);
      expect(completed, ['B']);
    });

    testWidgets('at length 1 a one-character autofill over the cell replaces '
        'the code and runs onCompleted', (tester) async {
      final c = _controller(tester, 'A');
      final changes = <String>[];
      final completed = <String>[];
      await tester.pumpWidget(
        _app(
          _field(
            c,
            length: 1,
            groups: const [1],
            onChanged: changes.add,
            onCompleted: completed.add,
          ),
        ),
      );
      await _focus(tester);
      tester
          .state<EditableTextState>(find.byType(EditableText))
          .autofill(
            const TextEditingValue(
              text: 'b',
              selection: TextSelection.collapsed(offset: 1),
            ),
          );
      await tester.pump();
      expect(c.text, 'B');
      expect(changes, ['B']);
      expect(completed, ['B']);
    });

    testWidgets('a length-12 field runs onCompleted once when a paste '
        'replaces a full code with another whole code', (tester) async {
      const first = 'K7M4Q9TXW8N2';
      const next = 'ABCDEFGHJKMN';
      final c = _controller(tester, first);
      _clipboard(tester, 'abcd-efgh-jkmn');
      final completed = <String>[];
      await tester.pumpWidget(
        _app(
          _field(
            c,
            length: 12,
            groups: const [4, 4, 4],
            onCompleted: completed.add,
          ),
        ),
      );
      await _focus(tester);
      await _paste(tester);
      expect(c.text, next);
      expect(completed, [next]);
    });
  });

  testWidgets('the soft keyboard asks for no suggestions or autocorrect, '
      'capitalizes characters and offers one-time-code autofill', (
    tester,
  ) async {
    final c = _controller(tester);
    await tester.pumpWidget(_app(_field(c)));
    await _focus(tester);
    final args = tester.testTextInput.setClientArgs!;
    expect(args['autocorrect'], isFalse);
    expect(args['enableSuggestions'], isFalse);
    expect(args['textCapitalization'], 'TextCapitalization.characters');
    final autofill = args['autofill']! as Map<String, Object?>;
    expect(autofill['hints'], [AutofillHints.oneTimeCode]);
  });

  group('busy', () {
    testWidgets('keeps focus and its Tab stop, refuses typing, Backspace and '
        'paste, reads enabled, and gives input back with no lost value', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final c = _controller(tester, 'K7');
      _clipboard(tester, 'abcd-efgh');
      final before = FocusNode();
      final node = FocusNode();
      addTearDown(before.dispose);
      addTearDown(node.dispose);
      Widget app({required bool busy}) => _app(
        _field(c, busy: busy, focusNode: node),
        before: Focus(
          focusNode: before,
          child: const SizedBox(width: 10, height: 10),
        ),
      );
      await tester.pumpWidget(app(busy: false));
      await _focus(tester);
      await tester.pumpWidget(app(busy: true));
      await tester.pump();
      expect(node.hasFocus, isTrue);
      await _type(tester, c, 'm');
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();
      await _paste(tester);
      expect(c.text, 'K7');
      final data = tester.getSemantics(_cells).getSemanticsData();
      expect(data.flagsCollection.isTextField, isTrue);
      expect(data.flagsCollection.isEnabled, Tristate.isTrue);
      before.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(node.hasFocus, isTrue);
      await tester.pumpWidget(app(busy: false));
      await tester.pump();
      await _type(tester, c, 'm');
      expect(c.text, 'K7M');
      handle.dispose();
    });

    testWidgets('an accepted code takes no edit', (tester) async {
      final c = _controller(tester, _code);
      final changes = <String>[];
      _clipboard(tester, 'abcd-efgh');
      await tester.pumpWidget(_app(_field(c, onChanged: changes.add)));
      await _focus(tester);
      await tester.pumpWidget(
        _app(_field(c, onChanged: changes.add, accepted: true)),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();
      await _paste(tester);
      expect(c.text, _code);
      expect(changes, isEmpty);
    });
  });

  group('a refused code', () {
    testWidgets('begins anew with the next sign, and is handed on again once '
        'it is put right by one', (tester) async {
      final c = _controller(tester, _code);
      final completed = <String>[];
      Widget app() =>
          _app(_field(c, errorText: 'Wrong.', onCompleted: completed.add));
      await tester.pumpWidget(app());
      await _focus(tester);
      await _type(tester, c, 'b');
      expect(c.text, 'B');
      expect(completed, isEmpty);
      c.value = const TextEditingValue(
        text: _code,
        selection: TextSelection(baseOffset: 7, extentOffset: 8),
      );
      await tester.pump();
      await _type(tester, c, 'z');
      expect(c.text, 'K7M4Q9TZ');
      expect(completed, ['K7M4Q9TZ']);
    });

    testWidgets('the phone tells how the code went, once for each answer', (
      tester,
    ) async {
      final c = _controller(tester, _code);
      final played = recordHaptics(tester);
      Future<void> show({String? error, bool accepted = false}) async {
        await tester.pumpWidget(
          _app(
            _field(c, errorText: error, accepted: accepted),
            platform: TargetPlatform.android,
          ),
        );
        await tester.pumpAndSettle();
      }

      await show();
      await show(error: 'Wrong.');
      await show(error: 'Wrong.');
      expect(played, ['HapticFeedbackType.errorNotification']);
      await tester.pumpWidget(
        _app(
          _field(c, busy: true, errorText: 'Wrong.'),
          platform: TargetPlatform.android,
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      await show(error: 'Wrong.');
      expect(played, hasLength(2));
      await show(accepted: true);
      await show(accepted: true);
      expect(played.skip(2), ['HapticFeedbackType.successNotification']);
    });
  });

  group('the IME', () {
    testWidgets('a composing run the normalize refuses is refused, leaving no '
        'composing region', (tester) async {
      final c = _controller(tester, 'K7');
      await tester.pumpWidget(_app(_field(c)));
      await _focus(tester);
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'K7ㅎ',
          selection: TextSelection.collapsed(offset: 3),
          composing: TextRange(start: 2, end: 3),
        ),
      );
      await tester.pump();
      expect(c.text, 'K7');
      expect(c.value.composing, TextRange.empty);
      expect(c.selection, _at(2));
    });

    testWidgets('a composing run kept as typed stays composing', (
      tester,
    ) async {
      final c = _controller(tester);
      await tester.pumpWidget(_app(_field(c, normalize: null)));
      await _focus(tester);
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'ㅎ',
          selection: TextSelection.collapsed(offset: 1),
          composing: TextRange(start: 0, end: 1),
        ),
      );
      await tester.pump();
      expect(c.text, 'ㅎ');
      expect(c.value.composing, const TextRange(start: 0, end: 1));
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '하',
          selection: TextSelection.collapsed(offset: 1),
        ),
      );
      await tester.pump();
      expect(c.text, '하');
      expect(c.value.composing, TextRange.empty);
    });

    testWidgets('a composing run the normalize maps commits the mapped value '
        'with no composing region', (tester) async {
      final c = _controller(tester, 'K7');
      await tester.pumpWidget(
        _app(_field(c, normalize: (char) => char.toUpperCase())),
      );
      await _focus(tester);
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'K7a',
          selection: TextSelection.collapsed(offset: 3),
          composing: TextRange(start: 2, end: 3),
        ),
      );
      await tester.pump();
      expect(c.text, 'K7A');
      expect(c.value.composing, TextRange.empty);
      expect(c.selection, _at(3));
    });

    testWidgets('autofill fills the whole code at once', (tester) async {
      final c = _controller(tester, 'K7');
      final completed = <String>[];
      await tester.pumpWidget(_app(_field(c, onCompleted: completed.add)));
      await _focus(tester);
      tester
          .state<EditableTextState>(find.byType(EditableText))
          .autofill(
            const TextEditingValue(
              text: 'k7m4-q9tx',
              selection: TextSelection.collapsed(offset: 9),
            ),
          );
      await tester.pump();
      expect(c.text, _code);
      expect(completed, [_code]);
    });
  });

  group('a hardware keyboard', () {
    testWidgets(
      'Home and End, Shift+arrows, Ctrl+A then type, and Ctrl+V',
      (tester) async {
        final c = _controller(tester, 'K7M');
        _clipboard(tester, 'q9tx');
        await tester.pumpWidget(
          _app(_field(c), platform: defaultTargetPlatform),
        );
        await _focus(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.home);
        await tester.pump();
        expect(c.selection, _at(0));
        await tester.sendKeyEvent(LogicalKeyboardKey.end);
        await tester.pump();
        expect(c.selection, _at(3));
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pump();
        expect(c.selection, _range(3, 1));
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pump();
        expect(c.selection, _range(0, 3));
        await _type(tester, c, 'x');
        expect(c.text, 'X');
        expect(c.selection, _at(1));
        await _paste(tester);
        expect(c.text, 'XQ9TX');
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.linux,
        TargetPlatform.windows,
      }),
    );

    testWidgets('macOS: Cmd+A then type, and Cmd+V', (tester) async {
      final c = _controller(tester, 'K7M');
      _clipboard(tester, 'q9tx');
      await tester.pumpWidget(_app(_field(c), platform: defaultTargetPlatform));
      await _focus(tester);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pump();
      expect(c.selection, _range(0, 3));
      await _type(tester, c, 'x');
      expect(c.text, 'X');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(c.text, 'XQ9TX');
    }, variant: const TargetPlatformVariant({TargetPlatform.macOS}));
  });

  testWidgets('a caret inside a multi-code-unit grapheme counts the grapheme '
      'it splits as passed', (tester) async {
    final c = _controller(tester, '👍K');
    await tester.pumpWidget(_app(_field(c, normalize: null)));
    await _focus(tester);
    c.selection = const TextSelection.collapsed(offset: 2);
    await tester.pumpAndSettle();
    // The caret after the emoji stands in cell 1, the second cell.
    expect([for (var i = 0; i < 3; i++) _render(tester).litOf(i)], [0, 1, 0]);
  });

  group('a controller the app owns', () {
    testWidgets("a swapped controller and focus node dispose the field's "
        'own', (tester) async {
      await tester.pumpWidget(
        _app(
          const CloudyCodeField(
            length: 8,
            groups: [4, 4],
            semanticLabel: 'Pairing code',
          ),
        ),
      );
      final editable = tester.widget<EditableText>(find.byType(EditableText));
      final ownController = editable.controller;
      final ownNode = editable.focusNode;
      final next = _controller(tester, 'Q');
      final nextNode = FocusNode();
      addTearDown(nextNode.dispose);
      await tester.pumpWidget(
        _app(
          CloudyCodeField(
            length: 8,
            groups: const [4, 4],
            semanticLabel: 'Pairing code',
            controller: next,
            focusNode: nextNode,
          ),
        ),
      );
      expect(() => ownController.addListener(() {}), throwsFlutterError);
      expect(() => ownNode.addListener(() {}), throwsFlutterError);
    });

    testWidgets('an edit from outside redraws the cells', (tester) async {
      final c = _controller(tester, 'K7');
      await tester.pumpWidget(_app(_field(c)));
      expect(_render(tester).glyphRect(2), isNull);
      c.text = 'K7M';
      await tester.pump();
      expect(_render(tester).glyphRect(2), isNotNull);
    });

    testWidgets('a swapped controller is drawn and edited, the old one left '
        'alone', (tester) async {
      final old = _controller(tester, 'K7');
      final next = _controller(tester, 'Q');
      await tester.pumpWidget(_app(_field(old)));
      await tester.pumpWidget(_app(_field(next)));
      expect(_render(tester).glyphRect(0), isNotNull);
      expect(_render(tester).glyphRect(1), isNull);
      await _focus(tester);
      await _type(tester, next, '9');
      expect(next.text, 'Q9');
      expect(old.text, 'K7');
      old.text = 'K7M4';
      await tester.pump();
      expect(_render(tester).glyphRect(2), isNull);
    });

    testWidgets('a value longer than the length draws its first cells, '
        'refuses growth and takes a delete', (tester) async {
      final c = _controller(tester, '${_code}AB');
      await tester.pumpWidget(_app(_field(c)));
      expect(tester.takeException(), isNull);
      expect(_render(tester).glyphRect(7), isNotNull);
      await _focus(tester);
      await _type(tester, c, 'c');
      expect(c.text, '${_code}AB');
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();
      expect(c.text, '${_code}A');
    });

    testWidgets('length and groups changing live re-lay the cells', (
      tester,
    ) async {
      final c = _controller(tester, _code);
      await tester.pumpWidget(_app(_field(c)));
      await _focus(tester);
      // The caret fades in on the tint clock.
      await tester.pump(CloudyMotion.tint);
      await tester.pumpWidget(_app(_field(c, length: 6, groups: [3, 3])));
      await tester.pump();
      expect(tester.takeException(), isNull);
      // (320 - 2 * 2 * 4 - 16) / 6 = 48 a cell.
      expect(_render(tester).cellRect(5).right, moreOrLessEquals(320));
      expect(
        _render(tester).cellRect(3).left,
        moreOrLessEquals(3 * 48 + 2 * 4 + 16),
      );
      await tester.pumpWidget(_app(_field(c, length: 12, groups: [4, 4, 4])));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(_render(tester).cellRect(11).right, moreOrLessEquals(320));
    });
  });
}
