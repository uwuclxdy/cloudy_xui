// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyButton behaviour pins: what a screen reader hears, one size on every
// platform with the finger's floor round it, keys, inks that read on every
// ground, and the busy button, which keeps focus, its ring, its place and its
// width while it refuses every press.
import 'dart:ui' show SemanticsAction, SemanticsActionEvent, Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/button.dart' show cloudyButtonTone;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:cloudy_xui/src/tone.dart' show CloudyGround;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/contrast.dart';
import 'helpers/haptics.dart';
import 'helpers/hit_ring.dart';

void _noop() {}

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: child),
);

Widget _appPlatform(TargetPlatform platform, Widget child) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: platform),
  home: Center(child: child),
);

final Finder _body = find.byKey(const ValueKey('cloudyButtonBody'));

void main() {
  testWidgets('semantics carries role, label and enabled state', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(const CloudyButton(label: 'Deploy', onPressed: _noop)),
    );
    var data = tester.getSemantics(find.byType(CloudyButton));
    expect(data.flagsCollection.isButton, isTrue);
    expect(data.label, 'Deploy');
    expect(data.flagsCollection.isEnabled, Tristate.isTrue);

    await tester.pumpWidget(_app(const CloudyButton(label: 'Deploy')));
    data = tester.getSemantics(find.byType(CloudyButton));
    expect(data.flagsCollection.isButton, isTrue);
    expect(data.label, 'Deploy');
    expect(data.flagsCollection.isEnabled, Tristate.isFalse);
    handle.dispose();
  });

  testWidgets('an icon-only button announces its semantic label', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        const CloudyButton(
          onPressed: _noop,
          icon: CloudyIcons.settings,
          semanticLabel: 'Settings',
        ),
      ),
    );
    final data = tester.getSemantics(find.byType(CloudyButton));
    expect(data.flagsCollection.isButton, isTrue);
    expect(data.label, 'Settings');
    handle.dispose();
  });

  testWidgets('a button is one size on every platform, and large text grows '
      'it', (tester) async {
    const drawn = {
      CloudyButtonSize.sm: 36.0,
      CloudyButtonSize.md: 40.0,
      CloudyButtonSize.lg: 48.0,
    };
    _drawnOnIos();
    for (final platform in TargetPlatform.values) {
      for (final MapEntry(key: size, value: height) in drawn.entries) {
        for (final icon in [false, true]) {
          await tester.pumpWidget(
            _appPlatform(
              platform,
              CloudyButton(
                label: icon ? null : 'Deploy',
                icon: icon ? CloudyIcons.settings : null,
                semanticLabel: 'Deploy',
                size: size,
                onPressed: _noop,
              ),
            ),
          );
          await tester.pumpAndSettle();
          final box = tester.getSize(_body);
          final reason = '${platform.name} ${size.name} icon: $icon';
          expect(box.height, height, reason: reason);
          if (icon) expect(box.width, height, reason: reason);
        }
      }
    }
    await tester.pumpWidget(
      _app(
        const MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(2)),
          child: CloudyButton(label: 'Deploy', onPressed: _noop),
        ),
      ),
    );
    // A 20px line at twice the size, 8 above and below it.
    expect(tester.getSize(_body).height, 56);
  });

  testWidgets('a disabled button never calls back', (tester) async {
    await tester.pumpWidget(_app(const CloudyButton(label: 'Deploy')));
    await tester.tap(find.byType(CloudyButton));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Enter and Space activate a focused button', (tester) async {
    var calls = 0;
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);
    await tester.pumpWidget(
      _app(
        CloudyButton(
          label: 'Deploy',
          onPressed: () {
            calls++;
          },
          focusNode: focusNode,
          autofocus: true,
        ),
      ),
    );
    await tester.pump();
    expect(focusNode.hasFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(calls, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(calls, 2);
  });

  testWidgets('a finger reaches 48 on Android and 44 on iOS round a small '
      'button', (tester) async {
    var taps = 0;
    await expectPhoneRings(
      tester,
      build: () => CloudyButton(
        onPressed: () => taps++,
        size: CloudyButtonSize.sm,
        icon: CloudyIcons.settings,
        semanticLabel: 'Settings',
      ),
      box: find.byType(CloudyButton),
      width: 36,
      count: () => taps,
    );
  });

  testWidgets('android: in a tight row of buttons a tap 1px above the left '
      'one fires it', (tester) async {
    final taps = <String>[];
    await tester.pumpWidget(
      routedApp(
        TargetPlatform.android,
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CloudyButton(label: 'Cancel', onPressed: () => taps.add('cancel')),
            const SizedBox(width: 8),
            CloudyButton(label: 'Deploy', onPressed: () => taps.add('deploy')),
          ],
        ),
      ),
    );
    final left = tester.getRect(find.byType(CloudyButton).first);
    await tester.tapAt(Offset(left.center.dx, left.top - 1));
    await tester.pumpAndSettle();
    expect(taps, ['cancel']);
  });

  test('every label reads on its button, at rest and under a finger, on every '
      'ground', () {
    for (final p in [cloudyMocha, cloudyLatte]) {
      for (final tone in <CloudyTone?>[null, ...CloudyTone.values]) {
        for (final nested in [false, if (tone != null) true]) {
          final ground = tone == null
              ? null
              : CloudyGround(tone: tone, nested: nested, child: const Text(''));
          // What a button with no ground of its own lies on.
          final under = switch ((tone, nested)) {
            (null, _) => p.bg,
            (CloudyTone.plain, false) => p.surface1,
            (CloudyTone.plain, true) => p.surface2,
            (CloudyTone.chosen, false) => p.surface2,
            (CloudyTone.chosen, true) => p.surface3,
            (CloudyTone.needsYou, _) => p.warningQuiet,
            (CloudyTone.stopped, _) => p.dangerQuiet,
          };
          for (final variant in CloudyButtonVariant.values) {
            final it = cloudyButtonTone(p, variant, ground: ground);
            for (final fill in [it.fill, it.up]) {
              expect(
                contrastRatio(it.ink, Color.alphaBlend(fill, under)),
                greaterThanOrEqualTo(4.5),
                reason: '$variant on $tone nested $nested, $fill',
              );
            }
            final off = cloudyButtonTone(p, variant, ground: ground, off: true);
            expect(
              contrastRatio(off.ink, Color.alphaBlend(off.fill, under)),
              greaterThanOrEqualTo(
                variant == CloudyButtonVariant.danger ? 4.5 : 3,
              ),
              reason: '$variant off on $tone nested $nested',
            );
          }
        }
      }
    }
  });

  testWidgets('a button keeps its width while it is busy, one narrower than '
      'the mark too', (tester) async {
    for (final label in ['I', 'Deploy']) {
      final widths = <double>{};
      for (final loading in [false, true, false]) {
        await tester.pumpWidget(
          _app(
            CloudyButton(
              key: ValueKey(label),
              label: label,
              onPressed: _noop,
              loading: loading,
            ),
          ),
        );
        for (var frame = 0; frame < 20; frame++) {
          widths.add(tester.getSize(_body).width);
          await tester.pump(const Duration(milliseconds: 16));
        }
      }
      expect(widths, hasLength(1), reason: label);
    }
  });

  // A busy button keeps focus and its ring, as the web's `.btn-loading`
  // `<button>` with no `disabled` does: a keyboard user keeps their place
  // while the app works, and Tab goes on to the control after it.
  for (final (how, activate) in <(String, Future<void> Function(WidgetTester))>[
    ('Enter', (t) => t.sendKeyEvent(LogicalKeyboardKey.enter)),
    ('Space', (t) => t.sendKeyEvent(LogicalKeyboardKey.space)),
    (
      'click',
      (t) => t.tap(
        find.widgetWithText(CloudyButton, 'Save'),
        kind: PointerDeviceKind.mouse,
      ),
    ),
  ]) {
    testWidgets('a button its own $how turns busy keeps focus and its ring, '
        'and Tab moves on from it', (tester) async {
      _drawnOnIos();
      final row = _BusyRow();
      await tester.pumpWidget(_app(row.build()));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(row.save.hasPrimaryFocus, isTrue, reason: 'Tab reaches Save');

      await activate(tester);
      await tester.pump();
      expect(row.presses, 1);
      expect(row.busy.value, isTrue);
      // Across the busy fade and past it, frame by frame.
      for (var frame = 0; frame < 12; frame++) {
        expect(
          row.save.hasPrimaryFocus,
          isTrue,
          reason: 'focus at frame $frame',
        );
        expect(_ringOf(tester, 'Save'), _paintsRing, reason: 'frame $frame');
        await tester.pump(const Duration(milliseconds: 16));
      }

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(row.after.hasPrimaryFocus, isTrue, reason: 'Tab goes on');
      await _shiftTab(tester);
      expect(row.save.hasPrimaryFocus, isTrue, reason: 'busy is a stop');
      await _shiftTab(tester);
      expect(row.before.hasPrimaryFocus, isTrue, reason: 'Shift+Tab goes back');

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(row.save.hasPrimaryFocus, isTrue);
      row.busy.value = false;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(row.save.hasPrimaryFocus, isTrue, reason: 'live again in place');
      expect(_ringOf(tester, 'Save'), _paintsRing);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(row.presses, 2, reason: 'the live button fires again');
      row.busy.value = false;
      await tester.pump(const Duration(milliseconds: 200));
    }, variant: _drawnPlatforms);
  }

  testWidgets('a focused busy button runs nothing on a tap, a click, Enter, '
      'Space or a reader tap, and plays no haptic', (tester) async {
    _drawnOnIos();
    final haptics = recordHaptics(tester);
    final handle = tester.ensureSemantics();
    final save = FocusNode();
    addTearDown(save.dispose);
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    var presses = 0;
    var shortcuts = 0;
    await tester.pumpWidget(
      CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.enter): () => shortcuts++,
          const SingleActivator(LogicalKeyboardKey.space): () => shortcuts++,
        },
        child: _app(
          CloudyButton(
            label: 'Save',
            focusNode: save,
            autofocus: true,
            loading: true,
            onPressed: () => presses++,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(save.hasPrimaryFocus, isTrue);

    final button = find.byType(CloudyButton);
    await tester.tap(button);
    await tester.tap(button, kind: PointerDeviceKind.mouse);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    tester.binding.platformDispatcher.onSemanticsActionEvent!(
      SemanticsActionEvent(
        type: SemanticsAction.tap,
        viewId: tester.view.viewId,
        nodeId: tester.getSemantics(button).id,
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(presses, 0);
    expect(shortcuts, 0, reason: "the refused keys stay the button's");
    expect(haptics, isEmpty);
    expect(save.hasPrimaryFocus, isTrue, reason: 'a refused press keeps it');

    // The mouse click's hover grow settles before the press leg: a press on a
    // busy button may not squash it off the grow.
    await tester.pump(CloudyMotion.press + const Duration(milliseconds: 100));
    handle.dispose();
  }, variant: _drawnPlatforms);

  testWidgets('a busy button reads an enabled, focusable button with no tap '
      'action', (tester) async {
    _drawnOnIos();
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(CloudyButton(label: 'Save', loading: true, onPressed: () {})),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(
      tester.getSemantics(find.byType(CloudyButton)),
      isSemantics(
        isButton: true,
        label: 'Save',
        hasEnabledState: true,
        isEnabled: true,
        isFocusable: true,
        hasTapAction: false,
      ),
    );
    handle.dispose();
  }, variant: _drawnPlatforms);

  for (final kind in [PointerDeviceKind.mouse, PointerDeviceKind.touch]) {
    testWidgets('a ${kind.name} press held when the app turns the button busy '
        'fires nothing when it lifts', (tester) async {
      var presses = 0;
      Widget b({required bool loading}) => _app(
        CloudyButton(
          label: 'Deploy',
          loading: loading,
          onPressed: () => presses++,
        ),
      );
      await tester.pumpWidget(b(loading: false));
      final press = await tester.startGesture(
        tester.getCenter(find.byType(CloudyButton)),
        kind: kind,
      );
      await tester.pump(const Duration(milliseconds: 60));
      await tester.pumpWidget(b(loading: true));
      await press.up();
      await tester.pump(const Duration(milliseconds: 200));
      expect(presses, 0);
    });
  }
}

/// Every platform the button draws itself on: iOS takes the drawn path with
/// no Liquid Glass.
const _drawnPlatforms = TargetPlatformVariant({
  TargetPlatform.android,
  TargetPlatform.iOS,
  TargetPlatform.macOS,
  TargetPlatform.windows,
  TargetPlatform.linux,
});

/// Answers the glass probe with no Liquid Glass, so iOS draws the button.
void _drawnOnIos() {
  CloudyGlassSupport.debugOverride(available: false);
  addTearDown(CloudyGlassSupport.debugReset);
}

Future<void> _shiftTab(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.pump();
}

/// The focus ring painter around [label]'s button body.
RenderObject _ringOf(WidgetTester tester, String label) => tester.renderObject(
  find
      .ancestor(
        of: find.descendant(
          of: find.widgetWithText(CloudyButton, label),
          matching: find.byKey(const ValueKey('cloudyButtonBody')),
        ),
        matching: find.byType(CustomPaint),
      )
      .first,
);

/// The keyline, then the ring.
final PaintPattern _paintsRing = paints
  ..drrect(color: cloudyMocha.bg)
  ..drrect(color: cloudyMocha.focusRing);

/// Before, Save and After in a row; Save's own press turns it busy. The
/// test's tear-down disposes its nodes and its notifier.
class _BusyRow {
  /// Constructs the row.
  // ignore: unnecessary_type_name_in_constructor
  _BusyRow() {
    addTearDown(before.dispose);
    addTearDown(save.dispose);
    addTearDown(after.dispose);
    addTearDown(busy.dispose);
  }

  final FocusNode before = FocusNode();
  final FocusNode save = FocusNode();
  final FocusNode after = FocusNode();
  final ValueNotifier<bool> busy = ValueNotifier(false);
  int presses = 0;

  Widget build() => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      CloudyButton(label: 'Before', focusNode: before, onPressed: _noop),
      ValueListenableBuilder<bool>(
        valueListenable: busy,
        builder: (context, loading, _) => CloudyButton(
          label: 'Save',
          focusNode: save,
          loading: loading,
          onPressed: () {
            presses++;
            busy.value = true;
          },
        ),
      ),
      CloudyButton(label: 'After', focusNode: after, onPressed: _noop),
    ],
  );
}
