// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Every part that is pressed takes its menu as a list of rows and does the
// rest. What holds for each of them stands here; what the menu does by itself
// is menu_test.dart's, and the finger's part slide_pick_test.dart's.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/bar_item.dart';
import 'package:cloudy_xui/src/pressable.dart' as ours;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

typedef _Build = Widget Function({
  List<CloudyMenuEntry>? menu,
  VoidCallback? onPressed,
  FocusNode? focusNode,
});

final Map<String, _Build> _parts = {
  'CloudyButton': ({menu, onPressed, focusNode}) => CloudyButton(
    label: 'Part',
    menu: menu,
    onPressed: onPressed,
    focusNode: focusNode,
  ),
  'CloudyPressable': ({menu, onPressed, focusNode}) => CloudyPressable(
    semanticLabel: 'Part',
    menu: menu,
    onPressed: onPressed,
    focusNode: focusNode,
    child: const SizedBox(width: 90, height: 48, child: Text('Part')),
  ),
  'CloudyBlockRow': ({menu, onPressed, focusNode}) => CloudyBlockRow.pressable(
    semanticLabel: 'Part',
    menu: menu,
    onPressed: onPressed,
    focusNode: focusNode,
    child: const Text('Part'),
  ),
  'CloudyRow': ({menu, onPressed, focusNode}) =>
      CloudyRow('Part', menu: menu, onPressed: onPressed, focusNode: focusNode),
  'CloudyListRow': ({menu, onPressed, focusNode}) => CloudyListRow(
    title: 'Part',
    menu: menu,
    onPressed: onPressed,
    focusNode: focusNode,
  ),
  'CloudyBarItem': ({menu, onPressed, focusNode}) => CloudyTopBar(
    actions: [
      CloudyBarItem(
        label: 'Part',
        menu: menu,
        onPressed: onPressed,
        focusNode: focusNode,
      ),
    ],
  ),
};

final Finder _part = find.text('Part');
final Finder _panel = find.byKey(const ValueKey('cloudyMenuPanel'));
Finder _row(String label) => find.byKey(ValueKey('cloudyMenuRow:$label'));

/// Mounts what [build] makes and returns the page's `setState`.
Future<StateSetter> _mount(WidgetTester tester, WidgetBuilder build) async {
  late StateSetter set;
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme(),
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return Column(children: [build(context)]);
          },
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return set;
}

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

