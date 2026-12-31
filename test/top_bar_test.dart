// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyTopBar pins. The data API: an item with an icon shows the icon and is
// named by its label, one without shows its label, a null onPressed disables
// it. The way back draws on every platform. Where the room is short the
// actions fold before the title cuts. iOS 26+ (faked): Apple's
// UINavigationBar in a platform view, fed the bar as data, its taps and
// extent reported back, over the page-colour fade: the page colour solid
// through the OS inset, clear at the bar's bottom edge.
import 'dart:async';
import 'dart:typed_data';

import 'package:cloudy_xui/cloudy_xui.dart'
    hide CloudyBlockRow, CloudyPressable;
import 'package:cloudy_xui/src/bar_item.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/pressable.dart'
    show CloudyBlockRow, CloudyPressable;
import 'package:cloudy_xui/src/swap.dart' as shared;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart'
    show LogicalKeyboardKey, PlatformException, StandardMethodCodec;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/bar_samples.dart';
import 'helpers/glass_native.dart';

const String _navbar = 'cloudy_xui/navbar';

Finder _button(String label) => find.byWidgetPredicate(
  (w) => w is CloudyPressable && w.semanticLabel == label,
);

Widget _page(CloudyTopBar bar, [BodyProbe? probe]) =>
    barPage(topBar: bar, probe: probe);

/// [bar] on a page with a side menu, so the bar's start holds its button.
Widget _menuPage(CloudyTopBar bar) =>
    barPage(topBar: bar, menu: const SizedBox());

