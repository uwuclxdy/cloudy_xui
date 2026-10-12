// CloudyTopBar pins. The data API (cloudy's ruling, 2026-10-11): an item
// with an icon shows the icon and is named by its label, one without shows
// its label, a null onPressed disables it, a null onBack shows no back.
// Package-drawn (Android, macOS and the tonal fallback): the web's slab,
// `.mobile-topbar` at 768px and under (16px padding) and `.navbar` over it
// (32px), surface-1 with a line-soft bottom hairline, the title centred in
// `.logo-name`, the subtitle under it in the caption (`--t-2`, `--text-3`);
// on macOS 26+ glass the back, the shared action capsule and the CTA float
// as capsules, the CTA's tint sapphire. iOS 26+ (faked): Apple's
// UINavigationBar in a platform view, fed the bar as data, its taps and
// extent reported back. On glass the bar sits on the 1a fade: the page
// colour solid through the OS inset, clear at the bar's bottom edge. The
// numbers are the web's and the OS inset's,
// worked by hand.
import 'dart:typed_data';
import 'dart:ui' show Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/bar_item.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/bar_samples.dart';
import 'helpers/glass_native.dart';
import 'helpers/hit_ring.dart';

const String _navbar = 'cloudy_xui/navbar';

Finder _button(String label) => find.byWidgetPredicate(
  (w) => w is CloudyButton && w.semanticLabel == label,
);
final Finder _save = _button('Save');

Finder _slab(CloudyPalette p) => find.descendant(
  of: find.byType(CloudyTopBar),
  matching: find.byWidgetPredicate(
    (w) =>
        w is DecoratedBox &&
        w.decoration ==
            BoxDecoration(
              color: p.surface1,
              border: Border(bottom: BorderSide(color: p.lineSoft)),
            ),
  ),
);

/// The tints the glass panes paint over the untinted glass, in pane order
/// (back, the action group, the CTA).
List<Color?> _tints(WidgetTester tester) => tester
    .widgetList<DecoratedBox>(
      find.descendant(
        of: find.byType(CloudyGlassPane),
        matching: find.byType(DecoratedBox),
      ),
    )
    .map((b) => b.decoration)
    .whereType<ShapeDecoration>()
    .map((d) => d.color)
    .toList();

Widget _page(CloudyTopBar bar, [BodyProbe? probe]) =>
    CloudyScaffold(topBar: bar, body: probeBody(probe ?? BodyProbe()));

