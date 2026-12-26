// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The pages that show the parts in use open from the gallery's own list and
// lead back to it.
import 'package:cloudy_xui_example/gallery.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final shows = find.byWidgetPredicate(
    (w) => w.key is ValueKey<(String, String)> && _isShow(w.key!),
    skipOffstage: false,
  );

  testWidgets('each opens from its row and leads back', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(393, 852);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const GalleryApp());
    await tester.pump(const Duration(seconds: 1));
    final keys = [for (final row in tester.widgetList(shows)) row.key!];
    expect(keys, hasLength(15));
    for (final key in keys) {
      await tester.ensureVisible(find.byKey(key, skipOffstage: false));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.byKey(key));
      // A page can hold something that turns for ever.
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.byType(GalleryHome).hitTestable(), findsNothing);
      final back = find.bySemanticsLabel('Back');
      final id = (key as ValueKey<(String, String)>).value.$2;
      if (id == 'app' || id == 'frame') {
        expect(back, findsNothing);
        await tester.binding.handlePopRoute();
      } else {
        await tester.tap(back.first);
      }
      for (var i = 0; i < 80; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.byKey(key).hitTestable(), findsOneWidget, reason: '$key');
    }
    // What a page began may still wait for its answer.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 30));
  });
}

bool _isShow(Key key) =>
    (key as ValueKey<(String, String)>).value.$1 == 'galleryShow';
