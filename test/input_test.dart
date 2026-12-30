// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyInput: which ground it stands on, that every word in it reads there,
// what a finger, a mouse and a screen reader reach, and what a change from the
// app leaves alone. Its growing lines are in input_lines_test.dart, its
// keyboard in input_composer_test.dart.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/field_box.dart' show RenderCloudyFieldBox;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show TextInputFormatter;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/contrast.dart';
import 'helpers/hit_ring.dart';

Widget _app(
  Widget child, {
  Brightness brightness = Brightness.dark,
  TargetPlatform? platform,
  double scale = 1,
}) => MaterialApp(
  theme: buildCloudyTheme(brightness: brightness).copyWith(platform: platform),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: child!,
  ),
  home: Scaffold(
    body: Center(child: SizedBox(width: 320, child: child)),
  ),
);

Widget _inBlock(Widget child) =>
    CloudyBlock(children: [CloudyBlockRow(child: child)]);

Finder get _box => find.byKey(const ValueKey('cloudyInputBox'));

RenderCloudyFieldBox _ground(WidgetTester tester) =>
    tester.renderObject<RenderCloudyFieldBox>(_box);

TextEditingController _words(String text) {
  final words = TextEditingController(text: text);
  addTearDown(words.dispose);
  return words;
}

FocusNode _node() {
  final node = FocusNode();
  addTearDown(node.dispose);
  return node;
}

