// CloudyTabBar pins: one floating capsule centred over the home indicator, a
// float gap above it; each item a `.tab-box` (6px 12px padding, the coarse
// 44px floor) holding its icon over its 12/1.2 label; the selection reported
// by index; one semantics node per item, selected, named by its label with
// the badge; the items spread evenly across the capsule (cloudy's reference
// shots), the selected one on the opaque `--well` pill; the capsule on the
// panel material; the glass / tonal swap in place; the page-colour fade under
// the bar, pointer-transparent. The expected numbers are worked by hand from
// the web's rules.
import 'dart:typed_data';
import 'dart:ui' show Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/bar_item.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart'
    show PlatformException, StandardMethodCodec;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/bar_samples.dart';
import 'helpers/focus_probe.dart';
import 'helpers/glass_native.dart';
import 'helpers/haptics.dart';

final Finder _bar = find.byType(CloudyTabBar);
Finder _item(int i) => find.byKey(ValueKey('cloudyTabBarItem$i'));
final Finder _capsule = find.descendant(
  of: _bar,
  matching: find.byType(CloudyGlassPane),
);
final Finder _body = find.byKey(const ValueKey('probeBody'));

BoxDecoration? _fill(WidgetTester tester, int i) =>
    tester
            .widget<AnimatedContainer>(
              find.descendant(
                of: _item(i),
                matching: find.byKey(const ValueKey('cloudyTabBarItemBody')),
              ),
            )
            .decoration
        as BoxDecoration?;

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets('the capsule floats 8px over the home indicator, the body '
      'padded by inset + capsule + gap', (tester) async {
    sizeWindow(tester);
    final probe = BodyProbe();
    await tester.pumpWidget(
      barApp(
        CloudyScaffold(
          tabBar: CloudyTabBar(
            items: tabItems,
            selectedIndex: 0,
            onSelected: (_) {},
          ),
          body: probeBody(probe),
        ),
      ),
    );
    // Item: 6 + 20 icon + 4 + 12 x 1.2 label + 6 = 50.4; capsule 3 + 50.4 + 3.
    final capsule = tester.getRect(_capsule);
    expect(capsule.height, closeTo(56.4, 1e-9));
    expect(capsule.bottom, 844 - 34 - 8);
    expect(capsule.center.dx, 195);
    expect(probe.data!.padding.bottom, closeTo(34 + 56.4 + 8, 1e-9));
    expect(probe.data!.padding.top, 47);
    expect(probe.data!.viewPadding, const EdgeInsets.only(top: 47, bottom: 34));
    expect(tester.getRect(_body), const Rect.fromLTWH(0, 0, 390, 844));
    // The capsule spans the window less 16px each side (4 x 96 + 6 = 390 is
    // wider than the 358 room): the items spread evenly, (358 - 6 - 3 x 2) / 4
    // = 86.5 each, 2px apart, 3px in from the capsule.
    expect(capsule.width, 358);
    for (var i = 0; i < 4; i++) {
      expect(tester.getSize(_item(i)).width, 86.5);
    }
    expect(tester.getRect(_item(0)).left, capsule.left + 3);
    expect(tester.getRect(_item(1)).left, tester.getRect(_item(0)).right + 2);
    expect(tester.getRect(_item(3)).right, capsule.right - 3);
  });

  testWidgets('focus rings an item over the bg keyline; the selected one '
      'drops it', (tester) async {
    sizeWindow(tester);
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
    Finder body(int i) => find.descendant(
      of: _item(i),
      matching: find.byKey(const ValueKey('cloudyTabBarItemBody')),
    );
    // `.tab-box.active`'s own box-shadow (none under `.has-ink`) outranks
    // the base keyline on the selection alone; the ring is the shared 2px at
    // a 3px offset.
    for (final (i, keyline) in [(0, false), (1, true)]) {
      cloudyProbeFocus(tester, body(i));
      await tester.pumpAndSettle();
      final p = CloudyTokens.of(tester.element(body(i))).palette;
      final box = tester.getSize(body(i));
      final ring = find
          .ancestor(of: body(i), matching: find.byType(CustomPaint))
          .first;
      final accent = RRect.fromRectAndRadius(
        (Offset.zero & box).inflate(5),
        const Radius.circular(CloudyRadii.pill + 5),
      );
      final pattern = keyline
          ? (paints
              ..drrect(
                outer: RRect.fromRectAndRadius(
                  (Offset.zero & box).inflate(1),
                  const Radius.circular(CloudyRadii.pill + 1),
                ),
                inner: RRect.fromRectAndRadius(
                  Offset.zero & box,
                  const Radius.circular(CloudyRadii.pill),
                ),
                color: p.bg,
              )
              ..drrect(outer: accent, color: p.accent))
          : (paints..drrect(outer: accent, color: p.accent));
      expect(tester.renderObject(ring), pattern, reason: 'item $i');
    }
  });

  testWidgets('a top bar and a tab bar: both paddings, the body still full', (
    tester,
  ) async {
    sizeWindow(tester);
    final probe = BodyProbe();
    await tester.pumpWidget(
      barApp(
        CloudyScaffold(
          topBar: fullTopBar(),
          tabBar: CloudyTabBar(
            items: tabItems,
            selectedIndex: 0,
            onSelected: (_) {},
          ),
          body: probeBody(probe),
        ),
      ),
    );
    expect(probe.data!.padding.top, 47 + 52);
    expect(probe.data!.padding.bottom, closeTo(34 + 56.4 + 8, 1e-9));
    expect(tester.getRect(_body), const Rect.fromLTWH(0, 0, 390, 844));
  });

  testWidgets('the label grows with the text scale: 12 x 1.3 x 1.2', (
    tester,
  ) async {
    sizeWindow(tester);
    final probe = BodyProbe();
    await tester.pumpWidget(
      barApp(livePage(probe: probe), scaler: const TextScaler.linear(1.3)),
    );
    // 6 + 20 + 4 + 18.72 + 6 = 54.72; the capsule 60.72.
    expect(tester.getSize(_item(0)).height, closeTo(54.72, 1e-9));
    expect(probe.data!.padding.bottom, closeTo(34 + 60.72 + 8, 1e-9));
  });

  testWidgets('a tap reports its index; the app moves the selection', (
    tester,
  ) async {
    sizeWindow(tester);
    final picked = <int>[];
    await tester.pumpWidget(barApp(livePage(picked: picked)));
    await tester.tap(_item(2));
    await tester.pumpAndSettle();
    await tester.tap(_item(1));
    await tester.pumpAndSettle();
    expect(picked, [2, 1]);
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

  testWidgets('the 44px floor at a small text scale, both tap guidelines', (
    tester,
  ) async {
    sizeWindow(tester);
    final handle = tester.ensureSemantics();
    const tiny = [
      CloudyTabBarItem(icon: CloudyIcons.grid, label: 'A'),
      CloudyTabBarItem(icon: CloudyIcons.bell, label: 'B'),
    ];
    // At 0.5x the 6px label leaves 6 + 20 + 4 + 7.2 + 6 = 43.2, floored to
    // 44 on a coarse pointer; two items at most 96 wide spread to
    // (2 x 96 + 6 - 6 - 2) / 2 = 95.
    for (final platform in [TargetPlatform.android, TargetPlatform.linux]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme().copyWith(platform: platform),
          builder: (context, child) => CloudyHitAreaRouter(
            child: MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(0.5)),
              child: child!,
            ),
          ),
          home: livePage(items: tiny),
        ),
      );
      await tester.pumpAndSettle();
      final expected = platform == TargetPlatform.android
          ? const Size(95, 44)
          : const Size(95, 43.2);
      expect(tester.getSize(_item(0)).width, expected.width);
      expect(
        tester.getSize(_item(0)).height,
        closeTo(expected.height, 1e-9),
        reason: platform.name,
      );
      if (platform == TargetPlatform.android) {
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      }
    }
    handle.dispose();
  });

  testWidgets('tonal: the panel capsule on surface-1, the selected item on '
      'the --well pill', (tester) async {
    sizeWindow(tester);
    await tester.pumpWidget(barApp(livePage()));
    final pane = tester.widget<CloudyGlassPane>(_capsule);
    expect(pane.material, CloudyGlassMaterial.panel);
    expect(pane.tonal, cloudyMocha.surface1);
    expect(pane.tonalBorder, isNull);
    expect(pane.tonalRadius, CloudyRadii.pillAll);
    expect(_fill(tester, 0)!.color, cloudyMocha.well);
    expect(_fill(tester, 1)?.color, isNull);
    expect(find.byType(UiKitView), findsNothing);
    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('the count chip: surface-2 / text-3 at rest; on the selected '
      "item its label on the item's own pill", (tester) async {
    sizeWindow(tester);
    Finder chip() => find.byKey(const ValueKey('cloudyTabBarBadge1'));
    Color label() => tester
        .widget<Text>(find.descendant(of: chip(), matching: find.text('3')))
        .style!
        .color!;
    await tester.pumpWidget(barApp(livePage()));
    var box = tester.widget<Container>(chip()).decoration! as BoxDecoration;
    expect(box.color, cloudyMocha.surface2);
    expect(label(), cloudyMocha.text3);
    await tester.tap(_item(1));
    await tester.pumpAndSettle();
    box = tester.widget<Container>(chip()).decoration! as BoxDecoration;
    expect(box.color, isNull);
    expect(label(), CloudyMix.accentLabel(cloudyMocha));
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

  group("the page-colour fade under the bar (the top bar's 1a, mirrored)", () {
    const tabbar = 'cloudy_xui/tabbar';
    const white = Color(0xFFFFFFFF);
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

    testWidgets('package-drawn: the page colour along the bottom edge, clear '
        "at the capsule's top", (tester) async {
      sizeWindow(tester);
      const probe = ValueKey('fadeProbe');
      await tester.pumpWidget(
        RepaintBoundary(
          key: probe,
          child: barApp(
            CloudyScaffold(
              tabBar: CloudyTabBar(
                items: tabItems,
                selectedIndex: 0,
                onSelected: (_) {},
              ),
              body: const ColoredBox(color: white, child: SizedBox.expand()),
            ),
          ),
        ),
      );
      // The capsule's top: 844 - 34 inset - 8 gap - 56.4 capsule = 745.6.
      expectFade(
        tester,
        const Rect.fromLTRB(0, 745.6, 390, 844),
        over: CloudyGlassPane,
      );
      expect(tester.getRect(fade).top, tester.getRect(_capsule).top);
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(probe),
      );
      final (bytes, width) = (await tester.runAsync(() async {
        final image = await boundary.toImage();
        final bytes = await image.toByteData();
        final width = image.width;
        image.dispose();
        return (bytes!, width);
      }))!;
      List<int> rgb(int x, int y) {
        final i = (y * width + x) * 4;
        return [
          bytes.getUint8(i),
          bytes.getUint8(i + 1),
          bytes.getUint8(i + 2),
        ];
      }

      final bg = cloudyMocha.bg;
      final page = [
        (bg.r * 255).round(),
        (bg.g * 255).round(),
        (bg.b * 255).round(),
      ];
      // Beside the capsule (it starts 16px in): the bottom row and the top
      // of the home indicator's band are the page colour, the dither aside;
      // the row above the capsule is the body untouched.
      for (final y in [843, 811]) {
        final px = rgb(4, y);
        for (var c = 0; c < 3; c++) {
          expect(px[c], closeTo(page[c], 1), reason: 'channel $c at y $y');
        }
      }
      expect(rgb(4, 744), [255, 255, 255]);
    });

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
