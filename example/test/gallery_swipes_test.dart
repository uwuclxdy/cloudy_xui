// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

import 'dart:ui' as ui;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/app/home.dart';
import 'package:cloudy_xui_example/app/sessions_page.dart';
import 'package:cloudy_xui_example/gallery.dart';
import 'package:cloudy_xui_example/show_app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _wait(WidgetTester tester, [int ms = 900]) async {
  for (var i = 0; i < ms; i += 50) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _start(WidgetTester tester, Widget app) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = const Size(393, 852);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app);
  await _wait(tester);
}

Future<void> _push(WidgetTester tester, double y, int interval) async {
  final finger = await tester.createGesture();
  final down = Offset(393 * 980 / 1080, y);
  await finger.down(down);
  for (var ms = 16; ms < 90; ms += 16) {
    await tester.pump(const Duration(milliseconds: 16));
    await finger.moveTo(
      down + const Offset(-780, 4) * (393 / 1080 * ms / 90),
      timeStamp: Duration(milliseconds: ms),
    );
    expect(tester.getTopLeft(find.byType(SessionsPage)).dx, 0);
  }
  await tester.pump(const Duration(milliseconds: 10));
  await finger.up(timeStamp: const Duration(milliseconds: 90));
  for (var left = interval - 90; left > 0; left -= 16) {
    await tester.pump(Duration(milliseconds: left.clamp(1, 16)));
  }
  expect(
    tester.widget<CloudyTabBar>(find.byType(CloudyTabBar)).selectedIndex,
    0,
  );
  expect(
    tester
        .widget<CloudySideMenu>(find.byType(CloudySideMenu))
        .controller!
        .isOpen,
    isFalse,
  );
}

