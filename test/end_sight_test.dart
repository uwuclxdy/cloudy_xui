// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late CloudyChatController chat;
  late List<bool> changes;
  setUp(() {
    chat = CloudyChatController();
    changes = [];
    final end = chat.endSightOf(0);
    end.addListener(() => changes.add(end.value));
  });
  tearDown(() => chat.dispose());

  Widget messages({int lines = 2, int count = 1, EdgeInsets? padding}) =>
      CloudyChatView(
        controller: chat,
        padding: padding ?? EdgeInsets.zero,
        startAt: count == 1 ? null : 0,
        itemCount: count,
        idAt: (i) => i,
        itemBuilder: (_, i) => Column(
          key: ValueKey(i),
          children: [
            for (var line = 0; line < (i == 0 ? lines : 15); line++)
              SizedBox(height: 20, child: Text('$i:$line')),
          ],
        ),
      );

  Widget app(Widget child) => MaterialApp(
    theme: buildCloudyTheme(),
    home: Scaffold(body: child),
  );

  ScrollPosition scroll(WidgetTester tester) =>
      tester.state<ScrollableState>(find.byType(Scrollable)).position;

  testWidgets('only a visible last line above the foot counts', (tester) async {
    const foot = Key('foot');
    final end = chat.endSightOf(0);
    expect(end.value, isFalse);
    await tester.pumpWidget(
      app(
        CloudyScreen(
          foot: const SizedBox(key: foot, height: 60),
          body: (_, padding) => messages(lines: 40, count: 4, padding: padding),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(chat.inSight(0), isTrue);
    expect(changes, isEmpty);
    final pos = scroll(tester);
    double covered() =>
        tester.getBottomLeft(find.text('0:39')).dy -
        tester.getTopLeft(find.byKey(foot)).dy;
    Future<void> move(double by) async {
      pos.jumpTo(pos.pixels - by);
      await tester.pumpAndSettle();
    }

    await move(covered() - 1);
    expect(covered(), 1);
    expect(changes, isEmpty);
    await move(1);
    expect(covered(), 0);
    expect(changes, [true]);
    addTearDown(tester.view.resetViewInsets);
    tester.view.viewInsets = const FakeViewPadding(bottom: 600);
    await tester.pumpAndSettle();
    expect(covered(), greaterThan(0));
    expect(changes, [true, false]);
    await move(covered());
    expect(changes, [true, false, true]);
    await move(400);
    expect(chat.inSight(0), isFalse);
    expect(changes, [true, false, true, false]);
    expect(chat.endSightOf(9).value, isFalse);
  });

  testWidgets('a growing answer follows only at the end', (tester) async {
    Future<void> grow(int lines) async {
      await tester.pumpWidget(app(messages(lines: lines)));
      await tester.pumpAndSettle();
    }

    await grow(40);
    final end = chat.endSightOf(0);
    final row = find.byKey(const ValueKey(0));
    final foot = tester.getBottomLeft(find.byType(CloudyChatView)).dy;
    await tester.pumpWidget(app(messages(lines: 42)));
    for (var frame = 0; frame < 40; frame++) {
      expect(end.value, tester.getBottomLeft(row).dy <= foot + 0.5);
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(changes, [true, false, true]);
    final pos = scroll(tester);
    pos.jumpTo(pos.pixels + 100);
    await tester.pumpAndSettle();
    await grow(47);
    expect(changes, [true, false, true, false]);
    chat.toEnd();
    await tester.pumpAndSettle();
    expect(changes, [true, false, true, false, true]);
  });

  testWidgets('a closed tab does not expose a message', (tester) async {
    final child = messages();
    for (final hidden in [false, true, false]) {
      await tester.pumpWidget(app(Offstage(offstage: hidden, child: child)));
      await tester.pumpAndSettle();
      expect(chat.endSightOf(0).value, !hidden);
    }
    expect(changes, [true, false, true]);
  });

  testWidgets('a message that comes behind a side menu is seen once that has '
      'gone', (tester) async {
    for (final atEnd in [false, true]) {
      final reply = CloudyChatController();
      addTearDown(reply.dispose);
      final count = ValueNotifier(1);
      addTearDown(count.dispose);
      final seen = <bool>[];
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: buildCloudyTheme(),
          home: CloudyScaffold(
            drawer: const Text('Folders'),
            endDrawer: const Text('Files'),
            body: ValueListenableBuilder(
              valueListenable: count,
              builder: (_, n, _) => CloudyChatView(
                controller: reply,
                itemCount: n,
                idAt: (i) => i,
                itemBuilder: (_, i) => SizedBox(height: 40, child: Text('$i')),
              ),
            ),
          ),
        ),
      );
      final sight = reply.endSightOf(1);
      sight.addListener(() => seen.add(sight.value));
      final page = tester.state<ScaffoldState>(
        find.byWidgetPredicate((widget) => widget is Scaffold),
      );
      atEnd ? page.openEndDrawer() : page.openDrawer();
      await tester.pumpAndSettle();
      count.value = 2;
      await tester.pumpAndSettle();
      expect(seen, isEmpty);
      atEnd ? page.closeEndDrawer() : page.closeDrawer();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 32));
      expect(seen, isEmpty);
      await tester.pumpAndSettle();
      expect(seen, [true]);
      expect(tester.binding.hasScheduledFrame, isFalse);
    }
  });

  testWidgets('removal clears both held listenables', (tester) async {
    final sight = chat.sightOf(0);
    final seen = <bool>[];
    sight.addListener(() => seen.add(sight.value));
    await tester.pumpWidget(app(messages()));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    expect(changes, [true, false]);
    expect(seen, [true, false]);
  });

  testWidgets('opening from a row and returning from a cover wait for rest', (
    tester,
  ) async {
    final count = ValueNotifier(1);
    addTearDown(count.dispose);
    final page = CloudyPageRoute<void>(
      from: 'session',
      builder: (_) => Scaffold(
        body: ValueListenableBuilder(
          valueListenable: count,
          builder: (_, n, _) => messages(count: n),
        ),
      ),
    );
    await tester.pumpWidget(
      app(
        Builder(
          builder: (context) => CloudyListRow(
            id: 'session',
            title: 'Open',
            onPressed: () => Navigator.push(context, page),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(CloudyListRow));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(page.animation!.isCompleted, isFalse);
    expect(changes, isEmpty);
    await tester.pumpAndSettle();
    expect(changes, [true]);
    final nav = page.navigator!;
    final reply = chat.endSightOf(1);
    final seen = <bool>[];
    reply.addListener(() => seen.add(reply.value));
    final cover = CloudyPageRoute<void>(builder: (_) => const Scaffold());
    nav.push(cover);
    await tester.pumpAndSettle();
    count.value = 2;
    await tester.pumpAndSettle();
    expect(seen, isEmpty);
    expect(changes, [true, false]);
    nav.pop();
    await tester.pump();
    while (cover.animation!.isAnimating) {
      expect(seen, isEmpty);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pumpAndSettle();
    expect(seen, [true]);
    nav.pop();
    await tester.pumpAndSettle();
    expect(seen, [true, false]);
  });
}
