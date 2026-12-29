// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The phone press: it shows in the frame the finger lands, a slide-off takes
// it back, it reaches a finger's floor, and it speaks and takes keys as every
// control of the package does.
import 'package:cloudy_xui/cloudy_xui.dart'
    hide CloudyBlockRow, CloudyPressable;
import 'package:cloudy_xui/src/opening.dart' show CloudyOpener;
import 'package:cloudy_xui/src/pressable.dart'
    show CloudyBlockRow, CloudyPressable;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:cloudy_xui/src/tone.dart' show CloudyToneFills;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show RendererBinding, SemanticsRole;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/contrast.dart';
import 'helpers/glide_oracle.dart';
import 'helpers/hit_ring.dart';

const _inside = Key('inside');

Future<void> _pumpRow(
  WidgetTester tester, {
  required VoidCallback? onPressed,
  bool reduce = false,
  bool block = true,
}) {
  final row = CloudyBlockRow.pressable(
    onPressed: onPressed,
    semanticLabel: 'Row',
    padding: EdgeInsets.zero,
    minHeight: 80,
    child: const SizedBox(key: _inside, width: double.infinity, height: 80),
  );
  return tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
        child: child!,
      ),
      home: Center(
        child: SizedBox(
          width: 400,
          child: !block
              ? row
              : CloudyBlock(
                  children: [
                    const CloudyBlockRow(child: SizedBox(height: 40)),
                    row,
                  ],
                ),
        ),
      ),
    ),
  );
}

/// The ground of the one pressable as drawn now, in its own box.
Rect _ground(WidgetTester tester) =>
    (tester.state(find.byType(CloudyPressable)) as CloudyOpener).look;

/// The row's colour in the middle, as painted.
PaintPattern _painted(Color tone) => paints..rrect(color: tone);

