// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The claim an open drawn panel holds on Android back (lib/src/panel_back.dart)
// beyond the back itself: the exit back plays, the pops that still leave the
// page (a row's, a checkbox row's, a pick's, a run's, a screen reader's action
// on another control, a route pushed over the page), the device gate, the
// engine's back handoff on a first route, and the two pops that still close
// the panel instead (any other pop of the route, a back-guarded page).
import 'dart:ui' as ui;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final Finder _home = find.byKey(const ValueKey('home'));
final Finder _second = find.byKey(const ValueKey('second'));
final Finder _menuPanel = find.byKey(const ValueKey('cloudyMenuPanel'));
final Finder _selectPanel = find.byKey(const ValueKey('cloudySelectMenu'));
final Finder _palettePanel = find.byKey(const ValueKey('cloudyPalettePanel'));
final Finder _panelOpacity = find.byKey(const ValueKey('cloudyPanelOpacity'));

final GlobalKey<NavigatorState> _nav = GlobalKey();

/// An app whose page `second` holds [body]: pushed over `home`, or the first
/// route when [first]; [guard] wraps it in a back guard that asks to discard.
Widget _app(
  WidgetBuilder body, {
  bool first = false,
  TargetPlatform theme = TargetPlatform.android,
  Widget Function(BuildContext page, Widget child)? guard,
}) {
  Widget page(BuildContext context) {
    final Widget scaffold = Scaffold(
      key: const ValueKey('second'),
      body: Center(child: Builder(builder: body)),
    );
    return guard == null ? scaffold : guard(context, scaffold);
  }

  return MaterialApp(
    navigatorKey: _nav,
    theme: buildCloudyTheme().copyWith(platform: theme),
    home: first
        ? Builder(builder: page)
        : Builder(
            builder: (context) => Scaffold(
              key: const ValueKey('home'),
              body: Center(
                child: TextButton(
                  onPressed: () =>
                      Navigator.of(context)
                          .push(MaterialPageRoute<void>(builder: page)),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
  );
}

Future<void> _mount(WidgetTester tester, Widget app) async {
  await tester.pumpWidget(app);
  if (find.text('Open').evaluate().isNotEmpty) {
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }
  expect(_second, findsOneWidget);
}

/// Frames for a second and a half: a Material dialog under the cloudy theme
/// never lets `pumpAndSettle` settle.
Future<void> _frames(WidgetTester tester) async {
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _back(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

ModalRoute<Object?> _route(WidgetTester tester) =>
    ModalRoute.of(tester.element(_second))!;

/// A menu the app holds, logging every ask.
class _Menu extends StatefulWidget {
  const new({this.log, this.items, this.extra});
  final List<bool>? log;
  final List<CloudyMenuEntry> Function(BuildContext context)? items;
  final Widget? extra;
  @override
  State<_Menu> createState() => _MenuState();
}

class _MenuState extends State<_Menu> {
  bool _open = false;
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      CloudyMenu(
        open: _open,
        onOpenChanged: (value) {
          widget.log?.add(value);
          setState(() => _open = value);
        },
        anchor: CloudyButton(
          label: 'Actions',
          onPressed: () => setState(() => _open = !_open),
        ),
        items:
            widget.items?.call(context) ??
            [CloudyMenuItem(label: 'Rename', onPressed: () {})],
      ),
      ?widget.extra,
    ],
  );
}

/// A palette the app holds, opened by a button.
class _Palette extends StatefulWidget {
  const new({this.onRun});
  final VoidCallback? onRun;
  @override
  State<_Palette> createState() => _PaletteState();
}

class _PaletteState extends State<_Palette> {
  bool _open = false;
  String _query = '';
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      CloudyButton(
        label: 'Open palette',
        onPressed: () => setState(() => _open = true),
      ),
      CloudyCommandPalette(
        open: _open,
        onOpenChanged: (value) => setState(() => _open = value),
        query: _query,
        onQueryChanged: (value) => setState(() => _query = value),
        groups: [
          CloudyPaletteGroup('Go to', [
            CloudyPaletteItem(
              label: 'Deploys',
              onPressed: widget.onRun ?? () {},
            ),
          ]),
        ],
      ),
    ],
  );
}

Widget _select({ValueChanged<String>? onChanged}) => CloudySelect<String>(
  value: 'eu',
  options: const [
    CloudySelectOption(value: 'eu', label: 'eu-west-2'),
    CloudySelectOption(value: 'us', label: 'us-east-1'),
  ],
  onChanged: onChanged ?? (_) {},
);

Future<void> _openMenu(WidgetTester tester) async {
  await tester.tap(find.text('Actions'));
  await tester.pumpAndSettle();
  expect(_menuPanel, findsOneWidget);
}

Future<void> _openSelect(WidgetTester tester) async {
  await tester.tap(find.byType(CloudySelect<String>));
  await tester.pumpAndSettle();
  expect(_selectPanel, findsOneWidget);
}

Future<void> _openPalette(WidgetTester tester) async {
  await tester.tap(find.text('Open palette'));
  await tester.pumpAndSettle();
  expect(_palettePanel, findsOneWidget);
}

/// A guard asking to discard before the page goes, the idiom `PopScope`
/// documents: a veto, a dialog, and the page's own pop on a confirm.
Widget _discardGuard(BuildContext page, Widget child, List<bool> heard) =>
    PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        heard.add(didPop);
        if (didPop) return;
        final discard = await showDialog<bool>(
          context: page,
          builder: (dialog) => Center(
            child: TextButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Discard'),
            ),
          ),
        );
        if ((discard ?? false) && page.mounted) Navigator.pop(page);
      },
      child: child,
    );

