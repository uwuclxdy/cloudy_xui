// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyInput's keyboard: the platform text-input params pass through to the
// inner field; a multiline field with onSubmitted sends on the hardware Enter
// its submitOn names (iOS and the desktop; Android's Enter types a newline),
// never from a soft keyboard's Enter; a send action with onSubmitted keeps
// focus and the keyboard. CloudyScrollFade is public.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child, {TargetPlatform? platform}) {
  final theme = buildCloudyTheme();
  return MaterialApp(
    theme: platform == null ? theme : theme.copyWith(platform: platform),
    home: Scaffold(
      body: Center(child: SizedBox(width: 320, child: child)),
    ),
  );
}

CloudyInput _composer(
  TextEditingController controller, {
  int? minLines = 1,
  int? maxLines = 6,
  ValueChanged<String>? onSubmitted,
  ValueChanged<String>? onChanged,
  CloudySubmitOn submitOn = CloudySubmitOn.enter,
  TextInputAction? textInputAction,
}) => CloudyInput(
  controller: controller,
  semanticLabel: 'Draft',
  variant: CloudyInputVariant.multiline,
  minLines: minLines,
  maxLines: maxLines,
  onSubmitted: onSubmitted,
  onChanged: onChanged,
  submitOn: submitOn,
  textInputAction: textInputAction,
);

TextEditingController _controller(WidgetTester tester, [String text = '']) {
  final controller = TextEditingController(text: text);
  addTearDown(controller.dispose);
  return controller;
}

EditableText _editableText(WidgetTester tester) =>
    tester.widget<EditableText>(find.byType(EditableText));

RenderEditable _editable(WidgetTester tester) =>
    tester.state<EditableTextState>(find.byType(EditableText)).renderEditable;

/// The action key the platform's text input was last configured with.
String? _engineAction(WidgetTester tester) =>
    tester.testTextInput.setClientArgs?['inputAction'] as String?;

/// Types [text] as the platform's text input does, the caret at its end.
void _type(WidgetTester tester, String text) =>
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      ),
    );

/// Sends [key], held together with [modifier] when one is passed, and
/// returns the framework's reply: true when the composer took the key.
Future<bool> _chord(
  WidgetTester tester,
  LogicalKeyboardKey key, [
  LogicalKeyboardKey? modifier,
]) async {
  if (modifier != null) await tester.sendKeyDownEvent(modifier);
  final handled = await tester.sendKeyEvent(key);
  if (modifier != null) await tester.sendKeyUpEvent(modifier);
  await tester.pump();
  return handled;
}

