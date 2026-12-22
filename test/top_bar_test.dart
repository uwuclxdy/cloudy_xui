// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyTopBar pins. The data API: an item with an icon shows the icon and is
// named by its label, one without shows its label, a null onPressed disables
// it. onBack draws `< Back` at the bar's start on macOS, Windows and Linux
// only: Android and iOS draw no top-bar back, Apple's bar included.
// Package-drawn (every platform but iOS 26+): the web's slab,
// `.mobile-topbar` at 768px and under (16px padding) and `.navbar` over it
// (32px), surface-1 with a line-soft bottom hairline, the title centred in
// `.logo-name`, the subtitle under it in the caption (`--t-2`, `--text-3`).
// iOS 26+ (faked): Apple's
// UINavigationBar in a platform view, fed the bar as data, its taps and
// extent reported back, over the page-colour fade: the page colour solid
// through the OS inset, clear at the bar's bottom edge. The numbers are the
// web's and the OS inset's, worked by hand.
import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' show Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/bar_item.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:flutter/services.dart'
    show PlatformException, StandardMethodCodec;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/bar_samples.dart';
import 'helpers/glass_native.dart';
import 'helpers/hit_ring.dart';

const String _navbar = 'cloudy_xui/navbar';

Finder _button(String label) => find.byWidgetPredicate(
  (w) => w is CloudyButton && (w.semanticLabel ?? w.label) == label,
);
final Finder _save = _button('Save');

/// The scaffold's drawer menu at the bar's start.
final Finder _menu = find.byWidgetPredicate(
  (w) => w is CloudyButton && w.icon == CloudyIcons.menu,
);

/// The desktop's `< Back`.
final Finder _back = find.byWidgetPredicate(
  (w) => w is CloudyButton && w.icon == CloudyIcons.chevronLeft,
);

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

Widget _page(CloudyTopBar bar, [BodyProbe? probe]) =>
    CloudyScaffold(topBar: bar, body: probeBody(probe ?? BodyProbe()));