/// The opacity of the panel's motion around or inside [panel].
double _opacityOf(WidgetTester tester, Finder panel) {
  final around = find.ancestor(of: panel, matching: _panelOpacity);
  final inside = find.descendant(of: panel, matching: _panelOpacity);
  final found = around.evaluate().isNotEmpty ? around : inside;
  return tester.widget<Opacity>(found.first).opacity;
}

/// Every `SystemNavigator.setFrameworkHandlesBack` the framework sends.
List<Object?> _handoffs(WidgetTester tester) {
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  final calls = <Object?>[];
  final messenger = tester.binding.defaultBinaryMessenger
    ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemNavigator.setFrameworkHandlesBack') {
        calls.add(call.arguments);
      }
      return null;
    });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return calls;
}

/// A screen reader's [action] on [node], sent the way the engine sends it:
/// through the dispatcher, so the binding's action listeners hear it before
/// the node acts (`tester.semantics.tap` calls the node directly and skips
/// them).
void _readerAction(
  WidgetTester tester,
  SemanticsNode node,
  ui.SemanticsAction action,
) {
  tester.binding.platformDispatcher.onSemanticsActionEvent!(
    ui.SemanticsActionEvent(
      type: action,
      viewId: tester.view.viewId,
      nodeId: node.id,
    ),
  );
}

void _readerTap(WidgetTester tester, String text) => _readerAction(
  tester,
  tester.getSemantics(find.text(text)),
  ui.SemanticsAction.tap,
);

