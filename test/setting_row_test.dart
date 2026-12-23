// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySettingRow / CloudySettingsCard behaviour pins against the web's
// "---- Setting rows ----" block as Chrome paints it (a 480px card: rows pad
// 16/20, label 18.2 + gap 4 + description 18.6, row 72.78 tall, the control
// 24px past the text; under 768px the three stack 12px apart): the flush card,
// the dividers, the edge rows' corners, hover, disabled, the toggle row as one
// target, the stacked form and the coarse floor.
import 'dart:ui' show Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/setting_row.dart' show CloudySettingControlScope;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/hit_ring.dart';
import 'helpers/setting_row_samples.dart';

const _label = 'Auto-scale instances';
const _desc = 'Add workers when queue depth passes 100.';
const _semantics = '$_label\n$_desc';

void _noop(bool value) {}

void _noPick(String value) {}

void _noSlide(double value) {}

/// A select of [sampleRegions] picking [value], as a row's control.
CloudySelect<String> _select({
  String value = 'eu-west-2',
  ValueChanged<String>? onChanged = _noPick,
}) => CloudySelect<String>(
  value: value,
  options: sampleRegions,
  onChanged: onChanged,
);

final Finder _selectBox = find.byType(CloudySelect<String>);

class _WrappedInput extends StatelessWidget {
  /// Constructs an app widget that wraps the input.
  // ignore: unnecessary_type_name_in_constructor
  const _WrappedInput();

  @override
  Widget build(BuildContext context) =>
      const CloudyInput(semanticLabel: 'Limit');
}

Widget _app(Widget child, {TargetPlatform platform = TargetPlatform.macOS}) {
  return MaterialApp(
    theme: buildCloudyTheme().copyWith(platform: platform),
    home: Scaffold(
      body: Center(child: SizedBox(width: 480, child: child)),
    ),
  );
}

CloudySettingRow _toggleRow({
  bool value = true,
  ValueChanged<bool>? onChanged = _noop,
  FocusNode? focusNode,
}) {
  return CloudySettingRow(
    label: _label,
    description: _desc,
    value: value,
    onChanged: onChanged,
    focusNode: focusNode,
  );
}

final Finder _row = find.byType(CloudySettingRow);
final Finder _track = find.byKey(const ValueKey('cloudyToggleTrack'));
final Finder _text = find.byKey(const ValueKey('cloudySettingText'));
final Finder _slot = find.byType(CloudySettingControlScope);
final Finder _surface = find.byKey(const ValueKey('cloudySettingSurface'));
final Finder _divider = find.byKey(const ValueKey('cloudySettingDivider'));

BoxDecoration _surfaceOf(WidgetTester tester, [int index = 0]) {
  final box = tester.widget<AnimatedContainer>(_surface.at(index));
  return box.decoration! as BoxDecoration;
}

Color? _textColor(WidgetTester tester, String text) =>
    tester.widget<Text>(find.text(text)).style?.color;

