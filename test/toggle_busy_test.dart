// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyToggle(busy:) and CloudySettingRow(busy:), on CloudyButton(loading:)'s
// model: while the app's request runs the switch flips nothing on a tap, a
// drag, Enter, Space, a held key, a screen reader's tap or Apple's own
// switch, and it keeps its Tab stop, the focus it holds, an enabled node
// reading its value, its enabled colours, the click cursor and the app's own
// value changes. Drawn (Android, macOS, iOS without Liquid Glass) and on
// iOS 26+ through Apple's UISwitch.
import 'dart:ui' show SemanticsAction, SemanticsActionEvent;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show RendererBinding;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';
import 'helpers/haptics.dart';
import 'helpers/hit_ring.dart';
import 'helpers/oklab.dart';

const _control = 'cloudy_xui/control';
const _label = 'Use this account';
const _desc = 'New sessions start on it.';

const Map<String, Object?> _measured = {
  'available': true,
  'reduceTransparency': false,
  'controls': {
    'switch': {'width': 63.0, 'height': 28.0},
  },
};

final Finder _track = find.byKey(const ValueKey('cloudyToggleTrack'));
final Finder _knob = find.byKey(const ValueKey('cloudyToggleKnob'));

enum _Kind { toggle, row }

/// A switch the app drives through two notifiers, between two focus stops,
/// recording every value its onChanged hears. [turnsBusy] makes the flip
/// start the app's request; [live] off passes a null onChanged.
class _Switch {
  /// Constructs the harness.
  // ignore: unnecessary_type_name_in_constructor
  _Switch(
    this.kind, {
    bool value = false,
    bool busy = false,
    this.turnsBusy = false,
    this.live = true,
  }) : value = ValueNotifier(value),
       busy = ValueNotifier(busy) {
    addTearDown(this.value.dispose);
    addTearDown(this.busy.dispose);
    addTearDown(before.dispose);
    addTearDown(node.dispose);
    addTearDown(after.dispose);
  }

  final _Kind kind;
  final bool turnsBusy;
  final bool live;
  final ValueNotifier<bool> value;
  final ValueNotifier<bool> busy;
  final List<bool> heard = [];
  final FocusNode before = FocusNode();
  final FocusNode node = FocusNode();
  final FocusNode after = FocusNode();

  void _onChanged(bool next) {
    heard.add(next);
    // The app applies the flip it hears, as a controlled switch's does.
    value.value = next;
    if (turnsBusy) busy.value = true;
  }

  /// The widget the switch is, for semantics and taps.
  Finder get finder => switch (kind) {
    _Kind.toggle => find.byType(CloudyToggle),
    _Kind.row => find.byType(CloudySettingRow),
  };

  /// The name its node reads.
  String get spoken => switch (kind) {
    _Kind.toggle => _label,
    _Kind.row => '$_label\n$_desc',
  };

  Widget build() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Focus(focusNode: before, child: const SizedBox.square(dimension: 40)),
      ListenableBuilder(
        listenable: Listenable.merge([value, busy]),
        builder: (context, _) => switch (kind) {
          _Kind.toggle => CloudyToggle(
            value: value.value,
            busy: busy.value,
            onChanged: live ? _onChanged : null,
            focusNode: node,
            semanticLabel: _label,
          ),
          _Kind.row => CloudySettingsCard(
            rows: [
              CloudySettingRow(
                label: _label,
                description: _desc,
                value: value.value,
                busy: busy.value,
                onChanged: live ? _onChanged : null,
                focusNode: node,
              ),
            ],
          ),
        },
      ),
      Focus(focusNode: after, child: const SizedBox.square(dimension: 40)),
    ],
  );
}

Widget _app(Widget child, {TargetPlatform? platform}) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: platform),
  home: Scaffold(
    body: Center(child: SizedBox(width: 360, child: child)),
  ),
);

/// Answers the glass probe with no Liquid Glass, so iOS draws the switch.
void _drawnOnIos() {
  CloudyGlassSupport.debugOverride(available: false);
  addTearDown(CloudyGlassSupport.debugReset);
}

/// The drawn platforms: Android, and iOS without Liquid Glass.
const _drawn = TargetPlatformVariant({
  TargetPlatform.android,
  TargetPlatform.iOS,
});

final _apple = TargetPlatformVariant.only(TargetPlatform.iOS);

/// Installs the fake native side with the switch's size measured.
GlassNative _native(WidgetTester tester) => GlassNative(tester)
  ..support = Map.of(_measured)
  ..install();