void main() {
  setUp(() => CloudyGlassSupport.debugOverride(available: false));
  tearDown(CloudyGlassSupport.debugReset);

  group('back plays the exit', () {
    testWidgets('of the menu, from the pose on screen', (tester) async {
      await _mount(tester, _app((_) => const _Menu()));
      await _openMenu(tester);
      expect(_opacityOf(tester, _menuPanel), 1);
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      expect(_menuPanel, findsOneWidget, reason: 'mid-exit');
      expect(_opacityOf(tester, _menuPanel), inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      expect(_menuPanel, findsNothing);
      expect(_second, findsOneWidget);
    });

    testWidgets('of the select panel, folding into the trigger', (
      tester,
    ) async {
      await _mount(tester, _app((_) => _select()));
      await _openSelect(tester);
      final open = tester.getRect(_selectPanel);
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      expect(_selectPanel, findsOneWidget, reason: 'mid-exit');
      expect(tester.getRect(_selectPanel).top, lessThan(open.top - 1));
      await tester.pumpAndSettle();
      expect(_selectPanel, findsNothing);
      expect(_second, findsOneWidget);
    });

    testWidgets('of the palette', (tester) async {
      await _mount(tester, _app((_) => const _Palette()));
      await _openPalette(tester);
      expect(_opacityOf(tester, _palettePanel), 1);
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      expect(_palettePanel, findsOneWidget, reason: 'mid-exit');
      expect(_opacityOf(tester, _palettePanel), inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      expect(_palettePanel, findsNothing);
      expect(_second, findsOneWidget);
    });
  });

  group("a pop the panel's own action sends leaves the page", () {
    testWidgets('from a row', (tester) async {
      await _mount(
        tester,
        _app(
          (_) => _Menu(
            items: (context) => [
              CloudyMenuItem(
                label: 'Close page',
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
      );
      await _openMenu(tester);
      await tester.tap(find.text('Close page'));
      await tester.pumpAndSettle();
      expect(_second, findsNothing);
      expect(_home, findsOneWidget);
    });

    testWidgets('from a checkbox row, which keeps the menu open', (
      tester,
    ) async {
      await _mount(
        tester,
        _app(
          (_) => _Menu(
            items: (context) => [
              CloudyMenuItem(
                label: 'Pin',
                checked: false,
                onToggled: (_) => Navigator.pop(context),
              ),
            ],
          ),
        ),
      );
      await _openMenu(tester);
      await tester.tap(find.text('Pin'));
      await tester.pumpAndSettle();
      expect(_second, findsNothing);
      expect(_home, findsOneWidget);
    });

    testWidgets('a checkbox row that stays keeps back on the menu', (
      tester,
    ) async {
      final log = <bool>[];
      var pinned = false;
      await _mount(
        tester,
        _app(
          (_) => StatefulBuilder(
            builder: (context, setState) => _Menu(
              log: log,
              items: (_) => [
                CloudyMenuItem(
                  label: 'Pin',
                  checked: pinned,
                  onToggled: (value) => setState(() => pinned = value),
                ),
              ],
            ),
          ),
        ),
      );
      await _openMenu(tester);
      await tester.tap(find.text('Pin'));
      await tester.pumpAndSettle();
      expect(pinned, isTrue);
      await _back(tester);
      expect(_menuPanel, findsNothing);
      expect(_second, findsOneWidget);
      expect(log, [false]);
    });

    testWidgets('from a pick', (tester) async {
      await _mount(
        tester,
        _app((context) => _select(onChanged: (_) => Navigator.pop(context))),
      );
      await _openSelect(tester);
      await tester.tap(find.text('us-east-1'));
      await tester.pumpAndSettle();
      expect(_second, findsNothing);
    });

    testWidgets('from a run', (tester) async {
      await _mount(
        tester,
        _app((context) => _Palette(onRun: () => Navigator.pop(context))),
      );
      await _openPalette(tester);
      await tester.tap(find.text('Deploys'));
      await tester.pumpAndSettle();
      expect(_second, findsNothing);
    });
  });

  group("a screen reader's action outside the panel is a press outside", () {
    Widget done(BuildContext context) =>
        CloudyButton(label: 'Done', onPressed: () => Navigator.pop(context));

    // Save, then close: the pop lands after the action has returned.
    Widget saveAndClose(BuildContext context) => CloudyButton(
      label: 'Done',
      onPressed: () async {
        await Future<void>.value();
        if (context.mounted) Navigator.pop(context);
      },
    );

    testWidgets('with the menu open, its pop leaves the page', (tester) async {
      final semantics = tester.ensureSemantics();
      await _mount(tester, _app((context) => _Menu(extra: done(context))));
      await _openMenu(tester);
      _readerTap(tester, 'Done');
      await tester.pumpAndSettle();
      expect(_second, findsNothing);
      expect(_home, findsOneWidget);
      semantics.dispose();
    });

    testWidgets('with the select open, its pop leaves the page', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _mount(
        tester,
        _app(
          (context) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [_select(), done(context)],
          ),
        ),
      );
      await _openSelect(tester);
      _readerTap(tester, 'Done');
      await tester.pumpAndSettle();
      expect(_second, findsNothing);
      semantics.dispose();
    });

    testWidgets('with the menu open, a pop after an await leaves the page', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _mount(
        tester,
        _app((context) => _Menu(extra: saveAndClose(context))),
      );
      await _openMenu(tester);
      _readerTap(tester, 'Done');
      await tester.pumpAndSettle();
      expect(_second, findsNothing);
      expect(_home, findsOneWidget);
      semantics.dispose();
    });

    testWidgets('with the select open, a pop after an await leaves the page', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _mount(
        tester,
        _app(
          (context) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [_select(), saveAndClose(context)],
          ),
        ),
      );
      await _openSelect(tester);
      _readerTap(tester, 'Done');
      await tester.pumpAndSettle();
      expect(_second, findsNothing);
      semantics.dispose();
    });

    testWidgets('one that pops nothing closes the menu with its exit', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final log = <bool>[];
      var taps = 0;
      await _mount(
        tester,
        _app(
          (_) => _Menu(
            log: log,
            extra: CloudyButton(label: 'Count', onPressed: () => taps++),
          ),
        ),
      );
      await _openMenu(tester);
      _readerTap(tester, 'Count');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      expect(taps, 1);
      expect(log, [false]);
      expect(_menuPanel, findsOneWidget, reason: 'mid-exit');
      expect(_opacityOf(tester, _menuPanel), inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      expect(_menuPanel, findsNothing);
      expect(_route(tester).willHandlePopInternally, isFalse);
      semantics.dispose();
    });

    testWidgets('on a control the open menu lies over', (tester) async {
      final semantics = tester.ensureSemantics();
      final log = <bool>[];
      var taps = 0;
      await _mount(
        tester,
        _app(
          (_) => _Menu(
            log: log,
            items: (_) => [
              for (final label in ['Rename', 'Move', 'Copy', 'Share'])
                CloudyMenuItem(label: label, onPressed: () {}),
            ],
            extra: CloudyButton(label: 'Under', onPressed: () => taps++),
          ),
        ),
      );
      await _openMenu(tester);
      expect(
        tester.getRect(_menuPanel).overlaps(tester.getRect(find.text('Under'))),
        isTrue,
        reason: 'the panel lies over the control',
      );
      _readerTap(tester, 'Under');
      await tester.pumpAndSettle();
      expect(taps, 1);
      expect(log, [false]);
      expect(_menuPanel, findsNothing);
      semantics.dispose();
    });
  });

  group("a screen reader's action inside the panel is the panel's own", () {
    testWidgets('a tap on the anchor toggles the menu closed once', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final log = <bool>[];
      await _mount(tester, _app((_) => _Menu(log: log)));
      await _openMenu(tester);
      _readerTap(tester, 'Actions');
      await tester.pumpAndSettle();
      expect(_menuPanel, findsNothing);
      expect(log, isEmpty, reason: 'the anchor closed it, nothing outside');
      semantics.dispose();
    });

    testWidgets("a scroll in the select's own list keeps it open and back "
        'on it', (tester) async {
      final semantics = tester.ensureSemantics();
      await _mount(
        tester,
        _app(
          (_) => CloudySelect<int>(
            value: 0,
            options: [
              for (var i = 0; i < 40; i++)
                CloudySelectOption(value: i, label: 'region $i'),
            ],
            onChanged: (_) {},
          ),
        ),
      );
      await tester.tap(find.byType(CloudySelect<int>));
      await tester.pumpAndSettle();
      expect(_selectPanel, findsOneWidget);
      // The one node on the page that scrolls: the select's own list.
      SemanticsNode? list;
      bool visit(SemanticsNode node) {
        if (node.getSemanticsData().hasAction(ui.SemanticsAction.scrollUp)) {
          list = node;
          return false;
        }
        node.visitChildren(visit);
        return list == null;
      }

      visit(tester.getSemantics(find.byType(MaterialApp)));
      expect(list, isNotNull);
      final scroll = tester.state<ScrollableState>(
        find.descendant(of: _selectPanel, matching: find.byType(Scrollable)),
      );
      expect(scroll.position.pixels, 0);
      _readerAction(tester, list!, ui.SemanticsAction.scrollUp);
      await tester.pumpAndSettle();
      expect(scroll.position.pixels, greaterThan(0), reason: 'it scrolled');
      expect(_selectPanel, findsOneWidget);
      expect(_route(tester).willHandlePopInternally, isTrue);
      semantics.dispose();
    });
  });

  group(
    "a screen reader's tap on an anchor an app merges into its own node",
    () {
      for (final (name, wrap) in <(String, Widget Function(Widget))>[
        ('a field', (child) => CloudyField(label: 'Sort', child: child)),
        ('MergeSemantics', (child) => MergeSemantics(child: child)),
      ]) {
        testWidgets('under $name closes the open menu for good', (
          tester,
        ) async {
          final semantics = tester.ensureSemantics();
          final log = <bool>[];
          await _mount(tester, _app((_) => wrap(_Menu(log: log))));
          await _openMenu(tester);
          final node = tester.getSemantics(find.text('Actions'));
          expect(
            node.mergeAllDescendantsIntoThisNode,
            isTrue,
            reason: 'the reader acts on the merged node',
          );
          _readerTap(tester, 'Actions');
          await tester.pumpAndSettle();
          expect(_menuPanel, findsNothing);
          expect(log, isNot(contains(true)), reason: 'never reopened');
          semantics.dispose();
        });
      }

      testWidgets("under MergeSemantics, the select's trigger closes it", (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        await _mount(tester, _app((_) => MergeSemantics(child: _select())));
        await _openSelect(tester);
        // The picked label shows on the trigger and on its open option; the
        // reader acts on the node the merge makes of the trigger.
        final trigger = tester.getSemantics(
          find
              .descendant(
                of: find.byType(MergeSemantics),
                matching: find.text('eu-west-2'),
              )
              .first,
        );
        expect(trigger.mergeAllDescendantsIntoThisNode, isTrue);
        _readerAction(tester, trigger, ui.SemanticsAction.tap);
        await tester.pumpAndSettle();
        expect(_selectPanel, findsNothing);
        expect(_route(tester).willHandlePopInternally, isFalse);
        semantics.dispose();
      });

      // One merged node holding the anchor and another control is one target
      // for the reader; the owner runs the first of them with a tap. Either
      // way the menu closes: the anchor toggles it shut, the other control is
      // a press outside.
      for (final anchorFirst in [true, false]) {
        testWidgets('with another control in the merge, '
            '${anchorFirst ? 'the anchor first' : 'the control first'}', (
          tester,
        ) async {
          final semantics = tester.ensureSemantics();
          final log = <bool>[];
          var taps = 0;
          final count = CloudyButton(label: 'Count', onPressed: () => taps++);
          await _mount(
            tester,
            _app(
              (_) => MergeSemantics(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: anchorFirst
                      ? [_Menu(log: log), count]
                      : [count, _Menu(log: log)],
                ),
              ),
            ),
          );
          await _openMenu(tester);
          _readerTap(tester, 'Actions');
          await tester.pumpAndSettle();
          expect(_menuPanel, findsNothing);
          expect(log, isNot(contains(true)), reason: 'never reopened');
          expect(taps, anchorFirst ? 0 : 1);
          semantics.dispose();
        });
      }
    },
  );

  for (final reader in [true, false]) {
    testWidgets(
      "a ${reader ? "screen reader's" : "finger's"} tap on a dialog over the "
      "page leaves the page's menu open, as the other's does",
      (tester) async {
        final semantics = tester.ensureSemantics();
        final log = <bool>[];
        await _mount(tester, _app((_) => _Menu(log: log)));
        await _openMenu(tester);
        showDialog<void>(
          context: tester.element(_second),
          builder: (dialog) => Center(
            child: TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Dismiss'),
            ),
          ),
        );
        await _frames(tester);
        expect(_route(tester).willHandlePopInternally, isFalse);
        if (reader) {
          _readerTap(tester, 'Dismiss');
        } else {
          await tester.tap(find.text('Dismiss'));
        }
        await _frames(tester);
        expect(find.text('Dismiss'), findsNothing);
        expect(log, isEmpty);
        expect(_menuPanel, findsOneWidget);
        expect(
          _route(tester).willHandlePopInternally,
          isTrue,
          reason: 'back is on the menu again',
        );
        semantics.dispose();
      },
    );
  }

  group('a route pushed over the page takes the claim off it', () {
    testWidgets("a guard's confirmed pop leaves the page under an open menu", (
      tester,
    ) async {
      final heard = <bool>[];
      await _mount(
        tester,
        _app(
          (_) => const _Menu(),
          guard: (page, child) => _discardGuard(page, child, heard),
        ),
      );
      await _openMenu(tester);
      await tester.binding.handlePopRoute();
      await _frames(tester);
      expect(heard, [false]);
      expect(find.text('Discard'), findsOneWidget);
      await tester.tap(find.text('Discard'));
      await _frames(tester);
      expect(_second, findsNothing);
      expect(_home, findsOneWidget);
    });

    testWidgets("a guard's confirmed pop leaves the page under an open "
        'palette', (tester) async {
      final heard = <bool>[];
      await _mount(
        tester,
        _app(
          (_) => const _Palette(),
          guard: (page, child) => _discardGuard(page, child, heard),
        ),
      );
      await _openPalette(tester);
      await tester.binding.handlePopRoute();
      await _frames(tester);
      expect(find.text('Discard'), findsOneWidget);
      await tester.tap(find.text('Discard'));
      await _frames(tester);
      expect(_second, findsNothing);
      expect(_home, findsOneWidget);
    });

    testWidgets('and back takes it again once the page is on top', (
      tester,
    ) async {
      final log = <bool>[];
      await _mount(tester, _app((_) => _Menu(log: log)));
      await _openMenu(tester);
      final route = _route(tester);
      expect(route.willHandlePopInternally, isTrue);
      _nav.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(key: ValueKey('third')),
        ),
      );
      await tester.pumpAndSettle();
      expect(route.willHandlePopInternally, isFalse);
      await _back(tester);
      expect(find.byKey(const ValueKey('third')), findsNothing);
      expect(route.willHandlePopInternally, isTrue);
      expect(log, isEmpty);
      await _back(tester);
      expect(_menuPanel, findsNothing);
      expect(_second, findsOneWidget);
      expect(log, [false]);
    });
  });

  group('the claim follows the device', () {
    testWidgets(
      'an iOS device holds none, whatever the theme',
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      (tester) async {
        await _mount(tester, _app((_) => const _Menu()));
        await _openMenu(tester);
        expect(_route(tester).willHandlePopInternally, isFalse);
        expect(_route(tester).popGestureEnabled, isTrue);
      },
    );

    testWidgets('an Android device holds it under an iOS theme', (
      tester,
    ) async {
      await _mount(
        tester,
        _app((_) => const _Menu(), theme: TargetPlatform.iOS),
      );
      await _openMenu(tester);
      expect(_route(tester).popGestureEnabled, isFalse);
      await _back(tester);
      expect(_menuPanel, findsNothing);
      expect(_second, findsOneWidget);
    });
  });

  group("the engine's back on a first route", () {
    testWidgets('goes to the framework while a panel is open', (tester) async {
      final calls = _handoffs(tester);
      await _mount(tester, _app((_) => const _Menu(), first: true));
      await tester.pumpAndSettle();
      calls.clear();
      await _openMenu(tester);
      expect(calls, [true]);
      await _back(tester);
      expect(_menuPanel, findsNothing);
      expect(calls, [true, false]);
      await _openMenu(tester);
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(_menuPanel, findsNothing);
      expect(calls, [true, false, true, false]);
    });

    testWidgets('stays with a WillPopScope veto once the panel closes', (
      tester,
    ) async {
      final calls = _handoffs(tester);
      await _mount(
        tester,
        _app(
          (_) => const _Menu(),
          first: true,
          guard: (_, child) =>
              // The engine handoff's own predicate still reads the
              // deprecated callbacks, so an app on it keeps its veto.
              // ignore: deprecated_member_use
              WillPopScope(onWillPop: () async => false, child: child),
        ),
      );
      await tester.pumpAndSettle();
      await _openMenu(tester);
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(_menuPanel, findsNothing);
      expect(calls.last, true);
    });

    testWidgets('is never re-sent from a route that is not first', (
      tester,
    ) async {
      final calls = _handoffs(tester);
      await _mount(tester, _app((_) => const _Menu()));
      await tester.pumpAndSettle();
      calls.clear();
      await _openMenu(tester);
      await _back(tester);
      await _openMenu(tester);
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(_menuPanel, findsNothing);
      expect(calls, isEmpty);
    });
  });

  group('what still closes the panel instead', () {
    testWidgets('a checkbox row whose toggle awaits before popping', (
      tester,
    ) async {
      final log = <bool>[];
      await _mount(
        tester,
        _app(
          (_) => _Menu(
            log: log,
            items: (context) => [
              CloudyMenuItem(
                label: 'Pin',
                checked: false,
                onToggled: (_) async {
                  await Future<void>.value();
                  if (context.mounted) Navigator.pop(context);
                },
              ),
            ],
          ),
        ),
      );
      await _openMenu(tester);
      await tester.tap(find.text('Pin'));
      await tester.pumpAndSettle();
      expect(_menuPanel, findsNothing);
      expect(_second, findsOneWidget);
      expect(log, [false]);
    });

    testWidgets('any other pop of the route: the menu closes, the page stays', (
      tester,
    ) async {
      final log = <bool>[];
      await _mount(tester, _app((_) => _Menu(log: log)));
      await _openMenu(tester);
      // A pop from no control: a timer's, a stream's.
      _nav.currentState!.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      expect(_menuPanel, findsOneWidget, reason: 'mid-exit');
      await tester.pumpAndSettle();
      expect(_menuPanel, findsNothing);
      expect(_second, findsOneWidget);
      expect(log, [false]);
    });

    testWidgets('a back guard hears back first, over the open menu', (
      tester,
    ) async {
      final heard = <bool>[];
      final log = <bool>[];
      await _mount(
        tester,
        _app(
          (_) => _Menu(log: log),
          guard: (_, child) => PopScope<Object?>(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) => heard.add(didPop),
            child: child,
          ),
        ),
      );
      await _openMenu(tester);
      await _back(tester);
      expect(heard, [false]);
      expect(_menuPanel, findsOneWidget);
      expect(_second, findsOneWidget);
      expect(log, isEmpty);
    });
  });
}
