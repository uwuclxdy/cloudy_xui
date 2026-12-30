// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Every part that is pressed takes its menu as a list of rows, or a panel as a
// builder, and does the rest. What holds for each of them stands here; what the
// menu does by itself is menu_test.dart's, the finger's part
// slide_pick_test.dart's, and the rows of a panel are panel_rows_test.dart's.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/bar_item.dart';
import 'package:cloudy_xui/src/pressable.dart' as ours;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';
import 'helpers/painted.dart';

typedef _Build = Widget Function({
  List<CloudyMenuEntry>? menu,
  WidgetBuilder? panel,
  VoidCallback? onPressed,
  FocusNode? focusNode,
});

final Map<String, _Build> _parts = {
  'CloudyButton': ({menu, panel, onPressed, focusNode}) => CloudyButton(
    label: 'Part',
    menu: menu,
    panel: panel,
    onPressed: onPressed,
    focusNode: focusNode,
  ),
  'CloudyPressable': ({menu, panel, onPressed, focusNode}) => CloudyPressable(
    semanticLabel: 'Part',
    menu: menu,
    panel: panel,
    onPressed: onPressed,
    focusNode: focusNode,
    child: const SizedBox(width: 90, height: 48, child: Text('Part')),
  ),
  'CloudyBlockRow': ({menu, panel, onPressed, focusNode}) =>
      CloudyBlockRow.pressable(
        semanticLabel: 'Part',
        menu: menu,
        panel: panel,
        onPressed: onPressed,
        focusNode: focusNode,
        child: const Text('Part'),
      ),
  'CloudyRow': ({menu, panel, onPressed, focusNode}) => CloudyRow(
    'Part',
    menu: menu,
    panel: panel,
    onPressed: onPressed,
    focusNode: focusNode,
  ),
  'CloudyListRow': ({menu, panel, onPressed, focusNode}) => CloudyListRow(
    title: 'Part',
    menu: menu,
    panel: panel,
    onPressed: onPressed,
    focusNode: focusNode,
  ),
  'CloudyBarItem': ({menu, panel, onPressed, focusNode}) => CloudyTopBar(
    actions: [
      CloudyBarItem(
        label: 'Part',
        menu: menu,
        panel: panel,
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

    test('$name refuses two of a menu, a panel and onPressed', () {
      Widget panel(BuildContext _) => const SizedBox();
      for (final both in [
        () => build(menu: const [], onPressed: () {}),
        () => build(panel: panel, onPressed: () {}),
        () => build(menu: const [], panel: panel),
      ]) {
        expect(both, throwsAssertionError);
      }
    });
  }

  testWidgets('a key on another part shuts an open panel and does nothing '
      'else; when the part goes its panel does, a tap beside it then keeps the '
      'page, and the next back leaves that', (tester) async {
    final log = <String>[];
    final other = FocusNode();
    final navigator = GlobalKey<NavigatorState>();
    late StateSetter set;
    var there = true;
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
          body: StatefulBuilder(
            builder: (context, setState) {
              set = setState;
              return Column(
                children: [
                  if (there)
                    CloudyRow('Part', panel: (_) => const Text('in it')),
                  const SizedBox(height: 200),
                  CloudyButton(
                    label: 'Other',
                    focusNode: other,
                    onPressed: () => log.add('Other'),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    other.requestFocus();
    await tester.pumpAndSettle();
    // As on a phone with a keyboard beside it: the finger opens the panel and
    // leaves the focus where it is.
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTouch;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    await tester.tap(_part);
    await tester.pumpAndSettle();
    expect(find.text('in it'), findsOneWidget);
    await _key(tester, LogicalKeyboardKey.enter);
    expect(find.text('in it'), findsNothing);
    expect(log, isEmpty);

    await tester.tap(_part);
    await tester.pumpAndSettle();
    set(() => there = false);
    await tester.pumpAndSettle();
    expect(find.text('in it'), findsNothing);
    set(() => there = true);
    await tester.pumpAndSettle();
    await tester.tap(_part);
    await tester.pumpAndSettle();
    set(() => there = false);
    await tester.pump();
    // Before the next frame what lies behind the panel still takes the finger.
    await tester.tapAt(const Offset(700, 500));
    await tester.pumpAndSettle();
    expect(find.text('Other'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('what a row opens lies on no ground of the block of that row', (
    tester,
  ) async {
    late BuildContext row;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Scaffold(
          body: CloudyBlock(
            tone: CloudyTone.stopped,
            children: [
              CloudyRow('Part', panel: (_) => const CloudyRow('in it')),
              Builder(
                builder: (context) {
                  row = context;
                  return const CloudyRow('Other');
                },
              ),
            ],
          ),
        ),
      ),
    );
    // In a plain block the ground has the tone of a drawn panel, and shows on
    // glass alone.
    Future<void> hasNone() async {
      await tester.pumpAndSettle();
      final inIt = find.widgetWithText(CloudyRow, 'in it');
      final fills = [
        for (final box in boxesOf(tester, inIt))
          if (box.color.a > 0) box.color,
      ];
      expect(fills, isEmpty);
      Navigator.of(tester.element(inIt)).pop();
      await tester.pumpAndSettle();
    }

    await tester.tap(_part);
    await hasNone();
    unawaited(
      showCloudySheet<void>(
        context: row,
        builder: (_, _) => const CloudyRow('in it'),
      ),
    );
    await hasNone();
  });

  testWidgets('a panel is wide enough for a field and a slider, and as wide as '
      'what has a width of its own', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(360, 700);
    addTearDown(tester.view.reset);
    const part = Key('part');
    for (final (child, width) in [
      (const CloudyInput(key: part, semanticLabel: 'Field'), 260.0),
      (CloudySlider(key: part, value: 1, max: 3, onChanged: (_) {}), 260.0),
      (
        const SizedBox(
          key: part,
          width: 120,
          child: CloudyInput(semanticLabel: 'Field'),
        ),
        120.0,
      ),
      (const SizedBox(key: part, width: 70, height: 20), 70.0),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: buildCloudyTheme(),
          home: Center(
            child: CloudyButton(label: 'Open', panel: (_) => child),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byKey(part)).width, width);
    }
  });

  testWidgets('a field in the panel of a row keeps what is typed as its '
      'keyboard covers the row', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(360, 700);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Scaffold(
          body: ListView.builder(
            itemBuilder: (_, i) => CloudyRow(
              'Row $i',
              panel: (_) => const SizedBox(width: 200, child: TextField()),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Row 13'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'typed');
    tester.view.viewInsets = const FakeViewPadding(bottom: 420);
    await tester.pumpAndSettle();
    expect(find.text('Row 12'), findsNothing);
    expect(find.text('typed'), findsOneWidget);
  });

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
