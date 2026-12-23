// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The toast stack's column past its moves' shapes: it paints oldest first,
// as `Column` and the web's DOM order do, so a toast's float shadow falls
// behind the newer toast under it; a move whose target lands behind the
// pose carries the speed it had through the turn; a batch of arrivals rises
// no faster than one arrival; and the column answers dry layout and
// intrinsics as its layout does.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/bar_samples.dart';

const _frame = Duration(milliseconds: 16);

final Finder _body = find.byKey(const ValueKey('cloudyToastBody'));

Finder _toast(String title) =>
    find.ancestor(of: find.text(title), matching: _body);

Finder _slot(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(CloudyToast));

void _window(WidgetTester tester, {double bottom = 0}) =>
    sizeWindow(tester, width: 412, height: 915, top: 0, bottom: bottom);

Widget _app({
  TargetPlatform platform = TargetPlatform.macOS,
  Brightness brightness = Brightness.dark,
  Widget? home,
}) => MaterialApp(
  theme: buildCloudyTheme(brightness: brightness).copyWith(platform: platform),
  builder: (context, child) => CloudyToastStack(child: child!),
  home: home ?? const SizedBox.expand(key: ValueKey('page')),
);

CloudyScaffold _barPage({required bool tabBar}) => CloudyScaffold(
  tabBar: tabBar
      ? CloudyTabBar(items: tabItems, selectedIndex: 0, onSelected: (_) {})
      : null,
  body: const SizedBox.expand(key: ValueKey('page')),
);

void _show(WidgetTester tester, String title) => CloudyToast.show(
  tester.element(find.byKey(const ValueKey('page'))),
  title: title,
  message: 'Production updated to v3.2.1.',
);

Future<void> _drain(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 6));
  await tester.pumpAndSettle();
}