double _knobDx(WidgetTester tester) =>
    tester.getTopLeft(_knob).dx - tester.getTopLeft(_track).dx;

Color? _trackFill(WidgetTester tester) =>
    (tester
                .widget<Container>(
                  find
                      .descendant(of: _track, matching: find.byType(Container))
                      .first,
                )
                .decoration!
            as BoxDecoration)
        .color;

Color? _knobFill(WidgetTester tester) =>
    (tester.widget<Container>(_knob).decoration! as BoxDecoration).color;

Color? _textColor(WidgetTester tester, String text) =>
    tester.widget<Text>(find.text(text)).style?.color;

/// A screen reader's tap on [finder]'s node, through the engine's path.
void _readerTap(WidgetTester tester, Finder finder) =>
    tester.binding.platformDispatcher.onSemanticsActionEvent!(
      SemanticsActionEvent(
        type: SemanticsAction.tap,
        viewId: tester.view.viewId,
        nodeId: tester.getSemantics(finder).id,
      ),
    );

/// Holds [key]: one down, two repeats, one up.
Future<void> _hold(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(key);
  await tester.pump();
  await tester.sendKeyRepeatEvent(key);
  await tester.pump();
  await tester.sendKeyRepeatEvent(key);
  await tester.pump();
  await tester.sendKeyUpEvent(key);
  await tester.pump();
}

Future<void> _shiftTab(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.pump();
}

/// A drag of [by] from the knob's centre, released there.
Future<void> _dragKnob(WidgetTester tester, Offset by) async {
  final gesture = await tester.startGesture(tester.getCenter(_knob));
  await tester.pump();
  await gesture.moveBy(by);
  await tester.pump();
  await gesture.up();
  await tester.pump();
}