/// [bar] on a page with a drawer, so the bar's start holds the menu.
Widget _drawerPage(CloudyTopBar bar) => CloudyScaffold(
  topBar: bar,
  drawer: const Drawer(),
  body: probeBody(BodyProbe()),
);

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
      await tester.pumpWidget(barApp(_drawerPage(fullTopBar())));
      expect(
        tester.getRect(_slab(cloudyMocha)),
        const Rect.fromLTWH(0, 0, 768, 99),
      );
      // Android is coarse: 36px controls, centred in the slab's 51px content
      // box (52 less its hairline) under the 47px inset. The start holds the
      // drawer's menu, and Android draws no top-bar back.
      expect(tester.getRect(_menu), const Rect.fromLTWH(16, 54.5, 36, 36));
      expect(_back, findsNothing);
      final save = tester.getRect(_save);
      expect(save.right, 768 - 16);
      expect(save.top, 54.5);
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
      await tester.pumpWidget(barApp(_drawerPage(fullTopBar())));
      expect(
        tester.getRect(_slab(cloudyMocha)),
        const Rect.fromLTWH(0, 0, 769, 103),
      );
      expect(tester.getRect(_menu), const Rect.fromLTWH(32, 56.5, 36, 36));
      expect(_back, findsNothing);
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

    // A desktop draws back, so it shows both sides of a null onBack.
    testWidgets('a null onPressed disables, a null onBack shows no back; '
        'the rest fire', (tester) async {
      sizeWindow(tester);
      final handle = tester.ensureSemantics();
      final taps = BarTaps();
      await tester.pumpWidget(
        barApp(
          _page(fullTopBar(taps: taps, alertsEnabled: false)),
          platform: TargetPlatform.macOS,
        ),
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
      await tester.tap(_back);
      await tester.pumpAndSettle();
      for (final label in ['Search', 'Alerts', 'Save']) {
        await tester.tap(_button(label));
        await tester.pumpAndSettle();
      }
      expect(taps.taps, ['back', 'search', 'save']);
      await tester.pumpWidget(
        barApp(_page(fullTopBar(back: false)), platform: TargetPlatform.macOS),
      );
      expect(_button('Back'), findsNothing);
      handle.dispose();
    });

    testWidgets('no platform view, no BackdropFilter', (tester) async {
      sizeWindow(tester);
      await tester.pumpWidget(barApp(_page(fullTopBar())));
      expect(find.byType(UiKitView), findsNothing);
      expect(find.byType(BackdropFilter), findsNothing);
    });

    testWidgets('iOS under 26: the package bar, 36px, the iOS tap guideline', (
      tester,
    ) async {
      sizeWindow(tester);
      final handle = tester.ensureSemantics();
      GlassNative(tester)
        ..support = {'available': false, 'reduceTransparency': false}
        ..install();
      // The router an app holds makes each 36 box's 44 ring its target.
      await tester.pumpWidget(
        barApp(CloudyHitAreaRouter(child: _drawerPage(fullTopBar()))),
      );
      await tester.pumpAndSettle();
      expect(find.byType(UiKitView), findsNothing);
      expect(tester.getSize(_menu), const Size(36, 36));
      expect(_back, findsNothing);
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      handle.dispose();
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('an action draws 36, its ring 48 on Android and 44 on iOS', (
      tester,
    ) async {
      var presses = 0;
      await expectPhoneRings(
        tester,
        build: () => SizedBox(
          width: 390,
          child: CloudyTopBar(
            actions: [
              CloudyBarItem(
                icon: CloudyIcons.search,
                label: 'Search',
                onPressed: () => presses++,
              ),
            ],
          ),
        ),
        box: find.byKey(const ValueKey('cloudyButtonBody')),
        width: 36,
        count: () => presses,
      );
    });
  });

  group('the start: back on desktop only', () {
    CloudyTopBar deploys() => CloudyTopBar(
      title: 'Deploys',
      onBack: () {},
      actions: [
        CloudyBarItem(
          label: 'Search',
          icon: CloudyIcons.search,
          onPressed: () {},
        ),
        CloudyBarItem(
          label: 'Filter',
          icon: CloudyIcons.search,
          onPressed: () {},
        ),
      ],
      cta: CloudyBarItem(label: 'Save', onPressed: () {}),
    );

    Future<void> expectNoBack(WidgetTester tester) async {
      final handle = tester.ensureSemantics();
      final bare = deploys();
      await tester.pumpWidget(
        barApp(
          _page(
            CloudyTopBar(
              title: bare.title,
              actions: bare.actions,
              cta: bare.cta,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final title = tester.getRect(find.text('Deploys'));
      await tester.pumpWidget(barApp(_page(deploys())));
      await tester.pumpAndSettle();
      expect(find.byType(UiKitView), findsNothing);
      final back = MaterialLocalizations.of(
        tester.element(find.byType(CloudyTopBar)),
      ).backButtonTooltip;
      expect(find.bySemanticsLabel(back), findsNothing);
      expect(_back, findsNothing);
      // Nothing at the start: the first control is the first action.
      final first = find.descendant(
        of: find.byType(CloudyTopBar),
        matching: find.byType(CloudyButton),
      );
      expect(tester.widget<CloudyButton>(first.first).semanticLabel, 'Search');
      // Where the same bar with no onBack puts it.
      expect(tester.getRect(find.text('Deploys')), title);
      await tester.pumpWidget(
        barApp(_page(CloudyTopBar(title: 'Library', onBack: () {}))),
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text('Library')).center.dx, 390 / 2);
      handle.dispose();
    }

    testWidgets('Android: onBack draws no back, nothing at the start, the '
        'title where the bar with none puts it', (tester) async {
      sizeWindow(tester);
      await expectNoBack(tester);
    });

    testWidgets('iOS with glass unavailable: onBack draws no back, nothing at '
        'the start, the title where the bar with none puts it', (tester) async {
      sizeWindow(tester);
      GlassNative(tester)
        ..support = {'available': false, 'reduceTransparency': false}
        ..install();
      await expectNoBack(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    for (final platform in [
      TargetPlatform.macOS,
      TargetPlatform.windows,
      TargetPlatform.linux,
    ]) {
      testWidgets('${platform.name}: onBack draws `< Back` at the start, after '
          'the menu with a drawer', (tester) async {
        sizeWindow(tester);
        final handle = tester.ensureSemantics();
        var backs = 0;
        final bar = CloudyTopBar(title: 'Deploys', onBack: () => backs++);
        await tester.pumpWidget(barApp(_page(bar), platform: platform));
        await tester.pumpAndSettle();
        expect(_back, findsOneWidget);
        expect(
          find.descendant(of: _back, matching: find.text('Back')),
          findsOneWidget,
          reason: 'the visible label beside the chevron',
        );
        expect(find.bySemanticsLabel('Back'), findsOneWidget);
        expect(tester.getRect(_back).left, 16);
        await tester.tap(_back);
        expect(backs, 1);

        await tester.pumpWidget(barApp(_drawerPage(bar), platform: platform));
        await tester.pumpAndSettle();
        final menu = tester.getRect(_menu);
        expect(menu.left, 16);
        expect(tester.getRect(_back).left, menu.right + 8);
        expect(tester.getRect(find.text('Deploys')).center.dx, 390 / 2);
        handle.dispose();
      });
    }

    testWidgets('under rtl the menu and back mirror to the right edge', (
      tester,
    ) async {
      sizeWindow(tester);
      await tester.pumpWidget(
        barApp(
          Directionality(
            textDirection: TextDirection.rtl,
            child: _drawerPage(deploys()),
          ),
          platform: TargetPlatform.macOS,
        ),
      );
      await tester.pumpAndSettle();
      final menu = tester.getRect(_menu);
      expect(menu.right, 390 - 16);
      expect(tester.getRect(_back).right, menu.left - 8);
    });

    testWidgets('a screen reader reads menu, back, title, actions', (
      tester,
    ) async {
      sizeWindow(tester);
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        barApp(_drawerPage(deploys()), platform: TargetPlatform.macOS),
      );
      await tester.pumpAndSettle();
      // At 390 the bar gives `< Back` its chevron alone: its tip names it,
      // so a reader hears each node's label, else its tip.
      expect(
        [
          for (final node in tester.semantics.simulatedAccessibilityTraversal())
            if (node.getSemanticsData().label case final label
                when label.isNotEmpty)
              label
            else if (node.getSemanticsData().tooltip case final tip
                when tip.isNotEmpty)
              tip,
        ],
        ['Menu', 'Back', 'Deploys', 'Search', 'Filter', 'Save'],
      );
      handle.dispose();
    });
  });

  group("iOS 26+: Apple's UINavigationBar", () {
    testWidgets('the bar goes to native as data: title, subtitle, items, '
        'CTA, the sapphire, and no back', (tester) async {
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
      // The sample has an onBack; iOS goes back by the edge swipe.
      expect(bar.containsKey('back'), isFalse);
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

    // The CTA's label takes the web's on-accent ink, per theme: dark #171A24,
    // light #FCFEFF, from tokens.css by hand in tokens_test.dart.
    for (final (brightness, ink) in [
      (Brightness.dark, 0xFF171A24),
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
    // filled button's does: dark #A3ABBE, light #565B66 (tokens_test.dart).
    for (final (brightness, ink) in [
      (Brightness.dark, 0xFFA3ABBE),
      (Brightness.light, 0xFF565B66),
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

    testWidgets('a change goes out as an update: a disabled item, no '
        'subtitle; a dropped onBack sends nothing new', (tester) async {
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
        barApp(_page(fullTopBar(alertsEnabled: false, back: false))),
      );
      await tester.pumpAndSettle();
      expect(native.barUpdates[_navbar], hasLength(1), reason: 'no back');
      await tester.pumpWidget(
        barApp(
          _page(fullTopBar(alertsEnabled: false, back: false, subtitle: null)),
        ),
      );
      await tester.pumpAndSettle();
      expect(native.barUpdates[_navbar], hasLength(2));
      final bar = native.barUpdates[_navbar]!.last;
      expect(bar.containsKey('back'), isFalse);
      expect(bar['subtitle'], isNull);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('native taps reach their callbacks', (tester) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      final taps = BarTaps();
      await _glyphs(tester);
      await tester.pumpWidget(barApp(_page(fullTopBar(taps: taps))));
      await tester.pumpAndSettle();
      await native.barEvent(_navbar, 'action', {'index': 1});
      await native.barEvent(_navbar, 'action', {'index': 0});
      await native.barEvent(_navbar, 'cta');
      expect(taps.taps, ['alerts', 'search', 'save']);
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

    // Native sends its reports without a reply handler, so an error reply
    // alone would vanish: each malformed report is one reported error.
    for (final (arguments, quoted) in const [
      ({'extent': '130'}, '{"extent": "130"}'),
      ({'extent': double.nan}, '{"extent": NaN}'),
      ({'extent': double.infinity}, '{"extent": Infinity}'),
      ({'extent': -1.0}, '{"extent": -1.0}'),
      (<String, Object?>{}, '{}'),
    ]) {
      testWidgets('a malformed extent report $quoted reports one error and '
          'moves no padding', (tester) async {
        sizeWindow(tester);
        final native = GlassNative(tester)..install();
        final probe = BodyProbe();
        await _glyphs(tester);
        await tester.pumpWidget(barApp(_page(fullTopBar(), probe)));
        await tester.pumpAndSettle();
        await native.barEvent(_navbar, 'extent', {'extent': 120.5});
        await tester.pump();
        final reported = <FlutterErrorDetails>[];
        final previous = FlutterError.onError;
        FlutterError.onError = reported.add;
        await native.barEvent(_navbar, 'extent', arguments);
        await tester.pump();
        FlutterError.onError = previous;
        expect(reported, hasLength(1));
        expect(reported.single.library, 'cloudy_xui');
        expect(
          reported.single.context.toString(),
          "while reading the native top bar's extent report $quoted",
        );
        expect(
          reported.single.exception,
          isA<ArgumentError>()
              .having((e) => e.name, 'name', 'extent')
              .having(
                (e) => e.message,
                'message',
                'expected {extent: finite double > 0}',
              ),
        );
        expect(probe.data!.padding.top, 120.5);
        expect(tester.getSize(find.byType(CloudyTopBar)).height, 120.5);
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
    }

    for (final (method, arguments, quoted) in const [
      ('action', {'index': 9}, '{"index": 9}'),
      ('action', {'index': '0'}, '{"index": "0"}'),
      ('swipe', null, 'null'),
      // Apple's bar shows no back, so a back report is no bar event, nor a
      // menu report from a bar with no drawer behind it.
      ('back', null, 'null'),
      ('menu', null, 'null'),
    ]) {
      testWidgets('a malformed $method event $quoted reports one error and '
          'calls nothing', (tester) async {
        sizeWindow(tester);
        final native = GlassNative(tester)..install();
        final taps = BarTaps();
        await _glyphs(tester);
        await tester.pumpWidget(barApp(_page(fullTopBar(taps: taps))));
        await tester.pumpAndSettle();
        final reported = <FlutterErrorDetails>[];
        final previous = FlutterError.onError;
        FlutterError.onError = reported.add;
        await native.barEvent(_navbar, method, arguments);
        await tester.pump();
        FlutterError.onError = previous;
        expect(taps.taps, isEmpty);
        expect(reported, hasLength(1));
        expect(reported.single.library, 'cloudy_xui');
        expect(
          reported.single.context.toString(),
          "while reading the native top bar's $method report $quoted",
        );
        expect(
          reported.single.exception,
          isA<ArgumentError>()
              .having((e) => e.name, 'name', method)
              .having((e) => e.message, 'message', 'not a top bar event'),
        );
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
    }

    // Native reports only a laid-out bar, never 0.
    testWidgets('a malformed extent report {"extent": 0.0} reports one error '
        'and moves no padding', (tester) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      final probe = BodyProbe();
      await _glyphs(tester);
      await tester.pumpWidget(barApp(_page(fullTopBar(), probe)));
      await tester.pumpAndSettle();
      await native.barEvent(_navbar, 'extent', {'extent': 120.5});
      await tester.pump();
      final reported = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = reported.add;
      await native.barEvent(_navbar, 'extent', {'extent': 0.0});
      await tester.pump();
      FlutterError.onError = previous;
      expect(reported, hasLength(1));
      expect(reported.single.library, 'cloudy_xui');
      expect(
        reported.single.context.toString(),
        "while reading the native top bar's extent report {\"extent\": 0.0}",
      );
      expect(
        reported.single.exception,
        isA<ArgumentError>()
            .having((e) => e.name, 'name', 'extent')
            .having(
              (e) => e.message,
              'message',
              'expected {extent: finite double > 0}',
            ),
      );
      expect(probe.data!.padding.top, 120.5);
      expect(tester.getSize(find.byType(CloudyTopBar)).height, 120.5);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    // An app callback that throws is the app's error, never a malformed
    // report: native reads no reply, so it is reported once, as a gesture
    // recognizer reports a throwing onTap, and native gets a success reply.
    // The ArgumentError family is the malformed reports' own error type.
    for (final (method, arguments, error, message) in [
      ('cta', null, StateError('cta failed'), 'Bad state: cta failed'),
      (
        'action',
        {'index': 0},
        StateError('action failed'),
        'Bad state: action failed',
      ),
      (
        'cta',
        null,
        ArgumentError('cta failed'),
        'Invalid argument(s): cta failed',
      ),
      (
        'action',
        {'index': 0},
        RangeError.index(3, const <Object>[]),
        'RangeError: Index out of range: no indices are valid: 3',
      ),
    ]) {
      testWidgets('the $method event whose callback throws "$message" reports '
          'it once, naming the event, and replies success', (tester) async {
        sizeWindow(tester);
        final native = GlassNative(tester)..install();
        await _glyphs(tester);
        VoidCallback fail(String name) =>
            () => throw name == method ? error : StateError('$name ran');
        await tester.pumpWidget(
          barApp(
            _page(
              CloudyTopBar(
                title: 'Library',
                onBack: fail('back'),
                actions: [
                  CloudyBarItem(
                    icon: CloudyIcons.search,
                    label: 'Search',
                    onPressed: fail('action'),
                  ),
                ],
                cta: CloudyBarItem(label: 'Save', onPressed: fail('cta')),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final reported = <FlutterErrorDetails>[];
        final previous = FlutterError.onError;
        FlutterError.onError = reported.add;
        final reply = await native.barEvent(_navbar, method, arguments);
        await tester.pump();
        FlutterError.onError = previous;
        expect(reported, hasLength(1));
        expect(reported.single.exception, same(error));
        expect(reported.single.exception.toString(), message);
        expect(reported.single.library, 'cloudy_xui');
        expect(
          reported.single.context.toString(),
          "while handling the native top bar's $method event",
        );
        expect(const StandardMethodCodec().decodeEnvelope(reply!), isNull);
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
    }

    testWidgets('an update native refuses is reported once, naming the bar', (
      tester,
    ) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      await _glyphs(tester);
      await tester.pumpWidget(
        barApp(_page(const CloudyTopBar(title: 'Library'))),
      );
      await tester.pumpAndSettle();
      expect(native.barUpdates[_navbar], isNull);
      final refusal = PlatformException(
        code: 'refused',
        message: 'no such view',
      );
      native.updateError = refusal;
      final reported = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = reported.add;
      await tester.pumpWidget(
        barApp(_page(const CloudyTopBar(title: 'Settings'))),
      );
      await tester.pumpAndSettle();
      FlutterError.onError = previous;
      expect(native.barUpdates[_navbar], hasLength(1));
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
        'while updating the native top bar',
      );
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

    testWidgets("a new action's glyph keeps Apple's bar mounted on every "
        'frame, the shown items live, then the action goes out', (
      tester,
    ) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      final taps = BarTaps();
      final bell = Completer<Uint8List>();
      debugCloudyGlyphsReset();
      debugCloudyGlyphRenderer = (icon) => icon == CloudyIcons.bell
          ? bell.future
          : Future.value(Uint8List.fromList([icon.index]));
      addTearDown(() {
        debugCloudyGlyphRenderer = null;
        debugCloudyGlyphsReset();
      });
      CloudyBarItem search() => CloudyBarItem(
        icon: CloudyIcons.search,
        label: 'Search',
        onPressed: () => taps.taps.add('search'),
      );
      await tester.pumpWidget(
        barApp(_page(CloudyTopBar(title: 'Library', actions: [search()]))),
      );
      await tester.pumpAndSettle();
      expect(find.byType(UiKitView), findsOneWidget);
      await tester.pumpWidget(
        barApp(
          _page(
            CloudyTopBar(
              title: 'Library',
              actions: [
                CloudyBarItem(
                  icon: CloudyIcons.bell,
                  label: 'Alerts',
                  onPressed: () => taps.taps.add('alerts'),
                ),
                search(),
              ],
            ),
          ),
        ),
      );
      final views = [find.byType(UiKitView).evaluate().length];
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        views.add(find.byType(UiKitView).evaluate().length);
      }
      // The bar still shows Search alone: its press runs Search.
      await native.barEvent(_navbar, 'action', {'index': 0});
      expect(taps.taps, ['search']);
      bell.complete(Uint8List.fromList(const [7]));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        views.add(find.byType(UiKitView).evaluate().length);
      }
      expect(views, everyElement(1), reason: 'one view on every frame');
      final calls = native.viewCalls.map((call) => call.method);
      expect(calls.where((m) => m == 'create'), hasLength(1));
      expect(calls.where((m) => m == 'dispose'), isEmpty);
      final actions = (native.bar(_navbar)['actions']! as List<Object?>)
          .cast<Map<Object?, Object?>>();
      expect(actions.map((a) => a['label']), ['Alerts', 'Search']);
      expect(actions.first['icon'], Uint8List.fromList(const [7]));
      await native.barEvent(_navbar, 'action', {'index': 0});
      expect(taps.taps, ['search', 'alerts']);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });

  group('the page-colour fade under the bar on glass', () {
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

    // 47 / 20 would be a stop past the clear end.
    testWidgets("Apple's bar reporting 20pt under a 47pt inset: solid "
        'throughout, its stops finite and ascending', (tester) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      await _glyphs(tester);
      await tester.pumpWidget(barApp(_page(fullTopBar())));
      await tester.pumpAndSettle();
      await native.barEvent(_navbar, 'extent', {'extent': 20.0});
      await tester.pump();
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
      expect((decoration.gradient! as LinearGradient).stops, [0, 1, 1]);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('none off glass: the slab is the ground', (tester) async {
      sizeWindow(tester);
      await tester.pumpWidget(barApp(_page(fullTopBar())));
      expect(_slab(cloudyMocha), findsOneWidget);
      expect(fade, findsNothing);
    });
  });
}