void main() {
  testWidgets('its words, its hint and its marks read on every ground it '
      'takes', (tester) async {
    for (final (brightness, p) in [
      (Brightness.dark, cloudyMocha),
      (Brightness.light, cloudyLatte),
    ]) {
      final grounds = <Color>{};
      for (final invalid in [false, true]) {
        for (final wrap in <Widget Function(Widget)>[(w) => w, _inBlock]) {
          await tester.pumpWidget(
            _app(
              wrap(
                CloudyInput(
                  placeholder: 'A name',
                  semanticLabel: 'Name',
                  invalid: invalid,
                ),
              ),
              brightness: brightness,
            ),
          );
          await tester.pumpAndSettle();
          grounds.add(_ground(tester).fill!);
          final field = tester.widget<TextField>(find.byType(TextField));
          for (final ink in [
            field.style!.color!,
            tester.widget<Text>(find.text('A name')).style!.color!,
          ]) {
            expect(
              contrastRatio(ink, _ground(tester).fill!),
              greaterThanOrEqualTo(4.5),
              reason: '$brightness $invalid $ink',
            );
          }
          expect(
            contrastRatio(p.text4, _ground(tester).fill!),
            greaterThanOrEqualTo(3),
          );
        }
      }
      expect(grounds, {p.surface1, p.track, p.dangerQuiet});
    }
  });

  testWidgets('its height is the same on every platform, low in a row, and a '
      'finger there still reaches 48 on Android and 44 on iOS', (tester) async {
    for (final platform in TargetPlatform.values) {
      await tester.pumpWidget(
        _app(
          _inBlock(const CloudyInput(semanticLabel: 'Field')),
          platform: platform,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(_box).height, 48, reason: platform.name);
    }
    var gains = 0;
    await expectPhoneRings(
      tester,
      build: () {
        final node = _node();
        node.addListener(() {
          if (node.hasFocus) gains++;
        });
        return SizedBox(
          width: 160,
          child: CloudyInput(
            focusNode: node,
            place: CloudyInputPlace.inRow,
            semanticLabel: 'Field',
          ),
        );
      },
      box: find.byType(CloudyInput),
      width: 160,
      count: () => gains,
    );
  });

  testWidgets('one line stands in the middle of its box at every text size, '
      'and none is cut', (tester) async {
    for (final scale in [1.0, 1.3, 2.0]) {
      for (final place in [CloudyInputPlace.alone, CloudyInputPlace.inRow]) {
        await tester.pumpWidget(
          _app(
            _inBlock(
              CloudyInput(
                controller: _words('desk'),
                semanticLabel: 'Desk',
                place: place,
              ),
            ),
            scale: scale,
          ),
        );
        await tester.pumpAndSettle();
        final ground = tester.getRect(_box);
        final line = tester.getRect(find.byType(EditableText));
        expect(
          line.center.dy,
          closeTo(ground.center.dy, 0.5),
          reason: '$scale $place',
        );
        expect(line.height, lessThan(ground.height), reason: '$scale $place');
      }
    }
  });

  testWidgets('a finger or a mouse on its edge or on its mark lands in the '
      'words; one on the control at its end leaves it the focus', (
    tester,
  ) async {
    final focus = _node();
    final words = _words('a draft');
    var pressed = 0;
    await tester.pumpWidget(
      _app(
        CloudyInput(
          controller: words,
          focusNode: focus,
          semanticLabel: 'Search',
          leading: const CloudyIcon(CloudyIcons.search),
          trailing: CloudyPressable(
            onPressed: () => pressed++,
            semanticLabel: 'Speak',
            child: const SizedBox.square(dimension: 40),
          ),
        ),
      ),
    );
    final box = tester.getRect(_box);
    for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
      for (final at in [
        box.topLeft + const Offset(1, 1),
        tester.getCenter(find.byType(CloudyIcon)),
        // Under the control, which is lower than the box.
        box.bottomRight - const Offset(26, 2),
      ]) {
        focus.unfocus();
        await tester.pump();
        await tester.tapAt(at, kind: kind);
        await tester.pump(const Duration(milliseconds: 400));
        expect(focus.hasFocus, isTrue, reason: '$kind $at');
      }
      await tester.tap(find.bySemanticsLabel('Speak'), kind: kind);
      await tester.pump(const Duration(milliseconds: 400));
      expect(focus.hasFocus, isTrue, reason: '$kind on the control');
    }
    expect(pressed, 2);
  });

  testWidgets('a screen reader hears its name, its words and that they are '
      'wrong, and the control at its end apart from it', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        CloudyInput(
          controller: _words('desk'),
          semanticLabel: 'Address',
          invalid: true,
          trailing: CloudyPressable(
            onPressed: () {},
            semanticLabel: 'Speak',
            child: const SizedBox.square(dimension: 40),
          ),
        ),
      ),
    );
    final data = tester
        .getSemantics(find.byType(EditableText))
        .getSemanticsData();
    expect(data.label, 'Address');
    expect(data.value, 'desk');
    expect(data.flagsCollection.isTextField, isTrue);
    expect(data.validationResult, SemanticsValidationResult.invalid);
    expect(
      tester.semantics.simulatedAccessibilityTraversal().map((n) => n.label),
      ['Address', 'Speak'],
    );
    handle.dispose();
  });

  testWidgets('a screen reader hears the hint of an empty field, never beside '
      'words, and one that is the name as well once', (tester) async {
    final handle = tester.ensureSemantics();
    for (final (name, empty) in [
      ('Address', 'Address\ndesk:8443'),
      ('desk:8443', 'desk:8443'),
    ]) {
      final words = _words('');
      await tester.pumpWidget(
        _app(
          CloudyInput(
            key: ValueKey(name),
            controller: words,
            semanticLabel: name,
            placeholder: 'desk:8443',
          ),
        ),
      );
      String label() => tester.getSemantics(find.byType(EditableText)).label;
      expect(label(), empty);
      words.text = 'my desk';
      await tester.pumpAndSettle();
      expect(label(), name);
      words.clear();
      await tester.pumpAndSettle();
      expect(label(), empty);
    }
    handle.dispose();
  });

  testWidgets('a field that is off takes no focus; one that is only read keeps '
      'its focus and selection while it changes', (tester) async {
    final focus = _node();
    final words = _words('a draft');
    Widget at({bool enabled = true, bool readOnly = false}) => _app(
      CloudyInput(
        controller: words,
        focusNode: focus,
        semanticLabel: 'Draft',
        enabled: enabled,
        readOnly: readOnly,
      ),
    );
    await tester.pumpWidget(at());
    await tester.showKeyboard(find.byType(EditableText));
    words.selection = const TextSelection(baseOffset: 2, extentOffset: 7);
    for (final readOnly in [true, false]) {
      await tester.pumpWidget(at(readOnly: readOnly));
      await tester.pump();
      expect(focus.hasFocus, isTrue);
      expect(
        words.selection,
        const TextSelection(baseOffset: 2, extentOffset: 7),
      );
    }
    await tester.pumpWidget(at(enabled: false));
    await tester.tap(_box, warnIfMissed: false);
    await tester.pump();
    expect(focus.hasFocus, isFalse);
    expect(words.text, 'a draft');
  });

  testWidgets('a number takes the number pad and what the app lets in', (
    tester,
  ) async {
    final words = _words('');
    await tester.pumpWidget(
      _app(
        CloudyInput(
          controller: words,
          semanticLabel: 'Number',
          variant: CloudyInputVariant.number,
          inputFormatters: [
            TextInputFormatter.withFunction(
              (old, now) => now.text.length > 3 ? old : now,
            ),
          ],
        ),
      ),
    );
    await tester.showKeyboard(find.byType(EditableText));
    expect(
      tester.testTextInput.setClientArgs!['inputType'],
      containsPair('name', 'TextInputType.number'),
    );
    await tester.enterText(find.byType(EditableText), '100');
    await tester.enterText(find.byType(EditableText), '1000');
    expect(words.text, '100');
  });

  testWidgets('a long line fades at the end that hides more of it', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        CloudyInput(
          controller: _words('a long name ' * 12),
          semanticLabel: 'Long',
        ),
      ),
    );
    await tester.pump();
    ShaderMaskLayer mask() => tester.layers.whereType<ShaderMaskLayer>().single;
    expect(mask().maskRect!.width, closeTo(320 - 24 + 4, 0.01));
    await tester.pumpWidget(
      _app(CloudyInput(controller: _words('short'), semanticLabel: 'Short')),
    );
    await tester.pump();
    expect(tester.layers.whereType<ShaderMaskLayer>(), isEmpty);
  });
}
