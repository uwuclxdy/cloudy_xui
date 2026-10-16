// CloudyTopBar pins. The data API (cloudy's ruling, 2026-10-11): an item
// with an icon shows the icon and is named by its label, one without shows
// its label, a null onPressed disables it, a null onBack shows no back.
// Package-drawn (every platform but iOS 26+): the web's slab,
// `.mobile-topbar` at 768px and under (16px padding) and `.navbar` over it
// (32px), surface-1 with a line-soft bottom hairline, the title centred in
// `.logo-name`, the subtitle under it in the caption (`--t-2`, `--text-3`).
// iOS 26+ (faked): Apple's
// UINavigationBar in a platform view, fed the bar as data, its taps and
// extent reported back, over the 1a fade: the page
// colour solid through the OS inset, clear at the bar's bottom edge. The
// numbers are the web's and the OS inset's,
// worked by hand.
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
      ('back', null, StateError('back failed'), 'Bad state: back failed'),
      ('cta', null, StateError('cta failed'), 'Bad state: cta failed'),
      (
        'action',
        {'index': 0},
        StateError('action failed'),
        'Bad state: action failed',
      ),
      (
        'back',
        null,
        ArgumentError('back failed'),
        'Invalid argument(s): back failed',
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