/// The stack's painted RGBA at [spot], read off the frame on screen.
Future<List<int>> _pixel(WidgetTester tester, Offset spot) async {
  final rgba = await tester.runAsync(() async {
    final image = await captureImage(
      tester.element(find.byType(CloudyToastStack)),
    );
    // Raw straight RGBA, ByteData's own default format.
    final data = await image.toByteData();
    final i = (spot.dy.round() * image.width + spot.dx.round()) * 4;
    image.dispose();
    return [for (var c = 0; c < 4; c++) data!.getUint8(i + c)];
  });
  return rgba!;
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('${brightness.name}: an older toast casts its shadow behind '
        'the newer toast under it, which paints as a lone toast does', (
      tester,
    ) async {
      _window(tester);
      final shadows = debugDisableShadows;
      debugDisableShadows = false;
      try {
        await tester.pumpWidget(_app(brightness: brightness));
        _show(tester, 'A');
        await tester.pumpAndSettle();
        final lone = tester.getRect(_toast('A'));
        final alone = await _pixel(tester, lone.topLeft.translate(30, 6));
        _show(tester, 'B');
        await tester.pumpAndSettle();
        final lower = tester.getRect(_toast('B'));
        expect(lower.top, lone.top, reason: 'B rests where A rested alone');
        final under = await _pixel(tester, lower.topLeft.translate(30, 6));
        for (var c = 0; c < 4; c++) {
          expect(
            (under[c] - alone[c]).abs(),
            lessThanOrEqualTo(1),
            reason:
                'channel $c, 6px below the lower toast top: $under, '
                'a lone toast: $alone',
          );
        }
        await _drain(tester);
      } finally {
        debugDisableShadows = shadows;
      }
    });
  }

  for (final platform in [TargetPlatform.macOS, TargetPlatform.android]) {
    testWidgets('${platform.name}: a target landing behind a rising stack '
        'turns it with the speed it had, never a dead stop', (tester) async {
      _window(tester, bottom: osBottom);
      Widget app({required bool bar}) => _app(
        platform: platform,
        home: _barPage(tabBar: bar),
      );
      await tester.pumpWidget(app(bar: true));
      await tester.pumpAndSettle();
      _show(tester, 'A');
      await tester.pumpAndSettle();
      final tops = <double>[tester.getRect(_slot('A')).top];
      _show(tester, 'B');
      for (var i = 0; i < 40; i++) {
        if (i == 3) {
          // Two frames into the arrival's rise, the bar goes: the stack's
          // rest drops below where it stands.
          await tester.pumpWidget(app(bar: false), duration: _frame);
        } else {
          await tester.pump(_frame);
        }
        tops.add(tester.getRect(_slot('A')).top);
      }
      // The frame the bar left is tops[4]; its step is the rise's last.
      final before = tops[4] - tops[3];
      final after = tops[5] - tops[4];
      expect(before, lessThan(-2), reason: 'the rise is under way: $tops');
      expect(
        after,
        lessThanOrEqualTo(before / 2),
        reason: 'the turn keeps at least half the speed it had: $tops',
      );
      await tester.pumpAndSettle();
      // At rest with no bar: B on the edge, 24 over the home indicator.
      expect(
        tester.getRect(_slot('A')).bottom,
        closeTo(
          915 - osBottom - 24 - tester.getSize(_slot('B')).height - 8,
          0.01,
        ),
      );
      await _drain(tester);
    });

    // A burst catches up in fast steps (the stack lags below its edge), so its
    // bound is half a slot, as toast_burst_test pins with the burst's other
    // bounds; a lone move keeps the third-of-a-slot bound elsewhere.
    testWidgets('${platform.name}: six arrivals 48ms apart never move a '
        'toast more than half a slot in a frame', (tester) async {
      _window(tester);
      await tester.pumpWidget(_app(platform: platform));
      final titles = [for (var i = 0; i < 6; i++) 'T$i'];
      final tops = {for (final t in titles) t: <double>[]};
      double? slot;
      for (var i = 0; i < 90; i++) {
        // A show every third frame: 48ms apart.
        if (i % 3 == 0 && i ~/ 3 < 6) _show(tester, 'T${i ~/ 3}');
        await tester.pump(_frame);
        for (final t in titles) {
          final f = _slot(t);
          tops[t]!.add(
            f.evaluate().isEmpty ? double.nan : tester.getRect(f).top,
          );
        }
        slot ??= find.text('T0').evaluate().isEmpty
            ? null
            : tester.getSize(_slot('T0')).height + 8;
      }
      for (final t in titles) {
        final s = tops[t]!;
        for (var i = 1; i < s.length; i++) {
          if (s[i].isNaN || s[i - 1].isNaN) continue;
          expect(
            (s[i] - s[i - 1]).abs(),
            lessThanOrEqualTo(slot! / 2),
            reason: '$t frame $i: ${s.map((v) => v.toStringAsFixed(1))}',
          );
        }
      }
      // At most three show: the three oldest left through their exits.
      final up = [
        for (final t in titles)
          if (_slot(t).evaluate().isNotEmpty) t,
      ];
      expect(up, titles.sublist(3));
      for (var i = 1; i < up.length; i++) {
        expect(
          tester.getRect(_slot(up[i])).top -
              tester.getRect(_slot(up[i - 1])).bottom,
          8,
        );
      }
      await _drain(tester);
    });
  }

  testWidgets("the column's dry layout and intrinsics match its layout", (
    tester,
  ) async {
    _window(tester);
    await tester.pumpWidget(_app());
    _show(tester, 'A');
    _show(tester, 'B');
    await tester.pumpAndSettle();
    final a = tester.renderObject<RenderBox>(_slot('A'));
    final b = tester.renderObject<RenderBox>(_slot('B'));
    final column = a.parent!.parent! as RenderBox;
    expect(b.parent!.parent, same(column));
    final width = column.size.width;
    expect(column.getDryLayout(BoxConstraints(maxWidth: width)), column.size);
    final height = a.size.height + 8 + b.size.height;
    expect(column.size.height, height);
    expect(column.getMinIntrinsicHeight(width), height);
    expect(column.getMaxIntrinsicHeight(width), height);
    for (final (name, of) in [
      ('min', (RenderBox box) => box.getMinIntrinsicWidth(double.infinity)),
      ('max', (RenderBox box) => box.getMaxIntrinsicWidth(double.infinity)),
    ]) {
      expect(of(column), greaterThan(0), reason: '$name intrinsic width');
      expect(
        of(column),
        of(a) > of(b) ? of(a) : of(b),
        reason: '$name intrinsic width: the widest toast',
      );
    }
    await _drain(tester);
  });
}
