// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyTabBar pins: the block's place over the home indicator and the room the
// page gets for it, one node per tab with its state and its badge, words that
// fit at any text size, the tile's way between tabs, and Apple's own bar on
// iOS 26+ (faked): the bar as data, its reports read back.
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/bar_item.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/tab_bar.dart' show debugCloudyTabTile;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart'
    show PlatformException, StandardMethodCodec;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/bar_samples.dart';
import 'helpers/glass_native.dart';
import 'helpers/glide_oracle.dart';
import 'helpers/haptics.dart';
import 'helpers/painted.dart';

final Finder _bar = find.byType(CloudyTabBar);
Finder _item(int i) => find.byKey(ValueKey('cloudyTabBarItem$i'));
final Finder _tiles = find.byKey(const ValueKey('cloudyTabBarTiles'));

/// The tile as drawn now, from the bar's start, counted in tabs.
double _tileAt(WidgetTester tester) {
  // The tile lies 2px inside its tab at either side.
  final tab = debugCloudyTabTile(tester.renderObject(_tiles)).inflate(2);
  return tab.left / tab.width;
}

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets('the block floats 8px over the home indicator, the body padded '
      'by its height, and a keyboard comes up over it', (tester) async {
    sizeWindow(tester);
    final probe = BodyProbe();
    await tester.pumpWidget(barApp(livePage(probe: probe)));
    // 40 for a tile and 6 round it.
    final tile = tester.getRect(_item(0));
    expect(tile.bottom, 844 - 34 - 8 - 6);
    expect(tile.height, 40);
    expect(probe.data!.padding.bottom, 34 + 8 + 52);
    expect(probe.data!.viewPadding.bottom, 34);
    for (final up in [30.0, 60.0, 300.0]) {
      tester.view
        ..viewInsets = FakeViewPadding(bottom: up)
        ..padding = FakeViewPadding(top: osTop, bottom: math.max(0, 34 - up));
      await tester.pump();
      expect(
        tester.getRect(_item(0)).top,
        up <= 94 ? tile.top : greaterThanOrEqualTo(844 - up),
        reason: 'the keyboard at $up covers it where it stands',
      );
      expect(probe.data!.padding.bottom, math.max(0, 94 - up));
    }
  });

  testWidgets('holding another tab paints no second tile', (tester) async {
    sizeWindow(tester);
    await tester.pumpWidget(barApp(livePage()));
    final before = boxesOf(tester, _tiles);
    final finger = await tester.startGesture(tester.getCenter(_item(2)));
    await tester.pumpAndSettle();
    expect(boxesOf(tester, _tiles), before);
    await finger.cancel();
  });

  testWidgets('a tap reports its index; the app moves the selection', (
    tester,
  ) async {
    sizeWindow(tester);
    final picked = <int>[];
    await tester.pumpWidget(barApp(livePage(picked: picked)));
    await tester.tap(_item(2));
    await tester.pumpAndSettle();
    await tester.tap(_item(2));
    await tester.pumpAndSettle();
    expect(picked, [2, 2], reason: 'the open one too');
  });

  testWidgets('one node per item: selected, named by label and badge', (
    tester,
  ) async {
    sizeWindow(tester);
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(barApp(livePage(initial: 1)));
    final presses = find.descendant(
      of: _bar,
      matching: find.byType(CloudyPress),
    );
    expect(presses, findsNWidgets(4));
    final labels = <String>[];
    for (var i = 0; i < 4; i++) {
      final node = tester.getSemantics(presses.at(i));
      labels.add(node.label);
      expect(
        node.flagsCollection.isSelected,
        i == 1 ? Tristate.isTrue : Tristate.isFalse,
      );
      expect(node.flagsCollection.isButton, isFalse);
    }
    expect(labels, ['Home', 'Inbox 3', 'Files', 'You']);
    handle.dispose();
  });

  testWidgets('every word is whole at any text size, on a narrow phone too', (
    tester,
  ) async {
    const words = [
      CloudyTabBarItem(icon: CloudyIcons.grid, label: 'Home'),
      CloudyTabBarItem(icon: CloudyIcons.bell, label: 'Sessions', badge: '12'),
      CloudyTabBarItem(icon: CloudyIcons.settings, label: 'Settings'),
    ];
    for (final (width, scale) in [(360.0, 1.3), (393.0, 2.0), (360.0, 3.0)]) {
      sizeWindow(tester, width: width);
      final probe = BodyProbe();
      await tester.pumpWidget(
        barApp(
          livePage(items: words, probe: probe),
          scaler: TextScaler.linear(scale),
        ),
      );
      final at = '$width wide, text $scale';
      expect(tester.takeException(), isNull, reason: at);
      final item = tester.getRect(_item(1));
      for (final word in tester.renderObjectList<RenderParagraph>(
        find.descendant(
          of: _tiles,
          matching: find.byType(RichText, skipOffstage: false),
          skipOffstage: false,
        ),
      )) {
        expect(word.didExceedMaxLines, isFalse, reason: at);
        expect(word.size.width, lessThanOrEqualTo(item.width), reason: at);
      }
      expect(
        probe.data!.padding.bottom,
        greaterThanOrEqualTo(844 - item.top),
        reason: 'the page clears it, $at',
      );
    }
  });

  testWidgets('the tile goes to the tab that opens and turns round half way '
      'from its place at its speed; nothing is built or laid out for it', (
    tester,
  ) async {
    sizeWindow(tester);
    await tester.pumpWidget(barApp(livePage()));
    await tester.tap(_item(3));
    await tester.pump();
    const step = Duration(milliseconds: 16);
    await tester.pump(step * 5);
    final half = glideFrom(travelSpring, 0, 3, 0, step * 5);
    expect(_tileAt(tester), closeTo(half.at, 0.01));
    await tester.tap(_item(1));
    await tester.pump();
    for (var i = 1; i <= 6; i++) {
      final built = <Object?>[];
      debugOnRebuildDirtyWidget = (element, _) => built.add(element.widget);
      await tester.pump(step);
      debugOnRebuildDirtyWidget = null;
      expect(built, isEmpty);
      final now = glideFrom(travelSpring, half.at, 1, half.speed, step * i);
      expect(_tileAt(tester), closeTo(now.at, 0.02), reason: 'frame $i');
    }
    await tester.pumpAndSettle();
    expect(_tileAt(tester), 1);
  });

  testWidgets('a finger that slides over the tabs opens the one it lets go of, '
      'and none once it has gone away from the bar', (tester) async {
    sizeWindow(tester);
    final picked = <int>[];
    await tester.pumpWidget(barApp(livePage(picked: picked)));
    final wide = tester.getSize(_item(0)).width;
    Future<void> slide({required double away}) async {
      final finger = await tester.startGesture(tester.getCenter(_item(0)));
      for (var i = 0; i < 10; i++) {
        await finger.moveBy(Offset(wide / 5, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump(const Duration(milliseconds: 300));
      expect(_tileAt(tester), closeTo(2, 0.2), reason: 'under the finger');
      await finger.moveBy(Offset(0, away));
      await tester.pump(const Duration(milliseconds: 100));
      await finger.up();
      await tester.pumpAndSettle();
    }

    await slide(away: -200);
    expect(picked, isEmpty);
    expect(_tileAt(tester), 0);
    await slide(away: -20);
    expect(picked, [2]);
    expect(_tileAt(tester), 2);
  });

  testWidgets('cancelling a slide returns the light to the open tab', (
    tester,
  ) async {
    sizeWindow(tester);
    final picked = <int>[];
    await tester.pumpWidget(barApp(livePage(picked: picked)));
    final finger = await tester.startGesture(tester.getCenter(_item(0)));
    await finger.moveTo(tester.getCenter(_item(2)));
    await tester.pumpAndSettle();
    final tile = debugCloudyTabTile(tester.renderObject(_tiles));
    final target = tester.getCenter(_item(2)) - tester.getTopLeft(_tiles);
    expect(tile.center, target);
    await finger.cancel();
    await tester.pumpAndSettle();
    expect(picked, isEmpty);
    expect(_tileAt(tester), 0);
  });

  testWidgets('under reduced motion the tile fades in where it belongs', (
    tester,
  ) async {
    sizeWindow(tester);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(barApp(livePage()));
    await tester.tap(_item(3));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 32));
    expect(_tileAt(tester), 3);
    expect(tester.binding.hasScheduledFrame, isTrue, reason: 'it still fades');
    await tester.pumpAndSettle();
  });

  group("iOS 26+: Apple's UITabBar", () {
    const tabbar = 'cloudy_xui/tabbar';
    Future<void> glyphs(WidgetTester tester) => tester.runAsync(
      () => cloudyBarGlyphs(tabItems.map((item) => item.icon)),
    );

    testWidgets('the bar goes to native as data: items, glyphs, the badge in '
        'the chip colours, the selection, the sapphire', (tester) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      await glyphs(tester);
      await tester.pumpWidget(barApp(livePage(initial: 2)));
      await tester.pumpAndSettle();
      expect(find.byType(CloudyGlassHost), findsNothing);
      expect(_item(0), findsNothing);
      final bar = native.bar(tabbar);
      final items = (bar['items']! as List<Object?>)
          .cast<Map<Object?, Object?>>();
      expect(items.map((i) => i['label']), ['Home', 'Inbox', 'Files', 'You']);
      expect(items.map((i) => i['badge']), [null, '3', null, null]);
      for (final item in items) {
        expect((item['icon']! as Uint8List).length, greaterThan(0));
      }
      expect(bar['selected'], 2);
      expect(bar['accent'], 0xFF68BBEF);
      expect(bar['dark'], isTrue);
      expect(bar['chip'], cloudyMocha.surface2.toARGB32());
      expect(bar['chipText'], cloudyMocha.text3.toARGB32());
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets("a native selection reaches the app, the app's goes back", (
      tester,
    ) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      final picked = <int>[];
      await glyphs(tester);
      await tester.pumpWidget(barApp(livePage(picked: picked)));
      await tester.pumpAndSettle();
      await native.barEvent(tabbar, 'selected', {'index': 3});
      await tester.pumpAndSettle();
      expect(picked, [3]);
      expect(native.barUpdates[tabbar], hasLength(1));
      expect(native.barUpdates[tabbar]!.last['selected'], 3);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('a native selection of a new tab ticks once; the selected '
        'one is silent', (tester) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      final played = recordHaptics(tester);
      await glyphs(tester);
      await tester.pumpWidget(barApp(livePage()));
      await tester.pumpAndSettle();
      await native.barEvent(tabbar, 'selected', {'index': 0});
      await tester.pumpAndSettle();
      expect(played, isEmpty);
      await native.barEvent(tabbar, 'selected', {'index': 3});
      await tester.pumpAndSettle();
      expect(played, [tick]);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('an app that keeps its selection pushes it back to native', (
      tester,
    ) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      final picked = <int>[];
      await glyphs(tester);
      await tester.pumpWidget(
        barApp(
          CloudyScaffold(
            tabBar: CloudyTabBar(
              items: tabItems,
              selectedIndex: 0,
              onSelected: picked.add,
            ),
            body: probeBody(BodyProbe()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await native.barEvent(tabbar, 'selected', {'index': 1});
      await tester.pumpAndSettle();
      expect(picked, [1]);
      expect(native.barUpdates[tabbar], hasLength(1));
      expect(native.barUpdates[tabbar]!.last['selected'], 0);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets("the page's bottom padding is the bar's reported extent", (
      tester,
    ) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      final probe = BodyProbe();
      await glyphs(tester);
      await tester.pumpWidget(barApp(livePage(probe: probe)));
      await tester.pumpAndSettle();
      // Before a report: the 34pt inset and Apple's 49pt bar.
      expect(probe.data!.padding.bottom, 34 + 49);
      await native.barEvent(tabbar, 'extent', {'extent': 90.5});
      await tester.pump();
      expect(probe.data!.padding.bottom, 90.5);
      expect(probe.data!.viewPadding.bottom, 34);
      expect(tester.getRect(find.byType(CloudyTabBar)).top, 844 - 90.5);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    // Native sends its reports without a reply handler, so an error reply
    // alone would vanish: each malformed report is one reported error.
    for (final (method, arguments, quoted) in const [
      ('extent', {'extent': double.nan}, '{"extent": NaN}'),
      ('extent', {'extent': '90'}, '{"extent": "90"}'),
      ('selected', {'index': 9}, '{"index": 9}'),
      ('selected', {'index': -1}, '{"index": -1}'),
    ]) {
      testWidgets('a malformed $method report $quoted reports one error and '
          'moves nothing', (tester) async {
        sizeWindow(tester);
        final native = GlassNative(tester)..install();
        final probe = BodyProbe();
        final picked = <int>[];
        await glyphs(tester);
        await tester.pumpWidget(
          barApp(
            CloudyScaffold(
              tabBar: CloudyTabBar(
                items: tabItems,
                selectedIndex: 0,
                onSelected: picked.add,
              ),
              body: probeBody(probe),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await native.barEvent(tabbar, 'extent', {'extent': 90.5});
        await tester.pump();
        final reported = <FlutterErrorDetails>[];
        final previous = FlutterError.onError;
        FlutterError.onError = reported.add;
        await native.barEvent(tabbar, method, arguments);
        await tester.pump();
        FlutterError.onError = previous;
        expect(picked, isEmpty);
        expect(reported, hasLength(1));
        expect(reported.single.library, 'cloudy_xui');
        expect(
          reported.single.context.toString(),
          "while reading the native tab bar's $method report $quoted",
        );
        expect(
          reported.single.exception,
          isA<ArgumentError>()
              .having((e) => e.name, 'name', method)
              .having(
                (e) => e.message,
                'message',
                method == 'extent'
                    ? 'expected {extent: finite double > 0}'
                    : 'not a tab bar event',
              ),
        );
        expect(probe.data!.padding.bottom, 90.5);
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
    }

    // The index guard's boundary: one past the last item.
    testWidgets('a malformed selected report {"index": ${tabItems.length}} '
        'reports one error and moves nothing', (tester) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      final probe = BodyProbe();
      final picked = <int>[];
      await glyphs(tester);
      await tester.pumpWidget(
        barApp(
          CloudyScaffold(
            tabBar: CloudyTabBar(
              items: tabItems,
              selectedIndex: 0,
              onSelected: picked.add,
            ),
            body: probeBody(probe),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final reported = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = reported.add;
      await native.barEvent(tabbar, 'selected', {'index': tabItems.length});
      await tester.pump();
      FlutterError.onError = previous;
      expect(picked, isEmpty);
      expect(reported, hasLength(1));
      expect(reported.single.library, 'cloudy_xui');
      expect(
        reported.single.context.toString(),
        "while reading the native tab bar's selected report "
        '{"index": ${tabItems.length}}',
      );
      expect(
        reported.single.exception,
        isA<ArgumentError>()
            .having((e) => e.name, 'name', 'selected')
            .having((e) => e.message, 'message', 'not a tab bar event'),
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    // An app's onSelected that throws is the app's error, never a malformed
    // report: native reads no reply, so it is reported once, as a gesture
    // recognizer reports a throwing onTap, and native gets a success reply.
    // The ArgumentError family is the malformed reports' own error type.
    for (final (error, message) in [
      (
        (int i) => StateError('selected $i failed'),
        'Bad state: selected 2 failed',
      ),
      (
        (int i) => ArgumentError('selected $i failed'),
        'Invalid argument(s): selected 2 failed',
      ),
      (
        (int i) => RangeError.index(i, const <Object>[]),
        'RangeError: Index out of range: no indices are valid: 2',
      ),
    ]) {
      testWidgets('a selected event whose onSelected throws "$message" '
          'reports it once, naming the event, and replies success', (
        tester,
      ) async {
        sizeWindow(tester);
        final native = GlassNative(tester)..install();
        await glyphs(tester);
        Object? thrown;
        await tester.pumpWidget(
          barApp(
            CloudyScaffold(
              tabBar: CloudyTabBar(
                items: tabItems,
                selectedIndex: 0,
                onSelected: (i) => throw thrown = error(i),
              ),
              body: probeBody(BodyProbe()),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final reported = <FlutterErrorDetails>[];
        final previous = FlutterError.onError;
        FlutterError.onError = reported.add;
        final reply = await native.barEvent(tabbar, 'selected', {'index': 2});
        await tester.pump();
        FlutterError.onError = previous;
        expect(reported, hasLength(1));
        expect(thrown, isNotNull);
        expect(reported.single.exception, same(thrown));
        expect(reported.single.exception.toString(), message);
        expect(reported.single.library, 'cloudy_xui');
        expect(
          reported.single.context.toString(),
          "while handling the native tab bar's selected event",
        );
        expect(const StandardMethodCodec().decodeEnvelope(reply!), isNull);
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
    }

    testWidgets('an update native refuses is reported once, naming the bar', (
      tester,
    ) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      await glyphs(tester);
      Widget bar(int selected) => barApp(
        CloudyScaffold(
          tabBar: CloudyTabBar(
            items: tabItems,
            selectedIndex: selected,
            onSelected: (_) {},
          ),
          body: probeBody(BodyProbe()),
        ),
      );
      await tester.pumpWidget(bar(0));
      await tester.pumpAndSettle();
      expect(native.barUpdates[tabbar], isNull);
      final refusal = PlatformException(
        code: 'refused',
        message: 'no such view',
      );
      native.updateError = refusal;
      final reported = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = reported.add;
      await tester.pumpWidget(bar(1));
      await tester.pumpAndSettle();
      FlutterError.onError = previous;
      expect(native.barUpdates[tabbar], hasLength(1));
      expect(reported, hasLength(1));
      // The refusal crosses the codec, so Dart reads an equal copy.
      expect(
        reported.single.exception,
        isA<PlatformException>()
            .having((e) => e.code, 'code', refusal.code)
            .having((e) => e.message, 'message', refusal.message),
      );
      expect(reported.single.library, 'cloudy_xui');
      expect(
        reported.single.context.toString(),
        'while updating the native tab bar',
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('a selected event whose onSelected throws still pushes the '
        "app's selection back to native", (tester) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      await glyphs(tester);
      final error = StateError('selected failed');
      await tester.pumpWidget(
        barApp(
          CloudyScaffold(
            tabBar: CloudyTabBar(
              items: tabItems,
              selectedIndex: 0,
              onSelected: (_) => throw error,
            ),
            body: probeBody(BodyProbe()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final reported = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = reported.add;
      await native.barEvent(tabbar, 'selected', {'index': 1});
      await tester.pumpAndSettle();
      FlutterError.onError = previous;
      expect(reported, hasLength(1));
      expect(reported.single.exception, same(error));
      expect(native.barUpdates[tabbar], hasLength(1));
      expect(native.barUpdates[tabbar]!.last['selected'], 0);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });

  group("the page-colour fade under the bar (the top bar's, mirrored)", () {
    const tabbar = 'cloudy_xui/tabbar';
    final fade = find.byKey(const ValueKey('cloudyTabBarFade'));

    // Solid page colour from the bottom edge through the home indicator,
    // clear at the bar's far edge, under everything the bar draws.
    void expectFade(WidgetTester tester, Rect rect, {required Type over}) {
      expect(fade, findsOneWidget);
      expect(tester.getRect(fade), rectMoreOrLessEquals(rect));
      final decoration =
          tester
                  .widget<DecoratedBox>(
                    find.descendant(
                      of: fade,
                      matching: find.byType(DecoratedBox),
                    ),
                  )
                  .decoration
              as BoxDecoration;
      final gradient = decoration.gradient! as LinearGradient;
      expect(gradient.begin, Alignment.bottomCenter);
      expect(gradient.end, Alignment.topCenter);
      expect(gradient.colors, [
        cloudyMocha.bg,
        cloudyMocha.bg,
        cloudyMocha.bg.withValues(alpha: 0),
      ]);
      expect(gradient.stops, hasLength(3));
      expect(gradient.stops![0], 0);
      expect(gradient.stops![1], closeTo(34 / rect.height, 1e-9));
      expect(gradient.stops![2], 1);
      // Depth-first order is paint order among the bar's layers.
      final layers = find
          .byWidgetPredicate(
            (w) => w == tester.widget(fade) || w.runtimeType == over,
          )
          .evaluate()
          .map((e) => e.widget)
          .toList();
      expect(layers.first, tester.widget(fade));
      expect(layers.last.runtimeType, over);
    }

    testWidgets("Apple's bar: the same fade under the platform view, to the "
        "bar's reported extent", (tester) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      await tester.runAsync(
        () => cloudyBarGlyphs(tabItems.map((item) => item.icon)),
      );
      await tester.pumpWidget(barApp(livePage()));
      await tester.pumpAndSettle();
      // Before a report: the 34pt inset and Apple's 49pt bar.
      expectFade(
        tester,
        const Rect.fromLTRB(0, 761, 390, 844),
        over: UiKitView,
      );
      await native.barEvent(tabbar, 'extent', {'extent': 90.5});
      await tester.pump();
      expectFade(
        tester,
        const Rect.fromLTRB(0, 753.5, 390, 844),
        over: UiKitView,
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('it takes no pointer: a press on it reaches the page', (
      tester,
    ) async {
      sizeWindow(tester);
      final downs = <Offset>[];
      await tester.pumpWidget(
        barApp(
          CloudyScaffold(
            tabBar: CloudyTabBar(
              items: tabItems,
              selectedIndex: 0,
              onSelected: (_) {},
            ),
            body: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (event) => downs.add(event.position),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );
      expect(fade, findsOneWidget);
      // In the home indicator's band, beside the capsule, under it.
      const points = [Offset(4, 840), Offset(4, 760), Offset(195, 815)];
      for (final point in points) {
        expect(tester.getRect(fade).contains(point), isTrue);
        await tester.tapAt(point);
      }
      expect(downs, points);
    });

    testWidgets('present whenever a tab bar is, absent without one', (
      tester,
    ) async {
      sizeWindow(tester);
      await tester.pumpWidget(barApp(livePage()));
      expect(fade, findsOneWidget);
      await tester.pumpWidget(
        barApp(
          CloudyScaffold(topBar: fullTopBar(), body: probeBody(BodyProbe())),
        ),
      );
      expect(find.byType(CloudyTopBar), findsOneWidget);
      expect(fade, findsNothing);
    });
  });
}
