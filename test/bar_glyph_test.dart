// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The native glyph images every iOS 26+ control takes (the bars, the
// button): a render that fails is reported once, through one path, and the
// control shows without it; a load over any mix of rendered and pending
// glyphs, in any order, settles and never throws, so every bar mounts.
import 'dart:async';
import 'dart:typed_data';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/bar_item.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/bar_samples.dart';
import 'helpers/glass_native.dart';

const _control = 'cloudy_xui/control';
const _navbar = 'cloudy_xui/navbar';
const _tabbar = 'cloudy_xui/tabbar';

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(() async {
    debugCloudyGlyphRenderer = null;
    debugCloudyGlyphsReset();
    await CloudyGlassSupport.debugReset();
  });

  testWidgets(
    'a failing glyph render reports once; the button shows its name instead',
    (tester) async {
      final native = GlassNative(tester)..install();
      var renders = 0;
      debugCloudyGlyphRenderer = (icon) async {
        renders++;
        throw StateError('no canvas');
      };
      final errors = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = previous);
      Widget button(String key) => MaterialApp(
        theme: buildCloudyTheme(),
        home: Center(
          child: CloudyButton(
            key: ValueKey(key),
            icon: CloudyIcons.copy,
            semanticLabel: 'Copy',
            onPressed: () {},
          ),
        ),
      );
      await tester.pumpWidget(button('first'));
      await tester.pumpAndSettle();
      // A second button with the same glyph, mounted afresh.
      await tester.pumpWidget(button('second'));
      await tester.pumpAndSettle();
      FlutterError.onError = previous;
      expect(renders, 1);
      expect(errors, hasLength(1));
      expect(errors.single.library, 'cloudy_xui');
      expect(
        errors.single.context.toString(),
        'while rendering the copy glyph for a native control; the control '
        'shows without it',
      );
      expect(native.bar(_control), containsPair('title', 'Copy'));
      expect(native.bar(_control), containsPair('icon', null));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  group('a load over rendered and pending glyphs', () {
    // The stub renders [rendered] at once and holds every other glyph until
    // the test releases it.
    late Map<CloudyIcons, Completer<Uint8List>> held;
    void stub() {
      held = {};
      debugCloudyGlyphRenderer = (icon) =>
          (held[icon] ??= Completer<Uint8List>()).future;
    }

    Uint8List bytes(CloudyIcons icon) => Uint8List.fromList([icon.index]);

    /// Lets [icon]'s held render finish, once something asked for it.
    void release(CloudyIcons icon) {
      expect(held, contains(icon), reason: 'the $icon glyph was asked for');
      held[icon]!.complete(bytes(icon));
    }

    Future<void> render(CloudyIcons icon) {
      final done = cloudyBarGlyphs([icon]);
      release(icon);
      return done;
    }

    for (final (name, order) in [
      ('a pending glyph before a rendered one', [CloudyIcons.bell, null]),
      ('a rendered glyph before a pending one', [null, CloudyIcons.bell]),
      (
        'one pending glyph twice around a rendered one',
        [CloudyIcons.bell, null, CloudyIcons.bell],
      ),
      ('only rendered glyphs', [null, null]),
    ]) {
      test('settles over $name, never throwing', () async {
        stub();
        await render(CloudyIcons.search);
        final icons = [for (final icon in order) icon ?? CloudyIcons.search];
        final done = cloudyBarGlyphs(icons);
        if (order.contains(CloudyIcons.bell)) release(CloudyIcons.bell);
        await done;
        for (final icon in icons) {
          expect(cloudyBarGlyph(icon), bytes(icon));
        }
      });
    }

    testWidgets("Apple's top bar mounts with every item when an action's "
        'glyph is pending before one another bar rendered', (tester) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      stub();
      await render(CloudyIcons.search);
      await tester.pumpWidget(
        barApp(
          CloudyScaffold(
            topBar: CloudyTopBar(
              title: 'Library',
              actions: [
                CloudyBarItem(
                  icon: CloudyIcons.bell,
                  label: 'Alerts',
                  onPressed: () {},
                ),
                CloudyBarItem(
                  icon: CloudyIcons.search,
                  label: 'Search',
                  onPressed: () {},
                ),
              ],
            ),
            body: const SizedBox.expand(),
          ),
        ),
      );
      // The probe answers, the bar asks for its glyphs and waits.
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      release(CloudyIcons.bell);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(UiKitView), findsOneWidget);
      final actions = (native.bar(_navbar)['actions']! as List<Object?>)
          .cast<Map<Object?, Object?>>();
      expect(actions.map((a) => a['icon']), [
        bytes(CloudyIcons.bell),
        bytes(CloudyIcons.search),
      ]);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets("Apple's top bar on a drawer page mounts with the menu and an "
        'action whose glyph another bar rendered', (tester) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      stub();
      await render(CloudyIcons.search);
      await tester.pumpWidget(
        barApp(
          CloudyScaffold(
            topBar: CloudyTopBar(
              title: 'Library',
              actions: [
                CloudyBarItem(
                  icon: CloudyIcons.search,
                  label: 'Search',
                  onPressed: () {},
                ),
              ],
            ),
            drawer: const Drawer(),
            body: const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      release(CloudyIcons.menu);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(UiKitView), findsOneWidget);
      final bar = native.bar(_navbar);
      expect(
        (bar['menu']! as Map<Object?, Object?>)['icon'],
        bytes(CloudyIcons.menu),
      );
      expect(
        ((bar['actions']! as List<Object?>).single!
            as Map<Object?, Object?>)['icon'],
        bytes(CloudyIcons.search),
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets("Apple's tab bar mounts when a tab's glyph is pending before "
        'one another bar rendered', (tester) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      stub();
      await render(CloudyIcons.bell);
      await tester.pumpWidget(
        barApp(
          CloudyScaffold(
            tabBar: CloudyTabBar(
              items: tabItems,
              selectedIndex: 0,
              onSelected: (_) {},
            ),
            body: const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (final item in tabItems) {
        if (item.icon != CloudyIcons.bell) release(item.icon);
      }
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(UiKitView), findsOneWidget);
      expect(native.barCreated[_tabbar], hasLength(1));
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });
}