void main() {
  testWidgets('a finger that lands shows in that very frame, one that slides '
      'off takes it back and fires nothing', (tester) async {
    var fired = 0;
    await _pumpRow(tester, onPressed: () => fired++);
    final written = tester.getRect(find.byKey(_inside));
    // How far the ground has drawn in, which is as far on every side; what is
    // written on it stands still.
    double sunk() {
      expect(tester.getRect(find.byKey(_inside)), written);
      final ground = _ground(tester);
      final in_ = ground.left;
      expect(
        ground,
        within<Rect>(
          distance: 0.001,
          from: Rect.fromLTRB(in_, in_, 400 - in_, 80 - in_),
        ),
      );
      return in_;
    }

    expect(sunk(), 0);

    final finger = await tester.startGesture(
      tester.getCenter(find.byKey(_inside)),
    );
    await tester.pump();
    // The spring's place one frame of 60 Hz in, of its 2px a side.
    const frame = Duration(microseconds: 16667);
    expect(sunk(), closeTo(2 * glideFrom(downSpring, 0, 1, 0, frame).at, 0.01));
    expect(sunk(), greaterThan(0.25));
    await tester.pump(const Duration(milliseconds: 300));
    expect(sunk(), closeTo(2, 0.01));
    expect(
      find.byType(CloudyPressable),
      _painted(cloudyMocha.surface2),
      reason: 'one tone up',
    );

    await finger.moveBy(const Offset(0, 60));
    await tester.pumpAndSettle();
    expect(sunk(), 0);
    expect(find.byType(CloudyPressable), _painted(cloudyMocha.surface1));
    await finger.up();
    await tester.pumpAndSettle();
    expect(fired, 0);
    await tester.tap(find.byType(CloudyPressable));
    await tester.pumpAndSettle();
    expect(fired, 1);
  });

  testWidgets('under reduced motion the tone answers and nothing moves', (
    tester,
  ) async {
    await _pumpRow(tester, onPressed: () {}, reduce: true);
    final finger = await tester.startGesture(
      tester.getCenter(find.byKey(_inside)),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(_ground(tester), const Rect.fromLTWH(0, 0, 400, 80));
    expect(find.byType(CloudyPressable), _painted(cloudyMocha.surface2));
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a mouse shows the ground a finger does, in its place', (
    tester,
  ) async {
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    // One with a ground of its own, and one that has none at rest.
    for (final block in [true, false]) {
      await _pumpRow(tester, onPressed: () {}, block: block);
      final at = tester.getCenter(find.byKey(_inside));
      await mouse.moveTo(at);
      await tester.pumpAndSettle();
      final under = _ground(tester);
      await mouse.moveTo(Offset.zero);
      await tester.pumpAndSettle();
      final finger = await tester.startGesture(at);
      await tester.pumpAndSettle();
      expect(_ground(tester), under);
      expect(under, const Rect.fromLTWH(0, 0, 400, 80).deflate(block ? 2 : 0));
      await finger.cancel();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('it speaks its name, its role and its state, and a held key '
      'fires it once', (tester) async {
    final handle = tester.ensureSemantics();
    var fired = 0;
    await tester.pumpWidget(
      MaterialApp(
        // On a dark page the ring is the accent's own colour.
        theme: buildCloudyTheme(brightness: Brightness.light),
        home: Center(
          child: Column(
            children: [
              CloudyPressable(
                autofocus: true,
                onPressed: () => fired++,
                semanticLabel: 'Send',
                child: const SizedBox.square(dimension: 40),
              ),
              CloudyBlockRow.pressable(
                onPressed: () {},
                semanticLabel: 'Alerts',
                toggled: true,
                child: const SizedBox(),
              ),
              CloudyBlockRow.pressable(
                onPressed: () {},
                semanticLabel: 'All',
                mixed: true,
                child: const SizedBox(),
              ),
              Semantics(
                role: SemanticsRole.menu,
                explicitChildNodes: true,
                child: CloudyBlockRow.pressable(
                  onPressed: () {},
                  semanticLabel: 'Copy link',
                  role: SemanticsRole.menuItem,
                  child: const SizedBox(),
                ),
              ),
              CloudyPressable(
                onPressed: () {},
                semanticLabel: 'Week',
                button: false,
                selected: true,
                child: const SizedBox(),
              ),
              const CloudyBlockRow.pressable(
                semanticLabel: 'Off',
                child: SizedBox(),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    expect(
      tester.getSemantics(find.bySemanticsLabel('Send')),
      isSemantics(
        label: 'Send',
        isButton: true,
        isEnabled: true,
        isFocusable: true,
        isFocused: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Alerts')),
      isSemantics(
        label: 'Alerts',
        isButton: false,
        hasToggledState: true,
        isToggled: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('All')),
      isSemantics(label: 'All', isButton: false, isCheckStateMixed: true),
    );
    final entry = tester.getSemantics(find.bySemanticsLabel('Copy link'));
    expect(entry, isSemantics(label: 'Copy link', isButton: false));
    expect(entry.role, SemanticsRole.menuItem);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Week')),
      isSemantics(label: 'Week', isButton: false, isSelected: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Off')),
      isSemantics(label: 'Off', isEnabled: false, hasTapAction: false),
    );
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    expect(fired, 1);
    await tester.pumpAndSettle();
    expect(
      find.byType(CloudyPressable).first,
      paints
        ..drrect(color: cloudyLatte.bg)
        ..drrect(color: cloudyLatte.focusRing),
      reason: 'the ring and its keyline',
    );
    handle.dispose();
  });

  testWidgets('with no name of its own a row reads out what it holds, and a '
      'control in it stays a control', (tester) async {
    final handle = tester.ensureSemantics();
    var opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Center(
          child: CloudyBlockRow.pressable(
            onPressed: () => opened++,
            semanticLabel: null,
            child: Row(
              children: [
                const Text('This computer'),
                CloudyPressable(
                  onPressed: () {},
                  semanticLabel: 'Remove',
                  child: const SizedBox.square(dimension: 40),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final row = tester.getSemantics(find.text('This computer'));
    expect(
      row,
      isSemantics(label: 'This computer', isButton: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Remove')),
      isSemantics(label: 'Remove', isButton: true, hasTapAction: true),
    );
    tester.semantics.tap(find.semantics.byLabel('This computer'));
    expect(opened, 1);
    handle.dispose();
  });

  testWidgets('a field in a row keeps its words when the row gets a ground or '
      'loses it', (tester) async {
    Widget row(CloudyTone? tone) => MaterialApp(
      theme: buildCloudyTheme(),
      home: Material(
        child: CloudyBlockRow(tone: tone, child: const TextField()),
      ),
    );
    await tester.pumpWidget(row(null));
    await tester.enterText(find.byType(TextField), 'a name');
    for (final tone in [CloudyTone.plain, CloudyTone.stopped, null]) {
      await tester.pumpWidget(row(tone));
      await tester.pumpAndSettle();
      expect(find.text('a name'), findsOneWidget);
    }
  });

  testWidgets('its band answers a finger and no mouse, and its look and its '
      'cursor stay inside', (tester) async {
    var fired = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme().copyWith(platform: TargetPlatform.linux),
        home: Center(
          child: CloudyPressable(
            onPressed: () => fired++,
            semanticLabel: 'Page 3',
            touchBand: const EdgeInsets.all(10),
            cursor: SystemMouseCursors.basic,
            child: const SizedBox.square(key: _inside, dimension: 30),
          ),
        ),
      ),
    );
    final box = tester.getRect(find.byType(CloudyPressable));
    expect(box.size, const Size.square(50));
    expect(tester.getRect(find.byKey(_inside)), box.deflate(10));
    final band = box.topCenter + const Offset(0, 4);
    await tester.tapAt(band);
    expect(fired, 1);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: band);
    addTearDown(mouse.removePointer);
    await mouse.down(band);
    await mouse.up();
    expect(fired, 1);
    await mouse.moveTo(box.center);
    await tester.pumpAndSettle();
    expect(
      RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
      SystemMouseCursors.basic,
    );
  });

  testWidgets('a finger reaches 48 on Android and 44 on iOS round a 40 '
      'button', (tester) async {
    var fired = 0;
    await expectPhoneRings(
      tester,
      build: () => CloudyPressable(
        onPressed: () => fired++,
        semanticLabel: 'Attach',
        child: const SizedBox.square(key: _inside, dimension: 40),
      ),
      box: find.byType(CloudyPressable),
      height: 40,
      count: () => fired,
    );
  });

  test('every ink a row sets reads on every tone, at rest and pressed', () {
    for (final p in [cloudyMocha, cloudyLatte]) {
      for (final tone in CloudyTone.values) {
        for (final nested in [false, true]) {
          final fills = CloudyToneFills.of(tone, p, nested: nested);
          for (final fill in [fills.rest, fills.up]) {
            for (final ink in [p.text, p.text2, p.text3, p.text4]) {
              expect(
                contrastRatio(ink, fill),
                greaterThanOrEqualTo(4.5),
                reason: '$tone nested $nested $ink on $fill',
              );
            }
          }
        }
      }
      expect(contrastRatio(p.onInk, p.ink), greaterThanOrEqualTo(4.5));
      for (final ground in [p.track, p.said]) {
        expect(contrastRatio(p.text4, ground), greaterThanOrEqualTo(4.5));
      }
    }
  });
}