/// A finger that comes down at [at] and rests there.
Future<TestGesture> _rest(WidgetTester tester, Offset at) async {
  final finger = await tester.startGesture(at);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pumpAndSettle();
  return finger;
}

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  for (final MapEntry(key: name, value: build) in _parts.entries) {
    testWidgets('$name: a finger rests, slides to a row and picks it once; a '
        'key opens the menu too', (tester) async {
      final log = <String>[];
      final node = FocusNode();
      addTearDown(node.dispose);
      await _mount(
        tester,
        (_) => build(
          focusNode: node,
          menu: [
            for (final label in ['One', 'Two'])
              CloudyMenuItem(label: label, onPressed: () => log.add(label)),
          ],
        ),
      );
      final finger = await _rest(tester, tester.getCenter(_part));
      await finger.moveTo(tester.getCenter(_row('Two')));
      await finger.up();
      await tester.pumpAndSettle();
      expect(log, ['Two']);
      expect(_panel, findsNothing);
      node.requestFocus();
      await tester.pumpAndSettle();
      await _key(tester, LogicalKeyboardKey.arrowDown);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(log, ['Two', 'One']);
      expect(node.hasPrimaryFocus, isTrue);
    });

    testWidgets('$name keeps its focus and the press on it as its menu comes '
        'and goes', (tester) async {
      var has = false;
      var presses = 0;
      final node = FocusNode();
      addTearDown(node.dispose);
      final set = await _mount(
        tester,
        (_) => build(
          focusNode: node,
          menu: has ? [CloudyMenuItem(label: 'One', onPressed: () {})] : null,
          onPressed: has ? null : () => presses++,
        ),
      );
      node.requestFocus();
      await tester.pumpAndSettle();
      final finger = await tester.startGesture(tester.getCenter(_part));
      await tester.pump(const Duration(milliseconds: 20));
      set(() => has = true);
      await tester.pump(const Duration(milliseconds: 20));
      await finger.up();
      await tester.pumpAndSettle();
      expect(_panel, findsOneWidget);
      set(() => has = false);
      await tester.pumpAndSettle();
      expect(_panel, findsNothing);
      expect(node.hasPrimaryFocus, isTrue);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(presses, 1);
    });

    testWidgets(
      '$name: the last row goes under the open menu, which closes and '
      'runs nothing; without a row nothing opens it',
      (tester) async {
        final log = <String>[];
        var rows = ['One', 'Two'];
        final set = await _mount(
          tester,
          (_) => build(
            menu: [
              for (final label in rows)
                CloudyMenuItem(label: label, onPressed: () => log.add(label)),
              const CloudyMenuDivider(),
            ],
          ),
        );
        await tester.tap(_part);
        await tester.pumpAndSettle();
        set(() => rows = ['Two']);
        await tester.pumpAndSettle();
        expect(_row('One'), findsNothing);
        expect(_row('Two'), findsOneWidget);
        set(() => rows = []);
        await tester.pumpAndSettle();
        expect(_panel, findsNothing);
        final finger = await _rest(tester, tester.getCenter(_part));
        await finger.up();
        await tester.pumpAndSettle();
        expect(_panel, findsNothing);
        expect(log, isEmpty);
      },
    );

    testWidgets("$name asks for Apple's menu once and runs what it picks", (
      tester,
    ) async {
      debugCloudyGlyphsReset();
      debugCloudyGlyphRenderer = (icon) async => Uint8List(1);
      addTearDown(() {
        debugCloudyGlyphRenderer = null;
        debugCloudyGlyphsReset();
      });
      final native = GlassNative(tester)..install();
      final reply = native.menuReply = Completer<Object?>();
      final log = <String>[];
      await _mount(
        tester,
        (_) => build(
          menu: [CloudyMenuItem(label: 'One', onPressed: () => log.add('One'))],
        ),
      );
      final asked = native.supportCalls.where(
        (call) => call.method == 'presentMenu',
      );
      switch (name) {
        case 'CloudyButton':
          await native.barEvent('cloudy_xui/control', 'pressed');
        case 'CloudyBarItem':
          await native.barEvent('cloudy_xui/navbar', 'action', {'index': 0});
        case _:
          // The rest that opens ours opens nothing here.
          final finger = await _rest(tester, tester.getCenter(_part));
          expect(asked, isEmpty);
          await finger.up();
      }
      await tester.pumpAndSettle();
      expect(asked, hasLength(1));
      expect(_panel, findsNothing);
      reply.complete({'index': 0, 'version': 0});
      await tester.pumpAndSettle();
      expect(log, ['One']);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    test('$name refuses a menu beside onPressed', () {
      expect(
        () => build(menu: const [], onPressed: () {}),
        throwsAssertionError,
      );
    });
  }

  testWidgets('two fingers open one menu, and only the one that opened it '
      'picks', (tester) async {
    final log = <String>[];
    await _mount(
      tester,
      (_) => Column(
        children: [
          for (final part in ['A', 'B'])
            CloudyButton(
              label: part,
              menu: [
                CloudyMenuItem(
                  label: 'in $part',
                  onPressed: () => log.add(part),
                ),
              ],
            ),
        ],
      ),
    );
    final first = await tester.startGesture(tester.getCenter(find.text('A')));
    final second = await _rest(tester, tester.getCenter(find.text('B')));
    expect(_panel, findsOneWidget);
    await second.up();
    final third = await tester.startGesture(tester.getCenter(_row('in A')));
    await third.up();
    await tester.pumpAndSettle();
    expect(log, isEmpty);
    await first.moveTo(tester.getCenter(_row('in A')));
    await first.up();
    await tester.pumpAndSettle();
    expect(log, ['A']);
    // The next menu is not held up by the last.
    await tester.tap(find.text('B'));
    await tester.pumpAndSettle();
    expect(_row('in B'), findsOneWidget);
  });

  testWidgets('a key on another part shuts an open menu and does nothing else; '
      'what is typed, and a dialog over the menu, keep theirs', (tester) async {
    final log = <String>[];
    final part = FocusNode();
    final typed = FocusNode();
    final over = FocusNode();
    await _mount(
      tester,
      (_) => Column(
        children: [
          CloudyButton(
            label: 'A',
            menu: [CloudyMenuItem(label: 'in A', onPressed: () {})],
          ),
          const SizedBox(height: 200),
          CloudyButton(
            label: 'B',
            focusNode: part,
            onPressed: () => log.add('B'),
          ),
          TextField(focusNode: typed),
        ],
      ),
    );
    Future<void> open(FocusNode focused) async {
      focused.requestFocus();
      await tester.pumpAndSettle();
      await tester.tap(find.text('A'));
      await tester.pumpAndSettle();
      expect(_panel, findsOneWidget);
    }

    for (final (focused, key) in [
      (part, LogicalKeyboardKey.enter),
      (part, LogicalKeyboardKey.arrowDown),
      (typed, LogicalKeyboardKey.escape),
    ]) {
      await open(focused);
      await _key(tester, key);
      expect(_panel, findsNothing, reason: key.debugName);
      expect(log, isEmpty);
      expect(focused.hasPrimaryFocus, isTrue);
    }

    await open(typed);
    await _key(tester, LogicalKeyboardKey.space);
    expect(_panel, findsOneWidget);
    showDialog<void>(
      context: tester.element(find.text('B')),
      builder: (_) => CloudyButton(
        label: 'C',
        focusNode: over,
        onPressed: () => log.add('C'),
      ),
    ).ignore();
    await tester.pumpAndSettle();
    over.requestFocus();
    await tester.pumpAndSettle();
    await _key(tester, LogicalKeyboardKey.enter);
    expect(log, ['C']);
  });

  testWidgets('a screen reader hears the menu under the name of a part that is '
      'read out by its words', (tester) async {
    final semantics = tester.ensureSemantics();
    await _mount(
      tester,
      (_) => CloudyPressable(
        semanticLabel: null,
        menu: [CloudyMenuItem(label: 'One', onPressed: () {})],
        child: const Row(
          children: [
            ExcludeSemantics(child: Text('drawn')),
            Text('Move'),
            Icon(Icons.folder, semanticLabel: 'to a folder'),
          ],
        ),
      ),
    );
    await tester.tap(find.text('Move'));
    await tester.pumpAndSettle();
    expect(tester.getSemantics(_panel), isSemantics(label: 'Move to a folder'));
    semantics.dispose();
  });

  testWidgets('a bar item keeps its menu open while its label counts what is '
      'ticked in it', (tester) async {
    final ticked = <String>{};
    late StateSetter set;
    set = await _mount(
      tester,
      (_) => CloudyTopBar(
        actions: [
          CloudyBarItem(
            label: 'Tags ${ticked.length}',
            menu: [
              for (final tag in ['Work', 'Home'])
                CloudyMenuItem(
                  label: tag,
                  checked: ticked.contains(tag),
                  onToggled: (on) =>
                      set(() => on ? ticked.add(tag) : ticked.remove(tag)),
                ),
            ],
          ),
        ],
      ),
    );
    await tester.tap(find.text('Tags 0'));
    await tester.pumpAndSettle();
    for (final tag in ['Work', 'Home']) {
      await tester.tap(_row(tag));
      await tester.pumpAndSettle();
    }
    expect(ticked, {'Work', 'Home'});
    expect(_panel, findsOneWidget);
  });

  testWidgets('an item folded into the "more" menu opens its own out of that '
      "button, and Android's back closes it and leaves the page", (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        theme: buildCloudyTheme(),
        home: const Text('home'),
      ),
    );
    navigator.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          body: CloudyTopBar(
            title: 'A page with a long name',
            onBack: () {},
            actions: [
              for (final (label, row) in [('Sort', 'By name'), ('Tag', 'Work')])
                CloudyBarItem(
                  label: label,
                  icon: CloudyIcons.filter,
                  menu: [CloudyMenuItem(label: row, onPressed: () {})],
                ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final more = find.byWidgetPredicate(
      (w) => w is ours.CloudyPressable && w.semanticLabel == 'More',
    );
    await tester.tap(more);
    await tester.pumpAndSettle();
    await tester.tap(_row('Tag'));
    await tester.pumpAndSettle();
    expect(_row('Tag'), findsNothing);
    expect(
      tester.getTopRight(_row('Work')).dx,
      closeTo(tester.getTopRight(more).dx, CloudySpace.inset),
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_row('Work'), findsNothing);
    expect(more, findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
  });
}
