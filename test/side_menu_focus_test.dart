// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The side menu's button and focus. Beside a menu a button leads the page's top
// bar on every platform and opens the menu on a tap, Enter or Space. Opened
// from the keyboard, focus moves to the menu's first control; once the menu's
// content has left the screen, focus that was inside the menu, or on no
// control, goes back to the button, and focus a control outside the menu took
// stays there. A drag that crosses the menu's half and comes back open closes
// nothing. On iOS 26+ the button is Apple's leading bar item, its press
// reported back.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart' hide CloudyPressable;
import 'package:cloudy_xui/src/bar_item.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/pressable.dart' show CloudyPressable;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show RendererBinding;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/bar_samples.dart';
import 'helpers/glass_native.dart';

const String _navbar = 'cloudy_xui/navbar';

/// Every drawn menu button, the page's own and a nested one's.
final Finder _menus = barIcon(CloudyIcons.menu);

/// The handle on the page's menu.
late CloudySideMenuController _side;

/// The page's one menu button.
final Finder _menu = _menus.first;

final Finder _settings = find.text('Settings');

/// The menu most tests open: one control that does nothing, one popping the
/// menu's route entry, one closing it through its controller, and one popping
/// the menu and pushing a page over this one.
Widget _entries() => Builder(
  builder: (context) => Column(
    children: [
      CloudyButton(label: 'Settings', onPressed: () {}),
      CloudyButton(label: 'Pop', onPressed: () => Navigator.pop(context)),
      CloudyButton(label: 'Close', onPressed: () => _side.close()),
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
);

Widget _page({
  bool menu = true,
  bool topBar = true,
  FocusNode? pageFocus,
  VoidCallback? onBack,
}) => barPage(
  topBar: topBar ? CloudyTopBar(title: 'Library', onBack: onBack) : null,
  controller: _side,
  menu: menu ? _entries() : null,
  body: Align(
    alignment: Alignment.bottomCenter,
    child: CloudyButton(
      label: 'Page action',
      focusNode: pageFocus,
      onPressed: () {},
    ),
  ),
);

/// The menu's one item closes the menu, waits out a dialog or a pushed page,
/// then focuses the page control again when [refocus].
Widget _awaitingPage({
  required FocusNode pageFocus,
  required bool push,
  required bool refocus,
}) => barPage(
  topBar: const CloudyTopBar(title: 'Library'),
  controller: _side,
  menu: Builder(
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
  body: Align(
    alignment: Alignment.bottomCenter,
    child: CloudyButton(
      label: 'Page action',
      focusNode: pageFocus,
      onPressed: () {},
    ),
  ),
);

/// The name of the button holding focus, null when no button does.
String? _focused() {
  final at = FocusManager.instance.primaryFocus?.context;
  final button = at?.findAncestorWidgetOfExactType<CloudyButton>();
  return button?.semanticLabel ??
      button?.label ??
      at?.findAncestorWidgetOfExactType<CloudyPressable>()?.semanticLabel;
}

/// Whether a dialog or pushed page covers the page.
bool _covered() =>
    find.text('Dialog').evaluate().isNotEmpty ||
    find.text('Away page').evaluate().isNotEmpty;

/// One frame of a film: whether the side menu's content showed, whether a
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

/// Focuses the menu button and opens the side menu from the keyboard.
Future<void> _openByKey(
  WidgetTester tester, [
  LogicalKeyboardKey key = LogicalKeyboardKey.enter,
]) async {
  tester.widget<CloudyPressable>(_menu).focusNode!.requestFocus();
  await tester.pump();
  expect(_focused(), 'Menu', reason: 'the menu holds focus before the key');
  await _press(tester, key);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    _side = CloudySideMenuController();
    return CloudyGlassSupport.debugReset();
  });
  tearDown(() {
    _side.dispose();
    return CloudyGlassSupport.debugReset();
  });

  group('the menu button', () {
    for (final platform in [
      TargetPlatform.android,
      TargetPlatform.iOS,
      TargetPlatform.macOS,
      TargetPlatform.windows,
      TargetPlatform.linux,
    ]) {
      testWidgets(
        'on ${platform.name} a side menu puts the menu, named Menu, at '
        "the bar's start on the package's press, the title after "
        'it',
        (tester) async {
          sizeWindow(tester);
          final handle = tester.ensureSemantics();
          await tester.pumpWidget(barApp(_page(), platform: platform));
          await tester.pumpAndSettle();
          expect(_menus, findsOneWidget);
          expect(tester.widget<CloudyPressable>(_menu).semanticLabel, 'Menu');
          final press = find.descendant(
            of: _menu,
            matching: find.byType(CloudyPress),
          );
          expect(press, findsOneWidget);
          expect(tester.getSemantics(press).label, 'Menu');
          final menu = tester.getRect(_menu);
          // Over the edge of the blocks under it, centred in the 52px head
          // under the 47px inset, the title clear of the ground it shows.
          expect(menu.left, 8);
          expect(menu.center.dy, osTop + 52 / 2);
          expect(tester.getRect(find.text('Library')).left, 56);
          handle.dispose();
        },
      );
    }

    testWidgets('on iOS with glass unavailable the drawn bar leads with the '
        'menu', (tester) async {
      sizeWindow(tester);
      GlassNative(tester)
        ..support = {'available': false, 'reduceTransparency': false}
        ..install();
      await tester.pumpWidget(barApp(_page()));
      await tester.pumpAndSettle();
      expect(find.byType(UiKitView), findsNothing);
      expect(tester.getRect(_menu).left, 8);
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
      testWidgets('$way on the menu opens the side menu', (tester) async {
        sizeWindow(tester);
        await tester.pumpWidget(
          barApp(_page(), platform: TargetPlatform.macOS),
        );
        await tester.pumpAndSettle();
        expect(_settings, findsNothing);
        await open(tester);
        expect(_side.isOpen, isTrue);
        expect(_settings, findsOneWidget);
      });
    }

    testWidgets('no menu: no button, nothing at the bar start', (tester) async {
      sizeWindow(tester);
      await tester.pumpWidget(barApp(_page(menu: false)));
      await tester.pumpAndSettle();
      expect(_menus, findsNothing);
      expect(
        find.descendant(
          of: find.byType(CloudyTopBar),
          matching: find.byType(CloudyPressable),
        ),
        findsNothing,
      );
      expect(tester.getRect(find.text('Library')).left, 20);
    });

    testWidgets('no top bar: no button, and the menu still opens through its '
        'controller', (tester) async {
      sizeWindow(tester);
      await tester.pumpWidget(barApp(_page(topBar: false)));
      await tester.pumpAndSettle();
      expect(_menus, findsNothing);
      _side.open();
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
  });

  group('focus, as the web side menu', () {
    for (final (name, key) in [
      ('Enter', LogicalKeyboardKey.enter),
      ('Space', LogicalKeyboardKey.space),
    ]) {
      testWidgets(
        'opened by $name, focus moves to the side menu first control',
        (tester) async {
          sizeWindow(tester);
          await tester.pumpWidget(
            barApp(_page(), platform: TargetPlatform.macOS),
          );
          await tester.pumpAndSettle();
          await _openByKey(tester, key);
          expect(_focused(), 'Settings');
        },
      );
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
        'a side menu item that pops',
        (WidgetTester tester) => tester.tap(find.text('Pop')),
      ),
      (
        'an entry that closes it through its controller',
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

      // A tap leaves focus on the menu's own scope: inside it, on no control.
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
      testWidgets(
        'opened by $way, closed while a control outside the side menu '
        'holds focus, focus stays there',
        (tester) async {
          sizeWindow(tester);
          final page = FocusNode();
          addTearDown(page.dispose);
          await tester.pumpWidget(
            barApp(_page(pageFocus: page), platform: TargetPlatform.macOS),
          );
          await tester.pumpAndSettle();
          await open(tester);
          expect(_side.isOpen, isTrue);
          page.requestFocus();
          await tester.pump();
          expect(_focused(), 'Page action');
          _side.close();
          await tester.pumpAndSettle();
          expect(_settings, findsNothing, reason: 'closed');
          expect(_focused(), 'Page action');
        },
      );
    }

    testWidgets(
      'the page focus a side menu item moves while closing the side menu '
      'stays there',
      (tester) async {
        sizeWindow(tester);
        final page = FocusNode();
        addTearDown(page.dispose);
        await tester.pumpWidget(
          barApp(
            barPage(
              topBar: const CloudyTopBar(title: 'Library'),
              controller: _side,
              menu: CloudyButton(
                label: 'Settings',
                onPressed: () {
                  _side.close();
                  page.requestFocus();
                },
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
      },
    );
  });

  group('the drag, whose halfway crossing Material reports as a close', () {
    // Films focus on every frame from the drag's start through its release
    // and the settle. The side menu is 304px wide at 390: 200px in crosses its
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
        expect(_side.isOpen, isTrue, reason: 'released open');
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
        expect(gone, greaterThan(0), reason: 'the side menu closed: $frames');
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
        tester.widget<CloudyPressable>(_menu).focusNode!.requestFocus();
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
        expect(_side.isOpen, isTrue, reason: 'opened');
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
      expect(_side.isOpen, isTrue);
      expect(_focused(), isNull);
    });
  });

  group('a side menu item that pops the side menu and pushes a page', () {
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
    // The film covers every pumped frame from the side menu's close through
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
        testWidgets(
          'opened by $way, a side menu item closes the side menu, waits '
          'out $kind, then focuses a page control: the control keeps focus',
          (tester) async {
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
            await _pump(tester, film, 40);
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
          },
        );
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
      expect(_side.isOpen, isTrue, reason: 'open');
      final film = <_Frame>[];
      await tester.tap(find.text('Await'));
      await _pump(tester, film, 40);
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
      await _pump(tester, film, 40);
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
    // the side menu with no menu press. Their closes follow the menu's: a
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
      _side.open();
      await tester.pumpAndSettle();
    }

    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      testWidgets('opened by the edge swipe, a side menu item closes the '
          'side menu, waits out a dialog and focuses a page control: the '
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
        expect(_side.isOpen, isTrue, reason: 'opened');
        final film = <_Frame>[];
        await tester.tap(find.text('Await'));
        await _pump(tester, film, 40);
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
      testWidgets(
        'opened by the edge swipe, a side menu item closes the side menu '
        'and waits out a dialog, refocusing nothing: the menu takes focus '
        'back',
        (tester) async {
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
          expect(_side.isOpen, isTrue, reason: 'opened');
          final film = <_Frame>[];
          await tester.tap(find.text('Await'));
          await _pump(tester, film, 40);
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
        },
        variant: TargetPlatformVariant.only(platform),
      );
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
        expect(_side.isOpen, isTrue, reason: 'opened');
        final film = <_Frame>[];
        await tester.tap(find.text('Await'));
        await _pump(tester, film, 40);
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
      testWidgets(
        'opened by the edge swipe, a side menu item pops the side menu '
        'and pushes a page: back on the page, the menu takes focus back',
        (tester) async {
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
          expect(_side.isOpen, isTrue, reason: 'opened');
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
        },
        variant: TargetPlatformVariant.only(platform),
      );
    }

    testWidgets(
      'opened by app code, a side menu item closes the side menu, waits '
      'out a dialog and focuses a page control: the control keeps focus',
      (tester) async {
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
        expect(_side.isOpen, isTrue, reason: 'opened');
        final film = <_Frame>[];
        await tester.tap(find.text('Await'));
        await _pump(tester, film, 40);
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
      },
    );

    testWidgets('opened by app code, a side menu item closes the side menu and '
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
      expect(_side.isOpen, isTrue, reason: 'opened');
      final film = <_Frame>[];
      await tester.tap(find.text('Await'));
      await _pump(tester, film, 40);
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
      expect(_side.isOpen, isTrue, reason: 'opened');
      final film = <_Frame>[];
      await tester.tap(find.text('Await'));
      await _pump(tester, film, 40);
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

    testWidgets(
      'opened by app code, a side menu item pops the side menu and pushes '
      'a page: back on the page, the menu takes focus back',
      (tester) async {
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
        expect(_side.isOpen, isTrue, reason: 'opened');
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
      },
    );
  });

  group('a menu in another', () {
    Widget nested([CloudySideMenuController? controller]) => SizedBox(
      width: 220,
      height: 220,
      child: barPage(
        topBar: const CloudyTopBar(title: 'Inner'),
        controller: controller,
        menu: CloudyButton(label: 'Inner item', onPressed: () {}),
      ),
    );

    testWidgets('one in the page keeps its focus while the outer one closes', (
      tester,
    ) async {
      sizeWindow(tester);
      final inner = CloudySideMenuController();
      addTearDown(inner.dispose);
      await tester.pumpWidget(
        barApp(
          barPage(
            topBar: const CloudyTopBar(title: 'Outer'),
            controller: _side,
            menu: _entries(),
            body: Align(alignment: Alignment.bottomLeft, child: nested(inner)),
          ),
          platform: TargetPlatform.macOS,
        ),
      );
      await tester.pumpAndSettle();
      expect(_menus, findsNWidgets(2), reason: 'each menu its own button');
      inner.open();
      await tester.pumpAndSettle();
      _side.open();
      await tester.pumpAndSettle();
      expect(_side.isOpen, isTrue);
      expect(inner.isOpen, isTrue);
      Focus.of(tester.element(find.text('Inner item'))).requestFocus();
      await tester.pump();
      expect(_focused(), 'Inner item');
      _side.close();
      await tester.pumpAndSettle();
      expect(_side.isOpen, isFalse, reason: 'closed');
      expect(inner.isOpen, isTrue, reason: 'the inner menu stays');
      expect(_focused(), 'Inner item', reason: 'no steal from the outer close');
    });

    testWidgets('one in the menu closes back to its own button', (
      tester,
    ) async {
      sizeWindow(tester);
      const within = ValueKey('within');
      await tester.pumpWidget(
        barApp(
          barPage(
            topBar: const CloudyTopBar(title: 'Outer'),
            controller: _side,
            menu: Column(
              key: within,
              children: [
                CloudyButton(label: 'Settings', onPressed: () {}),
                nested(),
              ],
            ),
          ),
          platform: TargetPlatform.macOS,
        ),
      );
      await tester.pumpAndSettle();
      await _openByKey(tester);
      expect(_focused(), 'Settings');
      final innerMenu = find.descendant(
        of: find.byKey(within),
        matching: _menus,
      );
      expect(innerMenu, findsOneWidget);
      final innerFocus = tester.widget<CloudyPressable>(innerMenu).focusNode!
        ..requestFocus();
      await tester.pump();
      await _press(tester, LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(_side.isOpen, isTrue, reason: 'the outer stays');
      expect(_focused(), 'Inner item', reason: 'the inner menu opened');
      await _press(tester, LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Inner item'), findsNothing, reason: 'inner closed');
      expect(_side.isOpen, isTrue, reason: 'the outer stays');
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

    testWidgets('the one leading item is the menu button, its glyph named Menu '
        'and enabled, and without a side menu the way back', (tester) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      await glyphs(tester);
      await tester.runAsync(
        () => cloudyBarGlyphs(const [CloudyIcons.chevronLeft]),
      );
      var backs = 0;
      await tester.pumpWidget(
        barApp(_page(menu: false, onBack: () => backs++)),
      );
      await tester.pumpAndSettle();
      final back = native.bar(_navbar)['menu']! as Map<Object?, Object?>;
      expect(back['label'], 'Back');
      await native.barEvent(_navbar, 'menu');
      expect(backs, 1);
      await tester.pumpWidget(barApp(_page(onBack: () {})));
      await tester.pumpAndSettle();
      expect(_menus, findsNothing, reason: 'no drawn menu under native');
      final bar = native.bar(_navbar);
      final menu = bar['menu']! as Map<Object?, Object?>;
      expect(menu['label'], 'Menu');
      expect(menu['enabled'], isTrue);
      // The glyph a 20pt template image at 3x: a 60 x 60 PNG.
      final header = ByteData.sublistView(menu['icon']! as Uint8List, 16, 24);
      expect(header.getUint32(0), 60);
      expect(header.getUint32(4), 60);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets("native's menu press opens the menu, as a pointer opens "
        'it', (tester) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      await glyphs(tester);
      await tester.pumpWidget(barApp(_page()));
      await tester.pumpAndSettle();
      expect(_settings, findsNothing);
      await native.barEvent(_navbar, 'menu');
      await tester.pumpAndSettle();
      expect(_side.isOpen, isTrue);
      expect(_focused(), isNull, reason: 'a press moves no focus in');
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets("a way back that comes later keeps Apple's bar mounted on "
        'every frame while its glyph renders, then is sent', (tester) async {
      sizeWindow(tester);
      final native = GlassNative(tester)..install();
      final glyph = Completer<Uint8List>();
      debugCloudyGlyphRenderer = (icon) => glyph.future;
      debugCloudyGlyphsReset();
      var goesBack = false;
      late StateSetter setPage;
      await tester.pumpWidget(
        barApp(
          StatefulBuilder(
            builder: (context, setState) {
              setPage = setState;
              return _page(menu: false, onBack: goesBack ? () {} : null);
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
      setPage(() => goesBack = true);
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
      expect(menu['label'], 'Back');
      expect(menu['icon'], Uint8List.fromList(const [1, 2, 3]));
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });
}
