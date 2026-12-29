// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// Caret's eye writes an answer: he is back whatever becomes of it, an answer
// that was there before is not written again, his ways come in turn, and a
// frame of it costs next to nothing.
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui show SemanticsAction, SemanticsActionEvent;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/caret_act.dart';
import 'package:cloudy_xui/src/caret_figure.dart';
import 'package:cloudy_xui/src/caret_pose.dart';
import 'package:cloudy_xui/src/caret_way.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/drawn_frames.dart';

const _frame = Duration(milliseconds: 16);
const _said = 'The login loop is fixed, and all tests pass.';

/// Paragraphs and tables (`| `) as an app draws them out of what an agent has
/// said so far.
Widget _prose(String said) => CloudyProse(
  children: [
    for (final block in said.split('\n\n'))
      if (block.startsWith('| '))
        CloudyProseTable(
          head: const ['Cookie', 'Now'],
          rows: [
            for (final row in block.substring(2).split('\n'))
              [for (final cell in row.split('|')) TextSpan(text: cell)],
          ],
        )
      else
        CloudyProseParagraph(TextSpan(text: block)),
  ],
);

void main() {
  late StateSetter change;

  // What stands in the chat: the words of its answer, whether more come, and
  // whether the app shows the buttons under it once none do.
  String? text;
  var arriving = true;
  var shown = true;
  const key = ValueKey('chat');

  Widget app({
    Set<CloudyCaretWay> ways = const {CloudyCaretWay.ducks},
    bool still = false,
    bool chat = true,
    bool prose = false,
    Widget Function(String of, {required bool shown})? tools,
  }) => CloudyThemeBuilder(
    brightness: Brightness.dark,
    builder: (context, theme) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme,
      builder: (context, app) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: still),
        child: CloudyMascot(ways: ways, child: app!),
      ),
      home: Material(
        child: RepaintBoundary(
          key: key,
          child: StatefulBuilder(
            builder: (context, setState) {
              change = setState;
              if (!chat) return const SizedBox.expand();
              return CloudyChatView(
                itemCount: text == null ? 1 : 2,
                idAt: (i) => i,
                itemBuilder: (_, i) => i == 0
                    ? tools?.call('old', shown: true) ??
                          const Text('Is it fixed?')
                    : CloudyArrivingText(
                        arriving: arriving,
                        child: prose ? _prose(text!) : Text(text!),
                      ),
                below: Row(
                  children: [
                    const Expanded(
                      child: CloudyNowLine(mood: CloudyCaretMood.idle),
                    ),
                    ?tools?.call('now', shown: shown && !arriving),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    ),
  );

  setUp(() {
    text = null;
    arriving = true;
    shown = true;
    CloudyCaretWays.ofApp = CloudyCaretWays(math.Random(1));
  });

  Future<void> frames(WidgetTester tester, int milliseconds) async {
    for (var i = 0; i < milliseconds ~/ 16; i++) {
      await tester.pump(_frame);
    }
  }

  Future<Uint8List> pixels(WidgetTester tester) async {
    final box = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
    final bytes = await tester.runAsync(() async {
      final image = await box.toImage();
      final data = await image.toByteData();
      image.dispose();
      return data;
    });
    return bytes!.buffer.asUint8List();
  }

  // How much of the picture has a colour: he and his eye have the only one.
  Future<int> blue(WidgetTester tester) async {
    final all = await pixels(tester);
    var blue = 0;
    for (var i = 0; i < all.length; i += 4) {
      if (all[i + 2] - all[i] > 80) blue++;
    }
    return blue;
  }

  test('every way comes before one comes again, and none twice in a row', () {
    final all = CloudyCaretWay.values.toSet();
    for (var seed = 0; seed < 20; seed++) {
      final ways = CloudyCaretWays(math.Random(seed));
      final drawn = [
        for (var i = 0; i < 30; i++) ways.of(i, all, nearEdge: true),
      ];
      for (var i = 0; i < 30; i += 3) {
        expect(drawn.sublist(i, i + 3).toSet(), all, reason: '$drawn');
      }
      for (var i = 1; i < 30; i++) {
        expect(drawn[i], isNot(drawn[i - 1]), reason: '$drawn');
      }
    }
  });

  test('an answer keeps its way, a single one comes every time, and he backs '
      'out only where the edge of the screen is close', () {
    final all = CloudyCaretWay.values.toSet();
    final ways = CloudyCaretWays(math.Random(3));
    final first = ways.of('a', all, nearEdge: true);
    final between = {
      for (var i = 0; i < 9; i++) ways.of(i, all, nearEdge: true),
    };
    expect(between, all);
    expect(ways.of('a', all, nearEdge: true), first);

    for (final way in all) {
      expect(ways.of(way, {way}, nearEdge: true), way);
      expect(ways.of((way, 2), {way}, nearEdge: true), way);
    }
    final far = {
      for (var i = 0; i < 9; i++) ways.of((i, 3), all, nearEdge: false),
    };
    expect(far, {CloudyCaretWay.ducks, CloudyCaretWay.isWiped});
    expect(
      ways.of('far', {CloudyCaretWay.backsOut}, nearEdge: false),
      CloudyCaretWay.ducks,
    );
  });

  test('his eye is never smaller than in his face, but for a blink', () {
    double area(List<Offset> eye) {
      var sum = 0.0;
      for (var i = 0; i < 4; i++) {
        final (a, b) = (eye[i], eye[(i + 1) % 4]);
        sum += a.dx * b.dy - b.dx * a.dy;
      }
      return sum / 2;
    }

    final face =
        area(cloudyCaretEye(CloudyCaretPose.still(CloudyCaretMood.idle))) *
        math.pow(20 / 100 * 44.5, 2);
    for (final way in CloudyCaretWay.values) {
      for (final (act, begins) in [
        (CloudyCaretAct.goes(way), CloudyCaretMood.idle),
        (CloudyCaretAct.comes(way), null),
      ]) {
        final story =
            (begins == null
                  ? CloudyCaretStory.standing(act.stands)
                  : CloudyCaretStory(begins))
              ..act(act.keys, 0, mood: CloudyCaretMood.idle);
        for (var ms = 0.0; ms < act.lasts; ms += 4) {
          final pose = story.at(ms);
          // It blinks only while it is his: dark.
          if (!act.isLitAt(ms) && pose[CloudyCaretPart.lid] < 0.97) continue;
          expect(
            area(act.eyeAt(ms, pose)),
            greaterThan(face * 0.97),
            reason: '$way at $ms, begins: $begins',
          );
        }
      }
    }
  });

  testWidgets('he is back and rests once an answer is through, is taken away, '
      'or gave way to another', (tester) async {
    // Two seconds: a cat that is lost for good is told from a late one only by
    // waiting, three times in each of the three ways.
    for (final way in CloudyCaretWay.values) {
      await tester.pumpWidget(const SizedBox());
      text = null;
      arriving = true;
      await tester.pumpWidget(app(ways: {way}));
      await frames(tester, 900);
      final whole = await blue(tester);
      expect(whole, greaterThan(100));

      Future<void> isBack(String when) async {
        await frames(tester, 6000);
        expect(await blue(tester), closeTo(whole, 25), reason: '$way: $when');
      }

      // Stopped while he still goes, and again while he comes back.
      change(() => text = 'The');
      await frames(tester, 100);
      change(() => arriving = false);
      await isBack('stopped at once');
      change(() {
        text = _said;
        arriving = true;
      });
      await frames(tester, 1200);
      change(() => arriving = false);
      await frames(tester, 480);
      change(() {
        text = '$_said $_said';
        arriving = true;
      });
      await frames(tester, 900);
      change(() => arriving = false);
      await isBack('went on as he came');
      change(() {
        text = '$_said $_said $_said';
        arriving = true;
      });
      await frames(tester, 200);
      change(() => text = null);
      await isBack('taken away as he went');
    }
  });

  testWidgets('his eye grows lighter as he writes faster, stands still at a '
      'pause and goes home at the end', (tester) async {
    await tester.pumpWidget(app());
    await frames(tester, 900);
    final whole = await blue(tester);

    // The brightest accent pixel and the amount of it on the page. Even
    // the faint eye has more blue than the ground or the letters alone.
    Future<(int, int)> writing(int letters) async {
      for (var i = 0; i < 28; i++) {
        change(() => text = '${text ?? ''}${_said.substring(0, letters)}');
        await frames(tester, 64);
      }
      final all = await pixels(tester);
      var (peak, total) = (0, 0);
      for (var i = 0; i < all.length; i += 4) {
        final blue = all[i + 2] - all[i];
        peak = math.max(peak, blue);
        total += math.max(0, blue - 24);
      }
      return (peak, total);
    }

    final slow = await writing(4);
    final medium = await writing(12);
    final fast = await writing(23);
    expect(medium.$1, inExclusiveRange(fast.$1, slow.$1));
    expect(medium.$2, inExclusiveRange(fast.$2, slow.$2));
    expect(fast.$2, greaterThan(0));
    await frames(tester, 2000);
    expect(await blue(tester), closeTo(9 * 19, 40));
    await writing(23);
    expect(await blue(tester), 0);
    change(() => arriving = false);
    await frames(tester, 3000);
    expect(await blue(tester), closeTo(whole, 25));
  });

  testWidgets('a chat opened in the middle of an answer shows all of it at '
      'once, and he comes back once it is through', (tester) async {
    text = _said;
    arriving = false;
    await tester.pumpWidget(app());
    await frames(tester, 900);
    int ink(Uint8List all) {
      var ink = 0;
      for (var i = 0; i < all.length; i += 4) {
        if (all[i] > 120) ink++;
      }
      return ink;
    }

    final words = ink(await pixels(tester));
    final whole = await blue(tester);
    await tester.pumpWidget(app(chat: false));
    arriving = true;
    await tester.pumpWidget(app());
    await tester.pump(_frame);
    // The cursor alone is blue, and no light letter is missing.
    expect(ink(await pixels(tester)), closeTo(words, 20));
    expect(await blue(tester), closeTo(9 * 19, 40));

    change(() => arriving = false);
    await frames(tester, 6000);
    expect(await blue(tester), closeTo(whole, 25));
  });

  testWidgets('an answer that comes whole and is higher than the screen stays '
      'at its first line, and one that comes in pieces is followed', (
    tester,
  ) async {
    double top() => tester.getRect(find.text(text!)).top;

    await tester.pumpWidget(app());
    await frames(tester, 900);
    change(() => text = '$_said ' * 120);
    await frames(tester, 3000);
    expect(tester.getSize(find.text(text!)).height, greaterThan(600));
    expect(top(), inInclusiveRange(0, 100));

    await tester.pumpWidget(const SizedBox());
    text = null;
    await tester.pumpWidget(app());
    await frames(tester, 900);
    for (var i = 0; i < 60; i++) {
      change(() => text = '${text ?? ''}$_said $_said ');
      await frames(tester, 48);
    }
    await frames(tester, 1600);
    expect(top(), lessThan(0));
  });

  // Every picture of nearly two seconds is looked at: no single one shows a
  // stop.
  testWidgets('a fast answer does not stop under a table, and the page sets '
      'out softly', (tester) async {
    tester.view
      ..physicalSize = const Size(393, 600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final some = List.filled(5, _said).join(' ');
    final rows = List.filled(4, 'Old|asks\nNew|fine').join('\n');
    final whole =
        '$some\n\n$some\n\n$some\n\n$_said\n\n| $rows\n\n$some\n\n$some';
    await tester.pumpWidget(app(prose: true));
    await frames(tester, 900);

    // The place of the last letter that has come to light, in [page].
    Future<Offset?> letter(Rect page) async {
      final all = await pixels(tester);
      bool isLight(int x, int y) => all[4 * (y * 393 + x)] > 120;
      for (var y = math.min(600, page.bottom.floor()) - 1; y > 0; y--) {
        for (var x = 392; x >= 0; x--) {
          if (!isLight(x, y)) continue;
          for (var right = 392; ; right--) {
            for (var up = y; up > math.max(0, y - 14); up--) {
              if (isLight(right, up)) return Offset(right + 0.0, y - page.top);
            }
          }
        }
      }
      return null;
    }

    var stands = 0;
    var longest = 0;
    Offset? last;
    final tops = <double>[];
    for (var i = 1; i < 115; i++) {
      change(() {
        text = whole.substring(0, math.min(whole.length, i * 30));
        arriving = text!.length < whole.length;
      });
      await tester.pump(_frame);
      final page = tester.getRect(find.byType(CloudyProse));
      tops.add(page.top);
      final at = await letter(page);
      // He takes his leave before the first one, and the last one stays.
      final writes = i > 40 && at != null && at.dy < page.height - 40;
      stands = writes && (at - (last ?? at)).distance < 1.5 ? stands + 1 : 0;
      longest = math.max(longest, stands);
      last = at;
    }
    expect(last!.dy, greaterThan(800));
    expect(longest, lessThan(6));
    final ups = [for (var i = 1; i < tops.length; i++) tops[i - 1] - tops[i]];
    expect(ups.reduce(math.max), greaterThan(10));
    for (var i = 1; i < ups.length; i++) {
      expect((ups[i] - ups[i - 1]).abs(), lessThan(4), reason: 'picture $i');
    }
  });

  testWidgets('the buttons under an answer come after its last letter; whoever '
      'listens has them as soon as it is through', (tester) async {
    final copied = <String>[];
    Widget tools(String of, {required bool shown}) => CloudyAnswerTools(
      key: ValueKey(of),
      shown: shown,
      onCopy: () => copied.add(of),
      words: CloudyAnswerWords(copy: 'Copy $of'),
    );
    await tester.pumpWidget(app(tools: tools));
    await frames(tester, 900);
    int light(Uint8List all, Rect area) {
      var light = 0;
      for (var y = area.top.floor(); y < area.bottom; y++) {
        for (var x = area.left.floor(); x < area.right; x++) {
          if (all[(y * 800 + x) * 4] > 90) light++;
        }
      }
      return light;
    }

    Future<int> drawn(Key key) async =>
        light(await pixels(tester), tester.getRect(find.byKey(key)));
    const old = ValueKey('old');
    const now = ValueKey('now');
    final there = await drawn(old);
    expect(there, greaterThan(20));

    change(() => text = '$_said $_said $_said');
    await frames(tester, 640);
    change(() => arriving = false);
    final letters = <int>[];
    final buttons = <int>[];
    for (var i = 0; i < 150; i++) {
      await tester.pump(_frame);
      final all = await pixels(tester);
      letters.add(light(all, tester.getRect(find.text(text!))));
      buttons.add(light(all, tester.getRect(find.byKey(now))));
      if (i != 2) continue;
      expect(await drawn(old), there);
      final heard = tester.getSemantics(find.bySemanticsLabel('Copy now'));
      expect(heard, isSemantics(isButton: true, hasTapAction: true));
      // A finger does not find what nobody sees.
      await tester.tapAt(tester.getCenter(find.byKey(now)));
      expect(copied, isEmpty);
      tester.binding.platformDispatcher.onSemanticsActionEvent!(
        ui.SemanticsActionEvent(
          type: ui.SemanticsAction.tap,
          viewId: tester.view.viewId,
          nodeId: heard.id,
        ),
      );
      expect(copied, ['now']);
    }
    final first = buttons.indexWhere((light) => light > 0);
    expect(first, greaterThan(0));
    expect(letters[0], lessThan(letters.last - 100));
    expect(letters[first], closeTo(letters.last, 5));
    expect(buttons.last, greaterThan(20));
    await tester.tapAt(tester.getCenter(find.byKey(now)));
    expect(copied, ['now', 'now']);

    // With nothing being written over them they come as they always do.
    change(() => shown = false);
    await frames(tester, 900);
    expect(await drawn(now), 0);
    change(() => shown = true);
    await frames(tester, 160);
    expect(await drawn(now), greaterThan(0));
    await frames(tester, 900);
  });

  testWidgets('a frame of it builds nothing and lays no words out, and nobody '
      'asks for one once it stands or out of sight', (tester) async {
    await tester.pumpWidget(app());
    await frames(tester, 900);
    change(() => text = _said * 6);
    await frames(tester, 200);
    var (builds, layouts, words) = (0, 0, 0);
    final print = debugPrint;
    debugOnRebuildDirtyWidget = (_, _) => builds++;
    debugOnProfilePaint = (box) => words += box is RenderParagraph ? 1 : 0;
    debugPrintLayouts = true;
    // The box grows with the line being written, its words stay as they are.
    debugPrint = (message, {wrapWidth}) {
      if (message!.contains('RenderParagraph')) layouts++;
    };
    try {
      await frames(tester, 480);
    } finally {
      debugOnRebuildDirtyWidget = null;
      debugOnProfilePaint = null;
      debugPrintLayouts = false;
      debugPrint = print;
    }
    expect((builds, layouts, words), (0, 0, 0));

    // Its eye waits for more, and does not blink.
    await frames(tester, 3000);
    expect(await blue(tester), closeTo(9 * 19, 40));
    expect(await drawnIn(tester, 4000), isEmpty);
    expect(await blue(tester), closeTo(9 * 19, 40));

    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push<void>(
          PageRouteBuilder(
            transitionDuration: Duration.zero,
            pageBuilder: (_, _, _) => const Scaffold(),
          ),
        )
        .ignore();
    await drawnIn(tester, 1000);
    expect(await drawnIn(tester, 4000), isEmpty);
  });
}
