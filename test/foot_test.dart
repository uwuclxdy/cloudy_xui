// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The foot: a part joins and leaves by moving, its state and its text survive
// what happens round it, and its tabs make room for the keyboard.
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/keyboards.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const Duration _frame = Duration(milliseconds: 16);

const List<CloudyTabBarItem> _tabs = [
  CloudyTabBarItem(icon: CloudyIcons.grid, label: 'Home'),
  CloudyTabBarItem(icon: CloudyIcons.bell, label: 'Inbox'),
];

void main() {
  late StateSetter change;
  var row = false;
  var box = true;
  var built = 0;

  Future<void> pump(WidgetTester tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 800);
    addTearDown(tester.view.reset);
    row = false;
    box = true;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: StatefulBuilder(
          builder: (context, setState) {
            change = setState;
            return CloudyScreen(
              body: (context, padding) => ListView(
                padding: padding,
                children: [
                  for (var i = 0; i < 60; i++)
                    Builder(
                      builder: (context) {
                        built++;
                        return SizedBox(height: 40, child: Text('row $i'));
                      },
                    ),
                ],
              ),
              foot: CloudyFoot(
                children: [
                  if (row)
                    const SizedBox(
                      key: ValueKey('end'),
                      height: 48,
                      child: Text('To the end'),
                    ),
                  if (box)
                    const SizedBox(
                      key: ValueKey('box'),
                      height: 52,
                      child: TextField(),
                    ),
                  CloudyTabBar(
                    items: _tabs,
                    selectedIndex: 0,
                    onSelected: (_) {},
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  double top(WidgetTester tester) =>
      tester.getTopLeft(find.byType(CloudyFoot)).dy;

  testWidgets('a part joins and leaves by moving the upper edge, turned round '
      'it goes back from where it is, and what is typed stays', (tester) async {
    await pump(tester);
    await tester.enterText(find.byType(TextField), 'half a message');
    await tester.pumpAndSettle();
    // 52 of box, 8 between, 60 of tabs, 14 off the screen's bottom.
    const rest = 800.0 - 14 - 60 - 8 - 52;
    expect(top(tester), rest);
    change(() => row = true);
    await tester.pump();
    built = 0;
    final up = <double>[];
    for (var i = 0; i < 6; i++) {
      await tester.pump(_frame);
      up.add(top(tester));
    }
    expect(built, 0, reason: 'a move builds no row');
    expect(up, [...up]..sort((a, b) => b.compareTo(a)), reason: 'only up');
    expect(up.first, inExclusiveRange(rest - 50, rest), reason: 'no jump');
    change(() => row = false);
    await tester.pump();
    expect(top(tester), closeTo(up.last, 12), reason: 'from where it is');
    await tester.pumpAndSettle();
    expect(top(tester), rest);
    expect(find.text('To the end'), findsNothing);
    expect(find.text('half a message'), findsOneWidget);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
      isTrue,
    );
  });

  testWidgets('one part leaves while another still comes', (tester) async {
    await pump(tester);
    change(() => row = true);
    await tester.pump();
    await tester.pump(_frame * 3);
    change(() => box = false);
    await tester.pump();
    var last = top(tester);
    for (var i = 0; i < 40; i++) {
      await tester.pump(_frame);
      expect((top(tester) - last).abs(), lessThan(14), reason: 'frame $i');
      last = top(tester);
    }
    await tester.pumpAndSettle();
    // The row's 48 over the tabs.
    expect(top(tester), 800 - 14 - 60 - 8 - 48);
  });

  /// A keyboard on its way from [from] to [to] over [frames] frames, the
  /// phone's gesture bar 34 high: where the box's lower edge is in each.
  Future<List<double>> keyboard(
    WidgetTester tester, {
    required double from,
    required double to,
    int frames = 18,
  }) async {
    final at = <double>[];
    for (var i = 1; i <= frames + 40; i++) {
      final share = Curves.fastOutSlowIn.transform(math.min(1, i / frames));
      final up = from + (to - from) * share;
      tester.view
        ..viewInsets = FakeViewPadding(bottom: up)
        ..padding = FakeViewPadding(bottom: math.max(0, 34 - up));
      await tester.pump(_frame);
      at.add(tester.getBottomLeft(find.byType(TextField)).dy);
    }
    return at;
  }

  Rect tabs(WidgetTester tester) => tester.getRect(find.byType(CloudyTabBar));

  testWidgets('the box goes up with the keyboard and down with it, never the '
      'other way, and the tabs stand still', (tester) async {
    await pump(tester);
    tester.view
      ..viewPadding = const FakeViewPadding(bottom: 34)
      ..padding = const FakeViewPadding(bottom: 34);
    await tester.pumpAndSettle();
    const rest = 800.0 - 34 - 8 - 60 - 8;
    expect(tester.getBottomLeft(find.byType(TextField)).dy, rest);
    final stood = tabs(tester);
    expect(stood.top, rest + 8);

    final up = await keyboard(tester, from: 0, to: 300);
    var last = rest;
    for (final y in up) {
      expect(y, lessThanOrEqualTo(last + 0.5), reason: '$up');
      last = y;
    }
    expect(last, 800 - 300 - 8);
    expect(tabs(tester), stood);

    final down = await keyboard(tester, from: 300, to: 0);
    for (final y in down) {
      expect(y, greaterThanOrEqualTo(last - 0.5), reason: '$down');
      last = y;
    }
    expect(last, rest);
    expect(tabs(tester), stood);
  });

  testWidgets('a row of keys that is lower than the tabs leaves none of them '
      'half covered', (tester) async {
    await pump(tester);
    // As with a keyboard on a cable.
    tester.view.viewInsets = const FakeViewPadding(bottom: 30);
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pumpAndSettle();
    final tab = find.text('Home').hitTestable();
    expect(tab, findsNothing);
    expect(tester.getBottomLeft(find.byType(TextField)).dy, 800 - 30 - 8);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 48);
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pumpAndSettle();
    expect(tab, findsNothing);
    expect(tester.getBottomLeft(find.byType(TextField)).dy, 800 - 48 - 8);
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();
    expect(tab, findsOne);
  });

  testWidgets('where Android tells how low the keys will be, the tabs are gone '
      'when those stand, in one move', (tester) async {
    addTearDown(CloudyKeyboards.instance.debugForget);
    CloudyKeyboards.instance.watch();
    await pump(tester);
    // The told height reaches down to the screen's edge, under the safe area.
    tester.view.viewPadding = const FakeViewPadding(bottom: 16);
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'cloudy_xui/keyboard',
      const StandardMethodCodec().encodeMethodCall(
        const MethodCall('changed', {
          'keys': true,
          'shows': true,
          'height': 60,
        }),
      ),
      (_) {},
    );
    for (var up = 5.0; up <= 60; up += 5) {
      tester.view.viewInsets = FakeViewPadding(bottom: up);
      await tester.pump(_frame);
    }
    expect(find.text('Home').hitTestable(), findsNothing);
    expect(tester.getBottomLeft(find.byType(TextField)).dy, 800 - 60 - 8);
  });

  testWidgets('tabs with nothing but a wrapper round them stay under a '
      'keyboard, and a field of the page is seen over it; one beside them '
      'rises with them', (tester) async {
    final semantics = tester.ensureSemantics();
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 800)
      ..padding = const FakeViewPadding(bottom: 16)
      ..viewPadding = const FakeViewPadding(bottom: 16);
    addTearDown(tester.view.reset);
    final field = FocusNode();
    addTearDown(field.dispose);
    final bar = CloudyTabBar(
      items: _tabs,
      selectedIndex: 0,
      onSelected: (_) {},
    );
    for (final (foot, rises) in [
      (SafeArea(child: bar), 0.0),
      (
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [const TextField(), bar],
        ),
        284.0,
      ),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          home: CloudyScreen(
            key: ValueKey(rises),
            body: (context, padding) => ListView(
              padding: padding,
              children: [
                const SizedBox(height: 560),
                TextField(key: const Key('field'), focusNode: field),
              ],
            ),
            foot: foot,
          ),
        ),
      );
      final stood = tester.getRect(find.byType(CloudyTabBar));
      field.requestFocus();
      for (var up = 20.0; up <= 300; up += 20) {
        tester.view.viewInsets = FakeViewPadding(bottom: up);
        await tester.pump(_frame);
      }
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byType(CloudyTabBar)),
        stood.translate(0, -rises),
      );
      expect(
        tester.getRect(find.byKey(const Key('field'))).bottom,
        lessThanOrEqualTo(500),
      );
      expect(
        find.semantics.byLabel('Home'),
        rises == 0 ? findsNothing : findsOne,
      );
      field.unfocus();
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byType(CloudyTabBar)), stood);
      expect(find.semantics.byLabel('Home'), findsOne);
    }
    semantics.dispose();
  });
}