void main() {
  group('the text field params reach the field', () {
    testWidgets('each one reaches the EditableText on the text and number '
        'variants', (tester) async {
      for (final variant in [
        CloudyInputVariant.text,
        CloudyInputVariant.number,
      ]) {
        await tester.pumpWidget(
          _app(
            CloudyInput(
              key: ValueKey(variant),
              semanticLabel: 'Draft',
              variant: variant,
              onSubmitted: (_) {},
              textInputAction: TextInputAction.send,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              autocorrect: false,
              textCapitalization: TextCapitalization.sentences,
              autofillHints: const [AutofillHints.url],
            ),
          ),
        );
        final field = _editableText(tester);
        expect(field.textInputAction, TextInputAction.send, reason: '$variant');
        expect(
          field.keyboardType,
          const TextInputType.numberWithOptions(decimal: true),
          reason: '$variant',
        );
        expect(field.autocorrect, isFalse, reason: '$variant');
        expect(
          field.textCapitalization,
          TextCapitalization.sentences,
          reason: '$variant',
        );
        expect(field.autofillHints, [AutofillHints.url], reason: '$variant');
      }
    });

    testWidgets('a multiline field without onSubmitted passes its action and '
        'keyboard through', (tester) async {
      for (final composer in [false, true]) {
        await tester.pumpWidget(
          _app(
            CloudyInput(
              key: ValueKey(composer),
              semanticLabel: 'Draft',
              variant: CloudyInputVariant.multiline,
              maxLines: composer ? 6 : null,
              textInputAction: TextInputAction.done,
              keyboardType: TextInputType.text,
              autocorrect: false,
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.name],
            ),
          ),
        );
        final field = _editableText(tester);
        expect(field.textInputAction, TextInputAction.done);
        expect(field.keyboardType, TextInputType.text);
        expect(field.autocorrect, isFalse);
        expect(field.textCapitalization, TextCapitalization.words);
        expect(field.autofillHints, [AutofillHints.name]);
      }
    });

    testWidgets('onSubmitted runs once on the action key with the text', (
      tester,
    ) async {
      final sent = <String>[];
      final controller = _controller(tester, 'deploy staging');
      await tester.pumpWidget(
        _app(
          CloudyInput(
            controller: controller,
            semanticLabel: 'Draft',
            textInputAction: TextInputAction.go,
            onSubmitted: sent.add,
          ),
        ),
      );
      await tester.showKeyboard(find.byType(EditableText));
      await tester.testTextInput.receiveAction(TextInputAction.go);
      await tester.pump();
      expect(sent, ['deploy staging']);
    });

    testWidgets("unset, each variant keeps today's keyboard defaults", (
      tester,
    ) async {
      for (final (variant, action, keyboard) in [
        (CloudyInputVariant.text, TextInputAction.done, TextInputType.text),
        (CloudyInputVariant.number, TextInputAction.done, TextInputType.number),
        (
          CloudyInputVariant.multiline,
          TextInputAction.newline,
          TextInputType.multiline,
        ),
      ]) {
        await tester.pumpWidget(
          _app(
            CloudyInput(
              key: ValueKey(variant),
              semanticLabel: 'Draft',
              variant: variant,
            ),
          ),
        );
        final field = _editableText(tester);
        // Unset reaches the field as unset; the field then picks the action
        // from the keyboard, and that is what the platform is told.
        expect(field.textInputAction, isNull, reason: '$variant');
        await tester.showKeyboard(find.byType(EditableText));
        expect(_engineAction(tester), action.toString(), reason: '$variant');
        expect(field.keyboardType, keyboard, reason: '$variant');
        expect(field.autocorrect, isTrue, reason: '$variant');
        expect(field.textCapitalization, TextCapitalization.none);
        expect(field.autofillHints, isEmpty, reason: '$variant');
        expect(field.autofillHints, isNotNull, reason: '$variant');
      }
    });
  });

  group('a send action keeps focus', () {
    for (final variant in [
      CloudyInputVariant.text,
      CloudyInputVariant.number,
    ]) {
      testWidgets('${variant.name}: after a send the field keeps focus and the '
          'keyboard', (tester) async {
        final node = FocusNode();
        addTearDown(node.dispose);
        final sent = <String>[];
        await tester.pumpWidget(
          _app(
            CloudyInput(
              controller: _controller(tester, '12'),
              semanticLabel: 'Draft',
              variant: variant,
              focusNode: node,
              textInputAction: TextInputAction.send,
              onSubmitted: sent.add,
            ),
          ),
        );
        await tester.showKeyboard(find.byType(EditableText));
        tester.testTextInput.log.clear();
        await tester.testTextInput.receiveAction(TextInputAction.send);
        await tester.pumpAndSettle();
        expect(sent, ['12']);
        expect(node.hasFocus, isTrue);
        expect(tester.testTextInput.isVisible, isTrue);
        expect(
          tester.testTextInput.log.map((c) => c.method),
          isNot(contains('TextInput.hide')),
        );
      });
    }

    for (final variant in [
      CloudyInputVariant.text,
      CloudyInputVariant.number,
    ]) {
      testWidgets('${variant.name}: a send action without onSubmitted keeps '
          "Flutter's own unfocus", (tester) async {
        final node = FocusNode();
        addTearDown(node.dispose);
        await tester.pumpWidget(
          _app(
            CloudyInput(
              semanticLabel: 'Draft',
              variant: variant,
              focusNode: node,
              textInputAction: TextInputAction.send,
            ),
          ),
        );
        await tester.showKeyboard(find.byType(EditableText));
        await tester.testTextInput.receiveAction(TextInputAction.send);
        await tester.pumpAndSettle();
        expect(node.hasFocus, isFalse);
      });
    }

    testWidgets("another action keeps Flutter's own unfocus", (tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        _app(
          CloudyInput(
            semanticLabel: 'Draft',
            focusNode: node,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) {},
          ),
        ),
      );
      await tester.showKeyboard(find.byType(EditableText));
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(node.hasFocus, isFalse);
    });
  });

  group('a hardware Enter on a multiline field', () {
    const pointer = TargetPlatformVariant({
      TargetPlatform.windows,
      TargetPlatform.linux,
      TargetPlatform.macOS,
    });

    LogicalKeyboardKey command() =>
        defaultTargetPlatform == TargetPlatform.macOS ||
            defaultTargetPlatform == TargetPlatform.iOS
        ? LogicalKeyboardKey.metaLeft
        : LogicalKeyboardKey.controlLeft;

    Future<(TextEditingController, List<String>)> mount(
      WidgetTester tester, {
      CloudySubmitOn submitOn = CloudySubmitOn.enter,
      String text = 'ship it',
      List<String>? changes,
    }) async {
      final sent = <String>[];
      final controller = _controller(tester, text);
      await tester.pumpWidget(
        _app(
          _composer(
            controller,
            submitOn: submitOn,
            onSubmitted: sent.add,
            onChanged: changes?.add,
            textInputAction: TextInputAction.send,
          ),
        ),
      );
      await tester.showKeyboard(find.byType(EditableText));
      controller.selection = TextSelection.collapsed(offset: text.length);
      await tester.pump();
      return (controller, sent);
    }

    testWidgets('enter: Enter and the keypad Enter send the text, Shift+Enter '
        'types a newline', (tester) async {
      final changes = <String>[];
      final (controller, sent) = await mount(tester, changes: changes);
      expect(await _chord(tester, LogicalKeyboardKey.enter), isTrue);
      expect(sent, ['ship it']);
      expect(controller.text, 'ship it');
      // flutter_test's Windows key map has no keypad Enter.
      final keypad = defaultTargetPlatform != TargetPlatform.windows;
      if (keypad) {
        expect(await _chord(tester, LogicalKeyboardKey.numpadEnter), isTrue);
      }
      expect(sent, ['ship it', if (keypad) 'ship it']);
      expect(
        await _chord(
          tester,
          LogicalKeyboardKey.enter,
          LogicalKeyboardKey.shiftLeft,
        ),
        isTrue,
      );
      expect(controller.text, 'ship it\n');
      expect(controller.selection, const TextSelection.collapsed(offset: 8));
      expect(changes, ['ship it\n'], reason: "the newline is the user's edit");
      // Alt, as Shift, never sends.
      expect(
        await _chord(
          tester,
          LogicalKeyboardKey.enter,
          LogicalKeyboardKey.altLeft,
        ),
        isTrue,
      );
      expect(controller.text, 'ship it\n\n');
      expect(sent, hasLength(keypad ? 2 : 1));
      expect(_editable(tester).hasFocus, isTrue);
    }, variant: pointer);

    testWidgets('modifierEnter: Enter and Shift+Enter type a newline, '
        'Ctrl+Enter (Cmd+Enter on Apple) sends', (tester) async {
      final (controller, sent) = await mount(
        tester,
        submitOn: CloudySubmitOn.modifierEnter,
      );
      expect(await _chord(tester, LogicalKeyboardKey.enter), isTrue);
      expect(controller.text, 'ship it\n');
      expect(
        await _chord(
          tester,
          LogicalKeyboardKey.enter,
          LogicalKeyboardKey.shiftLeft,
        ),
        isTrue,
      );
      expect(controller.text, 'ship it\n\n');
      expect(sent, isEmpty);
      expect(await _chord(tester, LogicalKeyboardKey.enter, command()), isTrue);
      expect(sent, ['ship it\n\n']);
      expect(controller.text, 'ship it\n\n');
    }, variant: pointer);

    testWidgets('Shift+Enter over a selected range replaces it and collapses '
        'the caret after the newline', (tester) async {
      for (final selection in const [
        TextSelection(baseOffset: 2, extentOffset: 6),
        TextSelection(baseOffset: 6, extentOffset: 2),
      ]) {
        final (controller, sent) = await mount(tester, text: 'ab\ncd\nef');
        controller.selection = selection;
        await tester.pump();
        await _chord(
          tester,
          LogicalKeyboardKey.enter,
          LogicalKeyboardKey.shiftLeft,
        );
        expect(
          controller.value,
          const TextEditingValue(
            text: 'ab\nef',
            selection: TextSelection.collapsed(offset: 3),
          ),
          reason: '$selection',
        );
        expect(sent, isEmpty, reason: '$selection');
      }
    }, variant: pointer);

    testWidgets('Ctrl+Enter and Cmd+Enter send in both modes', (tester) async {
      for (final mode in CloudySubmitOn.values) {
        for (final modifier in [
          LogicalKeyboardKey.controlLeft,
          LogicalKeyboardKey.metaLeft,
        ]) {
          final (controller, sent) = await mount(tester, submitOn: mode);
          expect(
            await _chord(tester, LogicalKeyboardKey.enter, modifier),
            isTrue,
          );
          expect(sent, ['ship it'], reason: '$mode $modifier');
          expect(controller.text, 'ship it', reason: '$mode $modifier');
        }
      }
    }, variant: pointer);

    testWidgets('an Enter that commits an IME composition sends nothing and '
        "stays the IME's", (tester) async {
      for (final mode in CloudySubmitOn.values) {
        final (controller, sent) = await mount(tester, submitOn: mode);
        tester.testTextInput.updateEditingValue(
          const TextEditingValue(
            text: 'ship it nihon',
            selection: TextSelection.collapsed(offset: 13),
            composing: TextRange(start: 8, end: 13),
          ),
        );
        await tester.pump();
        expect(await _chord(tester, LogicalKeyboardKey.enter), isFalse);
        expect(
          await _chord(tester, LogicalKeyboardKey.enter, command()),
          isFalse,
        );
        expect(sent, isEmpty, reason: '$mode');
        expect(controller.text, 'ship it nihon');
        // Committed, the same text sends on the field's own send key.
        tester.testTextInput.updateEditingValue(
          const TextEditingValue(
            text: 'ship it nihon',
            selection: TextSelection.collapsed(offset: 13),
          ),
        );
        await tester.pump();
        expect(
          await _chord(tester, LogicalKeyboardKey.enter, command()),
          isTrue,
        );
        expect(sent, ['ship it nihon'], reason: '$mode');
      }
    }, variant: pointer);

    testWidgets('blank and whitespace-only text sends nothing', (tester) async {
      for (final text in [
        '',
        '   ',
        ' \n\t ',
        String.fromCharCodes([0xA0, 0x3000]),
      ]) {
        final (controller, sent) = await mount(tester, text: text);
        await _chord(tester, LogicalKeyboardKey.enter);
        await _chord(tester, LogicalKeyboardKey.enter, command());
        expect(sent, isEmpty, reason: text.codeUnits.toString());
        expect(controller.text, text);
        // One visible character around the blank sends it whole.
        final word = '${text}x';
        _type(tester, word);
        await tester.pump();
        await _chord(tester, LogicalKeyboardKey.enter);
        expect(sent, [word], reason: text.codeUnits.toString());
      }
    }, variant: pointer);

    testWidgets('a held Enter sends once and none of its repeats reaches an '
        'app shortcut', (tester) async {
      var shortcut = 0;
      final sent = <String>[];
      final controller = _controller(tester, 'ship it');
      await tester.pumpWidget(
        CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.enter): () => shortcut++,
          },
          child: _app(_composer(controller, onSubmitted: sent.add)),
        ),
      );
      await tester.showKeyboard(find.byType(EditableText));
      controller.selection = const TextSelection.collapsed(offset: 7);
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(sent, ['ship it']);
      expect(shortcut, 0);
      expect(controller.text, 'ship it');
    }, variant: pointer);

    testWidgets('a held Shift+Enter types a newline per repeat', (
      tester,
    ) async {
      final (controller, sent) = await mount(tester);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect(controller.text, 'ship it\n\n\n');
      expect(sent, isEmpty);
    }, variant: pointer);

    testWidgets('a multiline field without onSubmitted leaves every Enter '
        'to the keyboard', (tester) async {
      final controller = _controller(tester, 'notes');
      await tester.pumpWidget(_app(_composer(controller)));
      await tester.showKeyboard(find.byType(EditableText));
      expect(await _chord(tester, LogicalKeyboardKey.enter), isFalse);
      expect(
        await _chord(
          tester,
          LogicalKeyboardKey.enter,
          LogicalKeyboardKey.shiftLeft,
        ),
        isFalse,
      );
      expect(controller.text, 'notes');
      expect(_engineAction(tester), TextInputAction.newline.toString());
    }, variant: pointer);

    testWidgets('iOS hardware keyboard: Enter follows submitOn, Shift+Enter '
        'types a newline, and Ctrl or Cmd with Enter sends in both modes', (
      tester,
    ) async {
      // enter: Enter sends, Shift+Enter types a newline.
      final (enterController, enterSent) = await mount(tester);
      expect(await _chord(tester, LogicalKeyboardKey.enter), isTrue);
      expect(enterSent, ['ship it']);
      expect(enterController.text, 'ship it');
      expect(
        await _chord(
          tester,
          LogicalKeyboardKey.enter,
          LogicalKeyboardKey.shiftLeft,
        ),
        isTrue,
      );
      expect(enterController.text, 'ship it\n');
      expect(enterSent, ['ship it']);
      for (final modifier in [
        LogicalKeyboardKey.metaLeft,
        LogicalKeyboardKey.controlLeft,
      ]) {
        expect(
          await _chord(tester, LogicalKeyboardKey.enter, modifier),
          isTrue,
        );
      }
      expect(enterSent, ['ship it', 'ship it\n', 'ship it\n']);
      expect(enterController.text, 'ship it\n');

      // modifierEnter: Enter and Shift+Enter type newlines, Ctrl and Cmd send.
      final (modifierController, modifierSent) = await mount(
        tester,
        submitOn: CloudySubmitOn.modifierEnter,
      );
      expect(await _chord(tester, LogicalKeyboardKey.enter), isTrue);
      expect(modifierController.text, 'ship it\n');
      expect(
        await _chord(
          tester,
          LogicalKeyboardKey.enter,
          LogicalKeyboardKey.shiftLeft,
        ),
        isTrue,
      );
      expect(modifierController.text, 'ship it\n\n');
      expect(modifierSent, isEmpty);
      for (final modifier in [
        LogicalKeyboardKey.controlLeft,
        LogicalKeyboardKey.metaLeft,
      ]) {
        expect(
          await _chord(tester, LogicalKeyboardKey.enter, modifier),
          isTrue,
        );
      }
      expect(modifierSent, ['ship it\n\n', 'ship it\n\n']);
      expect(modifierController.text, 'ship it\n\n');
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets("android: a hardware Enter stays the keyboard's newline in "
        'both modes, and Ctrl+Enter sends', (tester) async {
      for (final mode in CloudySubmitOn.values) {
        final (controller, sent) = await mount(tester, submitOn: mode);
        // The composer leaves it unhandled, so the Android engine's
        // InputConnectionAdaptor inserts the newline for a multiline field.
        expect(await _chord(tester, LogicalKeyboardKey.enter), isFalse);
        expect(
          await _chord(
            tester,
            LogicalKeyboardKey.enter,
            LogicalKeyboardKey.shiftLeft,
          ),
          isFalse,
        );
        expect(controller.text, 'ship it', reason: '$mode');
        expect(sent, isEmpty, reason: '$mode');
        // The soft keyboard's return inserts a newline as text input.
        _type(tester, 'ship it\n');
        await tester.pump();
        expect(controller.text, 'ship it\n', reason: '$mode');
        expect(sent, isEmpty, reason: '$mode');
        expect(
          await _chord(
            tester,
            LogicalKeyboardKey.enter,
            LogicalKeyboardKey.controlLeft,
          ),
          isTrue,
        );
        expect(sent, ['ship it\n'], reason: '$mode');
      }
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  });

  // The Enter rule is a fact of the device the app runs on, never of the
  // theme it wears: the Android engine types every Enter's newline, and the
  // Apple and desktop framework paths send.
  group("the device's platform decides the Enter rule", () {
    Future<(TextEditingController, List<String>)> mount(
      WidgetTester tester, {
      required TargetPlatform theme,
    }) async {
      final sent = <String>[];
      final controller = _controller(tester, 'ship it');
      await tester.pumpWidget(
        _app(
          _composer(
            controller,
            onSubmitted: sent.add,
            textInputAction: TextInputAction.send,
          ),
          platform: theme,
        ),
      );
      await tester.showKeyboard(find.byType(EditableText));
      controller.selection = const TextSelection.collapsed(offset: 7);
      await tester.pump();
      return (controller, sent);
    }

    for (final theme in [TargetPlatform.iOS, TargetPlatform.macOS]) {
      testWidgets('an Android device under an ${theme.name} theme keeps '
          "Android's Enter rule", (tester) async {
        final (controller, sent) = await mount(tester, theme: theme);
        expect(await _chord(tester, LogicalKeyboardKey.enter), isFalse);
        expect(controller.text, 'ship it');
        expect(sent, isEmpty);
        expect(
          await _chord(
            tester,
            LogicalKeyboardKey.enter,
            LogicalKeyboardKey.controlLeft,
          ),
          isTrue,
        );
        expect(sent, ['ship it']);
      }, variant: TargetPlatformVariant.only(TargetPlatform.android));
    }

    for (final device in [
      TargetPlatform.iOS,
      TargetPlatform.macOS,
      TargetPlatform.linux,
    ]) {
      testWidgets('a ${device.name} device under an android theme keeps '
          'its own Enter rule', (tester) async {
        final (controller, sent) = await mount(
          tester,
          theme: TargetPlatform.android,
        );
        expect(await _chord(tester, LogicalKeyboardKey.enter), isTrue);
        expect(sent, ['ship it']);
        expect(controller.text, 'ship it');
      }, variant: TargetPlatformVariant.only(device));
    }

    testWidgets('an iOS device under an android theme keeps the send rule: '
        'Shift+Enter a newline, Cmd+Enter a send', (tester) async {
      final (controller, sent) = await mount(
        tester,
        theme: TargetPlatform.android,
      );
      expect(
        await _chord(
          tester,
          LogicalKeyboardKey.enter,
          LogicalKeyboardKey.shiftLeft,
        ),
        isTrue,
      );
      expect(controller.text, 'ship it\n');
      expect(sent, isEmpty);
      expect(
        await _chord(
          tester,
          LogicalKeyboardKey.enter,
          LogicalKeyboardKey.metaLeft,
        ),
        isTrue,
      );
      expect(sent, ['ship it\n']);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });

  // flutter_test models the framework's reply, not an engine: no embedder
  // sits under it, so the newline a desktop engine inserts for an unhandled
  // Enter cannot run here. The reply is what its text-input handler is gated
  // on, so pin it: every Enter the composer acts on replies handled, and the
  // only newline in the text is the composer's own.
  group('a desktop engine and the composer Enter', () {
    for (final platform in [
      TargetPlatform.linux,
      TargetPlatform.macOS,
      TargetPlatform.windows,
    ]) {
      testWidgets('${platform.name}: a send replies handled and leaves no '
          'newline', (tester) async {
        final sent = <String>[];
        final controller = _controller(tester, 'ship it');
        await tester.pumpWidget(
          _app(
            _composer(controller, onSubmitted: sent.add),
            platform: platform,
          ),
        );
        await tester.showKeyboard(find.byType(EditableText));
        controller.selection = const TextSelection.collapsed(offset: 7);
        await tester.pump();
        expect(
          await tester.sendKeyEvent(LogicalKeyboardKey.enter),
          isTrue,
          reason: 'the reply a desktop engine reads',
        );
        await tester.pump();
        expect(sent, ['ship it']);
        expect(controller.text, 'ship it', reason: 'no newline');
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        expect(await tester.sendKeyEvent(LogicalKeyboardKey.enter), isTrue);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pump();
        expect(sent, ['ship it']);
        expect(
          controller.text,
          'ship it\n',
          reason: "the shift newline is the composer's, one",
        );
      }, variant: TargetPlatformVariant.only(platform));
    }
  });

  group('a touch keyboard', () {
    testWidgets(
      'keeps its newline key on a multiline field in both modes, and its '
      'return types a newline without sending',
      (tester) async {
        for (final mode in CloudySubmitOn.values) {
          final sent = <String>[];
          final controller = _controller(tester, 'ship it');
          await tester.pumpWidget(
            _app(
              CloudyInput(
                key: ValueKey(mode),
                controller: controller,
                semanticLabel: 'Draft',
                variant: CloudyInputVariant.multiline,
                minLines: 1,
                maxLines: 6,
                submitOn: mode,
                textInputAction: TextInputAction.send,
                onSubmitted: sent.add,
              ),
            ),
          );
          await tester.showKeyboard(find.byType(EditableText));
          final field = _editableText(tester);
          expect(
            field.textInputAction,
            TextInputAction.newline,
            reason: '$mode',
          );
          expect(field.keyboardType, TextInputType.multiline, reason: '$mode');
          expect(_engineAction(tester), TextInputAction.newline.toString());
          // The soft keyboard's return inserts a newline as text input.
          _type(tester, 'ship it\n');
          await tester.pump();
          expect(controller.text, 'ship it\n', reason: '$mode');
          expect(sent, isEmpty, reason: '$mode');
          // Its own newline action adds nothing: the newline was text input.
          await tester.testTextInput.receiveAction(TextInputAction.newline);
          await tester.pump();
          expect(controller.text, 'ship it\n', reason: '$mode');
          expect(sent, isEmpty, reason: '$mode');
        }
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.iOS,
      }),
    );
  });

  group('CloudyScrollFade', () {
    testWidgets('is public and fades a scroller outside the package', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          SizedBox(
            height: 200,
            child: CloudyScrollFade(
              axis: Axis.vertical,
              child: ListView(
                children: [
                  for (var i = 0; i < 30; i++)
                    SizedBox(height: 40, child: Text('Row $i')),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final render = tester.renderObject<RenderShaderMask>(
        find.byType(CloudyScrollFade),
      );
      final size = render.size;
      final bytes = await tester.runAsync(() async {
        final recorder = ui.PictureRecorder();
        Canvas(recorder).drawRect(
          Offset.zero & size,
          Paint()..shader = render.shaderCallback(Offset.zero & size),
        );
        final image = await recorder.endRecording().toImage(
          size.width.ceil(),
          size.height.ceil(),
        );
        final data = await image.toByteData();
        image.dispose();
        return data!;
      });
      int alpha(int y) =>
          bytes!.getUint8((y * size.width.ceil() + size.width ~/ 2) * 4 + 3);
      expect(alpha(1), greaterThanOrEqualTo(250), reason: 'at the start');
      expect(alpha(size.height.ceil() - 1), lessThan(40), reason: 'more below');
    });

    test('its dartdoc names its use and carries an example', () {
      final source = File('lib/src/scroll_fade.dart').readAsStringSync();
      final at = source.indexOf('class CloudyScrollFade ');
      final doc = source
          .substring(0, at)
          .split('\n')
          .reversed
          .skip(1)
          .takeWhile((l) => l.trimLeft().startsWith('///'))
          .toList()
          .reversed
          .join('\n');
      expect(doc, contains('initScrollFade'));
      expect(doc, contains('```dart'));
      expect(doc, contains('CloudyScrollFade('));
    });
  });
}