const List<(String, LogicalKeyboardKey)> _keys = [
  ('Enter', LogicalKeyboardKey.enter),
  ('Numpad Enter', LogicalKeyboardKey.numpadEnter),
  ('Space', LogicalKeyboardKey.space),
];

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  test('busy defaults to false', () {
    const toggle = CloudyToggle(
      value: true,
      onChanged: null,
      semanticLabel: _label,
    );
    const row = CloudySettingRow(label: _label, value: true);
    expect((toggle.busy, row.busy), (false, false));
  });

  test('busy belongs to a switch row alone', () {
    expect(
      () => CloudySettingRow(
        label: _label,
        control: const SizedBox(),
        busy: true,
      ),
      throwsAssertionError,
    );
    expect(
      () => CloudySettingRow(
        label: _label,
        slider: CloudySlider(value: 1, onChanged: (_) {}),
        busy: true,
      ),
      throwsAssertionError,
    );
  });

  for (final kind in _Kind.values) {
    group('drawn ${kind.name}', () {
      testWidgets('busy: a tap, a drag on the knob, Enter, Space and a reader '
          'tap flip nothing, move no knob and play no haptic', (tester) async {
        _drawnOnIos();
        final s = _Switch(kind);
        await tester.pumpWidget(_app(s.build()));
        await tester.pumpAndSettle();
        final haptics = recordHaptics(tester);
        final handle = tester.ensureSemantics();
        s.node.requestFocus();
        await tester.pump();
        // Rest is sampled live, so a busy state that moved the drawn value
        // would show here.
        final rest = _knobDx(tester);
        s.busy.value = true;
        await tester.pumpAndSettle();

        await tester.tap(_track);
        if (kind == _Kind.row) {
          await tester.tap(find.text(_label));
          await tester.tap(find.text(_desc));
        }
        await _dragKnob(tester, const Offset(6, 0));
        await _dragKnob(tester, const Offset(30, 0));
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        _readerTap(tester, s.finder);
        await tester.pumpAndSettle();

        expect(s.heard, isEmpty);
        expect(_knobDx(tester), rest, reason: 'the knob stays');
        expect(haptics, isEmpty);
        expect(s.node.hasPrimaryFocus, isTrue, reason: 'a refusal keeps it');
        handle.dispose();
      }, variant: _drawn);

      testWidgets('a flip that turns it busy keeps focus and its Tab stop, '
          'and refuses every flip until busy ends', (tester) async {
        final s = _Switch(kind, turnsBusy: true);
        await tester.pumpWidget(_app(s.build()));
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(s.node.hasPrimaryFocus, isTrue, reason: 'Tab reaches it');

        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pump();
        expect(s.heard, [true]);
        expect(s.busy.value, isTrue);
        for (var frame = 0; frame < 12; frame++) {
          expect(s.node.hasPrimaryFocus, isTrue, reason: 'focus at $frame');
          await tester.pump(const Duration(milliseconds: 16));
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.tap(_track);
        await tester.pump();
        expect(s.heard, [true], reason: 'busy flips nothing');

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(s.after.hasPrimaryFocus, isTrue, reason: 'Tab goes on');
        await _shiftTab(tester);
        expect(s.node.hasPrimaryFocus, isTrue, reason: 'busy is a stop');
        await _shiftTab(tester);
        expect(s.before.hasPrimaryFocus, isTrue, reason: 'and back past it');
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();

        s.busy.value = false;
        await tester.pump();
        expect(s.node.hasPrimaryFocus, isTrue, reason: 'live again in place');
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(s.heard, [true, false], reason: 'the live switch flips again');
      });

      for (final (label, key) in _keys) {
        testWidgets('a held $label on a switch the app turned busy while '
            'focused fires nothing and none of it reaches an app shortcut', (
          tester,
        ) async {
          var shortcut = 0;
          final s = _Switch(kind);
          await tester.pumpWidget(
            CallbackShortcuts(
              bindings: {SingleActivator(key): () => shortcut++},
              child: _app(s.build()),
            ),
          );
          await tester.pumpAndSettle();
          s.node.requestFocus();
          await tester.pump();
          s.busy.value = true;
          await tester.pump();
          await _hold(tester, key);
          expect(s.heard, isEmpty);
          expect(shortcut, 0, reason: "the refused key stays the switch's");
          expect(s.node.hasPrimaryFocus, isTrue);
        });

        testWidgets('a held $label whose press turns the switch busy flips it '
            'once and none of it reaches an app shortcut', (tester) async {
          var shortcut = 0;
          final s = _Switch(kind, turnsBusy: true);
          await tester.pumpWidget(
            CallbackShortcuts(
              bindings: {SingleActivator(key): () => shortcut++},
              child: _app(s.build()),
            ),
          );
          await tester.pumpAndSettle();
          s.node.requestFocus();
          await tester.pump();
          await _hold(tester, key);
          expect(s.heard, [true]);
          expect(shortcut, 0);
          expect(s.node.hasPrimaryFocus, isTrue);
        });
      }

      for (final live in [true, false]) {
        testWidgets('busy${live ? '' : ' with a null onChanged'} reads an '
            'enabled, focusable switch with its value and no tap action', (
          tester,
        ) async {
          final handle = tester.ensureSemantics();
          for (final value in [true, false]) {
            final s = _Switch(kind, value: value, busy: true, live: live);
            await tester.pumpWidget(_app(s.build()));
            await tester.pumpAndSettle();
            expect(
              tester.getSemantics(s.finder),
              isSemantics(
                label: s.spoken,
                hasToggledState: true,
                isToggled: value,
                hasEnabledState: true,
                isEnabled: true,
                isFocusable: true,
                hasTapAction: false,
              ),
              reason: 'value $value',
            );
          }
          handle.dispose();
        });

        testWidgets('busy${live ? '' : ' with a null onChanged'} keeps the '
            'enabled colours and the click cursor', (tester) async {
          final mouse = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
            pointer: 1,
          );
          await mouse.addPointer(location: Offset.zero);
          addTearDown(mouse.removePointer);
          for (final value in [true, false]) {
            final s = _Switch(kind, value: value, busy: true, live: live);
            await tester.pumpWidget(
              _app(s.build(), platform: TargetPlatform.macOS),
            );
            await tester.pumpAndSettle();
            const p = cloudyMocha;
            expect(_trackFill(tester), value ? p.accent : p.surface3);
            expect(_knobFill(tester), p.text);
            if (kind == _Kind.row) {
              expect(_textColor(tester, _label), p.text2);
              expect(_textColor(tester, _desc), p.text3);
            }
            await mouse.moveTo(tester.getCenter(_track));
            await tester.pump();
            expect(
              RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
              SystemMouseCursors.click,
              reason: 'value $value',
            );
            await mouse.moveTo(Offset.zero);
            await tester.pump();
          }
        });
      }

      testWidgets('a press held when the app turns it busy, and one held '
          'across a whole busy spell, release flipping nothing', (
        tester,
      ) async {
        final s = _Switch(kind);
        await tester.pumpWidget(_app(s.build()));
        await tester.pumpAndSettle();

        var press = await tester.startGesture(tester.getCenter(_track));
        await tester.pump();
        s.busy.value = true;
        await tester.pump(const Duration(milliseconds: 60));
        await press.up();
        await tester.pumpAndSettle();
        expect(s.heard, isEmpty, reason: 'released while busy');

        s.busy.value = false;
        await tester.pump();
        press = await tester.startGesture(tester.getCenter(_track));
        await tester.pump();
        s.busy.value = true;
        await tester.pump(const Duration(milliseconds: 60));
        s.busy.value = false;
        await tester.pump(const Duration(milliseconds: 60));
        await press.up();
        await tester.pumpAndSettle();
        expect(s.heard, isEmpty, reason: 'a press spanning busy flips nothing');

        await tester.tap(_track);
        await tester.pump();
        expect(s.heard, [true], reason: 'a fresh press flips the live switch');
      });

      testWidgets("the app's own value change while busy slides the knob on "
          'its clock', (tester) async {
        final s = _Switch(kind, busy: true);
        await tester.pumpWidget(
          _app(s.build(), platform: TargetPlatform.macOS),
        );
        await tester.pumpAndSettle();
        expect(_knobDx(tester), 3);
        s.value.value = true;
        await tester.pump();
        await tester.pump(CloudyMotion.near * 0.5);
        final mid = _knobDx(tester);
        expect(mid, greaterThan(3));
        expect(mid, lessThan(19));
        await tester.pumpAndSettle();
        expect(_knobDx(tester), 19);
        expect(s.heard, isEmpty);
      });

      testWidgets('busy turning on and off cuts nothing: the track, the knob '
          'and the text hold frame by frame', (tester) async {
        final s = _Switch(kind, value: true);
        await tester.pumpWidget(
          _app(s.build(), platform: TargetPlatform.macOS),
        );
        await tester.pumpAndSettle();
        final fill = _trackFill(tester);
        final knob = (_knobDx(tester), _knobFill(tester));
        final label = kind == _Kind.row ? _textColor(tester, _label) : null;
        for (final busy in [true, false]) {
          s.busy.value = busy;
          for (var frame = 0; frame < 8; frame++) {
            await tester.pump(const Duration(milliseconds: 30));
            final at = 'busy $busy, frame $frame';
            expect(_trackFill(tester), fill, reason: at);
            expect((_knobDx(tester), _knobFill(tester)), knob, reason: at);
            if (kind == _Kind.row) {
              expect(_textColor(tester, _label), label, reason: at);
            }
          }
        }
      });

      // A state change fades every colour it moves: the track's fill, the
      // knob's colour and a switch row's two lines ride the tint clock
      // (`--dur-tint` on `--ease`) and mix in Oklab, so a disabled switch
      // turning busy (or turning back) cuts nothing. Both values cover the
      // track's two disabled pairs.
      testWidgets('a disabled switch the app turns busy fades its track, its '
          "knob and a row's two lines on the tint clock", (tester) async {
        // The web's `--ease`, typed from tokens.css, not read off the package.
        const ease = Cubic(0.2, 0, 0, 1);
        const p = cloudyMocha;
        void expectMix(String what, Color? actual, Color from, Color to) {
          expect(actual, isNotNull, reason: what);
          expect(actual, isNot(from), reason: 'the $what fade runs');
          expect(actual, isNot(to), reason: 'the $what is still mid-fade');
          expectWithinLevel(
            actual!,
            oklabLerp(from, to, ease.transform(0.5), palette: p),
            reason: 'the $what mix',
          );
        }

        for (final value in [false, true]) {
          final s = _Switch(kind, value: value, live: false);
          await tester.pumpWidget(
            _app(s.build(), platform: TargetPlatform.macOS),
          );
          await tester.pumpAndSettle();
          Color? label() =>
              kind == _Kind.row ? _textColor(tester, _label) : null;
          Color? desc() => kind == _Kind.row ? _textColor(tester, _desc) : null;
          final off = kind == _Kind.row ? p.textDisabled : null;
          final trackOff = value ? p.accentQuiet : p.surface2;
          final trackOn = value ? p.accent : p.surface3;
          expect(_trackFill(tester), trackOff);
          expect(_knobFill(tester), p.text4);
          expect(label(), off);
          expect(desc(), off);

          s.busy.value = true;
          await tester.pump();
          expect(_trackFill(tester), trackOff, reason: 'clock start');
          expect(_knobFill(tester), p.text4, reason: 'clock start');
          await tester.pump(CloudyMotion.tint * 0.5);
          expectMix('track', _trackFill(tester), trackOff, trackOn);
          expectMix('knob', _knobFill(tester), p.text4, p.text);
          if (kind == _Kind.row) {
            expectMix('label', label(), p.textDisabled, p.text2);
            expectMix('description', desc(), p.textDisabled, p.text3);
          }
          await tester.pump(CloudyMotion.tint);
          expect(_trackFill(tester), trackOn);
          expect(_knobFill(tester), p.text);
          expect(label(), kind == _Kind.row ? p.text2 : null);
          expect(desc(), kind == _Kind.row ? p.text3 : null);

          s.busy.value = false;
          await tester.pump();
          await tester.pump(CloudyMotion.tint * 0.5);
          expectMix('track back', _trackFill(tester), trackOn, trackOff);
          expectMix('knob back', _knobFill(tester), p.text, p.text4);
          if (kind == _Kind.row) {
            expectMix('label back', label(), p.text2, p.textDisabled);
            expectMix('description back', desc(), p.text3, p.textDisabled);
          }
          await tester.pump(CloudyMotion.tint);
          expect(_knobFill(tester), p.text4);
          expect(label(), off);
          expect(desc(), off);
        }
      });
    });
  }

  testWidgets('a busy toggle refuses a tap in its Android 48 ring as on its '
      'track; the live one takes it', (tester) async {
    var taps = 0;
    Future<void> pump({required bool busy}) async {
      await tester.pumpWidget(
        routedApp(
          TargetPlatform.android,
          CloudyToggle(
            key: UniqueKey(),
            value: false,
            busy: busy,
            onChanged: (_) => taps++,
            semanticLabel: _label,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await pump(busy: true);
    final ring = ringPoints(tester.getRect(find.byType(CloudyToggle)));
    expect(ring, isNotEmpty, reason: 'the 44x26 track is under 48');
    expect(
      await countTaps(
        tester,
        ring,
        pump: () => pump(busy: true),
        count: () => taps,
      ),
      0,
    );
    expect(
      await countTaps(
        tester,
        ring,
        pump: () => pump(busy: false),
        count: () => taps,
      ),
      ring.length,
    );
  });

  testWidgets('a busy setting row keeps the 48 floor and refuses a tap at its '
      'edge', (tester) async {
    final handle = tester.ensureSemantics();
    final s = _Switch(_Kind.row, busy: true);
    await tester.pumpWidget(routedApp(TargetPlatform.android, s.build()));
    await tester.pumpAndSettle();
    // The tap-target guideline skips a node with no tap action, as a busy row
    // deliberately exposes none: the floor is measured off the row's own box,
    // and it stays the live row's box.
    final busyBox = tester.getSize(s.finder);
    expect(busyBox.height, greaterThanOrEqualTo(48), reason: 'the 48 floor');
    await tester.tapAt(tester.getTopLeft(s.finder) + const Offset(2, 2));
    await tester.pumpAndSettle();
    expect(s.heard, isEmpty);
    s.busy.value = false;
    await tester.pumpAndSettle();
    expect(tester.getSize(s.finder), busyBox, reason: 'the live row box');
    handle.dispose();
  });

  group("Apple's switch", () {
    testWidgets('busy: native hears it with the enabled state, the node reads '
        'enabled with its value and no tap, and a reader tap flips nothing', (
      tester,
    ) async {
      final native = _native(tester);
      final handle = tester.ensureSemantics();
      final view = find.byType(UiKitView);
      await tester.pumpWidget(_app(_Switch(_Kind.toggle, value: true).build()));
      await tester.pumpAndSettle();
      final live = tester.getSemantics(view).flagsCollection;
      final s = _Switch(_Kind.toggle, value: true, busy: true);
      await tester.pumpWidget(_app(s.build()));
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(view).flagsCollection,
        live,
        reason: 'busy reads as the live switch, flag for flag',
      );
      final shown = native.bar(_control);
      expect(shown, containsPair('busy', true));
      expect(shown, containsPair('enabled', true));
      expect(
        tester.getSemantics(view),
        isSemantics(
          label: _label,
          hasToggledState: true,
          isToggled: true,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: false,
        ),
      );
      _readerTap(tester, view);
      await tester.pumpAndSettle();
      expect(s.heard, isEmpty);
      handle.dispose();
    }, variant: _apple);

    testWidgets('busy refuses a flip native reports: no onChanged, and Dart '
        'sends the value back; busy ending takes the next flip', (
      tester,
    ) async {
      final native = _native(tester);
      final s = _Switch(_Kind.toggle, value: true, busy: true);
      await tester.pumpWidget(_app(s.build()));
      await tester.pumpAndSettle();
      final sent = native.barUpdates[_control]?.length ?? 0;
      await native.barEvent(_control, 'changed', {'value': false});
      await tester.pumpAndSettle();
      expect(s.heard, isEmpty);
      final updates = native.barUpdates[_control]!;
      expect(updates.length, sent + 1, reason: 'one update puts it back');
      expect(updates.last, containsPair('value', true));
      expect(updates.last, containsPair('busy', true));

      s.busy.value = false;
      await tester.pumpAndSettle();
      expect(native.bar(_control), containsPair('busy', false));
      await native.barEvent(_control, 'changed', {'value': false});
      await tester.pumpAndSettle();
      expect(s.heard, [false], reason: 'live again');
    }, variant: _apple);

    for (final (label, key) in _keys) {
      testWidgets('a flip that turns it busy keeps focus and its Tab stop, and '
          'a held $label then fires nothing and none of it climbs', (
        tester,
      ) async {
        _native(tester);
        var shortcut = 0;
        final s = _Switch(_Kind.toggle, turnsBusy: true);
        await tester.pumpWidget(
          CallbackShortcuts(
            bindings: {SingleActivator(key): () => shortcut++},
            child: _app(s.build()),
          ),
        );
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(s.node.hasPrimaryFocus, isTrue, reason: 'Tab reaches it');
        await tester.sendKeyEvent(key);
        await tester.pump();
        expect(s.heard, [true]);
        for (var frame = 0; frame < 6; frame++) {
          expect(s.node.hasPrimaryFocus, isTrue, reason: 'focus at $frame');
          await tester.pump(const Duration(milliseconds: 16));
        }
        await _hold(tester, key);
        expect(s.heard, [true], reason: 'busy fires nothing');
        expect(shortcut, 0);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(s.after.hasPrimaryFocus, isTrue, reason: 'Tab goes on');
        await _shiftTab(tester);
        expect(s.node.hasPrimaryFocus, isTrue, reason: 'busy is a stop');
      }, variant: _apple);
    }

    testWidgets('busy with a null onChanged shows enabled and keeps its Tab '
        'stop', (tester) async {
      final native = _native(tester);
      final s = _Switch(_Kind.toggle, busy: true, live: false);
      await tester.pumpWidget(_app(s.build()));
      await tester.pumpAndSettle();
      expect(native.bar(_control), containsPair('enabled', true));
      expect(native.bar(_control), containsPair('busy', true));
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(s.node.hasPrimaryFocus, isTrue);
    }, variant: _apple);

    testWidgets('a busy setting row: its switch hears busy and enabled, and '
        'the row tap flips nothing', (tester) async {
      final native = _native(tester);
      final s = _Switch(_Kind.row, busy: true);
      await tester.pumpWidget(_app(s.build()));
      await tester.pumpAndSettle();
      expect(native.bar(_control), containsPair('busy', true));
      expect(native.bar(_control), containsPair('enabled', true));
      await tester.tap(find.text(_label));
      await tester.tap(find.byType(UiKitView), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(s.heard, isEmpty);
      expect(_textColor(tester, _label), cloudyMocha.text2);
    }, variant: _apple);

    testWidgets("the app's value change while busy reaches native", (
      tester,
    ) async {
      final native = _native(tester);
      final s = _Switch(_Kind.toggle, busy: true);
      await tester.pumpWidget(_app(s.build()));
      await tester.pumpAndSettle();
      s.value.value = true;
      await tester.pumpAndSettle();
      expect(native.bar(_control), containsPair('value', true));
      expect(native.bar(_control), containsPair('busy', true));
      expect(s.heard, isEmpty);
    }, variant: _apple);
  });

  testWidgets(
    'a tooltip around a busy toggle alone is not refused',
    (tester) async {
      _native(tester);
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          CloudyTooltip(
            message: 'Switches accounts',
            child: CloudyToggle(
              value: true,
              busy: true,
              onChanged: (_) {},
              semanticLabel: _label,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      handle.dispose();
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );
}