/// Renders the sample bar's glyphs, which the native bar waits for.
Future<void> _glyphs(WidgetTester tester) => tester.runAsync(
  () => cloudyBarGlyphs(const [CloudyIcons.search, CloudyIcons.bell]),
);

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  group('the data', () {
    test('an item holds its label, icon and callback', () {
      void press() {}
      final item = CloudyBarItem(
        icon: CloudyIcons.bell,
        label: 'Alerts',
        onPressed: press,
      );
      expect(item.label, 'Alerts');
      expect(item.icon, CloudyIcons.bell);
      expect(item.onPressed, same(press));
      const bare = CloudyBarItem(label: 'Save');
      expect(bare.icon, isNull);
      expect(bare.onPressed, isNull);
    });
  });

  group('package-drawn, tonal', () {
    testWidgets('768px: the 52px slab, 16px in, the title centred', (
      tester,
    ) async {
      sizeWindow(tester, width: 768);
      await tester.pumpWidget(barApp(_page(fullTopBar())));
      expect(
        tester.getRect(_slab(cloudyMocha)),
        const Rect.fromLTWH(0, 0, 768, 99),
      );
      // Android is coarse: 44px controls, centred in the slab's 51px content
      // box (52 less its hairline) under the 47px inset.
      expect(
        tester.getRect(_button('Back')),
        const Rect.fromLTWH(16, 50.5, 44, 44),
      );
      final save = tester.getRect(_save);
      expect(save.right, 768 - 16);
      expect(save.top, 50.5);
      // `.navbar-actions { gap: 8px }`, the CTA after them.
      expect(tester.getRect(_button('Alerts')).right, save.left - 8);
      expect(
        tester.getRect(_button('Search')).right,
        tester.getRect(_button('Alerts')).left - 8,
      );
      expect(tester.getRect(find.text('Library')).center.dx, 768 / 2);
      expect(tester.getRect(find.text('Synced')).center.dx, 768 / 2);
      expect(
        tester.getRect(find.text('Synced')).top,
        tester.getRect(find.text('Library')).bottom,
      );
    });

    testWidgets('769px: the 56px slab, 32px in', (tester) async {
      sizeWindow(tester, width: 769);
      await tester.pumpWidget(barApp(_page(fullTopBar())));
      expect(
        tester.getRect(_slab(cloudyMocha)),
        const Rect.fromLTWH(0, 0, 769, 103),
      );
      expect(
        tester.getRect(_button('Back')),
        const Rect.fromLTWH(32, 52.5, 44, 44),
      );
      expect(tester.getRect(_save).right, 769 - 32);
    });

    testWidgets('the title wears `.logo-name`, the subtitle the caption', (
      tester,
    ) async {
      sizeWindow(tester);
      await tester.pumpWidget(barApp(_page(fullTopBar())));
      TextStyle style(String text) => tester
          .widget<RichText>(
            find.descendant(
              of: find.text(text),
              matching: find.byType(RichText),
            ),
          )
          .text
          .style!;
      final title = style('Library');
      expect(title.fontSize, 16);
      expect(title.height, 1.25);
      expect(title.fontWeight, FontWeight.w600);
      expect(title.letterSpacing, closeTo(-0.32, 1e-9));
      expect(title.color, cloudyMocha.text);
      // `.prose figcaption { font-size: var(--t-2); color: var(--text-3) }`.
      final subtitle = style('Synced');
      expect(subtitle.fontSize, 12);
      expect(subtitle.color, cloudyMocha.text3);
    });

    testWidgets('an icon item shows its icon named by its label; a bare one '
        'shows its label', (tester) async {
      sizeWindow(tester);
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(barApp(_page(fullTopBar())));
      expect(
        find.descendant(
          of: _button('Search'),
          matching: find.byWidgetPredicate(
            (w) => w is CloudyIcon && w.icon == CloudyIcons.search,
          ),
        ),
        findsOneWidget,
      );
      expect(find.text('Search'), findsNothing);
      expect(
        tester
            .getSemantics(
              find.descendant(
                of: _button('Search'),
                matching: find.byType(CloudyPress),
              ),
            )
            .label,
        'Search',
      );
      expect(
        find.descendant(of: _save, matching: find.text('Save')),
        findsOneWidget,
      );
      expect(
        tester.widget<CloudyButton>(_save).variant,
        CloudyButtonVariant.fill,
      );
      handle.dispose();
    });

    testWidgets('a null onPressed disables, a null onBack shows no back; '
        'the rest fire', (tester) async {
      sizeWindow(tester);
      final handle = tester.ensureSemantics();
      final taps = BarTaps();
      await tester.pumpWidget(
        barApp(_page(fullTopBar(taps: taps, alertsEnabled: false))),
      );
      expect(tester.widget<CloudyButton>(_button('Alerts')).onPressed, isNull);
      expect(
        tester
            .getSemantics(
              find.descendant(
                of: _button('Alerts'),
                matching: find.byType(CloudyPress),
              ),
            )
            .flagsCollection
            .isEnabled,
        Tristate.isFalse,
      );
      for (final label in ['Back', 'Search', 'Alerts', 'Save']) {
        await tester.tap(_button(label));
        await tester.pumpAndSettle();
      }
      expect(taps.taps, ['back', 'search', 'save']);
      await tester.pumpWidget(barApp(_page(fullTopBar(back: false))));
      expect(_button('Back'), findsNothing);
      handle.dispose();
    });

    testWidgets('no platform view, no BackdropFilter', (tester) async {
      sizeWindow(tester);
      await tester.pumpWidget(barApp(_page(fullTopBar())));
      expect(find.byType(UiKitView), findsNothing);
      expect(find.byType(BackdropFilter), findsNothing);
    });

    testWidgets('iOS under 26: the package bar, 44px, the iOS tap guideline', (
      tester,
    ) async {
      sizeWindow(tester);
      final handle = tester.ensureSemantics();
      GlassNative(tester)
        ..support = {'available': false, 'reduceTransparency': false}
        ..install();
      await tester.pumpWidget(barApp(_page(fullTopBar())));
      await tester.pumpAndSettle();
      expect(find.byType(UiKitView), findsNothing);
      expect(tester.getSize(_button('Back')), const Size(44, 44));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      handle.dispose();
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('Android reaches 48 through the router, the look stays 44', (
      tester,
    ) async {
      var presses = 0;
      await expectAndroidRing(
        tester,
        build: () =>
            SizedBox(width: 390, child: CloudyTopBar(onBack: () => presses++)),
        box: find.byKey(const ValueKey('cloudyButtonBody')),
        height: 44,
        width: 44,
        count: () => presses,
      );
    });
  });

  group('package-drawn, macOS glass', () {
    testWidgets('no slab: back, one shared action capsule and the CTA float', (
      tester,
    ) async {
      sizeWindow(tester, top: 0, bottom: 0);
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(barApp(_page(fullTopBar())));
      await tester.pumpAndSettle();
      expect(find.byType(AppKitView), findsOneWidget);
      expect(_slab(cloudyMocha), findsNothing);
      expect(find.byType(BackdropFilter), findsNothing);
      // macOS is a fine pointer: 36px controls, centred in the 52px row.
      final back = tester.getRect(_button('Back'));
      expect(back, const Rect.fromLTWH(16, 8, 36, 36));
      final group = tester
          .getRect(_button('Search'))
          .expandToInclude(tester.getRect(_button('Alerts')));
      // Inside the one capsule the buttons touch; the capsule is the box.
      expect(group.width, 72);
      expect(group.right, tester.getRect(_save).left - 8);
      final panes = (native.setPanes.last['panes']! as List<Object?>)
          .cast<Map<Object?, Object?>>();
      expect(panes, hasLength(3));
      expect(panes.where((m) => m.containsKey('tint')), isEmpty);
      expect(panes.map((m) => m['interactive']), everyElement(isTrue));
      // `--glass-bar-tint` dark over the back and the group; the CTA's the
      // accent at the bar's own 0.90: 0xE6 over #68BBEF.
      expect(_tints(tester), const [
        Color(0xE620222E),
        Color(0xE620222E),
        Color(0xE668BBEF),
      ]);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets('inside a capsule the controls draw no box of their own', (
      tester,
    ) async {
      sizeWindow(tester, top: 0, bottom: 0);
      GlassNative(tester).install();
      await tester.pumpWidget(barApp(_page(fullTopBar())));
      await tester.pumpAndSettle();
      BoxDecoration body(Finder button) =>
          tester
                  .widget<Container>(
                    find.descendant(
                      of: button,
                      matching: find.byKey(const ValueKey('cloudyButtonBody')),
                    ),
                  )
                  .decoration!
              as BoxDecoration;
      expect(
        body(_button('Back')).border,
        Border.all(color: const Color(0x00000000)),
      );
      expect(body(_save).color, const Color(0x00000000));
      expect(body(_save).border, Border.all(color: const Color(0x00000000)));
      expect(
        tester.widget<Text>(find.text('Save')).style!.color,
        cloudyMocha.onAccent,
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets('a focused CTA rings its capsule in the accent', (
      tester,
    ) async {
      sizeWindow(tester, top: 0, bottom: 0);
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      addTearDown(
        () => FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.automatic,
      );
      GlassNative(tester).install();
      await tester.pumpWidget(barApp(_page(fullTopBar())));
      await tester.pumpAndSettle();
      final ring = find.byKey(const ValueKey('cloudyTopBarCtaRing'));
      expect(ring, isNot(paints..drrect(color: cloudyMocha.accent)));
      tester
          .widget<CloudyPress>(
            find.descendant(of: _save, matching: find.byType(CloudyPress)),
          )
          .focusNode
          .requestFocus();
      await tester.pumpAndSettle();
      expect(
        ring,
        paints
          ..drrect(color: cloudyMocha.bg)
          ..drrect(color: cloudyMocha.accent),
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets('a Reduce Transparency flip swaps capsules and slab in place', (
      tester,
    ) async {
      sizeWindow(tester, top: 0, bottom: 0);
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(barApp(_page(fullTopBar())));
      await tester.pumpAndSettle();
      final back = tester.state(
        find.descendant(
          of: _button('Back'),
          matching: find.byType(CloudyPress),
        ),
      );
      native.transparency!.success(true);
      await tester.pumpAndSettle();
      expect(find.byType(AppKitView), findsNothing);
      expect(_slab(cloudyMocha), findsOneWidget);
      expect(
        tester.state(
          find.descendant(
            of: _button('Back'),
            matching: find.byType(CloudyPress),
          ),
        ),
        same(back),
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
  });

  group("iOS 26+: Apple's UINavigationBar", () {
    testWidgets('the bar goes to native as data: title, subtitle, back, '
        'items, CTA, the sapphire', (tester) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      await _glyphs(tester);
      await tester.pumpWidget(barApp(_page(fullTopBar())));
      await tester.pumpAndSettle();
      expect(find.byType(CloudyGlassHost), findsNothing);
      expect(_button('Back'), findsNothing);
      final bar = native.bar(_navbar);
      expect(bar['title'], 'Library');
      expect(bar['subtitle'], 'Synced');
      expect(bar['back'], isTrue);
      expect(bar['accent'], 0xFF68BBEF);
      expect(bar['dark'], isTrue);
      final actions = (bar['actions']! as List<Object?>)
          .cast<Map<Object?, Object?>>();
      expect(actions.map((a) => a['label']), ['Search', 'Alerts']);
      expect(actions.map((a) => a['enabled']), [true, true]);
      // Each glyph a 20pt template image at 3x: a 60 x 60 PNG.
      for (final action in actions) {
        final png = action['icon']! as Uint8List;
        final header = ByteData.sublistView(png, 16, 24);
        expect(header.getUint32(0), 60);
        expect(header.getUint32(4), 60);
      }
      final cta = bar['cta']! as Map<Object?, Object?>;
      expect(cta['label'], 'Save');
      expect(cta['icon'], isNull);
      expect(cta['enabled'], isTrue);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    // The CTA's label takes the web's on-accent ink, per theme (the owner's
    // 2026-10-12 pick): dark #191A24, light #FCFEFF, from tokens.css by hand
    // in tokens_test.dart.
    for (final (brightness, ink) in [
      (Brightness.dark, 0xFF191A24),
      (Brightness.light, 0xFFFCFEFF),
    ]) {
      testWidgets('the CTA label goes to native as the on-accent ink '
          '(${brightness.name})', (tester) async {
        sizeWindow(tester);
        final native = GlassNative(tester)..install();
        await _glyphs(tester);
        await tester.pumpWidget(
          barApp(_page(fullTopBar()), brightness: brightness),
        );
        await tester.pumpAndSettle();
        expect(native.bar(_navbar)['onAccent'], ink);
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
    }

    // A disabled CTA's label takes the web's --text-disabled, as a disabled
    // filled button's does: dark #85889C, light #777A84 (tokens_test.dart).
    for (final (brightness, ink) in [
      (Brightness.dark, 0xFF85889C),
      (Brightness.light, 0xFF777A84),
    ]) {
      testWidgets('a disabled CTA goes to native with the disabled ink '
          '(${brightness.name})', (tester) async {
        sizeWindow(tester);
        final native = GlassNative(tester)..install();
        await _glyphs(tester);
        await tester.pumpWidget(
          barApp(
            _page(fullTopBar(cta: const CloudyBarItem(label: 'Save'))),
            brightness: brightness,
          ),
        );
        await tester.pumpAndSettle();
        final bar = native.bar(_navbar);
        expect((bar['cta']! as Map<Object?, Object?>)['enabled'], isFalse);
        expect(bar['textDisabled'], ink);
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
    }

    testWidgets('a change goes out as an update: a disabled item, no back, '
        'no subtitle', (tester) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      await _glyphs(tester);
      await tester.pumpWidget(barApp(_page(fullTopBar())));
      await tester.pumpAndSettle();
      expect(native.barUpdates[_navbar], isNull);
      // Only the second action's callback goes: one update, that item off.
      await tester.pumpWidget(barApp(_page(fullTopBar(alertsEnabled: false))));
      await tester.pumpAndSettle();
      expect(native.barUpdates[_navbar], hasLength(1));
      final disabled = native.barUpdates[_navbar]!.single;
      expect(
        (disabled['actions']! as List<Object?>).map(
          (a) => (a! as Map<Object?, Object?>)['enabled'],
        ),
        [true, false],
      );
      await tester.pumpWidget(
        barApp(
          _page(fullTopBar(alertsEnabled: false, back: false, subtitle: null)),
        ),
      );
      await tester.pumpAndSettle();
      expect(native.barUpdates[_navbar], hasLength(2));
      final bar = native.barUpdates[_navbar]!.last;
      expect(bar['back'], isFalse);
      expect(bar['subtitle'], isNull);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('native taps reach their callbacks', (tester) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      final taps = BarTaps();
      await _glyphs(tester);
      await tester.pumpWidget(barApp(_page(fullTopBar(taps: taps))));
      await tester.pumpAndSettle();
      await native.barEvent(_navbar, 'back');
      await native.barEvent(_navbar, 'action', {'index': 1});
      await native.barEvent(_navbar, 'action', {'index': 0});
      await native.barEvent(_navbar, 'cta');
      expect(taps.taps, ['back', 'alerts', 'search', 'save']);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets("the page's padding is the bar's reported extent", (
      tester,
    ) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      final probe = BodyProbe();
      await _glyphs(tester);
      await tester.pumpWidget(barApp(_page(fullTopBar(), probe)));
      await tester.pumpAndSettle();
      // Before a report: the 47pt inset and Apple's 54pt bar.
      expect(probe.data!.padding.top, 47 + 54);
      await native.barEvent(_navbar, 'extent', {'extent': 120.5});
      await tester.pump();
      expect(probe.data!.padding.top, 120.5);
      expect(probe.data!.viewPadding.top, 47);
      expect(tester.getSize(find.byType(CloudyTopBar)).height, 120.5);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets("Reduce Transparency on: still Apple's bar, which handles it", (
      tester,
    ) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      await _glyphs(tester);
      await tester.pumpWidget(barApp(_page(fullTopBar())));
      await tester.pumpAndSettle();
      native.transparency!.success(true);
      await tester.pumpAndSettle();
      expect(CloudyGlassSupport.instance.value, isFalse);
      expect(native.barCreated[_navbar], hasLength(1));
      expect(find.byType(UiKitView), findsOneWidget);
      expect(_slab(cloudyMocha), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });

  group('the 1a fade under the bar on glass', () {
    final fade = find.byKey(const ValueKey('cloudyTopBarFade'));

    // The page colour from the top edge, solid through the 47pt inset, clear
    // at the bar's bottom edge [rect.bottom].
    void expectFade(WidgetTester tester, Rect rect) {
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
      expect(gradient.begin, Alignment.topCenter);
      expect(gradient.end, Alignment.bottomCenter);
      expect(gradient.colors, [
        cloudyMocha.bg,
        cloudyMocha.bg,
        cloudyMocha.bg.withValues(alpha: 0),
      ]);
      expect(gradient.stops, hasLength(3));
      expect(gradient.stops![0], 0);
      expect(gradient.stops![1], closeTo(47 / rect.bottom, 1e-9));
      expect(gradient.stops![2], 1);
    }

    testWidgets('package-drawn on macOS glass: to the 52px bar under the '
        '47pt inset', (tester) async {
      sizeWindow(tester);
      GlassNative(tester).install();
      await tester.pumpWidget(barApp(_page(fullTopBar())));
      await tester.pumpAndSettle();
      expectFade(tester, const Rect.fromLTRB(0, 0, 390, 99));
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets("Apple's bar: to its 54pt bar, then to its reported extent", (
      tester,
    ) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      await _glyphs(tester);
      await tester.pumpWidget(barApp(_page(fullTopBar())));
      await tester.pumpAndSettle();
      expectFade(tester, const Rect.fromLTRB(0, 0, 390, 101));
      await native.barEvent(_navbar, 'extent', {'extent': 120.5});
      await tester.pump();
      expectFade(tester, const Rect.fromLTRB(0, 0, 390, 120.5));
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('none off glass: the slab is the ground', (tester) async {
      sizeWindow(tester);
      await tester.pumpWidget(barApp(_page(fullTopBar())));
      expect(_slab(cloudyMocha), findsOneWidget);
      expect(fade, findsNothing);
    });
  });
}