void main() {
  testWidgets('a toggle row pads 16/20, the description sits 4px under the '
      'label, and the switch centres 24px past the text', (tester) async {
    await tester.pumpWidget(_app(CloudySettingsCard(rows: [_toggleRow()])));
    final row = tester.getRect(_row);
    final label = tester.getRect(find.text(_label));
    final desc = tester.getRect(find.text(_desc));
    // The test font rounds each line box to a whole pixel (18.2 -> 18,
    // 18.6 -> 19), so the line heights are pinned on the styles below and
    // the geometry by its parts.
    expect(label.left - row.left, 20);
    expect(label.top - row.top, 16);
    expect(desc.top - label.bottom, 4);
    expect(row.bottom - desc.bottom, 16);
    expect(row.height, 16 + label.height + 4 + desc.height + 16);

    final text = tester.getRect(_text);
    final slot = tester.getRect(_slot);
    expect(slot.left - text.right, 24);
    expect(row.right - slot.right, 20);
    final track = tester.getRect(_track);
    expect(track.size, const Size(38, 22));
    expect(track.center.dy, closeTo(row.center.dy, 0.001));
  });

  testWidgets('the label is 14px 500 text2 at 1.3; the description 12px text3 '
      'at 1.55', (tester) async {
    await tester.pumpWidget(_app(CloudySettingsCard(rows: [_toggleRow()])));
    final label = tester.widget<Text>(find.text(_label)).style!;
    final desc = tester.widget<Text>(find.text(_desc)).style!;
    expect(label.fontSize, 14);
    expect(label.fontWeight, FontWeight.w500);
    expect(label.height, 1.3);
    expect(label.color, cloudyMocha.text2);
    expect(desc.fontSize, 12);
    expect(desc.fontWeight, FontWeight.w400);
    expect(desc.height, 1.55);
    expect(desc.color, cloudyMocha.text3);
  });

  testWidgets('a card of rows only sits flush: the edge rows take the card '
      'corners and a 1px lineSoft divider parts each pair', (tester) async {
    await tester.pumpWidget(
      _app(
        CloudySettingsCard(rows: [_toggleRow(), _toggleRow(), _toggleRow()]),
      ),
    );
    final card = tester.getRect(find.byType(CloudySettingsCard));
    final first = tester.getRect(_row.at(0));
    final last = tester.getRect(_row.at(2));
    expect(first.topLeft, card.topLeft);
    expect(first.width, card.width);
    expect(last.bottomRight, card.bottomRight);

    expect(_divider, findsNWidgets(2));
    for (var i = 0; i < 2; i++) {
      final line = tester.getRect(_divider.at(i));
      expect(line.height, 1);
      expect(line.width, card.width);
      expect(
        tester.widget<ColoredBox>(_divider.at(i)).color,
        cloudyMocha.lineSoft,
      );
    }
    expect(tester.getRect(_divider.at(0)).top, tester.getRect(_row.at(1)).top);

    const r = Radius.circular(CloudyRadii.r2);
    expect(
      _surfaceOf(tester).borderRadius,
      const BorderRadius.only(topLeft: r, topRight: r),
    );
    expect(_surfaceOf(tester, 1).borderRadius, BorderRadius.zero);
    expect(
      _surfaceOf(tester, 2).borderRadius,
      const BorderRadius.only(bottomLeft: r, bottomRight: r),
    );
  });

  testWidgets('a single row takes all four corners', (tester) async {
    await tester.pumpWidget(_app(CloudySettingsCard(rows: [_toggleRow()])));
    expect(_surfaceOf(tester).borderRadius, CloudyRadii.allR2);
    expect(_divider, findsNothing);
  });

  testWidgets('a header and footer keep the 20px gutter and the card its 20px '
      'block padding; the rows stay flush and lose the corners', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        CloudySettingsCard(
          header: const Text('Scaling'),
          rows: [_toggleRow(), _toggleRow()],
          footer: const Text('Saved'),
        ),
      ),
    );
    final card = tester.getRect(find.byType(CloudySettingsCard));
    final header = tester.getRect(find.text('Scaling'));
    final footer = tester.getRect(find.text('Saved'));
    final first = tester.getRect(_row.at(0));
    final last = tester.getRect(_row.at(1));
    expect(header.topLeft - card.topLeft, const Offset(20, 20));
    expect(first.top, header.bottom);
    expect(first.left, card.left);
    expect(first.width, card.width);
    expect(footer.top, last.bottom);
    expect(footer.left - card.left, 20);
    expect(card.bottom - footer.bottom, 20);
    expect(_divider, findsOneWidget);
    expect(_surfaceOf(tester).borderRadius, BorderRadius.zero);
    expect(_surfaceOf(tester, 1).borderRadius, BorderRadius.zero);
  });

  testWidgets('hover paints the row surface2 on the tint clock; a disabled row '
      'takes no hover', (tester) async {
    await tester.pumpWidget(
      _app(
        CloudySettingsCard(
          rows: [
            _toggleRow(),
            _toggleRow(onChanged: null),
            CloudySettingRow(label: 'Region', control: _select()),
          ],
        ),
      ),
    );
    expect(_surfaceOf(tester).color, const Color(0x00000000));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);

    await mouse.moveTo(tester.getCenter(find.text(_label).at(0)));
    await tester.pump();
    await tester.pump(CloudyMotion.tint);
    expect(_surfaceOf(tester).color, cloudyMocha.surface2);

    await mouse.moveTo(tester.getCenter(find.text(_label).at(1)));
    await tester.pump();
    await tester.pump(CloudyMotion.tint);
    expect(_surfaceOf(tester).color, const Color(0x00000000));
    expect(_surfaceOf(tester, 1).color, const Color(0x00000000));

    await mouse.moveTo(tester.getCenter(find.text('Region')));
    await tester.pump();
    await tester.pump(CloudyMotion.tint);
    expect(_surfaceOf(tester, 2).color, cloudyMocha.surface2);
  });

  testWidgets('a disabled row steps both lines to textDisabled', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        CloudySettingsCard(
          rows: [
            _toggleRow(onChanged: null),
            CloudySettingRow(
              label: 'Limit',
              description: 'Hard cap.',
              enabled: false,
              control: _select(onChanged: null),
            ),
          ],
        ),
      ),
    );
    for (final text in [_label, _desc, 'Limit', 'Hard cap.']) {
      expect(_textColor(tester, text), cloudyMocha.textDisabled, reason: text);
    }
  });

  testWidgets('the toggle row is one target: a tap anywhere flips it, and it '
      'is one switch node naming both lines', (tester) async {
    final handle = tester.ensureSemantics();
    final changes = <bool>[];
    await tester.pumpWidget(
      _app(CloudySettingsCard(rows: [_toggleRow(onChanged: changes.add)])),
    );
    await tester.tap(find.text(_label));
    await tester.tap(find.text(_desc));
    await tester.tapAt(tester.getTopLeft(_row) + const Offset(4, 4));
    await tester.tap(_track);
    expect(changes, [false, false, false, false]);

    final data = tester.getSemantics(_row);
    expect(data.flagsCollection.isButton, isFalse);
    expect(data.flagsCollection.isToggled, Tristate.isTrue);
    expect(data.flagsCollection.isEnabled, Tristate.isTrue);
    expect(data.label, _semantics);
    expect(find.bySemanticsLabel(_label), findsNothing);
    handle.dispose();
  });

  testWidgets('a disabled toggle row ignores taps and announces disabled', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(CloudySettingsCard(rows: [_toggleRow(onChanged: null)])),
    );
    await tester.tap(find.text(_label), warnIfMissed: false);
    final data = tester.getSemantics(_row);
    expect(data.flagsCollection.isEnabled, Tristate.isFalse);
    expect(data.flagsCollection.isToggled, Tristate.isTrue);
    handle.dispose();
  });

  testWidgets('a control row is no target: a tap on its text does nothing and '
      'the control takes its own', (tester) async {
    const panel = ValueKey<String>('cloudySelectMenu');
    await tester.pumpWidget(
      _app(
        CloudySettingsCard(
          rows: [
            CloudySettingRow(
              label: 'Region',
              description: 'Where new services deploy.',
              control: _select(),
            ),
          ],
        ),
      ),
    );
    await tester.tap(find.text('Region'));
    await tester.tap(find.text('Where new services deploy.'));
    await tester.pumpAndSettle();
    expect(find.byKey(panel), findsNothing);
    await tester.tap(_selectBox);
    await tester.pumpAndSettle();
    expect(find.byKey(panel), findsOneWidget);
  });

  testWidgets('Space and Enter flip a focused toggle row', (tester) async {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    final node = FocusNode();
    addTearDown(node.dispose);
    final changes = <bool>[];
    await tester.pumpWidget(
      _app(
        CloudySettingsCard(
          rows: [
            _toggleRow(value: false, onChanged: changes.add, focusNode: node),
          ],
        ),
      ),
    );
    node.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(changes, [true, true]);
  });

  testWidgets(
    'a wide row holds an input at the 160 floor and a select at 200',
    (tester) async {
      await tester.pumpWidget(
        _app(
          CloudySettingsCard(
            rows: [
              const CloudySettingRow(
                label: 'Limit',
                control: CloudyInput(semanticLabel: 'Limit'),
              ),
              CloudySettingRow(label: 'Region', control: _select()),
            ],
          ),
        ),
      );
      expect(tester.getSize(_slot.at(0)).width, 160);
      expect(tester.getSize(_slot.at(1)).width, 200);
      final row = tester.getRect(_row.at(0));
      expect(row.right - tester.getRect(_slot.at(0)).right, 20);
    },
  );

  testWidgets('an input wrapped in an app widget keeps the 160 floor', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const CloudySettingsCard(
          rows: [CloudySettingRow(label: 'Limit', control: _WrappedInput())],
        ),
      ),
    );
    expect(tester.getSize(find.byType(CloudyInput)).width, 160);
  });

  testWidgets('outside a setting row an input keeps its parent width, and a '
      'select the width its parent hands it', (tester) async {
    await tester.pumpWidget(
      _app(
        Column(
          children: [
            const CloudyInput(semanticLabel: 'Limit'),
            _select(),
            SizedBox(width: 480, child: _select()),
            // Each label in the trigger's value face, under the same default
            // text style, as the oracle for the floor.
            for (final option in sampleRegions)
              Text(
                option.label,
                key: ValueKey(('oracle', option.label)),
                style: CloudyType.base.copyWith(height: 1.4),
              ),
          ],
        ),
      ),
    );
    expect(tester.getSize(find.byType(CloudyInput)).width, 480);
    // Loose, the select takes its own floor: its widest option, rounded up
    // to a whole pixel, plus the trigger's 12px text inset, 8px gap, 14px
    // caret and 10px right inset.
    var widest = 0.0;
    for (final option in sampleRegions) {
      final oracle = find.byKey(ValueKey(('oracle', option.label)));
      final width = tester.getSize(oracle).width;
      if (width > widest) widest = width;
    }
    expect(
      tester.getSize(_selectBox.at(0)).width,
      widest.ceilToDouble() + 12 + 8 + 14 + 10,
    );
    expect(tester.getSize(_selectBox.at(1)).width, 480);
  });

  testWidgets('under 768px an input or select row stacks label, description '
      'and control 12px apart, the control full width', (tester) async {
    tester.view.physicalSize = const Size(700, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        CloudySettingsCard(
          rows: [
            const CloudySettingRow(
              label: 'Limit',
              description: 'Hard cap.',
              control: CloudyInput(semanticLabel: 'Limit'),
            ),
            _toggleRow(),
            CloudySettingRow(label: 'Region', control: _select()),
          ],
        ),
      ),
    );
    final row = tester.getRect(_row.at(0));
    final label = tester.getRect(find.text('Limit'));
    final desc = tester.getRect(find.text('Hard cap.'));
    final slot = tester.getRect(_slot.at(0));
    expect(label.top - row.top, 16);
    expect(desc.top - label.bottom, closeTo(12, 0.001));
    expect(slot.top - desc.bottom, closeTo(12, 0.001));
    expect(slot.left - row.left, 20);
    expect(slot.width, row.width - 40);
    expect(tester.getSize(find.byType(CloudyInput)).width, row.width - 40);
    expect(tester.getSize(_selectBox).width, row.width - 40);
    final selectRow = tester.getRect(_row.at(2));
    final region = tester.getRect(find.text('Region'));
    final selectSlot = tester.getRect(_slot.at(2));
    expect(selectSlot.top - region.bottom, closeTo(12, 0.001));
    expect(selectSlot.left - selectRow.left, 20);
    expect(selectSlot.width, selectRow.width - 40);
  });

  testWidgets('coarse: the switch grows to 44x26 and the row clears the 44px '
      'floor', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        CloudySettingsCard(rows: [_toggleRow()]),
        platform: TargetPlatform.iOS,
      ),
    );
    expect(tester.getSize(_track), const Size(44, 26));
    expect(tester.getSize(_row).height, greaterThanOrEqualTo(44));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    handle.dispose();
  });

  testWidgets('an input keeps its text when the window crosses 768px', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        const CloudySettingsCard(
          rows: [
            CloudySettingRow(
              label: 'Limit',
              control: CloudyInput(semanticLabel: 'Limit'),
            ),
          ],
        ),
      ),
    );
    await tester.enterText(find.byType(EditableText), 'hello');
    tester.view.physicalSize = const Size(700, 900);
    await tester.pumpAndSettle();
    expect(find.text('hello'), findsOneWidget);
    tester.view.physicalSize = const Size(1280, 900);
    await tester.pumpAndSettle();
    expect(find.text('hello'), findsOneWidget);
  });

  testWidgets('an input keeps its text when a row lands above it', (
    tester,
  ) async {
    Widget card({required bool above}) => _app(
      CloudySettingsCard(
        rows: [
          if (above) _toggleRow(),
          const CloudySettingRow(
            key: ValueKey('limit'),
            label: 'Limit',
            control: CloudyInput(semanticLabel: 'Limit'),
          ),
        ],
      ),
    );
    await tester.pumpWidget(card(above: false));
    await tester.enterText(find.byType(EditableText), 'hello');
    await tester.pumpWidget(card(above: true));
    await tester.pumpAndSettle();
    expect(_divider, findsOneWidget);
    expect(find.text('hello'), findsOneWidget);
  });

  test('a row takes a switch value or a control, never both or neither', () {
    expect(
      () => CloudySettingRow(
        label: _label,
        value: true,
        onChanged: _noop,
        control: const SizedBox(),
      ),
      throwsAssertionError,
    );
    expect(() => CloudySettingRow(label: _label), throwsAssertionError);
  });

  test('a slider takes the slider slot alone, never a switch value or the '
      'control slot', () {
    const slider = CloudySlider(value: 4, onChanged: _noSlide);
    expect(
      () => CloudySettingRow(
        label: _label,
        value: true,
        onChanged: _noop,
        slider: slider,
      ),
      throwsAssertionError,
    );
    expect(
      () => CloudySettingRow(
        label: _label,
        slider: slider,
        control: const SizedBox(),
      ),
      throwsAssertionError,
    );
    expect(
      () => CloudySettingRow(label: _label, control: slider),
      throwsAssertionError,
    );
    expect(
      const CloudySettingRow(label: _label, slider: slider).slider,
      slider,
    );
  });

  testWidgets('android: every control in a settings card meets the 48 '
      'target under the router, beside the text and stacked under it', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    addTearDown(tester.view.reset);
    // 800 lays the field beside the text; 390 (under the 768 boundary)
    // stacks it last in the row. The select trails the text at both.
    for (final width in [800.0, 390.0]) {
      tester.view.physicalSize =
          Size(width, 600) * tester.view.devicePixelRatio;
      await tester.pumpWidget(
        routedApp(TargetPlatform.android, settingRowsSample()),
      );
      await tester.pumpAndSettle();
      final reason = '$width';
      expect(
        tester.getSize(find.byType(CloudyInput)).height,
        36,
        reason: reason,
      );
      expect(tester.getSize(_selectBox).height, 36, reason: reason);
      await expectLater(
        tester,
        meetsGuideline(androidTapTargetGuideline),
        reason: reason,
      );
      final input = tester.getRect(find.byType(CloudyInput));
      await tester.tapAt(Offset(input.center.dx, input.bottom + 1));
      await tester.pumpAndSettle();
      expect(
        tester
            .state<EditableTextState>(find.byType(EditableText))
            .widget
            .focusNode
            .hasFocus,
        isTrue,
        reason: '$reason ring tap under the input',
      );
    }
    handle.dispose();
  });
}