void main() {
  for (final interval in [100, 200, 350]) {
    testWidgets('ten pushes at one height, $interval ms apart', (tester) async {
      tester.view.gestureSettings = const ui.GestureSettings(
        physicalTouchSlop: 8,
      );
      await _start(tester, const StudioApp());
      final studio = tester.widget<HomePage>(find.byType(HomePage)).studio;
      final scroll = Scrollable.of(
        tester.element(find.byType(SessionRow).first),
      ).position;
      scroll.jumpTo(scroll.maxScrollExtent);
      await _wait(tester);
      await tester.tap(find.text('Ended sessions').hitTestable());
      await _wait(tester);
      scroll.jumpTo(scroll.maxScrollExtent);
      await _wait(tester);
      final ended = studio.list
          .where((c) => c.state == CloudyMarkState.ended)
          .map((c) => c.id)
          .toList();
      expect(ended, hasLength(10));
      final before = studio.list.map((c) => c.id).toList();
      final last = find.byWidgetPredicate(
        (w) => w is SessionRow && w.card.id == ended.last,
      );
      final y = tester.getCenter(last).dy;
      for (final id in ended.reversed) {
        await _push(tester, y, interval);
        before.remove(id);
        expect(studio.list.map((c) => c.id), before);
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 30));
    });
  }

  for (final fling in [false, true]) {
    testWidgets('pushes at the fold, then a drag after a rest, '
        'scrolling: $fling', (tester) async {
      await _start(tester, const StudioApp());
      final studio = tester.widget<HomePage>(find.byType(HomePage)).studio;
      final scroll = Scrollable.of(
        tester.element(find.byType(SessionRow).first),
      ).position;
      scroll.jumpTo(scroll.maxScrollExtent);
      await _wait(tester);
      await tester.tap(find.text('Ended sessions').hitTestable());
      await _wait(tester);
      final before = studio.list.map((card) => card.id).toList();
      final above = studio.list
          .lastWhere((c) => c.state != CloudyMarkState.ended)
          .id;
      if (fling) {
        await tester.flingFrom(
          const Offset(180, 400),
          const Offset(0, -55),
          1100,
        );
        await tester.pump(const Duration(milliseconds: 16));
        expect(scroll.isScrollingNotifier.value, isTrue);
      }
      final row = find.byWidgetPredicate(
        (w) => w is SessionRow && w.card.id == above,
      );
      final y = tester.getCenter(row).dy;
      before.remove(above);
      // The spot is held until rows and fingers have rested for 700 ms: 710 ms
      // after the first push the rows have not, for they closed up after it.
      for (final (drift, interval) in [
        (0, 90 + 710),
        (3, 200),
        (-2, 200),
        (4, 90 + 690),
        (0, 90 + 710),
      ]) {
        await _push(tester, y + drift, interval);
        expect(studio.list.map((c) => c.id), before);
      }
      await tester.dragFrom(Offset(357, y), const Offset(-280, 0));
      await _wait(tester);
      expect(
        tester.widget<CloudyTabBar>(find.byType(CloudyTabBar)).selectedIndex,
        1,
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 30));
    });
  }

  for (final title in ['One app of all the parts', 'The frame of an app']) {
    testWidgets('$title opens its menu from the page and exits both ways', (
      tester,
    ) async {
      await _start(tester, const GalleryApp());
      for (final menu in [false, true]) {
        await tester.tap(find.text(title));
        await _wait(tester);
        expect(
          tester.widget<CloudyTabBar>(find.byType(CloudyTabBar)).selectedIndex,
          0,
        );
        if (menu) {
          await tester.dragFrom(const Offset(105, 320), const Offset(260, 0));
          await _wait(tester);
          await tester.tap(find.text('Back to the gallery').hitTestable());
        } else {
          await tester.binding.handlePopRoute();
        }
        await _wait(tester);
        expect(find.text(title).hitTestable(), findsOneWidget);
      }
    });
  }

  testWidgets('five fast pushes on ended sessions act on the rows touched', (
    tester,
  ) async {
    await _start(tester, const StudioApp());
    final studio = tester.widget<HomePage>(find.byType(HomePage)).studio;
    await tester.dragFrom(const Offset(190, 570), const Offset(0, -800));
    await _wait(tester);
    await tester.tap(find.text('Ended sessions').hitTestable());
    await _wait(tester);
    await tester.dragFrom(const Offset(190, 530), const Offset(0, -390));
    await _wait(tester);
    final before = studio.list.map((card) => card.id).toList();
    for (var i = 0; i < 5; i++) {
      final (hit, y) = tester
          .widgetList<SessionRow>(find.byType(SessionRow))
          .where(
            (row) =>
                row.card.state == CloudyMarkState.ended &&
                before.contains(row.card.id),
          )
          .map((row) => (row.card.id, tester.getCenter(find.byWidget(row)).dy))
          .firstWhere((row) => row.$2 > 130 && row.$2 < 550);
      await tester.flingFrom(Offset(330, y), const Offset(-260, 0), 1800);
      await _wait(tester, 150);
      expect(before.remove(hit), isTrue);
      expect(studio.list.map((card) => card.id), before);
    }
    await _wait(tester);
    expect(find.byType(CloudyToast), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 30));
  });

  testWidgets(
    'one undo restores the same sessions, still usable after five seconds',
    (tester) async {
      await _start(tester, const StudioApp());
      final studio = tester.widget<HomePage>(find.byType(HomePage)).studio;
      final initial = studio.list.map((card) => card.id).toList();
      final ids = studio.list
          .where(
            (card) => card.tone == null && card.state != CloudyMarkState.ended,
          )
          .take(3)
          .map((card) => card.id)
          .toList();
      final sessions = ids.map(studio.session).toList();
      Finder row(Object id) =>
          find.byWidgetPredicate((w) => w is SessionRow && w.card.id == id);
      for (final id in ids) {
        await tester.ensureVisible(row(id));
        await _wait(tester, 300);
        final y = tester.getCenter(row(id)).dy;
        await tester.dragFrom(Offset(330, y), const Offset(-270, 0));
        await _wait(tester, 450);
        expect(studio.list.map((c) => c.id), isNot(contains(id)));
      }
      await _wait(tester, 5000);
      expect(find.byType(CloudyToast), findsOneWidget);
      await tester.tap(find.text('Undo'));
      await _wait(tester);
      expect(studio.list.map((c) => c.id), initial);
      expect(ids.map(studio.session), sessions);
      for (final id in ids) {
        await tester.ensureVisible(row(id));
        await _wait(tester, 300);
        for (
          var i = 0;
          i < 30 && row(id).hitTestable().evaluate().isEmpty;
          i++
        ) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        await tester.tap(row(id).hitTestable());
        await _wait(tester);
        expect(find.byType(SessionRow).hitTestable(), findsNothing);
        await tester.binding.handlePopRoute();
        await _wait(tester);
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 30));
    },
  );
}