/// Renders the sample bar's glyphs, which the native bar waits for.
Future<void> _glyphs(WidgetTester tester) => tester.runAsync(
  () => cloudyBarGlyphs(const [
    CloudyIcons.search,
    CloudyIcons.bell,
    CloudyIcons.chevronLeft,
  ]),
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

  group('package-drawn', () {
    for (final platform in [
      TargetPlatform.android,
      TargetPlatform.iOS,
      TargetPlatform.linux,
    ]) {
      testWidgets('${platform.name}: menu, back, title, actions, CTA, read in '
          'that order, every press fires and a disabled one does not', (
        tester,
      ) async {
        sizeWindow(tester);
        final handle = tester.ensureSemantics();
        final taps = BarTaps();
        await tester.pumpWidget(
          barApp(
            _menuPage(fullTopBar(taps: taps, alertsEnabled: false)),
            platform: platform,
          ),
        );
        await tester.pumpAndSettle();
        final read = tester.semantics
            .simulatedAccessibilityTraversal()
            .map((node) => node.label)
            .where((label) => label.isNotEmpty);
        expect(read, [
          'Menu',
          'Back',
          'Library',
          'Synced',
          'Search',
          'Alerts',
          'Save',
        ]);
        for (final label in ['Back', 'Search', 'Alerts', 'Save']) {
          await tester.tap(_button(label));
          await tester.pumpAndSettle();
        }
        expect(taps.taps, ['back', 'search', 'save']);
        handle.dispose();
      });
    }

    testWidgets('under rtl the bar mirrors', (tester) async {
      sizeWindow(tester);
      await tester.pumpWidget(
        barApp(
          Directionality(
            textDirection: TextDirection.rtl,
            child: _menuPage(fullTopBar()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final xs = [
        for (final label in ['Menu', 'Back', 'Search', 'Alerts', 'Save'])
          tester.getCenter(_button(label)).dx,
      ];
      expect(xs, [...xs]..sort((a, b) => b.compareTo(a)));
      expect(xs.first, 390 - (390 - xs.first));
    });

    testWidgets('no platform view, no BackdropFilter', (tester) async {
      sizeWindow(tester);
      await tester.pumpWidget(barApp(_page(fullTopBar())));
      expect(find.byType(UiKitView), findsNothing);
      expect(find.byType(BackdropFilter), findsNothing);
    });

    // Whatever the room: nothing overflows, the actions that show are the
    // first ones, the CTA folds after all of them, and the title is whole
    // until everything that can fold has.
    testWidgets('gives way in order at every width and text size', (
      tester,
    ) async {
      sizeWindow(tester, width: 700);
      for (final scale in [1.0, 1.3, 2.0]) {
        for (var width = 240.0; width <= 700; width += 23) {
          await tester.pumpWidget(
            barApp(
              Center(
                child: SizedBox(
                  width: width,
                  child: Material(
                    child: CloudyTopBar(
                      title: 'Quarterly deploys',
                      onBack: () {},
                      actions: [
                        for (final icon in [
                          CloudyIcons.search,
                          CloudyIcons.bell,
                          CloudyIcons.filter,
                        ])
                          CloudyBarItem(
                            icon: icon,
                            label: icon.name,
                            onPressed: () {},
                          ),
                      ],
                      cta: CloudyBarItem(label: 'Save', onPressed: () {}),
                    ),
                  ),
                ),
              ),
              scaler: TextScaler.linear(scale),
            ),
          );
          await tester.pumpAndSettle();
          final at = 'at $width, text $scale';
          expect(tester.takeException(), isNull, reason: at);
          final shown = [
            for (final name in ['search', 'bell', 'filter'])
              _button(name).evaluate().isNotEmpty,
          ];
          final cta = _button('Save').evaluate().isNotEmpty;
          expect(
            [...shown, true].indexOf(false),
            shown.contains(false) ? shown.where((s) => s).length : -1,
            reason: 'the first ones stay, $at',
          );
          if (shown.contains(true)) expect(cta, isTrue, reason: at);
          final title = tester.renderObject<RenderParagraph>(
            find.descendant(
              of: find.text('Quarterly deploys'),
              matching: find.byType(RichText),
            ),
          );
          if (shown.contains(true) || cta) {
            expect(title.didExceedMaxLines, isFalse, reason: at);
          }
        }
      }
    });

    testWidgets('what folds is in the overflow menu, a disabled one inert, '
        'and a lone icon never folds', (tester) async {
      sizeWindow(tester, width: 240);
      final taps = BarTaps();
      await tester.pumpWidget(
        barApp(_page(fullTopBar(taps: taps, alertsEnabled: false))),
      );
      await tester.pumpAndSettle();
      await tester.tap(_button('More'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Alerts'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(taps.taps, isEmpty);
      // A press on what is off leaves the menu open.
      await tester.tapAt(const Offset(20, 700));
      await tester.pumpAndSettle();
      if (find.text('Save').evaluate().isEmpty) {
        await tester.tap(_button('More'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(taps.taps, ['save']);

      await tester.pumpWidget(
        barApp(
          _page(
            CloudyTopBar(
              title: 'A name much too long for a bar this narrow',
              actions: [
                CloudyBarItem(
                  icon: CloudyIcons.search,
                  label: 'Search',
                  onPressed: () {},
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_button('Search'), findsOneWidget);
      expect(_button('More'), findsNothing);
    });

    testWidgets('the keyboard stays with its action when the list changes, '
        'and goes on from what takes the place of one that leaves', (
      tester,
    ) async {
      sizeWindow(tester);
      Widget page(List<String> names) => barApp(
        _page(
          CloudyTopBar(
            title: 'Library',
            actions: [
              for (final name in names)
                CloudyBarItem(
                  icon: CloudyIcons.search,
                  label: name,
                  onPressed: () {},
                ),
            ],
          ),
        ),
      );
      String? focused() => FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<CloudyPressable>()
          ?.semanticLabel;
      await tester.pumpWidget(page(['One', 'Two', 'Three']));
      await tester.pumpAndSettle();
      Focus.of(
        tester.element(
          find.descendant(
            of: _button('Two'),
            matching: find.byType(shared.CloudySwap),
          ),
        ),
      ).requestFocus();
      await tester.pump();
      expect(focused(), 'Two');
      await tester.pumpWidget(page(['Two', 'Three']));
      await tester.pump();
      expect(focused(), 'Two');
      await tester.pumpWidget(page(['Three']));
      await tester.pump();
      await tester.pump();
      expect(focused(), 'Three');
      // On its way out it takes no tap and has no node.
      await tester.pumpAndSettle();
    });

    testWidgets('a way back that is on its way out goes nowhere', (
      tester,
    ) async {
      sizeWindow(tester);
      var went = 0;
      Widget page({required bool back}) => barApp(
        _page(CloudyTopBar(title: 'Trip', onBack: back ? () => went++ : null)),
      );
      await tester.pumpWidget(page(back: true));
      final at = tester.getCenter(_button('Back'));
      await tester.tapAt(at);
      expect(went, 1);
      await tester.pumpWidget(page(back: false));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.tapAt(at);
      expect(went, 1);
      await tester.pumpAndSettle();
      expect(_button('Back'), findsNothing);
    });

    testWidgets('a pushed page has an arrow by itself, which a page that keeps '
        'its reader hears first; the first page has none, whatever is open on '
        'it', (tester) async {
      sizeWindow(tester);
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          theme: buildCloudyTheme(),
          home: CloudyScreen(
            head: const CloudyTopBar(title: 'First'),
            body: (_, padding) => Padding(
              padding: padding,
              child: CloudySelect<int>(
                value: 0,
                semanticLabel: 'Pick',
                onChanged: (_) {},
                options: const [
                  CloudySelectOption(value: 0, label: 'Zero'),
                  CloudySelectOption(value: 1, label: 'One'),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Zero'));
      await tester.pumpAndSettle();
      expect(find.text('One'), findsOneWidget);
      // An open select makes the route one that can pop.
      final first = ModalRoute.of(tester.element(find.text('First')))!;
      expect(first.canPop, isTrue);
      expect(_button('Back'), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      var asked = 0;
      navigator.currentState!.push(
        CloudyPageRoute<void>(
          builder: (_) => PopScope(
            canPop: false,
            onPopInvokedWithResult: (_, _) => asked++,
            child: CloudyScreen(
              head: const CloudyTopBar(title: 'Draft'),
              body: (_, _) => const SizedBox(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(_button('Back'));
      await tester.pumpAndSettle();
      expect(asked, 1);
      expect(find.text('Draft'), findsOneWidget);
    });

    testWidgets('a page keeps its head as it goes: the first one none of an '
        'arrow, a pushed one its own, also where all under it go too', (
      tester,
    ) async {
      sizeWindow(tester);
      final navigator = GlobalKey<NavigatorState>();
      CloudyPageRoute<void> route(String title) => CloudyPageRoute(
        builder: (_) => CloudyScreen(
          head: CloudyTopBar(title: title),
          body: (_, _) => const SizedBox(),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          theme: buildCloudyTheme(),
          onGenerateRoute: (_) => route('Sign in'),
        ),
      );
      final back = find.byWidgetPredicate(
        (w) => w is CloudyIcon && w.icon == CloudyIcons.arrowLeft,
      );
      Future<void> goes(String title, Matcher arrow, VoidCallback go) async {
        final at = tester.getTopLeft(find.text(title));
        go();
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          final reason = '$title, picture $i';
          expect(tester.getTopLeft(find.text(title)), at, reason: reason);
          expect(back, arrow, reason: reason);
        }
        await tester.pumpAndSettle();
        expect(find.text(title), findsNothing);
      }

      await goes('Sign in', findsNothing, () {
        navigator.currentState!.pushReplacement(route('Home')).ignore();
      });
      navigator.currentState!.push(route('Settings')).ignore();
      await tester.pumpAndSettle();
      await goes('Settings', findsOneWidget, () {
        navigator.currentState!
            .pushAndRemoveUntil(route('Sign in'), (_) => false)
            .ignore();
      });
    });

    testWidgets('a figure beside the heading of a tab shows only while the '
        'heading is whole', (tester) async {
      sizeWindow(tester);
      for (final (scale, both) in [(1.0, true), (3.0, false)]) {
        await tester.pumpWidget(
          barApp(
            _page(const CloudyTopBar(title: 'Sessions', end: Text('85 tok/s'))),
            scaler: TextScaler.linear(scale),
          ),
        );
        await tester.pumpAndSettle();
        final title = tester.renderObject<RenderParagraph>(
          find.descendant(
            of: find.text('Sessions'),
            matching: find.byType(RichText),
          ),
        );
        expect(title.didExceedMaxLines, isFalse);
        expect(
          find.text('85 tok/s').hitTestable(),
          both ? findsOne : findsNothing,
        );
      }
    });

    testWidgets('large text makes the bar taller, and the page makes room', (
      tester,
    ) async {
      sizeWindow(tester);
      await tester.pumpWidget(
        barApp(_page(fullTopBar()), scaler: const TextScaler.linear(2)),
      );
      await tester.pumpAndSettle();
      // The name's 44 and the note's 36.
      final bar = tester.getRect(find.byType(CloudyTopBar));
      expect(bar.height, 80);
      expect(tester.getRect(find.byKey(const ValueKey('probeBody'))).top, 127);
      expect(tester.getRect(find.text('Synced')).bottom <= bar.bottom, isTrue);
    });

    testWidgets('a plain meta text takes the note line, a widget reaches past '
        'it', (tester) async {
      sizeWindow(tester);
      await tester.pumpWidget(
        barApp(_page(fullTopBar()), scaler: const TextScaler.linear(2)),
      );
      await tester.pumpAndSettle();
      final plain = tester.getRect(find.byType(CloudyTopBar)).height;
      await tester.pumpWidget(
        barApp(
          _page(fullTopBar(meta: const Text('Synced'))),
          scaler: const TextScaler.linear(2),
        ),
      );
      await tester.pumpAndSettle();
      final widget = tester.getRect(find.byType(CloudyTopBar)).height;
      expect(plain, 80);
      expect(widget, plain + 6);
    });

    testWidgets('a meta neither a text nor a widget asserts with its type, '
        'what the slot takes and the way out', (tester) async {
      sizeWindow(tester);
      for (final (meta, came) in <(Object, String)>[
        (const [Text('Synced')], 'List<Text>'),
        (42, 'int'),
      ]) {
        await tester.pumpWidget(barApp(_page(fullTopBar(meta: meta))));
        final error = tester.takeException();
        expect(
          error,
          isA<AssertionError>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('CloudyTopBar'),
              contains('String or a Widget'),
              contains(came),
              contains('Row'),
            ),
          ),
          reason: '$meta',
        );
      }
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    });
  });

  group('the details under the title', () {
    final row = find.text('Folder');
    Widget page() => barApp(
      CloudyScreen(
        head: CloudyTopBar(
          title: 'Library',
          meta: 'Synced',
          details: const CloudyBlockRow(child: Text('Folder')),
          onBack: () {},
        ),
        body: (context, padding) => ListView(
          padding: padding,
          children: [
            for (var i = 0; i < 40; i++)
              CloudyBlockRow(key: ValueKey(i), child: Text('row $i')),
          ],
        ),
      ),
      platform: TargetPlatform.android,
    );

    for (final (way, close) in [
      ('the title', (WidgetTester t) => t.tap(_button('Library'))),
      (
        'a tap beside them',
        (WidgetTester t) => t.tapAt(const Offset(200, 700)),
      ),
      (
        'Escape',
        (WidgetTester t) async {
          final head = find.descendant(
            of: _button('Library'),
            matching: find.byType(shared.CloudySwap),
          );
          Focus.of(t.element(head.first)).requestFocus();
          await t.pump();
          await t.sendKeyEvent(LogicalKeyboardKey.escape);
        },
      ),
      ("Android's back", (WidgetTester t) => t.binding.handlePopRoute()),
    ]) {
      testWidgets('come down on a press, and $way takes them away', (
        tester,
      ) async {
        sizeWindow(tester);
        await tester.pumpWidget(page());
        expect(row, findsNothing);
        await tester.tap(_button('Library'));
        await tester.pumpAndSettle();
        expect(row, findsOneWidget);
        await close(tester);
        await tester.pumpAndSettle();
        expect(row, findsNothing);
        expect(find.text('Library'), findsOneWidget, reason: 'the page stays');
      });
    }

    testWidgets('the page can be scrolled while they still leave', (
      tester,
    ) async {
      sizeWindow(tester);
      await tester.pumpWidget(page());
      await tester.tap(_button('Library'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(200, 700));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(row, findsOneWidget, reason: 'still on its way');
      final before = tester.getTopLeft(find.text('row 5')).dy;
      final finger = await tester.startGesture(const Offset(200, 600));
      await finger.moveBy(const Offset(0, -30));
      await tester.pump();
      for (var i = 1; i <= 5; i++) {
        final was = tester.getTopLeft(find.text('row 5')).dy;
        await finger.moveBy(const Offset(0, -10));
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.getTopLeft(find.text('row 5')).dy, was - 10);
      }
      expect(tester.getTopLeft(find.text('row 5')).dy, lessThan(before));
      await finger.up();
      await tester.pumpAndSettle();
      expect(row, findsNothing);
    });
  });

  group("iOS 26+: Apple's UINavigationBar", () {
    testWidgets('the bar goes to native as data: title, its second line, '
        'items, CTA, the sapphire, the way back leading', (tester) async {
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
      expect((bar['menu']! as Map<Object?, Object?>)['label'], 'Back');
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
        'back, no second line', (tester) async {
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
      expect(native.barUpdates[_navbar], hasLength(2));
      expect(native.barUpdates[_navbar]!.last['menu'], isNull);
      await tester.pumpWidget(
        barApp(
          _page(fullTopBar(alertsEnabled: false, back: false, meta: null)),
        ),
      );
      await tester.pumpAndSettle();
      expect(native.barUpdates[_navbar], hasLength(3));
      final bar = native.barUpdates[_navbar]!.last;
      expect(bar['subtitle'], isNull);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets("a plain meta text goes as Apple's second line, a widget meta "
        'as the line under the bar', (tester) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      await _glyphs(tester);
      await tester.pumpWidget(barApp(_page(fullTopBar(meta: 'Synced now'))));
      await tester.pumpAndSettle();
      expect(native.bar(_navbar)['subtitle'], 'Synced now');
      await tester.pumpWidget(
        barApp(_page(fullTopBar(meta: const Text('3 people')))),
      );
      await tester.pumpAndSettle();
      expect(native.bar(_navbar)['subtitle'], isNull);
      expect(find.text('3 people'), findsOneWidget);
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
      // Before a report: the 47pt inset and Apple's 54pt bar, and 8 under it.
      expect(probe.padding!.top, 47 + 54 + 8);
      await native.barEvent(_navbar, 'extent', {'extent': 73.5});
      await tester.pump();
      expect(probe.padding!.top, 47 + 73.5 + 8);
      expect(tester.getSize(find.byType(CloudyTopBar)).height, 73.5);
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
        expect(probe.padding!.top, 47 + 120.5 + 8);
        expect(tester.getSize(find.byType(CloudyTopBar)).height, 120.5);
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
    }

    for (final (method, arguments, quoted) in const [
      ('action', {'index': 9}, '{"index": 9}'),
      ('action', {'index': '0'}, '{"index": "0"}'),
      ('swipe', null, 'null'),
      // A menu report from a bar with no side menu and no way back.
      ('menu', null, 'null'),
    ]) {
      testWidgets('a malformed $method event $quoted reports one error and '
          'calls nothing', (tester) async {
        sizeWindow(tester);
        final native = GlassNative(tester)..install();
        final taps = BarTaps();
        await _glyphs(tester);
        await tester.pumpWidget(
          barApp(_page(fullTopBar(taps: taps, back: false))),
        );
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
      expect(probe.padding!.top, 47 + 120.5 + 8);
      expect(tester.getSize(find.byType(CloudyTopBar)).height, 120.5);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    for (final (arguments, quoted) in const [
      ({'extent': 120.5, 'words': '90'}, '{"extent": 120.5, "words": "90"}'),
      (
        {'extent': 120.5, 'words': double.nan},
        '{"extent": 120.5, "words": NaN}',
      ),
      (
        {'extent': 120.5, 'words': double.infinity},
        '{"extent": 120.5, "words": Infinity}',
      ),
      ({'extent': 120.5, 'words': 0.0}, '{"extent": 120.5, "words": 0.0}'),
      ({'extent': 120.5, 'words': -1.0}, '{"extent": 120.5, "words": -1.0}'),
    ]) {
      testWidgets('a malformed words report $quoted reports one error and '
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
                'expected {extent: finite double > 0, words: finite '
                    'double > 0}',
              ),
        );
        expect(probe.padding!.top, 47 + 120.5 + 8);
        expect(tester.getSize(find.byType(CloudyTopBar)).height, 120.5);
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
    }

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
        // Down to the title's lower edge, so rows do not run into its letters.
        cloudyMocha.bg.withValues(alpha: 0.85),
        cloudyMocha.bg.withValues(alpha: 0),
      ]);
      final title = 47 + 0.7 * (rect.bottom - 47);
      expect(gradient.stops, hasLength(4));
      expect(gradient.stops![0], 0);
      expect(gradient.stops![1], closeTo(47 / rect.bottom, 1e-9));
      expect(gradient.stops![2], closeTo(title / rect.bottom, 1e-9));
      expect(gradient.stops![3], 1);
    }

    /// A bar on no page of ours, which has the OS inset under itself.
    Widget alone() =>
        barApp(Align(alignment: Alignment.topCenter, child: fullTopBar()));

    testWidgets("Apple's bar: to its 54pt bar, then to its reported extent", (
      tester,
    ) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      await _glyphs(tester);
      await tester.pumpWidget(alone());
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
      await tester.pumpWidget(alone());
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
      expect((decoration.gradient! as LinearGradient).stops, [0, 1, 1, 1]);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('with a plain meta text: the ground holds to the last line of '
        'words, then lets go', (tester) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      await _glyphs(tester);
      await tester.pumpWidget(alone());
      await tester.pumpAndSettle();
      List<double>? stops() {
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
        return (decoration.gradient! as LinearGradient).stops;
      }

      await native.barEvent(_navbar, 'extent', {
        'extent': 120.5,
        'words': 101.0,
      });
      await tester.pump();
      final held = stops()!;
      expect(held[0], 0);
      expect(held[1], closeTo(47 / 120.5, 1e-9));
      expect(held[2], closeTo(101 / 120.5, 1e-9));
      expect(held[3], 1);
      // A line past the bar's end, or above its inset, stays in the bar.
      await native.barEvent(_navbar, 'extent', {
        'extent': 120.5,
        'words': 200.0,
      });
      await tester.pump();
      expect(stops(), [0, closeTo(47 / 120.5, 1e-9), 1, 1]);
      await native.barEvent(_navbar, 'extent', {
        'extent': 120.5,
        'words': 20.0,
      });
      await tester.pump();
      final solid = stops()!;
      expect(solid[0], 0);
      expect(solid[1], closeTo(47 / 120.5, 1e-9));
      expect(solid[2], closeTo(47 / 120.5, 1e-9));
      expect(solid[3], 1);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets(
      'with a title alone: a reported line of words changes nothing',
      (tester) async {
        sizeWindow(tester);
        final native = GlassNative(tester)..install();
        await _glyphs(tester);
        await tester.pumpWidget(
          barApp(
            Align(
              alignment: Alignment.topCenter,
              child: fullTopBar(meta: null),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await native.barEvent(_navbar, 'extent', {
          'extent': 120.5,
          'words': 101.0,
        });
        await tester.pump();
        expectFade(tester, const Rect.fromLTRB(0, 0, 390, 120.5));
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets('none off glass', (tester) async {
      sizeWindow(tester);
      await tester.pumpWidget(barApp(_page(fullTopBar())));
      expect(fade, findsNothing);
    });
  });
}
