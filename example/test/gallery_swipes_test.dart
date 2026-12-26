// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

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

void main() {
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
