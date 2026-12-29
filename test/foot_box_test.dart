// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A typing box and the tabs in one foot are one block: whatever the two do, no
// picture on the way shows a second ground in it or the page through it, and
// the tabs work while the box stands open.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/composer_keyboard.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const Duration _frame = Duration(milliseconds: 16);

// A page nothing of the block looks like, under a veil or a scrim either.
const Color _page = Color(0xFF00FF00);

final GlobalKey _screen = GlobalKey();

class _Home extends StatefulWidget {
  const _Home(this.box);

  final CloudyComposerController box;

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  int tab = 0;

  void _send() {
    widget.box
      ..take()
      ..close();
    Navigator.push(
      context,
      CloudyPageRoute<void>(
        from: 'start',
        builder: (_) => CloudyScreen(body: (_, _) => const SizedBox.expand()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => CloudyScreen(
    body: (_, _) => const ColoredBox(color: _page, child: SizedBox.expand()),
    foot: CloudyFoot(
      children: [
        CloudyComposer(
          key: const ValueKey('box'),
          id: 'start',
          controller: widget.box,
          dimsPage: true,
          hint: 'Start',
          tools: [
            CloudyComposerTool(label: 'Folder', onPressed: () {}),
            CloudyComposerTool(label: 'Account', onPressed: () {}),
          ],
          onSend: _send,
        ),
        CloudyTabBar(
          items: const [
            CloudyTabBarItem(icon: CloudyIcons.grid, label: 'Home'),
            CloudyTabBarItem(icon: CloudyIcons.bell, label: 'Inbox'),
          ],
          selectedIndex: tab,
          onSelected: (to) => setState(() => tab = to),
        ),
      ],
    ),
  );
}

Future<CloudyComposerController> _pump(WidgetTester tester) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = const Size(400, 800);
  addTearDown(tester.view.reset);
  addTearDown(CloudyKeyboardWatch.debugForget);
  final box = CloudyComposerController();
  addTearDown(box.dispose);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _screen,
      child: MaterialApp(
        theme: buildCloudyTheme(),
        home: CloudyFlight(child: _Home(box)),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return box;
}

/// The colours of the picture from the point [from] down to [to].
Future<List<Color>> _down(WidgetTester tester, Offset from, double to) async {
  late final ByteData bytes;
  await tester.runAsync(() async {
    final screen =
        _screen.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await screen.toImage();
    bytes = (await image.toByteData())!;
    image.dispose();
  });
  final x = from.dx.round();
  return [
    for (var y = from.dy.ceil(); y < to.floor(); y++)
      Color.fromARGB(
        255,
        bytes.getUint8((y * 400 + x) * 4),
        bytes.getUint8((y * 400 + x) * 4 + 1),
        bytes.getUint8((y * 400 + x) * 4 + 2),
      ),
  ];
}

Rect _block(WidgetTester tester) =>
    tester.getRect(find.byType(CloudyFoot, skipOffstage: false));

void main() {
  Future<void> keyboard(
    WidgetTester tester, {
    required double from,
    required double to,
    required int pictures,
    required Future<void> Function(int i) each,
  }) async {
    for (var i = 1; i <= pictures; i++) {
      final share = (i / 6).clamp(0.0, 1.0);
      tester.view.viewInsets = FakeViewPadding(
        bottom: from + (to - from) * share,
      );
      await tester.pump(_frame);
      await each(i);
    }
  }

  testWidgets('the box and the tabs under it lie on one ground in every '
      'picture, open, shut and turned round', (tester) async {
    final box = await _pump(tester);
    final ground = CloudyTokens.of(tester.element(find.byType(CloudyFoot)))
        .palette
        .surface1;
    // Down the side of the block: past everything that lies on it, and clear of
    // the corners it ends in.
    Future<void> one(int i) async {
      final block = _block(tester).deflate(20);
      final side = await _down(
        tester,
        Offset(block.left - 19, block.top),
        block.bottom,
      );
      expect(side.toSet(), {ground}, reason: 'picture $i');
    }

    box.focus.requestFocus();
    await keyboard(tester, from: 0, to: 300, pictures: 24, each: one);
    box.focus.unfocus();
    await keyboard(tester, from: 300, to: 0, pictures: 24, each: one);
    // Shut before it is open.
    box.focus.requestFocus();
    await keyboard(tester, from: 0, to: 300, pictures: 8, each: one);
    box.focus.unfocus();
    await keyboard(tester, from: 300, to: 0, pictures: 24, each: one);
    // Open with no keyboard on the screen, the tabs stay.
    box.expand();
    await keyboard(tester, from: 0, to: 0, pictures: 24, each: one);
  });

  testWidgets('with a keyboard the block makes one move: the box in it goes '
      'along with that, neither ahead of it nor after it', (tester) async {
    // Google's keyboard on a phone, every 8 ms (measured 2026-12-25).
    const comes = [
      ...[15.0, 44.0, 83.0, 129.0, 177.0, 208.0, 231.0, 252.0, 268.0, 283.0],
      ...[293.0, 302.0, 311.0, 318.0, 324.0, 330.0, 334.0, 338.0, 341.0, 344.0],
      ...[346.0, 350.0, 351.0, 353.0, 353.0, 355.0, 356.0, 356.0, 356.0, 356.0],
    ];
    const leaves = [
      ...[354.0, 348.0, 333.0, 308.0, 275.0, 227.0, 187.0, 154.0, 123.0, 101.0],
      ...[82.0, 65.0, 53.0, 43.0, 33.0, 26.0, 20.0, 14.0, 10.0, 6.0],
      ...[0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
    ];
    final box = await _pump(tester);
    double tall() => tester.getSize(find.byType(CloudyComposer)).height;
    final slim = tall();

    // The box's height in each picture; the block's upper edge gets faster,
    // then slower, and never turns.
    Future<List<double>> move(List<double> keyboard, {required int to}) async {
      final heights = <double>[];
      final steps = <double>[];
      var top = _block(tester).top;
      for (final height in keyboard) {
        tester.view.viewInsets = FakeViewPadding(bottom: height);
        await tester.pump(const Duration(milliseconds: 8));
        steps.add((_block(tester).top - top) * to);
        top = _block(tester).top;
        heights.add(tall());
      }
      final fastest = steps.indexOf(steps.reduce(math.max));
      for (var i = 1; i < steps.length; i++) {
        final more = steps[i] - steps[i - 1];
        // The heights are whole numbers, two of them in every step.
        expect(
          i <= fastest ? -more : more,
          lessThanOrEqualTo(3),
          reason: 'picture $i of $steps',
        );
        expect(steps[i], greaterThan(-0.5), reason: 'picture $i of $steps');
      }
      return heights;
    }

    // How much of its way open the box has behind it.
    double share(double height, double whole) =>
        (height - slim) / (whole - slim);

    box.focus.requestFocus();
    final up = await move(comes, to: -1);
    expect(up.last, greaterThan(slim + 20));
    expect(
      share(up[8], up.last),
      inInclusiveRange(0.35, 0.75),
      reason: 'the keyboard has three quarters behind it: $up',
    );
    expect(
      share(up[14], up.last),
      greaterThan(0.75),
      reason: 'the keyboard has nine tenths behind it: $up',
    );
    box.focus.unfocus();
    final down = await move(leaves, to: 1);
    expect(down.last, slim);
    expect(
      share(down[5], up.last),
      inInclusiveRange(0.35, 0.75),
      reason: 'a third of the keyboard is gone: $down',
    );
    expect(
      share(down[13], up.last),
      lessThan(0.2),
      reason: 'the tabs are about to be uncovered: $down',
    );
  });

  testWidgets('a page that grows out of the box leaves no gap to the block, '
      'however fast the keyboard goes meanwhile', (tester) async {
    final box = await _pump(tester);
    box.focus.requestFocus();
    await keyboard(tester, from: 0, to: 300, pictures: 6, each: (_) async {});
    await tester.pumpAndSettle();
    box.text.text = 'Clean the old logs';
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Send'));
    await keyboard(
      tester,
      from: 300,
      to: 0,
      pictures: 16,
      each: (i) async {
        final block = _block(tester);
        final all = await _down(
          tester,
          Offset(block.left + 30, 0),
          block.bottom - 20,
        );
        final below = all.skipWhile((color) => color.g > color.b + 0.1);
        expect(
          below.where((color) => color.g > color.b + 0.1),
          isEmpty,
          reason: 'the page shows under the card in picture $i',
        );
      },
    );
    await tester.pumpAndSettle();
  });

  testWidgets('a list that shuts keeps the round corners it shares with the '
      'box down to the last picture', (tester) async {
    final box = await _pump(tester);
    box.showShelf(
      (_) => const SizedBox(key: ValueKey('rows'), height: 200),
      id: 'rows',
    );
    await tester.pumpAndSettle();
    box.closeShelf();
    var low = 0;
    for (var i = 1; i < 40; i++) {
      await tester.pump(_frame);
      final rows = find.byKey(const ValueKey('rows'));
      if (rows.evaluate().isEmpty) break;
      final block = _block(tester);
      final out = block.top - (tester.getRect(rows).top - CloudySpace.nested);
      // Lower than this the edge of the page is free beside the round corner.
      if (out <= 0 || out > 10) continue;
      low++;
      Future<List<Color>> at(double x) =>
          _down(tester, block.topLeft + Offset(x, -2), block.top);
      expect(
        await at(1),
        await at(-3),
        reason: 'the list lies beside the corner in picture $i',
      );
    }
    expect(low, greaterThan(2));
  });

  testWidgets('a tap on a tab under the open box opens that tab and shuts the '
      'box, one on the page only shuts it', (tester) async {
    final box = await _pump(tester);
    box.expand();
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(200, 200));
    await tester.pumpAndSettle();
    expect(box.open, isFalse);
    expect(tester.state<_HomeState>(find.byType(_Home)).tab, 0);

    box.expand();
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(find.text('Inbox')));
    await tester.pumpAndSettle();
    expect(tester.state<_HomeState>(find.byType(_Home)).tab, 1);
    expect(box.open, isFalse);
  });

  testWidgets('under the row that leads to the end of a chat the box has a '
      'ground of its own', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 800);
    addTearDown(tester.view.reset);
    final box = CloudyComposerController();
    final chat = CloudyChatController();
    addTearDown(box.dispose);
    addTearDown(chat.dispose);
    await tester.pumpWidget(
      RepaintBoundary(
        key: _screen,
        child: MaterialApp(
          theme: buildCloudyTheme(),
          home: CloudyFlight(
            child: CloudyScreen(
              body: (_, _) =>
                  const ColoredBox(color: _page, child: SizedBox.expand()),
              foot: CloudyJumpRow(
                controller: chat,
                child: CloudyComposer(
                  controller: box,
                  hint: 'Message',
                  onSend: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final at = tester.getRect(find.byType(CloudyComposer));
    // Beside every word and button, clear of the round corners.
    final ground = await _down(
      tester,
      Offset(at.left + 3, at.top + 22),
      at.bottom - 22,
    );
    final p = CloudyTokens.of(tester.element(find.byType(CloudyComposer)))
        .palette;
    expect(ground, isNotEmpty);
    expect(ground, everyElement(isSameColorAs(p.surface1)));
  });
}
