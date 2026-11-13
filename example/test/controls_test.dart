// The controls' screen off glass (the test platform): the buttons, the pager,
// and the setting rows' switches and slider each take the user's press or
// change and show it as the receipt.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/controls.dart';
import 'package:flutter/foundation.dart' show ValueKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Scrollable;

/// Past every press and tint tween; the loading button's spinner never
/// settles.
Future<void> _settle(WidgetTester tester) =>
    tester.pump(const Duration(seconds: 1));

/// Scrolls [finder] into the list's view and taps it.
Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await _settle(tester);
  await tester.tap(finder);
  await _settle(tester);
}

void main() {
  testWidgets('each control reports its change as the receipt', (tester) async {
    await tester.pumpWidget(const ControlsApp());
    await _settle(tester);
    expect(find.text('Last: none'), findsOneWidget);

    await _tap(tester, find.text('Wi-Fi 0'));
    expect(find.text('Last: toggle 0 on'), findsOneWidget);

    await _tap(tester, find.text('Notifications 0'));
    expect(find.text('Last: row 0 on'), findsOneWidget);

    final track = find.byKey(const ValueKey('cloudySliderTrack')).first;
    await tester.ensureVisible(track);
    await _settle(tester);
    // The track's right end, not the slider's box: a wide row hands the
    // slider its own value readout past the track.
    final box = tester.getRect(track);
    await tester.tapAt(Offset(box.right - 1, box.center.dy));
    await _settle(tester);
    expect(find.textContaining('Last: slider 0 '), findsOneWidget);
  });

  testWidgets('a button and the pager report their press as the receipt', (
    tester,
  ) async {
    await tester.pumpWidget(const ControlsApp());
    await _settle(tester);
    await _tap(tester, find.text('Danger off'));
    expect(find.textContaining('Last: button'), findsNothing);

    await _tap(tester, find.text('Danger'));
    expect(find.text('Last: button danger'), findsOneWidget);

    await _tap(tester, find.bySemanticsLabel('Next page'));
    expect(find.text('Last: page 2'), findsOneWidget);
  });

  testWidgets('on Android a tap 1px above a button in a wrapped row '
      'reaches it', (tester) async {
    await tester.pumpWidget(const ControlsApp());
    await _settle(tester);
    final copy = find.widgetWithText(CloudyButton, 'Copy');
    await tester.ensureVisible(copy);
    await _settle(tester);
    final rect = tester.getRect(copy);
    await tester.tapAt(Offset(rect.center.dx, rect.top - 1));
    await _settle(tester);
    expect(find.text('Last: button copy'), findsOneWidget);
  });

  testWidgets('CONTROL_ON starts every switch on', (tester) async {
    await tester.pumpWidget(const ControlsApp(on: true));
    await _settle(tester);
    for (var i = 0; i < controlSets; i++) {
      await _reach(tester, find.text('Wi-Fi $i'));
      final row = _rowOf(find.text('Wi-Fi $i'));
      expect(row, findsOneWidget, reason: '$i');
      expect(tester.widget<CloudySettingRow>(row).value, isTrue, reason: '$i');
    }
  });

  testWidgets('no switch or slider sits loose: each Wi-Fi switch and each '
      'slider is a setting row in a settings card', (tester) async {
    await tester.pumpWidget(const ControlsApp());
    await _settle(tester);
    // The list builds lazily, so each set is scrolled into the build and
    // every switch and slider built at that point is checked.
    var looseChecked = 0;
    for (var i = 0; i < controlSets; i++) {
      await _reach(tester, find.text('Wi-Fi $i'));
      for (final label in ['Wi-Fi $i', 'Volume $i']) {
        final row = _rowOf(find.text(label));
        expect(row, findsOneWidget, reason: label);
        expect(_cardOf(row), findsOneWidget, reason: label);
      }
      expect(
        tester.widget<CloudySettingRow>(_rowOf(find.text('Volume $i'))).slider,
        isNotNull,
        reason: 'Volume $i',
      );
      expect(
        find.descendant(
          of: find.byType(CloudySettingsCard),
          matching: find.byType(CloudyToggle),
        ),
        findsNothing,
        reason: 'set $i builds no bare switch in a card',
      );
      for (final slider in find.byType(CloudySlider).evaluate()) {
        final of = find.byElementPredicate((e) => e == slider);
        expect(_cardOf(_rowOf(of)), findsOneWidget, reason: 'set $i');
        looseChecked++;
      }
    }
    expect(looseChecked, greaterThanOrEqualTo(controlSets));
  });

  testWidgets('the rig draws the bare switch: one CloudyToggle, named, '
      'flipping on tap', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(const ControlsApp());
    await _settle(tester);
    final toggle = find.byKey(const ValueKey('controlsBareToggle'));
    await _reach(tester, toggle);
    expect(find.byType(CloudyToggle), findsOneWidget);
    expect(find.bySemanticsLabel('Beta features'), findsOneWidget);
    expect(
      find.ancestor(of: toggle, matching: find.byType(CloudySettingsCard)),
      findsNothing,
    );
    await _tap(tester, toggle);
    await _settle(tester);
    expect(find.text('Last: toggle bare on'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('the field block cards its slider: a field holds no slider', (
    tester,
  ) async {
    await tester.pumpWidget(const ControlsApp(fields: true));
    await _settle(tester);
    for (final field in find.byType(CloudyField).evaluate()) {
      final of = find.byElementPredicate((e) => e == field);
      expect(
        find.descendant(of: of, matching: find.byType(CloudySlider)),
        findsNothing,
      );
    }
    final row = find.ancestor(
      of: find.text('Workers'),
      matching: find.byType(CloudySettingRow),
    );
    expect(row, findsOneWidget);
    expect(
      find.descendant(of: row, matching: find.byType(CloudySlider)),
      findsOneWidget,
    );
    expect(
      find.ancestor(of: row, matching: find.byType(CloudySettingsCard)),
      findsOneWidget,
    );
  });
}

/// The setting row holding [of].
Finder _rowOf(Finder of) =>
    find.ancestor(of: of, matching: find.byType(CloudySettingRow));

/// The settings card holding [row].
Finder _cardOf(Finder row) =>
    find.ancestor(of: row, matching: find.byType(CloudySettingsCard));

/// Scrolls the controls list until [finder] is built and on screen.
Future<void> _reach(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await _settle(tester);
}
