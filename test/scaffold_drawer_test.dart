// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyScaffold's drawer menu. With a drawer and a top bar, a menu button
// leads the bar on every platform and opens the drawer on a tap, Enter or
// Space. Focus follows the web drawer: opened from the keyboard, it moves to
// the drawer's first control; once the drawer's content has left the screen,
// focus that was inside the drawer, or on no control, goes back to the menu
// button, and focus a control outside the drawer took stays there. A drag
// that crosses the drawer's half and comes back open closes nothing. On iOS
// 26+ the menu is Apple's leading bar item, its press reported back.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/bar_item.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show RendererBinding;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/bar_samples.dart';
import 'helpers/glass_native.dart';
import 'helpers/hit_ring.dart';

const String _navbar = 'cloudy_xui/navbar';

/// Every drawn menu button, the scaffold's own and a nested one's.
final Finder _menus = find.byWidgetPredicate(
  (w) => w is CloudyButton && w.icon == CloudyIcons.menu,
);

/// The page's one menu button.
final Finder _menu = _menus.first;

final Finder _settings = find.text('Settings');

/// The drawer most tests open: one control that does nothing, one popping
/// the drawer's route entry, one closing it through the scaffold, and one
/// popping the drawer and pushing a page over this one.
Widget _drawer() => Drawer(
  child: Builder(
    builder: (context) => Column(
      children: [
        CloudyButton(label: 'Settings', onPressed: () {}),
        CloudyButton(label: 'Pop', onPressed: () => Navigator.pop(context)),
        CloudyButton(
          label: 'Close',
          onPressed: () => Scaffold.of(context).closeDrawer(),
        ),
        CloudyButton(
          label: 'Away',
          onPressed: () {
            Navigator.pop(context);
            Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const Scaffold(body: Text('Away page')),
              ),
            );
          },
        ),
      ],
    ),
  ),
);

Widget _page({
  bool drawer = true,
  bool topBar = true,
  FocusNode? pageFocus,
  VoidCallback? onBack,
}) => CloudyScaffold(
  topBar: topBar ? CloudyTopBar(title: 'Library', onBack: onBack) : null,
  drawer: drawer ? _drawer() : null,
  body: Align(
    alignment: Alignment.bottomCenter,
    child: CloudyButton(
      label: 'Page action',
      focusNode: pageFocus,
      onPressed: () {},
    ),
  ),
);

/// The drawer's one item closes the drawer, waits out a dialog or a pushed
/// page, then focuses the page control again when [refocus].
Widget _awaitingPage({
  required FocusNode pageFocus,
  required bool push,
  required bool refocus,
}) => CloudyScaffold(
  topBar: const CloudyTopBar(title: 'Library'),
  drawer: Drawer(
    child: Builder(
      builder: (context) => Align(
        alignment: Alignment.topCenter,
        child: CloudyButton(
          label: 'Await',
          onPressed: () async {
            Navigator.pop(context);
            if (push) {
              await Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const Scaffold(body: Text('Away page')),
                ),
              );
            } else {
              await showDialog<void>(
                context: context,
                builder: (dialogContext) => Dialog(
                  child: CloudyButton(
                    label: 'Dialog',
                    onPressed: () => Navigator.pop(dialogContext),
                  ),
                ),
              );
            }
            if (refocus) pageFocus.requestFocus();
          },
        ),
      ),
    ),
  ),
  body: Align(
    alignment: Alignment.bottomCenter,
    child: CloudyButton(
      label: 'Page action',
      focusNode: pageFocus,
      onPressed: () {},
    ),
  ),
);

ScaffoldState _scaffold(WidgetTester tester) =>
    tester.state<ScaffoldState>(find.byType(Scaffold).first);

/// The name of the button holding focus, null when no button does.
String? _focused() {
  final button = FocusManager.instance.primaryFocus?.context
      ?.findAncestorWidgetOfExactType<CloudyButton>();
  return button?.semanticLabel ?? button?.label;
}

/// Whether a dialog or pushed page covers the page.
bool _covered() =>
    find.text('Dialog').evaluate().isNotEmpty ||
    find.text('Away page').evaluate().isNotEmpty;

/// One frame of a film: whether the drawer's content showed, whether a
/// dialog or pushed page covers the page, and the name of the button
/// holding focus.
typedef _Frame = ({bool shown, bool up, String? focus});

_Frame _frame() =>
    (shown: _settings.evaluate().isNotEmpty, up: _covered(), focus: _focused());

/// Pumps [frames] 16ms frames, appending each one's record to [film].
Future<void> _pump(WidgetTester tester, List<_Frame> film, int frames) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 16));
    film.add(_frame());
  }
}

/// A held key: the keydown, two repeats and the release.
Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(key);
  await tester.sendKeyRepeatEvent(key);
  await tester.sendKeyRepeatEvent(key);
  await tester.sendKeyUpEvent(key);
}

