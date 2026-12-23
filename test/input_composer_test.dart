// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyInput's keyboard options and its composer: the platform text-input
// params pass through to the inner field; a multiline field with minLines or
// maxLines is one row as tall as the taller of the control height and the
// painted caret, growing a line per line of text up to its cap, then
// scrolls inside under the scroll-edge fade, its height
// following the controller's own text and caret in the frame they change;
// a multiline field with onSubmitted sends on the hardware Enter its
// submitOn names (iOS and the desktop; Android's Enter types a newline),
// never from a soft keyboard's Enter; a send action with onSubmitted keeps
// focus and the keyboard. CloudyScrollFade is public.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/os_flags.dart';
import 'helpers/spring_oracle.dart';

Finder _box() => find.byKey(const ValueKey('cloudyInputBox'));

Widget _app(
  Widget child, {
  TargetPlatform? platform,
  double scale = 1,
  double? lineHeight,
  bool reduce = false,
  TextDirection direction = TextDirection.ltr,
  double phase = 0,
}) {
  final theme = buildCloudyTheme();
  return MaterialApp(
    theme: platform == null ? theme : theme.copyWith(platform: platform),
    home: Scaffold(
      body: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(
                textScaler: TextScaler.linear(scale),
                disableAnimations: reduce,
              )
              .applyTextStyleOverrides(
                lineHeightScaleFactorOverride: lineHeight,
                letterSpacingOverride: null,
                wordSpacingOverride: null,
                paragraphSpacingOverride: null,
              ),
          child: Directionality(
            textDirection: direction,
            child: Center(
              child: Transform.translate(
                offset: Offset(0, phase),
                child: SizedBox(width: 320, child: child),
              ),
            ),
          ),
        ),
      ),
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

double _height(WidgetTester tester) => tester.getSize(_box()).height;

EditableText _editableText(WidgetTester tester) =>
    tester.widget<EditableText>(find.byType(EditableText));

RenderEditable _editable(WidgetTester tester) =>
    tester.state<EditableTextState>(find.byType(EditableText)).renderEditable;

ScrollPosition _inner(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(
        of: find.byType(EditableText),
        matching: find.byType(Scrollable),
      ),
    )
    .position;

/// The action key the platform's text input was last configured with.
String? _engineAction(WidgetTester tester) =>
    tester.testTextInput.setClientArgs?['inputAction'] as String?;

String _lines(int count) => List.filled(count, 'a').join('\n');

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

/// The caret as the field paints it: the SDK's own rect for the caret
/// (`RenderEditable.getLocalRectForCaret`, the rect the caret painter draws),
/// its top snapped to the device's pixel grid, mapped onto the screen.
Rect _paintedCaret(WidgetTester tester) {
  final editable = _editable(tester);
  final selection = editable.selection!;
  return MatrixUtils.transformRect(
    editable.getTransformTo(null),
    editable.getLocalRectForCaret(
      TextPosition(
        offset: selection.extentOffset,
        affinity: selection.affinity,
      ),
    ),
  );
}

/// The device pixel the painted caret snaps to.
double _snap(WidgetTester tester) => 1 / tester.view.devicePixelRatio;

/// The caret's text line on screen, from the SDK's own selection endpoint
/// (the line's bottom) and line height.
Rect _caretLine(WidgetTester tester) {
  final editable = _editable(tester);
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
  return MatrixUtils.transformRect(
    editable.getTransformTo(null),
    Rect.fromLTRB(
      point.dx,
      point.dy - editable.preferredLineHeight,
      point.dx + 1,
      point.dy,
    ),
  );
}

/// Whether the painted caret shows on this frame: within one device pixel of
/// the box (the paint snaps its top to the pixel grid), and its line inside
/// the editable's own scroll viewport, which keeps the text's line in view.
bool _caretShows(WidgetTester tester) {
  final caret = _paintedCaret(tester);
  final line = _caretLine(tester);
  final box = tester.getRect(_box());
  final editable = _editable(tester);
  final view = MatrixUtils.transformRect(
    editable.getTransformTo(null),
    Offset.zero & editable.size,
  );
  final snap = _snap(tester);
  return caret.top >= box.top - snap &&
      caret.bottom <= box.bottom + snap &&
      line.top >= view.top - 0.01 &&
      line.bottom <= view.bottom + 0.01;
}

/// The scroll-edge mask's alpha over the composer at [at], px from its top
/// (negative: from its bottom), read down its middle: 255 shows the text, 0
/// fades it out.
Future<List<int>> _fadeAlpha(WidgetTester tester, List<double> at) async {
  final render = tester.renderObject<RenderShaderMask>(
    find.descendant(
      of: find.byType(CloudyInput),
      matching: find.byType(ShaderMask),
    ),
  );
  final size = render.size;
  final w = size.width.ceil();
  final h = size.height.ceil();
  final bytes = await tester.runAsync(() async {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawRect(
      Offset.zero & size,
      Paint()..shader = render.shaderCallback(Offset.zero & size),
    );
    final image = await recorder.endRecording().toImage(w, h);
    final data = await image.toByteData();
    image.dispose();
    return data!;
  });
  return [
    for (final a in at)
      bytes!.getUint8((((a < 0 ? h + a : a).floor()) * w + w ~/ 2) * 4 + 3),
  ];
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
          _app(CloudyInput(key: ValueKey(variant), variant: variant)),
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

  group('lines', () {
    for (final (platform, ladder) in [
      (TargetPlatform.android, 36.0),
      (TargetPlatform.iOS, 36.0),
      (TargetPlatform.macOS, 36.0),
    ]) {
      testWidgets('${platform.name}: the empty composer is one control-height '
          "row, the text variant's", (tester) async {
        await tester.pumpWidget(_app(const CloudyInput(), platform: platform));
        expect(_height(tester), ladder);
        await tester.pumpWidget(
          _app(_composer(_controller(tester)), platform: platform),
        );
        await tester.pumpAndSettle();
        expect(_height(tester), ladder);
        expect(_editable(tester).preferredLineHeight, 22);
      }, variant: TargetPlatformVariant.only(platform));
    }

    testWidgets('a placeholder wider than the field keeps the empty composer '
        'one row', (tester) async {
      await tester.pumpWidget(
        _app(
          CloudyInput(
            controller: _controller(tester),
            variant: CloudyInputVariant.multiline,
            minLines: 1,
            maxLines: 6,
            placeholder: List.filled(40, 'note').join(' '),
          ),
          platform: TargetPlatform.android,
        ),
      );
      expect(_height(tester), 36);
    });

    // The row holds the caret's whole painted height: on Apple the line plus
    // 2 (45 at 2.0x, 67 at 3.0x, the line 43 and 65), and on every other
    // platform the line tall caret centred on the strut's full box, so the
    // row holds the strut too: the 36px row grows to 43.4 at 2.0x and 65.1
    // at 3.0x.
    for (final (device, theme, scale, line, row) in [
      (TargetPlatform.android, TargetPlatform.android, 2.0, 43.0, 43.4),
      (TargetPlatform.android, TargetPlatform.macOS, 2.0, 43.0, 43.4),
      (TargetPlatform.android, TargetPlatform.linux, 2.0, 43.0, 43.4),
      (TargetPlatform.android, TargetPlatform.windows, 2.0, 43.0, 43.4),
      (TargetPlatform.linux, TargetPlatform.linux, 2.0, 43.0, 43.4),
      (TargetPlatform.windows, TargetPlatform.windows, 2.0, 43.0, 43.4),
      (TargetPlatform.iOS, TargetPlatform.iOS, 2.0, 43.0, 45.0),
      (TargetPlatform.macOS, TargetPlatform.macOS, 2.0, 43.0, 45.0),
      (TargetPlatform.android, TargetPlatform.android, 3.0, 65.0, 65.1),
      (TargetPlatform.android, TargetPlatform.macOS, 3.0, 65.0, 65.1),
      (TargetPlatform.linux, TargetPlatform.linux, 3.0, 65.0, 65.1),
      (TargetPlatform.windows, TargetPlatform.windows, 3.0, 65.0, 65.1),
      (TargetPlatform.iOS, TargetPlatform.iOS, 3.0, 65.0, 67.0),
      (TargetPlatform.macOS, TargetPlatform.macOS, 3.0, 65.0, 67.0),
    ]) {
      final where = device == theme
          ? device.name
          : '${device.name} under a ${theme.name} theme';
      testWidgets('$where at ${scale}x: the empty row is $row and holds the '
          "caret's painted height", (tester) async {
        await tester.pumpWidget(
          _app(_composer(_controller(tester)), platform: theme, scale: scale),
        );
        await tester.pumpAndSettle();
        expect(_editable(tester).preferredLineHeight, line);
        expect(_height(tester), moreOrLessEquals(row, epsilon: 0.001));
        await tester.showKeyboard(find.byType(EditableText));
        await tester.pumpAndSettle();
        final box = tester.getRect(_box());
        final caret = _paintedCaret(tester);
        final snap = _snap(tester);
        expect(caret.height, lessThanOrEqualTo(row), reason: 'the row');
        expect(caret.top, greaterThanOrEqualTo(box.top - snap));
        expect(caret.bottom, lessThanOrEqualTo(box.bottom + snap));
      }, variant: TargetPlatformVariant.only(device));
    }

    // The reader's line-height override sets the line the composer measures:
    // 14px of body text at 2.0 is a 28px line in the row, at 4.0 a 56px line
    // whose strut rounds a hair past it, and on Apple the row holds the
    // caret past the line.
    for (final (platform, lineHeight, line, row) in [
      (TargetPlatform.android, 2.0, 28.0, 36.0),
      (TargetPlatform.android, 4.0, 56.0, 56.0),
      (TargetPlatform.macOS, 2.0, 28.0, 36.0),
      (TargetPlatform.macOS, 4.0, 56.0, 58.0),
    ]) {
      testWidgets('${platform.name}, a reader line height of $lineHeight: a '
          '$line line in a $row row', (tester) async {
        await tester.pumpWidget(
          _app(
            _composer(_controller(tester)),
            platform: platform,
            lineHeight: lineHeight,
          ),
        );
        await tester.pumpAndSettle();
        expect(_editable(tester).preferredLineHeight, line);
        expect(_height(tester), moreOrLessEquals(row, epsilon: 0.001));
      }, variant: TargetPlatformVariant.only(platform));
    }

    testWidgets('it grows a line per line of text up to maxLines, then '
        'scrolls inside under the fade', (tester) async {
      final controller = _controller(tester);
      await tester.pumpWidget(
        _app(_composer(controller), platform: TargetPlatform.android),
      );
      await tester.showKeyboard(find.byType(EditableText));
      for (var n = 1; n <= 10; n++) {
        _type(tester, _lines(n));
        await tester.pumpAndSettle();
        final rows = n < 6 ? n : 6;
        expect(_height(tester), 36 + 22.0 * (rows - 1), reason: '$n lines');
      }
      final inner = _inner(tester);
      expect(inner.maxScrollExtent, 4 * 22.0);
      expect(inner.pixels, inner.maxScrollExtent);
      expect(_caretShows(tester), isTrue);
      // More above the caret's line: the top fades, the bottom does not.
      final alpha = await _fadeAlpha(tester, [0, 29, -39, -1]);
      expect(alpha[0], lessThan(40), reason: 'the top edge fades');
      expect(alpha[1], lessThan(245), reason: '29.5px in is in the window');
      expect(alpha[2], greaterThanOrEqualTo(250));
      expect(alpha[3], greaterThanOrEqualTo(250), reason: 'nothing below');
    });

    testWidgets("past the cap a reader's own scroll holds until the caret "
        'moves, which brings its line in clear of the fade', (tester) async {
      final controller = _controller(tester, _lines(10));
      Widget composer(double scale) => _app(
        _composer(controller),
        platform: TargetPlatform.android,
        scale: scale,
      );
      await tester.pumpWidget(composer(1));
      await tester.showKeyboard(find.byType(EditableText));
      controller.selection = const TextSelection.collapsed(offset: 19);
      await tester.pumpAndSettle();
      final inner = _inner(tester);
      expect(inner.pixels, 4 * 22.0);
      inner.jumpTo(0);
      await tester.pump();
      // A rebuild and a text-scale change move no caret: the scroll holds.
      await tester.pumpWidget(composer(1));
      expect(inner.pixels, 0);
      await tester.pumpWidget(composer(1.3));
      await tester.pumpAndSettle();
      expect(inner.pixels, 0);
      await tester.pumpWidget(composer(1));
      await tester.pumpAndSettle();
      inner.jumpTo(inner.maxScrollExtent);
      await tester.pump();
      // The fifth line's start sits at the viewport's top edge: the caret
      // there brings the line one fade length down, on its frame.
      controller.selection = const TextSelection.collapsed(offset: 8);
      await tester.pump();
      expect(inner.pixels, 4 * 22.0 - CloudySpace.s8);
      expect(_caretShows(tester), isTrue);
    });

    testWidgets('on a desktop platform the composer keeps its line 24 down', (
      tester,
    ) async {
      final controller = _controller(tester, _lines(10));
      await tester.pumpWidget(
        _app(_composer(controller), platform: TargetPlatform.macOS),
      );
      await tester.showKeyboard(find.byType(EditableText));
      controller.selection = const TextSelection.collapsed(offset: 19);
      await tester.pumpAndSettle();
      final inner = _inner(tester);
      expect(inner.pixels, 4 * 22.0);
      inner.jumpTo(inner.maxScrollExtent);
      await tester.pump();
      controller.selection = const TextSelection.collapsed(offset: 8);
      await tester.pump();
      expect(inner.pixels, 4 * 22.0 - CloudySpace.s6);
      expect(_caretShows(tester), isTrue);
    });

    testWidgets('on a desktop platform the composer fades over 24', (
      tester,
    ) async {
      final controller = _controller(tester, _lines(10));
      await tester.pumpWidget(
        _app(_composer(controller), platform: TargetPlatform.macOS),
      );
      await tester.pump();
      final alpha = await _fadeAlpha(tester, [0, 20, -27, -14, -1]);
      expect(alpha[0], greaterThanOrEqualTo(250), reason: 'top closed');
      expect(alpha[1], greaterThanOrEqualTo(250), reason: 'top closed');
      expect(alpha[2], greaterThanOrEqualTo(250), reason: 'past 24px');
      expect(alpha[3], closeTo((255 * 13.5 / 24).round(), 6));
      expect(alpha[4], lessThan(40), reason: 'bottom edge clear');
    });

    testWidgets("a selection's line is the one it ends on: a forwards "
        'selection reveals its extent, not its start', (tester) async {
      final controller = _controller(tester, _lines(10));
      await tester.pumpWidget(
        _app(_composer(controller), platform: TargetPlatform.android),
      );
      await tester.showKeyboard(find.byType(EditableText));
      await tester.pumpAndSettle();
      final inner = _inner(tester)..jumpTo(0);
      await tester.pump();
      // Forwards [8,19): both ends show, so only the extent's reveal (the
      // last line) reaches the end of the scroll; the start's (line 5, at
      // rest inside the viewport) moves it 2px at most.
      controller.selection = const TextSelection(
        baseOffset: 8,
        extentOffset: 19,
      );
      await tester.pump();
      expect(inner.pixels, inner.maxScrollExtent);
      expect(_caretShows(tester), isTrue);
    });

    testWidgets('a growing field crops to the caret its selection ends on', (
      tester,
    ) async {
      final controller = _controller(tester, 'a');
      await tester.pumpWidget(
        _app(_composer(controller), platform: TargetPlatform.android),
      );
      await tester.showKeyboard(find.byType(EditableText));
      await tester.pumpAndSettle();
      // Line 1 to line 10 in one edit: the box crops to the caret's line
      // while it grows, and that caret is the selection's extent.
      controller.value = TextEditingValue(
        text: _lines(10),
        selection: const TextSelection(baseOffset: 0, extentOffset: 19),
      );
      await tester.pump();
      final hidden = <String>[];
      for (var ms = 0; ms <= 64; ms += 4) {
        if (ms > 0) await tester.pump(const Duration(milliseconds: 4));
        if (!_caretShows(tester)) hidden.add('+${ms}ms');
      }
      expect(hidden, isEmpty);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('minLines over one and maxLines alone rest at that many rows', (
      tester,
    ) async {
      for (final (min, max, rows) in [(3, null, 3), (null, 4, 4), (2, 5, 2)]) {
        await tester.pumpWidget(
          _app(
            CloudyInput(
              key: ValueKey((min, max)),
              variant: CloudyInputVariant.multiline,
              minLines: min,
              maxLines: max,
            ),
            platform: TargetPlatform.android,
          ),
        );
        expect(_height(tester), 36 + 22.0 * (rows - 1), reason: '$min $max');
      }
    });

    testWidgets('unset, multiline keeps its 80px minimum and no line cap', (
      tester,
    ) async {
      final controller = _controller(tester);
      await tester.pumpWidget(
        _app(
          CloudyInput(
            controller: controller,
            variant: CloudyInputVariant.multiline,
          ),
          platform: TargetPlatform.android,
        ),
      );
      expect(_height(tester), 80);
      expect(_editableText(tester).maxLines, isNull);
      expect(_editableText(tester).minLines, isNull);
      expect(
        find.descendant(
          of: find.byType(CloudyInput),
          matching: find.byType(ShaderMask),
        ),
        findsNothing,
      );
    });

    testWidgets('another variant refuses minLines and maxLines, naming each '
        'refused one once', (tester) async {
      Future<String?> report(CloudyInput input) async {
        await tester.pumpWidget(_app(input));
        final error = tester.takeException();
        return error == null ? null : (error as FlutterError).toString();
      }

      final min = await report(
        const CloudyInput(key: ValueKey(1), minLines: 2),
      );
      expect(min, contains('minLines'));
      expect(min, isNot(contains('maxLines')));
      expect(_editableText(tester).maxLines, 1);
      final max = await report(
        const CloudyInput(
          key: ValueKey(2),
          variant: CloudyInputVariant.number,
          maxLines: 3,
        ),
      );
      expect(max, contains('maxLines'));
      expect(max, isNot(contains('minLines')));
      expect(_editableText(tester).maxLines, 1);
      final both = await report(
        const CloudyInput(key: ValueKey(3), minLines: 1, maxLines: 6),
      );
      expect(both, contains('minLines'));
      expect(both, contains('maxLines'));
      // The same refusal reports once.
      expect(
        await report(
          const CloudyInput(key: ValueKey(3), minLines: 1, maxLines: 6),
        ),
        isNull,
      );
    });
  });

  // The row holds the painted caret's height, but the SDK centres that caret
  // on the strut's full box, which rounds to a different figure than the line
  // box the field lays out. The row and the caret's ends sit on the box's
  // edges; the paint then snaps its top to the device's pixel grid, so over
  // the layout phases an app can put the composer at, the caret stays within
  // one device pixel of the box on every device and theme pair: the row's
  // ladder is the theme's, the caret's height the device's.
  group('the empty row at rest over layout phases', () {
    for (final device in [
      TargetPlatform.android,
      TargetPlatform.iOS,
      TargetPlatform.macOS,
      TargetPlatform.linux,
      TargetPlatform.windows,
    ]) {
      for (final theme in [
        TargetPlatform.android,
        TargetPlatform.iOS,
        TargetPlatform.macOS,
        TargetPlatform.linux,
        TargetPlatform.windows,
      ]) {
        testWidgets('${device.name} under a ${theme.name} theme: the painted '
            'caret stays within one device pixel of the box at 1.0, 2.0 and '
            '3.0x', (tester) async {
          final controller = _controller(tester);
          for (final scale in [1.0, 2.0, 3.0]) {
            for (var i = 0; i <= 20; i++) {
              final phase = i * 0.05;
              await tester.pumpWidget(
                _app(
                  _composer(controller),
                  platform: theme,
                  scale: scale,
                  phase: phase,
                ),
              );
              await tester.showKeyboard(find.byType(EditableText));
              await tester.pumpAndSettle();
              final box = tester.getRect(_box());
              final caret = _paintedCaret(tester);
              final snap = _snap(tester);
              expect(
                caret.top,
                greaterThanOrEqualTo(box.top - snap),
                reason: '${scale}x phase $phase: the caret top',
              );
              expect(
                caret.bottom,
                lessThanOrEqualTo(box.bottom + snap),
                reason: '${scale}x phase $phase: the caret bottom',
              );
              expect(
                caret.height,
                lessThanOrEqualTo(_height(tester)),
                reason: '${scale}x phase $phase: the row holds the caret',
              );
            }
          }
        }, variant: TargetPlatformVariant.only(device));
      }
    }
  });

  group('the height follows the text', () {
    Future<TextEditingController> grown(
      WidgetTester tester, {
      required TargetPlatform platform,
      bool reduce = false,
    }) async {
      final controller = _controller(tester, 'a');
      await tester.pumpWidget(
        _app(_composer(controller), platform: platform, reduce: reduce),
      );
      await tester.showKeyboard(find.byType(EditableText));
      await tester.pumpAndSettle();
      expect(_height(tester), 36);
      _type(tester, 'a\na');
      await tester.pump();
      return controller;
    }

    testWidgets('Android: a newline grows the box on the default spring', (
      tester,
    ) async {
      await grown(tester, platform: TargetPlatform.android);
      expect(_height(tester), 36, reason: 'the edit frame starts the move');
      expect(_caretShows(tester), isTrue);
      await tester.pump(const Duration(milliseconds: 60));
      expect(
        _height(tester),
        moreOrLessEquals(
          springLerp(m3Default, 36, 58, const Duration(milliseconds: 60)),
          epsilon: 0.05,
        ),
      );
      expect(_caretShows(tester), isTrue);
      await tester.pumpAndSettle();
      expect(_height(tester), 58);
    });

    testWidgets('macOS: a newline grows the box on the standard cubic over '
        '260ms', (tester) async {
      await grown(tester, platform: TargetPlatform.macOS);
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        _height(tester),
        moreOrLessEquals(
          36 + 22 * webStandard.transform(100 / 260),
          epsilon: 0.05,
        ),
      );
      await tester.pumpAndSettle();
      expect(_height(tester), 58);
    });

    testWidgets('a move of exactly one 12px line takes the far curve, never '
        'near', (tester) async {
      // The near/far boundary is the travel itself: a 12px line is not
      // under 12px.
      final controller = _controller(tester);
      await tester.pumpWidget(
        _app(
          _composer(controller),
          platform: TargetPlatform.macOS,
          lineHeight: 12 / 14,
        ),
      );
      await tester.showKeyboard(find.byType(EditableText));
      await tester.pumpAndSettle();
      expect(_editable(tester).preferredLineHeight, 12);
      expect(_height(tester), 36);
      _type(tester, 'a\na');
      await tester.pump();
      expect(_height(tester), 36, reason: 'the edit frame starts the move');
      await tester.pump(const Duration(milliseconds: 200));
      expect(
        _height(tester),
        moreOrLessEquals(36 + 12 * webStandard.transform(200 / 260)),
        reason: 'the far curve at 200ms; a near move finished at 180ms',
      );
      await tester.pumpAndSettle();
      expect(_height(tester), 48);
    });

    testWidgets('a move of one 11px line takes the near curve', (tester) async {
      // Under 12px of travel is a near move.
      final controller = _controller(tester);
      await tester.pumpWidget(
        _app(
          _composer(controller),
          platform: TargetPlatform.macOS,
          lineHeight: 11 / 14,
        ),
      );
      await tester.showKeyboard(find.byType(EditableText));
      await tester.pumpAndSettle();
      expect(_editable(tester).preferredLineHeight, 11);
      expect(_height(tester), 36);
      _type(tester, 'a\na');
      await tester.pump();
      expect(_height(tester), 36, reason: 'the edit frame starts the move');
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        _height(tester),
        moreOrLessEquals(36 + 11 * webStandard.transform(100 / 180)),
        reason: 'the near curve at 100ms; the far clock is still behind it',
      );
      await tester.pumpAndSettle();
      expect(_height(tester), 47);
    });

    testWidgets('reduced motion lands the new height on the edit frame', (
      tester,
    ) async {
      await grown(tester, platform: TargetPlatform.android, reduce: true);
      expect(_height(tester), 58);
      await tester.pump(const Duration(milliseconds: 16));
      expect(_height(tester), 58);
    });

    testWidgets('forced motion under the OS remove-animations flag keeps the '
        "move's whole clock", (tester) async {
      osRemoveAnimations(tester);
      await grown(tester, platform: TargetPlatform.android);
      await tester.pump(const Duration(milliseconds: 60));
      expect(
        _height(tester),
        moreOrLessEquals(
          springLerp(m3Default, 36, 58, const Duration(milliseconds: 60)),
          epsilon: 0.05,
        ),
      );
    });

    testWidgets('dry layout and intrinsics equal the laid-out box at rest and '
        'mid-move', (tester) async {
      await grown(tester, platform: TargetPlatform.android);
      void same(String when) {
        final box = tester.renderObject<RenderBox>(_box());
        expect(box.getDryLayout(box.constraints), box.size, reason: when);
        expect(
          box.getMinIntrinsicHeight(box.size.width),
          box.size.height,
          reason: when,
        );
        expect(
          box.getMaxIntrinsicHeight(box.size.width),
          box.size.height,
          reason: when,
        );
      }

      await tester.pump(const Duration(milliseconds: 40));
      expect(_height(tester), isNot(58));
      same('mid-move');
      await tester.pumpAndSettle();
      same('at rest');
    });

    // Each newline lands 32ms after the last, so the box is still moving
    // toward the previous height when the next one, and the ones past the
    // cap, arrive.
    for (final (name, device, theme, scale, reduce, direction, ladder, line)
        in [
          (
            'Android',
            TargetPlatform.android,
            TargetPlatform.android,
            1.0,
            false,
            TextDirection.ltr,
            36.0,
            22.0,
          ),
          (
            'Android 2.0x',
            TargetPlatform.android,
            TargetPlatform.android,
            2.0,
            false,
            TextDirection.ltr,
            43.4,
            43.0,
          ),
          (
            'Android 3.0x',
            TargetPlatform.android,
            TargetPlatform.android,
            3.0,
            false,
            TextDirection.ltr,
            65.1,
            65.0,
          ),
          (
            'Android under a macOS theme 2.0x',
            TargetPlatform.android,
            TargetPlatform.macOS,
            2.0,
            false,
            TextDirection.ltr,
            43.4,
            43.0,
          ),
          (
            'Android under a linux theme 2.0x',
            TargetPlatform.android,
            TargetPlatform.linux,
            2.0,
            false,
            TextDirection.ltr,
            43.4,
            43.0,
          ),
          (
            'Android under a windows theme 2.0x',
            TargetPlatform.android,
            TargetPlatform.windows,
            2.0,
            false,
            TextDirection.ltr,
            43.4,
            43.0,
          ),
          (
            'Android under a macOS theme 3.0x',
            TargetPlatform.android,
            TargetPlatform.macOS,
            3.0,
            false,
            TextDirection.ltr,
            65.1,
            65.0,
          ),
          (
            'linux 2.0x',
            TargetPlatform.linux,
            TargetPlatform.linux,
            2.0,
            false,
            TextDirection.ltr,
            43.4,
            43.0,
          ),
          (
            'windows 2.0x',
            TargetPlatform.windows,
            TargetPlatform.windows,
            2.0,
            false,
            TextDirection.ltr,
            43.4,
            43.0,
          ),
          (
            'iOS',
            TargetPlatform.iOS,
            TargetPlatform.iOS,
            1.0,
            false,
            TextDirection.ltr,
            36.0,
            22.0,
          ),
          (
            'iOS 2.0x',
            TargetPlatform.iOS,
            TargetPlatform.iOS,
            2.0,
            false,
            TextDirection.ltr,
            45.0,
            43.0,
          ),
          (
            'iOS 3.0x',
            TargetPlatform.iOS,
            TargetPlatform.iOS,
            3.0,
            false,
            TextDirection.ltr,
            67.0,
            65.0,
          ),
          (
            'macOS',
            TargetPlatform.macOS,
            TargetPlatform.macOS,
            1.0,
            false,
            TextDirection.ltr,
            36.0,
            22.0,
          ),
          (
            'macOS 2.0x',
            TargetPlatform.macOS,
            TargetPlatform.macOS,
            2.0,
            false,
            TextDirection.ltr,
            45.0,
            43.0,
          ),
          (
            'macOS 3.0x',
            TargetPlatform.macOS,
            TargetPlatform.macOS,
            3.0,
            false,
            TextDirection.ltr,
            67.0,
            65.0,
          ),
          (
            'reduced motion',
            TargetPlatform.android,
            TargetPlatform.android,
            1.0,
            true,
            TextDirection.ltr,
            36.0,
            22.0,
          ),
          (
            'Android RTL',
            TargetPlatform.android,
            TargetPlatform.android,
            1.0,
            false,
            TextDirection.rtl,
            36.0,
            22.0,
          ),
        ]) {
      testWidgets('$name: newlines typed past the cap while the box grows, '
          'and deleted again, never hide the caret', (tester) async {
        final controller = _controller(tester, 'a');
        await tester.pumpWidget(
          _app(
            _composer(controller),
            platform: theme,
            scale: scale,
            reduce: reduce,
            direction: direction,
          ),
        );
        await tester.showKeyboard(find.byType(EditableText));
        await tester.pumpAndSettle();
        final hidden = <String>[];
        final heights = <double>{};
        void look(String when) {
          if (!_caretShows(tester)) hidden.add(when);
          heights.add(_height(tester));
        }

        Future<void> step(String text, String name) async {
          _type(tester, text);
          await tester.pump();
          look('$name, edit frame');
          for (var ms = 4; ms <= 32; ms += 4) {
            await tester.pump(const Duration(milliseconds: 4));
            look('$name, +${ms}ms');
          }
        }

        for (var n = 2; n <= 9; n++) {
          await step(_lines(n), 'line $n');
        }
        for (var i = 0; i < 150; i++) {
          await tester.pump(const Duration(milliseconds: 4));
          look('settling past the cap, frame $i');
        }
        expect(
          _height(tester),
          moreOrLessEquals(ladder + 5 * line, epsilon: 0.001),
          reason: 'at the cap',
        );
        for (var n = 8; n >= 1; n--) {
          await step(_lines(n), 'down to $n');
        }
        for (var i = 0; i < 150; i++) {
          await tester.pump(const Duration(milliseconds: 4));
          look('settling back, frame $i');
        }
        expect(_height(tester), moreOrLessEquals(ladder, epsilon: 0.001));
        expect(hidden, isEmpty);
        final rests = {for (var k = 0; k < 6; k++) ladder + k * line};
        if (reduce) {
          expect(heights.difference(rests), isEmpty, reason: 'snaps only');
        } else {
          expect(
            heights.difference(rests).length,
            greaterThan(10),
            reason: 'the height moves through the frames between rests',
          );
        }
      }, variant: TargetPlatformVariant.only(device));
    }
  });

  group('a mount and an outside change', () {
    for (final (name, text, min, max, rows) in [
      ('a three-line draft', _lines(3), 1, 6, 3),
      ('minLines 3', '', 3, 6, 3),
      ('maxLines alone', '', null, 4, 4),
    ]) {
      testWidgets('a composer mounted with $name lays out at its content on '
          'its first frame and plays nothing', (tester) async {
        await tester.pumpWidget(
          _app(
            _composer(_controller(tester, text), minLines: min, maxLines: max),
            platform: TargetPlatform.android,
          ),
        );
        expect(_height(tester), 36 + 22.0 * (rows - 1));
        expect(tester.hasRunningAnimations, isFalse);
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          expect(_height(tester), 36 + 22.0 * (rows - 1));
        }
      });
    }

    testWidgets('a controller swapped for one with more lines lands at once', (
      tester,
    ) async {
      final first = _controller(tester, 'a');
      final second = _controller(tester, _lines(4));
      await tester.pumpWidget(
        _app(_composer(first), platform: TargetPlatform.android),
      );
      await tester.pumpWidget(
        _app(_composer(second), platform: TargetPlatform.android),
      );
      expect(_height(tester), 36 + 3 * 22.0);
      expect(tester.hasRunningAnimations, isFalse);
      // The old controller drives nothing now.
      first.text = _lines(6);
      await tester.pump();
      expect(_height(tester), 36 + 3 * 22.0);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets("an app's own edit moves the height as a user's does", (
      tester,
    ) async {
      final controller = _controller(tester, 'a');
      await tester.pumpWidget(
        _app(_composer(controller), platform: TargetPlatform.android),
      );
      controller.text = _lines(3);
      await tester.pump();
      expect(_height(tester), 36);
      await tester.pump(const Duration(milliseconds: 60));
      expect(
        _height(tester),
        moreOrLessEquals(
          springLerp(m3Default, 36, 80, const Duration(milliseconds: 60)),
          epsilon: 0.05,
        ),
      );
      await tester.pumpAndSettle();
      expect(_height(tester), 80);
    });

    testWidgets('a field turned into a composer keeps its text and focus and '
        'lands at its draft', (tester) async {
      final controller = _controller(tester, _lines(3));
      final node = FocusNode();
      addTearDown(node.dispose);
      Widget field({required bool composer}) => _app(
        CloudyInput(
          controller: controller,
          focusNode: node,
          variant: CloudyInputVariant.multiline,
          minLines: composer ? 1 : null,
          maxLines: composer ? 6 : null,
        ),
        platform: TargetPlatform.android,
      );
      await tester.pumpWidget(field(composer: false));
      node.requestFocus();
      await tester.pump();
      await tester.pumpWidget(field(composer: true));
      await tester.pump();
      expect(_height(tester), 80);
      await tester.pump(const Duration(milliseconds: 16));
      expect(_height(tester), 80, reason: 'no move plays');
      expect(node.hasFocus, isTrue);
      expect(controller.text, _lines(3));
    });
  });

  group('a paste and a clear', () {
    for (final (device, theme, scale, line) in [
      (TargetPlatform.android, TargetPlatform.android, 1.0, 22.0),
      (TargetPlatform.android, TargetPlatform.android, 2.0, 43.0),
      (TargetPlatform.android, TargetPlatform.android, 3.0, 65.0),
      (TargetPlatform.android, TargetPlatform.macOS, 2.0, 43.0),
      (TargetPlatform.android, TargetPlatform.linux, 2.0, 43.0),
      (TargetPlatform.android, TargetPlatform.windows, 2.0, 43.0),
      (TargetPlatform.android, TargetPlatform.macOS, 3.0, 65.0),
      (TargetPlatform.linux, TargetPlatform.linux, 2.0, 43.0),
      (TargetPlatform.windows, TargetPlatform.windows, 2.0, 43.0),
      (TargetPlatform.iOS, TargetPlatform.iOS, 1.0, 22.0),
      (TargetPlatform.iOS, TargetPlatform.iOS, 2.0, 43.0),
      (TargetPlatform.iOS, TargetPlatform.iOS, 3.0, 65.0),
      (TargetPlatform.macOS, TargetPlatform.macOS, 1.0, 22.0),
      (TargetPlatform.macOS, TargetPlatform.macOS, 2.0, 43.0),
      (TargetPlatform.macOS, TargetPlatform.macOS, 3.0, 65.0),
    ]) {
      final where = device == theme
          ? device.name
          : '${device.name} under a ${theme.name} theme';
      testWidgets('$where at ${scale}x: a 10-line paste and a clear show the '
          'whole caret from their first frame', (tester) async {
        final controller = _controller(tester);
        await tester.pumpWidget(
          _app(_composer(controller), platform: theme, scale: scale),
        );
        await tester.showKeyboard(find.byType(EditableText));
        await tester.pumpAndSettle();
        expect(_editable(tester).preferredLineHeight, line);
        final rest = _height(tester);
        _type(tester, _lines(10));
        await tester.pump();
        expect(_height(tester), rest, reason: 'the move starts here');
        expect(_caretShows(tester), isTrue, reason: 'the paste frame');
        // The longest move here, the Android default spring, settles in
        // under 480ms.
        for (var ms = 4; ms <= 600; ms += 4) {
          await tester.pump(const Duration(milliseconds: 4));
          expect(_caretShows(tester), isTrue, reason: '+${ms}ms');
        }
        expect(
          _height(tester),
          moreOrLessEquals(rest + 5 * line, epsilon: 0.001),
        );
        // A user's clear, then the app's own after a refill.
        _type(tester, '');
        await tester.pump();
        expect(
          _height(tester),
          moreOrLessEquals(rest + 5 * line, epsilon: 0.001),
        );
        expect(_caretShows(tester), isTrue, reason: 'the clear frame');
        await tester.pumpAndSettle();
        expect(_height(tester), moreOrLessEquals(rest, epsilon: 0.001));
        _type(tester, _lines(10));
        await tester.pumpAndSettle();
        controller.clear();
        await tester.pump();
        expect(_caretShows(tester), isTrue, reason: "the app's clear frame");
        await tester.pumpAndSettle();
        expect(_height(tester), moreOrLessEquals(rest, epsilon: 0.001));
      }, variant: TargetPlatformVariant.only(device));
    }
  });

  // The paint snaps the caret's top to the device's pixel grid, so a frame's
  // overhang depends on where the composer sits; a move is sampled at the
  // phases an app can put it at, not only at rest.
  group('a move over layout phases', () {
    for (final phase in [0.05, 0.15, 0.25, 0.35, 0.45]) {
      testWidgets('iOS at 2.0x, phase $phase: a 10-line paste keeps the '
          'painted caret in the box', (tester) async {
        final controller = _controller(tester);
        await tester.pumpWidget(
          _app(
            _composer(controller),
            platform: TargetPlatform.iOS,
            scale: 2,
            phase: phase,
          ),
        );
        await tester.showKeyboard(find.byType(EditableText));
        await tester.pumpAndSettle();
        _type(tester, _lines(10));
        await tester.pump();
        final hidden = <String>[];
        for (var ms = 0; ms <= 600; ms += 4) {
          if (ms > 0) await tester.pump(const Duration(milliseconds: 4));
          if (!_caretShows(tester)) hidden.add('+${ms}ms');
        }
        expect(hidden, isEmpty);
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
    }
  });

  // The box paints its field above its own top while a move runs; the tap
  // path and the baseline it reports follow the shifted paint.
  group('the box crops its field mid-move', () {
    Future<TextEditingController> cropped(
      WidgetTester tester, {
      int lines = 10,
      int caret = 19,
    }) async {
      final controller = _controller(tester, 'a');
      await tester.pumpWidget(
        _app(_composer(controller), platform: TargetPlatform.android),
      );
      await tester.showKeyboard(find.byType(EditableText));
      await tester.pumpAndSettle();
      controller.value = TextEditingValue(
        text: _lines(lines),
        selection: TextSelection.collapsed(offset: caret),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      return controller;
    }

    testWidgets('a tap lands on the line it points at', (tester) async {
      final controller = await cropped(tester);
      final box = tester.getRect(_box());
      final editable = _editable(tester);
      final field = MatrixUtils.transformRect(
        editable.getTransformTo(null),
        Offset.zero & editable.size,
      );
      expect(
        box.top - field.top,
        greaterThan(22),
        reason: 'the field is cropped',
      );
      // The content y under the tap, the box's crop and the field's own
      // scroll both included.
      final contentY = box.top + 4 - field.top + _inner(tester).pixels;
      final expected = (contentY / 22).floor();
      await tester.tapAt(Offset(box.left + 20, box.top + 4));
      await tester.pump();
      expect(
        (controller.selection.baseOffset - 1) ~/ 2,
        expected,
        reason: 'a tap at $contentY lands on line $expected',
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets("a tap's hit path reaches the field under the crop", (
      tester,
    ) async {
      await cropped(tester);
      final box = tester.getRect(_box());
      final editable = _editable(tester);
      final hit = tester.hitTestOnBinding(Offset(box.left + 20, box.top + 4));
      expect(
        hit.path.map((entry) => entry.target),
        contains(editable),
        reason: 'the crop offset puts the field under the tap',
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('a baseline-aligned parent reads the shifted paint', (
      tester,
    ) async {
      await cropped(tester, lines: 3, caret: 5);
      final box = tester.renderObject<RenderBox>(_box());
      final editable = _editable(tester);
      // A baseline belongs to a layout or an intrinsic pass; read it as the
      // framework's own intrinsic probes do.
      final checking = RenderObject.debugCheckingIntrinsics;
      RenderObject.debugCheckingIntrinsics = true;
      final double painted;
      final double? reported;
      try {
        painted =
            editable.getDistanceToBaseline(
              TextBaseline.alphabetic,
              onlyReal: true,
            )! +
            (editable.localToGlobal(Offset.zero).dy -
                box.localToGlobal(Offset.zero).dy);
        reported = box.getDistanceToBaseline(
          TextBaseline.alphabetic,
          onlyReal: true,
        );
      } finally {
        RenderObject.debugCheckingIntrinsics = checking;
      }
      expect(reported, moreOrLessEquals(painted, epsilon: 0.01));
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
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
        find.byType(ShaderMask),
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
