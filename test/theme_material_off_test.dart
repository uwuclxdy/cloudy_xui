// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// buildCloudyTheme turns Material's own feedback off: an InkWell or an
// InkResponse paints no splash, no pressed highlight, no hover and no focus
// fill (the web's controls carry their own states and a focus ring, never an
// ink), and an elevated Material surface paints its own colour with no tonal
// overlay (the web's raised surfaces are a tone plus the measured coats). Every
// pin reads the painted pixels, both brightnesses.
import 'dart:typed_data';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const ValueKey<String> _boundary = ValueKey('boundary');
const ValueKey<String> _target = ValueKey('target');

/// Every distinct colour painted inside the boundary.
Future<Set<Color>> _painted(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_boundary),
  );
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData();
    image.dispose();
    return data!;
  });
  return _colors(bytes!);
}

Set<Color> _colors(ByteData bytes) => {
  for (var i = 0; i < bytes.lengthInBytes; i += 4)
    Color.fromARGB(
      bytes.getUint8(i + 3),
      bytes.getUint8(i),
      bytes.getUint8(i + 1),
      bytes.getUint8(i + 2),
    ),
};

/// The ink host: a 160x80 Material in surface1 holding [ink], inside the
/// boundary, under the cloudy theme for [brightness].
Widget _inkApp(Brightness brightness, Widget ink, CloudyPalette p) =>
    MaterialApp(
      theme: buildCloudyTheme(brightness: brightness),
      home: Align(
        alignment: Alignment.topLeft,
        child: RepaintBoundary(
          key: _boundary,
          child: Material(
            color: p.surface1,
            child: SizedBox(width: 160, height: 80, child: ink),
          ),
        ),
      ),
    );

void main() {
  for (final (brightness, p) in [
    (Brightness.dark, cloudyMocha),
    (Brightness.light, cloudyLatte),
  ]) {
    final name = brightness.name;
    for (final (kind, build) in [
      (
        'InkWell',
        (FocusNode node) => InkWell(
          key: _target,
          focusNode: node,
          onTap: () {},
          child: const SizedBox.expand(),
        ),
      ),
      (
        'InkResponse',
        (FocusNode node) => InkResponse(
          key: _target,
          focusNode: node,
          onTap: () {},
          child: const SizedBox.expand(),
        ),
      ),
    ]) {
      testWidgets('$name: a held press on an $kind paints no splash or '
          'highlight', (tester) async {
        final node = FocusNode();
        addTearDown(node.dispose);
        await tester.pumpWidget(_inkApp(brightness, build(node), p));
        expect(await _painted(tester), {p.surface1});
        final press = await tester.startGesture(
          tester.getCenter(find.byKey(_target)),
        );
        // Mid-splash, then past the highlight's 200ms fade-in.
        await tester.pump(const Duration(milliseconds: 100));
        expect(await _painted(tester), {p.surface1}, reason: 'mid-splash');
        await tester.pump(const Duration(milliseconds: 250));
        expect(await _painted(tester), {p.surface1}, reason: 'held');
        await press.up();
        await tester.pump(const Duration(milliseconds: 50));
        expect(await _painted(tester), {p.surface1}, reason: 'released');
        await tester.pumpAndSettle();
      });

      testWidgets('$name: a hovered $kind paints no hover fill', (
        tester,
      ) async {
        final node = FocusNode();
        addTearDown(node.dispose);
        await tester.pumpWidget(_inkApp(brightness, build(node), p));
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        addTearDown(mouse.removePointer);
        await mouse.moveTo(tester.getCenter(find.byKey(_target)));
        await tester.pumpAndSettle();
        expect(await _painted(tester), {p.surface1});
      });

      testWidgets('$name: a keyboard-focused $kind paints no focus fill', (
        tester,
      ) async {
        FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.alwaysTraditional;
        addTearDown(
          () => FocusManager.instance.highlightStrategy =
              FocusHighlightStrategy.automatic,
        );
        final node = FocusNode();
        addTearDown(node.dispose);
        await tester.pumpWidget(_inkApp(brightness, build(node), p));
        node.requestFocus();
        await tester.pumpAndSettle();
        expect(node.hasFocus, isTrue);
        expect(await _painted(tester), {p.surface1});
      });
    }

    testWidgets('$name: a scrolled-under AppBar paints its own tone', (
      tester,
    ) async {
      // AppBar is the M3 surface that falls back to the scheme's surfaceTint
      // (every other M3 default is transparent already), and it lifts to its
      // scrolled-under elevation (3) once content passes under it.
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(brightness: brightness),
          home: Scaffold(
            appBar: PreferredSize(
              preferredSize: const Size.fromHeight(56),
              child: RepaintBoundary(
                key: _boundary,
                child: AppBar(backgroundColor: p.surface1),
              ),
            ),
            body: ListView(
              children: [
                for (var i = 0; i < 40; i++) const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      );
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      final bar = tester.widget<Material>(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.byType(Material),
        ),
      );
      expect(bar.elevation, 3, reason: 'scrolled under');
      expect(await _painted(tester), {p.surface1});
    });
  }
}