/// Focuses the menu button and opens the drawer from the keyboard.
Future<void> _openByKey(
  WidgetTester tester, [
  LogicalKeyboardKey key = LogicalKeyboardKey.enter,
]) async {
  tester.widget<CloudyButton>(_menu).focusNode!.requestFocus();
  await tester.pump();
  expect(_focused(), 'Menu', reason: 'the menu holds focus before the key');
  await _press(tester, key);
  await tester.pumpAndSettle();
}

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  group('the menu button', () {
    for (final platform in [
      TargetPlatform.android,
      TargetPlatform.iOS,
      TargetPlatform.macOS,
      TargetPlatform.windows,
      TargetPlatform.linux,
    ]) {
      testWidgets('on ${platform.name} a drawer puts the menu, named Menu, at '
          "the bar's start on the package's press, the title still "
          'centred', (tester) async {
        sizeWindow(tester);
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(barApp(_page(), platform: platform));
        await tester.pumpAndSettle();
        expect(_menus, findsOneWidget);
        expect(tester.widget<CloudyButton>(_menu).semanticLabel, 'Menu');
        final press = find.descendant(
          of: _menu,
          matching: find.byType(CloudyPress),
        );
        expect(press, findsOneWidget);
        expect(tester.getSemantics(press).label, 'Menu');
        final menu = tester.getRect(_menu);
        // 16px in at 390px, centred in the slab's 51px content box under
        // the 47px inset.
        expect(menu.left, 16);
        expect(menu.center.dy, osTop + 51 / 2);
        expect(tester.getRect(find.text('Library')).center.dx, 390 / 2);
        handle.dispose();
      });
    }

    testWidgets('on iOS with glass unavailable the drawn bar leads with the '
        'menu, 36px', (tester) async {
      sizeWindow(tester);
      GlassNative(tester)
        ..support = {'available': false, 'reduceTransparency': false}
        ..install();
      await tester.pumpWidget(barApp(_page()));
      await tester.pumpAndSettle();
      expect(find.byType(UiKitView), findsNothing);
      expect(tester.getRect(_menu).left, 16);
      expect(tester.getSize(_menu), const Size(36, 36));
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    for (final (way, open) in [
      (
        'a tap',
        (WidgetTester tester) async {
          await tester.tap(_menu);
          await tester.pumpAndSettle();
        },
      ),
      ('Enter', _openByKey),
      (
        'Space',
        (WidgetTester tester) => _openByKey(tester, LogicalKeyboardKey.space),
      ),
      (
        'the keypad Enter',
        (WidgetTester tester) =>
            _openByKey(tester, LogicalKeyboardKey.numpadEnter),
      ),
    ]) {
      testWidgets('$way on the menu opens the drawer', (tester) async {
        sizeWindow(tester);
        await tester.pumpWidget(
          barApp(_page(), platform: TargetPlatform.macOS),
        );
        await tester.pumpAndSettle();
        expect(_settings, findsNothing);
        await open(tester);
        expect(_scaffold(tester).isDrawerOpen, isTrue);
        expect(_settings, findsOneWidget);
      });
    }

    testWidgets('no drawer: no menu, nothing at the bar start', (tester) async {
      sizeWindow(tester);
      await tester.pumpWidget(barApp(_page(drawer: false)));
      await tester.pumpAndSettle();
      expect(_menus, findsNothing);
      expect(
        find.descendant(
          of: find.byType(CloudyTopBar),
          matching: find.byType(CloudyButton),
        ),
        findsNothing,
      );
      expect(tester.getRect(find.text('Library')).center.dx, 390 / 2);
    });

    testWidgets('no top bar: no menu, and the drawer still opens through '
        'Material', (tester) async {
      sizeWindow(tester);
      await tester.pumpWidget(barApp(_page(topBar: false)));
      await tester.pumpAndSettle();
      expect(_menus, findsNothing);
      _scaffold(tester).openDrawer();
      await tester.pumpAndSettle();
      expect(_settings, findsOneWidget);
    });

    testWidgets('a mouse over the menu shows the click hand', (tester) async {
      sizeWindow(tester);
      await tester.pumpWidget(barApp(_page(), platform: TargetPlatform.macOS));
      await tester.pumpAndSettle();
      final mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
        pointer: 1,
      );
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(_menu));
      await tester.pump();
      expect(
        RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
        SystemMouseCursors.click,
      );
    });

    testWidgets('the menu draws 36, its ring 48 on Android and 44 on iOS '
        'through the router', (tester) async {
      var opened = 0;
      await expectPhoneRings(
        tester,
        build: () => SizedBox(
          width: 390,
          height: 400,
          child: CloudyScaffold(
            topBar: const CloudyTopBar(title: 'Library'),
            drawer: _Counted(onMount: () => opened++),
            body: const SizedBox.expand(),
          ),
        ),
        box: find.byKey(const ValueKey('cloudyButtonBody')),
        width: 36,
        count: () => opened,
      );
    });
  });

  group('focus, as the web drawer', () {
    for (final (name, key) in [
      ('Enter', LogicalKeyboardKey.enter),
      ('Space', LogicalKeyboardKey.space),
    ]) {
      testWidgets('opened by $name, focus moves to the drawer first control', (
        tester,
      ) async {
        sizeWindow(tester);
        await tester.pumpWidget(
          barApp(_page(), platform: TargetPlatform.macOS),
        );
        await tester.pumpAndSettle();
        await _openByKey(tester, key);
        expect(_focused(), 'Settings');
      });
    }

    final closes = [
      (
        'Escape',
        (WidgetTester tester) => _press(tester, LogicalKeyboardKey.escape),
      ),
      (
        'a scrim tap',
        (WidgetTester tester) => tester.tapAt(const Offset(380, 400)),
      ),
      (
        'Android back',
        (WidgetTester tester) async {
          await tester.binding.handlePopRoute();
        },
      ),
      (
        'a drawer item that pops',
        (WidgetTester tester) => tester.tap(find.text('Pop')),
      ),
      (
        'a drawer item calling closeDrawer',
        (WidgetTester tester) => tester.tap(find.text('Close')),
      ),
    ];

    for (final (way, close) in closes) {
      testWidgets('opened by the keyboard and closed by $way, focus returns '
          'to the menu', (tester) async {
        sizeWindow(tester);
        await tester.pumpWidget(
          barApp(_page(), platform: TargetPlatform.macOS),
        );
        await tester.pumpAndSettle();
        await _openByKey(tester);
        expect(_focused(), 'Settings', reason: 'focus starts inside');
        await close(tester);
        await tester.pumpAndSettle();
        expect(_settings, findsNothing, reason: 'closed');
        expect(_focused(), 'Menu');
      });

      // A tap leaves focus on Material's own scope around the drawer:
      // inside it, on no control.
      testWidgets('opened by a tap and closed by $way, focus goes to the '
          'menu', (tester) async {
        sizeWindow(tester);
        await tester.pumpWidget(
          barApp(_page(), platform: TargetPlatform.macOS),
        );
        await tester.pumpAndSettle();
        await tester.tap(_menu);
        await tester.pumpAndSettle();
        expect(_focused(), isNull, reason: 'no control holds focus');
        await close(tester);
        await tester.pumpAndSettle();
        expect(_settings, findsNothing, reason: 'closed');
        expect(_focused(), 'Menu');
      });
    }

    testWidgets('closed while focus rests on the route scope, focus goes to '
        'the menu', (tester) async {
      sizeWindow(tester);
      await tester.pumpWidget(barApp(_page(), platform: TargetPlatform.macOS));
      await tester.pumpAndSettle();
      await tester.tap(_menu);
      await tester.pumpAndSettle();
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pump();
      final primary = FocusManager.instance.primaryFocus;
      expect(primary, isA<FocusScopeNode>(), reason: 'no control holds focus');
      expect(_focused(), isNull);
      await tester.tapAt(const Offset(380, 400));
      await tester.pumpAndSettle();
      expect(_settings, findsNothing, reason: 'closed');
      expect(_focused(), 'Menu');
    });

    for (final (way, open) in [
      (
        'a tap',
        (WidgetTester tester) async {
          await tester.tap(_menu);
          await tester.pumpAndSettle();
        },
      ),
      ('the keyboard', _openByKey),
    ]) {
      testWidgets('opened by $way, closed while a control outside the drawer '
          'holds focus, focus stays there', (tester) async {
        sizeWindow(tester);
        final page = FocusNode();
        addTearDown(page.dispose);
        await tester.pumpWidget(
          barApp(_page(pageFocus: page), platform: TargetPlatform.macOS),
        );
        await tester.pumpAndSettle();
        await open(tester);
        expect(_scaffold(tester).isDrawerOpen, isTrue);
        page.requestFocus();
        await tester.pump();
        expect(_focused(), 'Page action');
        _scaffold(tester).closeDrawer();
        await tester.pumpAndSettle();
        expect(_settings, findsNothing, reason: 'closed');
        expect(_focused(), 'Page action');
      });
    }

    testWidgets('the page focus a drawer item moves while closing the drawer '
        'stays there', (tester) async {
      sizeWindow(tester);
      final page = FocusNode();
      addTearDown(page.dispose);
      await tester.pumpWidget(
        barApp(
          CloudyScaffold(
            topBar: const CloudyTopBar(title: 'Library'),
            drawer: Drawer(
              child: Builder(
                builder: (context) => CloudyButton(
                  label: 'Settings',
                  onPressed: () {
                    Scaffold.of(context).closeDrawer();
                    page.requestFocus();
                  },
                ),
              ),
            ),
            body: Align(
              alignment: Alignment.bottomCenter,
              child: CloudyButton(
                label: 'Page action',
                focusNode: page,
                onPressed: () {},
              ),
            ),
          ),
          platform: TargetPlatform.macOS,
        ),
      );
      await tester.pumpAndSettle();
      await _openByKey(tester);
      expect(_focused(), 'Settings');
      await _press(tester, LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(_settings, findsNothing, reason: 'closed');
      expect(_focused(), 'Page action');
    });
  });

  group('the drag, whose halfway crossing Material reports as a close', () {
    // Films focus on every frame from the drag's start through its release
    // and the settle. The drawer is 304px wide at 390: 200px in crosses its
    // half. 20px per 16ms clears its fling floor, 20px per 80ms does not.
    Future<List<_Frame>> film(
      WidgetTester tester, {
      required List<double> moves,
      required Duration step,
      Duration hold = Duration.zero,
    }) async {
      final film = <_Frame>[];
      final drag = await tester.startGesture(const Offset(200, 600));
      film.add(_frame());
      for (final dx in moves) {
        await drag.moveBy(Offset(dx, 0));
        await tester.pump(step);
        film.add(_frame());
      }
      if (hold > Duration.zero) {
        // Held still, the release carries no fling.
        await tester.pump(hold);
        film.add(_frame());
      }
      await drag.up();
      film.add(_frame());
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        film.add(_frame());
      }
      return film;
    }

    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      testWidgets('on ${platform.name} a drag past half shut and released '
          'open keeps focus inside on every frame, and the next Tab stays '
          'inside', (tester) async {
        sizeWindow(tester);
        if (platform == TargetPlatform.iOS) {
          GlassNative(tester)
            ..support = {'available': false, 'reduceTransparency': false}
            ..install();
        }
        await tester.pumpWidget(barApp(_page()));
        await tester.pumpAndSettle();
        await _openByKey(tester);
        expect(_focused(), 'Settings');
        final frames = await film(
          tester,
          moves: [
            for (var i = 0; i < 10; i++) -20,
            for (var i = 0; i < 10; i++) 20,
          ],
          step: const Duration(milliseconds: 16),
          hold: const Duration(milliseconds: 500),
        );
        expect(_scaffold(tester).isDrawerOpen, isTrue, reason: 'released open');
        expect(
          frames,
          everyElement((shown: true, up: false, focus: 'Settings')),
        );
        // One Tab, no repeats: a repeat would advance the traversal again.
        await tester.sendKeyDownEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(_focused(), 'Pop', reason: 'the next Tab stays inside');
      }, variant: TargetPlatformVariant.only(platform));
    }

    for (final (way, step) in [
      ('a drag shut released shut', const Duration(milliseconds: 80)),
      ('a fling shut', const Duration(milliseconds: 16)),
    ]) {
      testWidgets('$way keeps focus inside while the content shows and '
          'returns it to the menu on the first frame it is gone', (
        tester,
      ) async {
        sizeWindow(tester);
        await tester.pumpWidget(
          barApp(_page(), platform: TargetPlatform.android),
        );
        await tester.pumpAndSettle();
        await _openByKey(tester);
        expect(_focused(), 'Settings');
        final frames = await film(
          tester,
          moves: [for (var i = 0; i < 10; i++) -20],
          step: step,
        );
        final gone = frames.indexWhere((frame) => !frame.shown);
        expect(gone, greaterThan(0), reason: 'the drawer closed: $frames');
        expect(
          frames.sublist(0, gone),
          everyElement((shown: true, up: false, focus: 'Settings')),
        );
        expect(
          frames.sublist(gone),
          everyElement((shown: false, up: false, focus: 'Menu')),
        );
      });
    }
  });

  group('the open trigger', () {
    for (final (held, key) in [
      ('Shift', LogicalKeyboardKey.shiftLeft),
      ('Enter', LogicalKeyboardKey.enter),
    ]) {
      testWidgets('a click on the focused menu with $held held opens as a '
          'pointer: no focus moves in', (tester) async {
        sizeWindow(tester);
        await tester.pumpWidget(
          barApp(_page(), platform: TargetPlatform.macOS),
        );
        await tester.pumpAndSettle();
        // Pressed while no control holds focus, the key fires nothing.
        await tester.sendKeyDownEvent(key);
        expect(HardwareKeyboard.instance.logicalKeysPressed, contains(key));
        tester.widget<CloudyButton>(_menu).focusNode!.requestFocus();
        await tester.pump();
        expect(_focused(), 'Menu');
        expect(_settings, findsNothing, reason: 'the key opened nothing');
        final mouse = await tester.createGesture(
          kind: PointerDeviceKind.mouse,
          pointer: 1,
        );
        await mouse.addPointer(location: tester.getCenter(_menu));
        addTearDown(mouse.removePointer);
        await mouse.down(tester.getCenter(_menu));
        await mouse.up();
        await tester.pumpAndSettle();
        expect(_scaffold(tester).isDrawerOpen, isTrue, reason: 'opened');
        expect(_focused(), isNull, reason: 'a pointer open moves no focus in');
        await tester.sendKeyUpEvent(key);
      });
    }

    testWidgets('a touch on the menu opens with no focus moved in', (
      tester,
    ) async {
      sizeWindow(tester);
      await tester.pumpWidget(barApp(_page()));
      await tester.pumpAndSettle();
      await tester.tap(_menu);
      await tester.pumpAndSettle();
      expect(_scaffold(tester).isDrawerOpen, isTrue);
      expect(_focused(), isNull);
    });
  });

  group('a drawer item that pops the drawer and pushes a page', () {
    for (final (way, open, pick) in [
      (
        'a tap',
        (WidgetTester tester) async {
          await tester.tap(_menu);
          await tester.pumpAndSettle();
        },
        (WidgetTester tester) => tester.tap(find.text('Away')),
      ),
      (
        'the keyboard',
        _openByKey,
        (WidgetTester tester) async {
          Focus.of(tester.element(find.text('Away'))).requestFocus();
          await tester.pump();
          await _press(tester, LogicalKeyboardKey.enter);
        },
      ),
    ]) {
      testWidgets('opened by $way: back on the page, focus returns to the '
          'menu', (tester) async {
        sizeWindow(tester);
        await tester.pumpWidget(
          barApp(_page(), platform: TargetPlatform.macOS),
        );
        await tester.pumpAndSettle();
        await open(tester);
        await pick(tester);
        await tester.pumpAndSettle();
        expect(find.text('Away page'), findsOneWidget);
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await tester.pumpAndSettle();
        expect(find.text('Away page'), findsNothing, reason: 'back');
        expect(_settings, findsNothing, reason: 'closed');
        expect(_focused(), 'Menu');
      });
    }
  });

  group('a close the app follows', () {
    // The film covers every pumped frame from the drawer's close through
    // the settle, so a return that steals focus and hands it back inside
    // the settle shows on a frame.
    for (final (way, open) in [
      (
        'a tap',
        (WidgetTester tester) async {
          await tester.tap(_menu);
          await tester.pumpAndSettle();
        },
      ),
      ('the keyboard', _openByKey),
    ]) {
      for (final (kind, push) in [
        ('a dialog', false),
        ('a pushed page', true),
      ]) {
        testWidgets('opened by $way, a drawer item closes the drawer, waits '
            'out $kind, then focuses a page control: the control keeps focus', (
          tester,
        ) async {
          sizeWindow(tester);
          final page = FocusNode();
          addTearDown(page.dispose);
          await tester.pumpWidget(
            barApp(
              _awaitingPage(pageFocus: page, push: push, refocus: true),
              platform: TargetPlatform.macOS,
            ),
          );
          await tester.pumpAndSettle();
          await open(tester);
          final film = <_Frame>[];
          await tester.tap(find.text('Await'));
          await _pump(tester, film, 30);
          expect(film.last.shown, isFalse, reason: 'closed');
          if (push) {
            expect(find.text('Away page'), findsOneWidget, reason: 'pushed');
            final afterBack = film.length;
            tester.state<NavigatorState>(find.byType(Navigator)).pop();
            await _pump(tester, film, 60);
            expect(
              film.sublist(afterBack).map((f) => f.focus),
              everyElement('Page action'),
            );
          } else {
            expect(find.text('Dialog'), findsOneWidget, reason: 'up');
            final afterDialog = film.length;
            await tester.tap(find.text('Dialog'));
            await _pump(tester, film, 60);
            expect(
              film.sublist(afterDialog).map((f) => f.focus),
              everyElement('Page action'),
            );
          }
          expect(film.last.up, isFalse, reason: push ? 'back' : 'gone');
        });
      }
    }

    testWidgets('opened by a tap with a page control focused, the item waits '
        'out a dialog and refocuses nothing: the menu takes focus back', (
      tester,
    ) async {
      sizeWindow(tester);
      final page = FocusNode();
      addTearDown(page.dispose);
      await tester.pumpWidget(
        barApp(
          _awaitingPage(pageFocus: page, push: false, refocus: false),
          platform: TargetPlatform.macOS,
        ),
      );
      await tester.pumpAndSettle();
      page.requestFocus();
      await tester.pump();
      expect(_focused(), 'Page action');
      await tester.tap(_menu);
      await tester.pumpAndSettle();
      expect(_scaffold(tester).isDrawerOpen, isTrue, reason: 'open');
      final film = <_Frame>[];
      await tester.tap(find.text('Await'));
      await _pump(tester, film, 30);
      expect(film.last.shown, isFalse, reason: 'closed');
      expect(find.text('Dialog'), findsOneWidget, reason: 'up');
      final afterDialog = film.length;
      await tester.tap(find.text('Dialog'));
      await _pump(tester, film, 60);
      expect(
        film.sublist(afterDialog).map((f) => f.focus),
        everyElement('Menu'),
      );
      expect(film.last.up, isFalse, reason: 'gone');
    });

    testWidgets('opened by the keyboard, the item waits out a dialog and '
        'refocuses nothing: the menu takes focus back', (tester) async {
      sizeWindow(tester);
      final page = FocusNode();
      addTearDown(page.dispose);
      await tester.pumpWidget(
        barApp(
          _awaitingPage(pageFocus: page, push: false, refocus: false),
          platform: TargetPlatform.macOS,
        ),
      );
      await tester.pumpAndSettle();
      await _openByKey(tester);
      expect(_focused(), 'Await', reason: 'focus starts inside');
      final film = <_Frame>[];
      await tester.tap(find.text('Await'));
      await _pump(tester, film, 30);
      expect(film.last.shown, isFalse, reason: 'closed');
      expect(find.text('Dialog'), findsOneWidget, reason: 'up');
      final afterDialog = film.length;
      await tester.tap(find.text('Dialog'));
      await _pump(tester, film, 60);
      expect(
        film.sublist(afterDialog).map((f) => f.focus),
        everyElement('Menu'),
      );
      expect(film.last.up, isFalse, reason: 'gone');
    });
  });

  group('opens the menu does not make', () {
    // The edge swipe (Android; iOS with the drawn bar) and app code open
    // the drawer with no menu press. Their closes follow the menu's: a
    // control the app focused after the close keeps focus, and a close
    // with nothing else focused gives the menu its return.
    Future<void> openBySwipe(WidgetTester tester) async {
      final drag = await tester.startGesture(const Offset(5, 400));
      for (var i = 0; i < 10; i++) {
        await drag.moveBy(const Offset(30, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await drag.up();
      await tester.pumpAndSettle();
    }

    Future<void> openByApp(WidgetTester tester) async {
      _scaffold(tester).openDrawer();
      await tester.pumpAndSettle();
    }

    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      testWidgets('opened by the edge swipe, a drawer item closes the '
          'drawer, waits out a dialog and focuses a page control: the '
          'control keeps focus', (tester) async {
        sizeWindow(tester);
        if (platform == TargetPlatform.iOS) {
          GlassNative(tester)
            ..support = {'available': false, 'reduceTransparency': false}
            ..install();
        }
        final page = FocusNode();
        addTearDown(page.dispose);
        await tester.pumpWidget(
          barApp(
            _awaitingPage(pageFocus: page, push: false, refocus: true),
            platform: platform,
          ),
        );
        await tester.pumpAndSettle();
        await openBySwipe(tester);
        expect(_scaffold(tester).isDrawerOpen, isTrue, reason: 'opened');
        final film = <_Frame>[];
        await tester.tap(find.text('Await'));
        await _pump(tester, film, 30);
        expect(film.last.shown, isFalse, reason: 'closed');
        expect(find.text('Dialog'), findsOneWidget, reason: 'up');
        final afterDialog = film.length;
        await tester.tap(find.text('Dialog'));
        await _pump(tester, film, 60);
        expect(
          film.sublist(afterDialog).map((f) => f.focus),
          everyElement('Page action'),
        );
        expect(film.last.up, isFalse, reason: 'gone');
      }, variant: TargetPlatformVariant.only(platform));
    }

    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      testWidgets('opened by the edge swipe, a drawer item closes the drawer '
          'and waits out a dialog, refocusing nothing: the menu takes focus '
          'back', (tester) async {
        sizeWindow(tester);
        if (platform == TargetPlatform.iOS) {
          GlassNative(tester)
            ..support = {'available': false, 'reduceTransparency': false}
            ..install();
        }
        final page = FocusNode();
        addTearDown(page.dispose);
        await tester.pumpWidget(
          barApp(
            _awaitingPage(pageFocus: page, push: false, refocus: false),
            platform: platform,
          ),
        );
        await tester.pumpAndSettle();
        await openBySwipe(tester);
        expect(_scaffold(tester).isDrawerOpen, isTrue, reason: 'opened');
        final film = <_Frame>[];
        await tester.tap(find.text('Await'));
        await _pump(tester, film, 30);
        expect(film.last.shown, isFalse, reason: 'closed');
        expect(find.text('Dialog'), findsOneWidget, reason: 'up');
        final afterDialog = film.length;
        await tester.tap(find.text('Dialog'));
        await _pump(tester, film, 60);
        expect(
          film.sublist(afterDialog).map((f) => f.focus),
          everyElement('Menu'),
        );
        expect(film.last.up, isFalse, reason: 'gone');
      }, variant: TargetPlatformVariant.only(platform));
    }

    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      testWidgets('opened by the edge swipe with a page control focused, the '
          'item waits out a dialog and refocuses nothing: the menu takes '
          'focus back', (tester) async {
        sizeWindow(tester);
        if (platform == TargetPlatform.iOS) {
          GlassNative(tester)
            ..support = {'available': false, 'reduceTransparency': false}
            ..install();
        }
        final page = FocusNode();
        addTearDown(page.dispose);
        await tester.pumpWidget(
          barApp(
            _awaitingPage(pageFocus: page, push: false, refocus: false),
            platform: platform,
          ),
        );
        await tester.pumpAndSettle();
        page.requestFocus();
        await tester.pump();
        expect(_focused(), 'Page action');
        await openBySwipe(tester);
        expect(_scaffold(tester).isDrawerOpen, isTrue, reason: 'opened');
        final film = <_Frame>[];
        await tester.tap(find.text('Await'));
        await _pump(tester, film, 30);
        expect(film.last.shown, isFalse, reason: 'closed');
        expect(find.text('Dialog'), findsOneWidget, reason: 'up');
        final afterDialog = film.length;
        await tester.tap(find.text('Dialog'));
        await _pump(tester, film, 60);
        expect(
          film.sublist(afterDialog).map((f) => f.focus),
          everyElement('Menu'),
        );
        expect(film.last.up, isFalse, reason: 'gone');
      }, variant: TargetPlatformVariant.only(platform));
    }

    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      testWidgets('opened by the edge swipe, a drawer item pops the drawer '
          'and pushes a page: back on the page, the menu takes focus back', (
        tester,
      ) async {
        sizeWindow(tester);
        if (platform == TargetPlatform.iOS) {
          GlassNative(tester)
            ..support = {'available': false, 'reduceTransparency': false}
            ..install();
        }
        final page = FocusNode();
        addTearDown(page.dispose);
        await tester.pumpWidget(
          barApp(
            _awaitingPage(pageFocus: page, push: true, refocus: false),
            platform: platform,
          ),
        );
        await tester.pumpAndSettle();
        await openBySwipe(tester);
        expect(_scaffold(tester).isDrawerOpen, isTrue, reason: 'opened');
        final film = <_Frame>[];
        await tester.tap(find.text('Await'));
        await _pump(tester, film, 40);
        expect(film.last.shown, isFalse, reason: 'closed');
        expect(find.text('Away page'), findsOneWidget, reason: 'pushed');
        final afterBack = film.length;
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await _pump(tester, film, 60);
        expect(
          film.sublist(afterBack).map((f) => f.focus),
          everyElement('Menu'),
        );
        expect(film.last.up, isFalse, reason: 'back');
      }, variant: TargetPlatformVariant.only(platform));
    }

    testWidgets('opened by app code, a drawer item closes the drawer, waits '
        'out a dialog and focuses a page control: the control keeps focus', (
      tester,
    ) async {
      sizeWindow(tester);
      final page = FocusNode();
      addTearDown(page.dispose);
      await tester.pumpWidget(
        barApp(
          _awaitingPage(pageFocus: page, push: false, refocus: true),
          platform: TargetPlatform.macOS,
        ),
      );
      await tester.pumpAndSettle();
      await openByApp(tester);
      expect(_scaffold(tester).isDrawerOpen, isTrue, reason: 'opened');
      final film = <_Frame>[];
      await tester.tap(find.text('Await'));
      await _pump(tester, film, 30);
      expect(film.last.shown, isFalse, reason: 'closed');
      expect(find.text('Dialog'), findsOneWidget, reason: 'up');
      final afterDialog = film.length;
      await tester.tap(find.text('Dialog'));
      await _pump(tester, film, 60);
      expect(
        film.sublist(afterDialog).map((f) => f.focus),
        everyElement('Page action'),
      );
      expect(film.last.up, isFalse, reason: 'gone');
    });

    testWidgets('opened by app code, a drawer item closes the drawer and '
        'waits out a dialog, refocusing nothing: the menu takes focus back', (
      tester,
    ) async {
      sizeWindow(tester);
      final page = FocusNode();
      addTearDown(page.dispose);
      await tester.pumpWidget(
        barApp(
          _awaitingPage(pageFocus: page, push: false, refocus: false),
          platform: TargetPlatform.macOS,
        ),
      );
      await tester.pumpAndSettle();
      await openByApp(tester);
      expect(_scaffold(tester).isDrawerOpen, isTrue, reason: 'opened');
      final film = <_Frame>[];
      await tester.tap(find.text('Await'));
      await _pump(tester, film, 30);
      expect(film.last.shown, isFalse, reason: 'closed');
      expect(find.text('Dialog'), findsOneWidget, reason: 'up');
      final afterDialog = film.length;
      await tester.tap(find.text('Dialog'));
      await _pump(tester, film, 60);
      expect(
        film.sublist(afterDialog).map((f) => f.focus),
        everyElement('Menu'),
      );
      expect(film.last.up, isFalse, reason: 'gone');
    });

    testWidgets('opened by app code with a page control focused, the item '
        'waits out a dialog and refocuses nothing: the menu takes focus '
        'back', (tester) async {
      sizeWindow(tester);
      final page = FocusNode();
      addTearDown(page.dispose);
      await tester.pumpWidget(
        barApp(
          _awaitingPage(pageFocus: page, push: false, refocus: false),
          platform: TargetPlatform.macOS,
        ),
      );
      await tester.pumpAndSettle();
      page.requestFocus();
      await tester.pump();
      expect(_focused(), 'Page action');
      await openByApp(tester);
      expect(_scaffold(tester).isDrawerOpen, isTrue, reason: 'opened');
      final film = <_Frame>[];
      await tester.tap(find.text('Await'));
      await _pump(tester, film, 30);
      expect(film.last.shown, isFalse, reason: 'closed');
      expect(find.text('Dialog'), findsOneWidget, reason: 'up');
      final afterDialog = film.length;
      await tester.tap(find.text('Dialog'));
      await _pump(tester, film, 60);
      expect(
        film.sublist(afterDialog).map((f) => f.focus),
        everyElement('Menu'),
      );
      expect(film.last.up, isFalse, reason: 'gone');
    });

    testWidgets('opened by app code, a drawer item pops the drawer and pushes '
        'a page: back on the page, the menu takes focus back', (tester) async {
      sizeWindow(tester);
      final page = FocusNode();
      addTearDown(page.dispose);
      await tester.pumpWidget(
        barApp(
          _awaitingPage(pageFocus: page, push: true, refocus: false),
          platform: TargetPlatform.macOS,
        ),
      );
      await tester.pumpAndSettle();
      await openByApp(tester);
      expect(_scaffold(tester).isDrawerOpen, isTrue, reason: 'opened');
      final film = <_Frame>[];
      await tester.tap(find.text('Await'));
      await _pump(tester, film, 40);
      expect(film.last.shown, isFalse, reason: 'closed');
      expect(find.text('Away page'), findsOneWidget, reason: 'pushed');
      final afterBack = film.length;
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await _pump(tester, film, 60);
      expect(film.sublist(afterBack).map((f) => f.focus), everyElement('Menu'));
      expect(film.last.up, isFalse, reason: 'back');
    });
  });

  group('the drawers the start drawer is not', () {
    Widget endDrawerPage() => CloudyScaffold(
      topBar: const CloudyTopBar(title: 'Library'),
      drawer: Drawer(
        child: Builder(
          builder: (context) => Column(
            children: [
              CloudyButton(label: 'Settings', onPressed: () {}),
              CloudyButton(
                label: 'End',
                onPressed: () => Scaffold.of(context).openEndDrawer(),
              ),
            ],
          ),
        ),
      ),
      endDrawer: Drawer(
        child: CloudyButton(label: 'End item', onPressed: () {}),
      ),
      body: Builder(
        builder: (context) => Align(
          alignment: Alignment.bottomCenter,
          child: CloudyButton(
            label: 'Open end',
            onPressed: () => Scaffold.of(context).openEndDrawer(),
          ),
        ),
      ),
    );

    testWidgets("an end drawer's close leaves the start drawer's menu "
        'alone: focus goes back to the page control that opened it', (
      tester,
    ) async {
      sizeWindow(tester);
      await tester.pumpWidget(
        barApp(endDrawerPage(), platform: TargetPlatform.macOS),
      );
      await tester.pumpAndSettle();
      expect(_menus, findsOneWidget, reason: 'the start drawer has its menu');
      Focus.of(tester.element(find.text('Open end'))).requestFocus();
      await tester.pump();
      await _press(tester, LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(_scaffold(tester).isEndDrawerOpen, isTrue);
      await _press(tester, LogicalKeyboardKey.tab);
      await tester.pump();
      expect(_focused(), 'End item');
      await _press(tester, LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(_scaffold(tester).isEndDrawerOpen, isFalse, reason: 'closed');
      expect(_focused(), 'Open end');
    });

    testWidgets('an end drawer opened from the start drawer keeps its own '
        'focus', (tester) async {
      sizeWindow(tester);
      await tester.pumpWidget(
        barApp(endDrawerPage(), platform: TargetPlatform.macOS),
      );
      await tester.pumpAndSettle();
      await _openByKey(tester);
      expect(_focused(), 'Settings');
      Focus.of(tester.element(find.text('End'))).requestFocus();
      await tester.pump();
      await _press(tester, LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      final scaffold = _scaffold(tester);
      expect(scaffold.isEndDrawerOpen, isTrue);
      expect(scaffold.isDrawerOpen, isFalse);
      expect(_focused(), isNull, reason: 'the start drawer took nothing back');
      await _press(tester, LogicalKeyboardKey.tab);
      await tester.pump();
      expect(_focused(), 'End item', reason: 'the next Tab lands inside it');
    });

    Widget nestedPage() => CloudyScaffold(
      topBar: const CloudyTopBar(title: 'Outer'),
      drawer: _drawer(),
      body: Align(
        alignment: Alignment.bottomLeft,
        child: SizedBox(
          width: 220,
          height: 220,
          child: CloudyScaffold(
            topBar: const CloudyTopBar(title: 'Inner'),
            drawer: Drawer(
              child: CloudyButton(label: 'Inner item', onPressed: () {}),
            ),
            body: const SizedBox.expand(),
          ),
        ),
      ),
    );

    testWidgets('a scaffold nested in the page keeps its drawer focus while '
        'the outer drawer closes', (tester) async {
      sizeWindow(tester);
      await tester.pumpWidget(
        barApp(nestedPage(), platform: TargetPlatform.macOS),
      );
      await tester.pumpAndSettle();
      expect(_menus, findsNWidgets(2), reason: 'each scaffold its own menu');
      final outer = tester.state<ScaffoldState>(find.byType(Scaffold).first);
      final inner = tester.state<ScaffoldState>(find.byType(Scaffold).at(1))
        ..openDrawer();
      await tester.pumpAndSettle();
      outer.openDrawer();
      await tester.pumpAndSettle();
      expect(outer.isDrawerOpen, isTrue);
      expect(inner.isDrawerOpen, isTrue);
      Focus.of(tester.element(find.text('Inner item'))).requestFocus();
      await tester.pump();
      expect(_focused(), 'Inner item');
      outer.closeDrawer();
      await tester.pumpAndSettle();
      expect(outer.isDrawerOpen, isFalse, reason: 'closed');
      expect(inner.isDrawerOpen, isTrue, reason: 'the inner drawer stays');
      expect(_focused(), 'Inner item', reason: 'no steal from the outer close');
    });

    testWidgets('a scaffold nested in the drawer closes back to its own '
        'menu', (tester) async {
      sizeWindow(tester);
      await tester.pumpWidget(
        barApp(
          CloudyScaffold(
            topBar: const CloudyTopBar(title: 'Outer'),
            drawer: Drawer(
              child: Column(
                children: [
                  CloudyButton(label: 'Settings', onPressed: () {}),
                  SizedBox(
                    height: 220,
                    child: CloudyScaffold(
                      topBar: const CloudyTopBar(title: 'Inner'),
                      drawer: Drawer(
                        child: CloudyButton(
                          label: 'Inner item',
                          onPressed: () {},
                        ),
                      ),
                      body: const SizedBox.expand(),
                    ),
                  ),
                ],
              ),
            ),
            body: const SizedBox.expand(),
          ),
          platform: TargetPlatform.macOS,
        ),
      );
      await tester.pumpAndSettle();
      await _openByKey(tester);
      expect(_focused(), 'Settings');
      final innerMenu = find.descendant(
        of: find.byType(Drawer).first,
        matching: _menus,
      );
      expect(innerMenu, findsOneWidget);
      final innerFocus = tester.widget<CloudyButton>(innerMenu).focusNode!
        ..requestFocus();
      await tester.pump();
      await _press(tester, LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(_scaffold(tester).isDrawerOpen, isTrue, reason: 'the outer stays');
      expect(_focused(), 'Inner item', reason: 'the inner drawer opened');
      await _press(tester, LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Inner item'), findsNothing, reason: 'inner closed');
      expect(_scaffold(tester).isDrawerOpen, isTrue, reason: 'the outer stays');
      expect(
        FocusManager.instance.primaryFocus,
        innerFocus,
        reason: 'its own menu takes it back',
      );
    });
  });

  group("iOS 26+: Apple's bar", () {
    tearDown(() {
      debugCloudyGlyphRenderer = null;
      debugCloudyGlyphsReset();
    });

    Future<void> glyphs(WidgetTester tester) =>
        tester.runAsync(() => cloudyBarGlyphs(const [CloudyIcons.menu]));

    testWidgets('a drawer sends a leading menu item: the menu glyph, named '
        'Menu, enabled; no back goes out, whatever onBack holds', (
      tester,
    ) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      await glyphs(tester);
      await tester.pumpWidget(barApp(_page(drawer: false, onBack: () {})));
      await tester.pumpAndSettle();
      expect(native.bar(_navbar)['menu'], isNull);
      expect(native.bar(_navbar).containsKey('back'), isFalse);
      await tester.pumpWidget(barApp(_page(onBack: () {})));
      await tester.pumpAndSettle();
      expect(_menus, findsNothing, reason: 'no drawn menu under native');
      final bar = native.bar(_navbar);
      expect(bar.containsKey('back'), isFalse);
      final menu = bar['menu']! as Map<Object?, Object?>;
      expect(menu['label'], 'Menu');
      expect(menu['enabled'], isTrue);
      // The glyph a 20pt template image at 3x: a 60 x 60 PNG.
      final header = ByteData.sublistView(menu['icon']! as Uint8List, 16, 24);
      expect(header.getUint32(0), 60);
      expect(header.getUint32(4), 60);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets("native's menu press opens the drawer, as a pointer opens "
        'it', (tester) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      await glyphs(tester);
      await tester.pumpWidget(barApp(_page()));
      await tester.pumpAndSettle();
      expect(_settings, findsNothing);
      await native.barEvent(_navbar, 'menu');
      await tester.pumpAndSettle();
      expect(_scaffold(tester).isDrawerOpen, isTrue);
      expect(find.byType(Drawer), findsOneWidget);
      expect(_focused(), isNull, reason: 'a press moves no focus in');
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets("a drawer added at runtime keeps Apple's bar mounted on every "
        'frame while the menu glyph renders, then sends the menu', (
      tester,
    ) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      final glyph = Completer<Uint8List>();
      debugCloudyGlyphRenderer = (icon) => glyph.future;
      debugCloudyGlyphsReset();
      var drawer = false;
      late StateSetter setPage;
      await tester.pumpWidget(
        barApp(
          StatefulBuilder(
            builder: (context, setState) {
              setPage = setState;
              return _page(drawer: drawer);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      // The page's own button is Apple's too: count the bar's view alone.
      final bar = find.byWidgetPredicate(
        (w) => w is UiKitView && w.viewType == _navbar,
      );
      expect(bar, findsOneWidget);
      final created = native.viewCalls.singleWhere(
        (call) =>
            call.method == 'create' &&
            (call.arguments as Map<Object?, Object?>)['viewType'] == _navbar,
      );
      final id = (created.arguments as Map<Object?, Object?>)['id'];
      setPage(() => drawer = true);
      final views = <int>[];
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        views.add(bar.evaluate().length);
      }
      glyph.complete(Uint8List.fromList(const [1, 2, 3]));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        views.add(bar.evaluate().length);
      }
      expect(views, everyElement(1), reason: 'one view on every frame');
      expect(native.barCreated[_navbar], hasLength(1));
      expect(
        native.viewCalls.where(
          (call) => call.method == 'dispose' && call.arguments == id,
        ),
        isEmpty,
      );
      final menu = native.bar(_navbar)['menu']! as Map<Object?, Object?>;
      expect(menu['label'], 'Menu');
      expect(menu['icon'], Uint8List.fromList(const [1, 2, 3]));
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });
}

/// A drawer that counts each time it opens: Material mounts it on every
/// open and drops it once shut.
class _Counted extends StatefulWidget {
  /// Constructs the drawer.
  // ignore: unnecessary_type_name_in_constructor
  const _Counted({required this.onMount});

  final VoidCallback onMount;

  @override
  State<_Counted> createState() => _CountedState();
}

class _CountedState extends State<_Counted> {
  @override
  void initState() {
    super.initState();
    widget.onMount();
  }

  @override
  Widget build(BuildContext context) => const Drawer();
}
