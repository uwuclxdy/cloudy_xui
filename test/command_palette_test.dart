// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyCommandPalette, the web's command palette (components.css
// "---- Command palette ----", overlays.md §Command palette, ui.js
// `initPalette`): the package filters the rows from the app's query, the
// query field keeps focus and the keys walk one active row, the flat scrim
// under a CloudyPopover at the top centre, the popover-in / lift-out motion,
// glass and tonal, the touch floor and every text tier on the panel.
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/contrast.dart';
import 'helpers/glass_native.dart';
import 'helpers/hit_ring.dart';
import 'helpers/os_flags.dart';
import 'helpers/pose.dart';
import 'helpers/spring_oracle.dart';

const ValueKey<String> _panel = ValueKey('cloudyPalettePanel');
const ValueKey<String> _scrim = ValueKey('cloudyScrim');
const ValueKey<String> _empty = ValueKey('cloudyPaletteEmpty');

const _placeholder = 'Search commands';

/// Every run and every change the palette asked the app for, in order.
typedef _Log = List<String>;

List<CloudyPaletteGroup> _groups(_Log log) => [
  CloudyPaletteGroup('Navigate', [
    CloudyPaletteItem(
      label: 'Go to deployments',
      icon: CloudyIcons.arrowRight,
      keys: const ['G', 'D'],
      onPressed: () => log.add('run:deployments'),
    ),
    CloudyPaletteItem(
      label: 'Go to logs',
      icon: CloudyIcons.arrowRight,
      keys: const ['G', 'L'],
      onPressed: () => log.add('run:logs'),
    ),
  ]),
  CloudyPaletteGroup('Create', [
    CloudyPaletteItem(
      label: 'New project',
      icon: CloudyIcons.plus,
      keys: const ['⌘', 'N'],
      onPressed: () => log.add('run:project'),
    ),
    CloudyPaletteItem(
      label: 'Invite teammate',
      onPressed: () => log.add('run:invite'),
    ),
  ]),
];

const _all = [
  'Go to deployments',
  'Go to logs',
  'New project',
  'Invite teammate',
];

/// The app: open and query are its state, an opener button beside it.
class _Harness extends StatefulWidget {
  const new({
    required this.log,
    super.key,
    this.open = false,
    this.query = '',
    this.groups,
  });

  final _Log log;
  final bool open;
  final String query;

  /// Replaces the two sample groups.
  final List<CloudyPaletteGroup>? groups;

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  late bool _open = widget.open;
  late String _query = widget.query;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CloudyButton(
          label: 'Open palette',
          onPressed: () => setState(() => _open = true),
        ),
        CloudyCommandPalette(
          open: _open,
          onOpenChanged: (open) {
            widget.log.add('open:$open');
            setState(() => _open = open);
          },
          query: _query,
          onQueryChanged: (query) {
            widget.log.add('query:$query');
            setState(() => _query = query);
          },
          groups: widget.groups ?? _groups(widget.log),
          placeholder: _placeholder,
        ),
      ],
    );
  }
}

Widget _app(
  Widget child, {
  Brightness brightness = Brightness.dark,
  bool reduce = false,
  TargetPlatform? platform,
}) {
  final theme = buildCloudyTheme(brightness: brightness);
  return MaterialApp(
    theme: platform == null ? theme : theme.copyWith(platform: platform),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
      child: child!,
    ),
    home: Scaffold(body: Center(child: child)),
  );
}

/// Pins the window to [size] logical px for this test.
void _window(WidgetTester tester, Size size) {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  addTearDown(tester.view.reset);
}

/// The rows the palette shows, top to bottom.
List<String> _shown(WidgetTester tester) {
  final rows = find
      .descendant(
        of: find.byKey(_panel),
        matching: find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith(
                'cloudyPaletteRow:',
              ),
        ),
      )
      .evaluate()
      .map(
        (e) => (e.widget.key! as ValueKey<String>).value.substring(
          'cloudyPaletteRow:'.length,
        ),
      )
      .toList();
  return rows;
}

/// The group labels the palette shows.
List<String> _labels(WidgetTester tester) => [
  for (final label in ['NAVIGATE', 'CREATE'])
    if (find
        .descendant(of: find.byKey(_panel), matching: find.text(label))
        .evaluate()
        .isNotEmpty)
      label,
];

/// The one active row: the one row whose semantics node is selected.
Future<String> _active(WidgetTester tester) async {
  final handle = tester.ensureSemantics();
  await tester.pump();
  final active = [
    for (final label in _shown(tester))
      if (isSemantics(isSelected: true)
          .matches(tester.getSemantics(find.bySemanticsLabel(label)), {}))
        label,
  ];
  handle.dispose();
  expect(active, hasLength(1), reason: 'one active row');
  return active.single;
}

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pump();
}

/// The field the palette's focus stays on.
bool _fieldFocused(WidgetTester tester) {
  final field = find.descendant(
    of: find.byKey(_panel),
    matching: find.byType(EditableText),
  );
  expect(field, findsOneWidget);
  return tester.widget<EditableText>(field).focusNode.hasFocus;
}

Future<void> _open(WidgetTester tester, _Log log, {String query = ''}) async {
  await tester.pumpWidget(_app(_Harness(log: log, open: true, query: query)));
  await tester.pumpAndSettle();
  expect(find.byKey(_panel), findsOneWidget);
}

/// A fresh log for a test that reads none of it.
List<String> _sink() => <String>[];

/// One group of [count] rows, `Row 0` first, each logging its index.
List<CloudyPaletteGroup> _many(_Log log, int count) => [
  CloudyPaletteGroup('Many', [
    for (var i = 0; i < count; i++)
      CloudyPaletteItem(label: 'Row $i', onPressed: () => log.add('run:$i')),
  ]),
];

/// An open palette whose rows the app swaps under the same query.
class _LiveGroups extends StatelessWidget {
  const new({required this.groups, required this.log});

  final ValueNotifier<List<CloudyPaletteGroup>> groups;
  final _Log log;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: groups,
      builder: (context, value, _) =>
          _Harness(log: log, open: true, groups: value),
    );
  }
}

/// Every line the palette hands the screen reader, in order.
List<String> _announcements(WidgetTester tester) {
  final announced = <String>[];
  tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<dynamic>(
    SystemChannels.accessibility,
    (message) async {
      final map = message as Map<Object?, Object?>;
      if (map['type'] == 'announce') {
        announced.add(
          (map['data']! as Map<Object?, Object?>)['message']! as String,
        );
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger
        .setMockDecodedMessageHandler<dynamic>(
          SystemChannels.accessibility,
          null,
        ),
  );
  return announced;
}

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  group('filtering', () {
    final cases = <String, List<String>>{
      '': _all,
      'go': ['Go to deployments', 'Go to logs'],
      // A row matches on its own name plus its group's label.
      'navigate': ['Go to deployments', 'Go to logs'],
      'new proj': ['New project'],
      '  LOGS  ': ['Go to logs'],
      'create invite': ['Invite teammate'],
      'go create': <String>[],
    };
    for (final MapEntry(key: query, value: rows) in cases.entries) {
      testWidgets('${query.isEmpty ? '(empty)' : query} shows $rows', (
        tester,
      ) async {
        final log = <String>[];
        await _open(tester, log, query: query);
        expect(_shown(tester), rows);
        expect(
          find.byKey(_empty),
          rows.isEmpty ? findsOneWidget : findsNothing,
        );
        expect(_labels(tester), [
          if (rows.any((r) => r.startsWith('Go'))) 'NAVIGATE',
          if (rows.any((r) => !r.startsWith('Go'))) 'CREATE',
        ]);
      });
    }

    testWidgets('one word that matches nothing names another word', (
      tester,
    ) async {
      await _open(tester, <String>[], query: ' xyz ');
      expect(_shown(tester), isEmpty);
      expect(_labels(tester), isEmpty);
      expect(
        tester.widget<Text>(
          find.descendant(of: find.byKey(_empty), matching: find.byType(Text)),
        ),
        isA<Text>().having(
          (t) => t.data,
          'data',
          "No match for 'xyz'. Try another word.",
        ),
      );
    });

    testWidgets('two words that match nothing name fewer words', (
      tester,
    ) async {
      await _open(tester, <String>[], query: 'xyz  yz');
      expect(
        find.descendant(
          of: find.byKey(_empty),
          matching: find.text("No match for 'xyz  yz'. Try fewer words."),
        ),
        findsOneWidget,
      );
    });

    testWidgets('a no-match line is announced', (tester) async {
      final announced = _announcements(tester);
      final log = <String>[];
      await _open(tester, log);
      await tester.enterText(find.byType(EditableText), 'zz');
      await tester.pumpAndSettle();
      expect(announced, [
        'Go to deployments',
        "No match for 'zz'. Try another word.",
      ]);
    });

    testWidgets('a reopen on the same no-match query announces it again', (
      tester,
    ) async {
      final announced = _announcements(tester);
      final log = <String>[];
      await tester.pumpWidget(
        _app(_Harness(log: log, open: true, query: 'zz')),
      );
      await tester.pumpAndSettle();
      await _key(tester, LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(_panel), findsNothing);
      await tester.tap(find.byType(CloudyButton));
      await tester.pumpAndSettle();
      expect(find.byKey(_panel), findsOneWidget);
      expect(log, ['open:false']);
      expect(announced, [
        "No match for 'zz'. Try another word.",
        "No match for 'zz'. Try another word.",
      ]);
    });

    // ui.js `filter` with no rows: the line and its announcement need a word
    // in the query, so an empty query shows and says nothing.
    testWidgets(
      'no groups: nothing for an empty query, the line for a typed one',
      (tester) async {
        final log = <String>[];
        await tester.pumpWidget(
          _app(_Harness(log: log, open: true, groups: const [])),
        );
        await tester.pumpAndSettle();
        expect(_shown(tester), isEmpty);
        expect(find.byKey(_empty), findsNothing);
        expect(find.textContaining('No match for'), findsNothing);
        await tester.enterText(find.byType(EditableText), 'zz');
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(_empty),
            matching: find.text("No match for 'zz'. Try another word."),
          ),
          findsOneWidget,
        );
        await _key(tester, LogicalKeyboardKey.arrowDown);
        await _key(tester, LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(log, ['query:zz']);
        expect(find.byKey(_panel), findsOneWidget);
      },
    );

    testWidgets('no groups: a query with no word shows and says nothing', (
      tester,
    ) async {
      final announced = _announcements(tester);
      await tester.pumpWidget(
        _app(_Harness(log: _sink(), open: true, groups: const [])),
      );
      await tester.pumpAndSettle();
      expect(announced, isEmpty);
      expect(tester.getSize(find.byKey(_panel)).height, 52);
      await tester.enterText(find.byType(EditableText), '   ');
      await tester.pumpAndSettle();
      expect(find.byKey(_empty), findsNothing);
      expect(announced, isEmpty);
      await tester.enterText(find.byType(EditableText), 'zz');
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText), '');
      await tester.pumpAndSettle();
      expect(find.byKey(_empty), findsNothing);
      expect(announced, ["No match for 'zz'. Try another word."]);
    });

    testWidgets('typing reports the query to the app and resets the row', (
      tester,
    ) async {
      final log = <String>[];
      await _open(tester, log);
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(await _active(tester), 'Go to logs');
      await tester.enterText(find.byType(EditableText), 'new');
      await tester.pumpAndSettle();
      expect(log, ['query:new']);
      expect(_shown(tester), ['New project']);
      expect(await _active(tester), 'New project');
    });
  });

  group('keys', () {
    testWidgets('the first row is active and the field holds focus', (
      tester,
    ) async {
      await _open(tester, <String>[]);
      expect(await _active(tester), 'Go to deployments');
      expect(_fieldFocused(tester), isTrue);
    });

    // The field's select-all default reads the platform override, never the
    // theme's, so the variant sets it; the theme follows it by default.
    testWidgets(
      'a kept query opens with the caret at its end, no selection, on '
      'desktop too',
      (tester) async {
        await tester.pumpWidget(_app(_Harness(log: _sink(), query: 'logs')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Open palette'));
        await tester.pumpAndSettle();
        expect(_fieldFocused(tester), isTrue);
        expect(
          tester
              .widget<EditableText>(find.byType(EditableText))
              .controller
              .selection,
          const TextSelection.collapsed(offset: 4),
        );
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.macOS,
        TargetPlatform.windows,
        TargetPlatform.linux,
        TargetPlatform.android,
      }),
    );

    testWidgets('arrows walk and wrap, Home and End jump, focus stays', (
      tester,
    ) async {
      await _open(tester, <String>[]);
      await _key(tester, LogicalKeyboardKey.arrowUp);
      expect(await _active(tester), 'Invite teammate');
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(await _active(tester), 'Go to deployments');
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(await _active(tester), 'Go to logs');
      await _key(tester, LogicalKeyboardKey.end);
      expect(await _active(tester), 'Invite teammate');
      await _key(tester, LogicalKeyboardKey.home);
      expect(await _active(tester), 'Go to deployments');
      expect(_fieldFocused(tester), isTrue);
    });

    // The web's field names the active row (`aria-activedescendant`), so a
    // screen reader hears each row the keys, the pointer or the query land
    // on; a key that keeps the row says nothing.
    testWidgets('each active row is announced as it changes', (tester) async {
      final announced = _announcements(tester);
      await _open(tester, <String>[]);
      await _key(tester, LogicalKeyboardKey.arrowDown);
      await _key(tester, LogicalKeyboardKey.end);
      await _key(tester, LogicalKeyboardKey.home);
      await _key(tester, LogicalKeyboardKey.tab);
      await tester.enterText(find.byType(EditableText), 'new');
      await tester.pumpAndSettle();
      await _key(tester, LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(announced, [
        'Go to deployments',
        'Go to logs',
        'Invite teammate',
        'Go to deployments',
        'Go to logs',
        'New project',
      ]);
    });

    testWidgets('a rebuild that keeps the active row says nothing', (
      tester,
    ) async {
      final announced = _announcements(tester);
      await _open(tester, <String>[]);
      await tester.enterText(find.byType(EditableText), 'go');
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText), 'go ');
      await tester.pumpAndSettle();
      expect(announced, ['Go to deployments']);
    });

    testWidgets('Tab steps the row forward, Shift+Tab back, focus stays', (
      tester,
    ) async {
      await _open(tester, <String>[]);
      await _key(tester, LogicalKeyboardKey.tab);
      expect(await _active(tester), 'Go to logs');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await _key(tester, LogicalKeyboardKey.tab);
      expect(await _active(tester), 'Go to deployments');
      await _key(tester, LogicalKeyboardKey.tab);
      expect(await _active(tester), 'Invite teammate');
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      expect(_fieldFocused(tester), isTrue);
    });

    testWidgets('Enter runs the active row once and closes', (tester) async {
      final log = <String>[];
      await _open(tester, log);
      await _key(tester, LogicalKeyboardKey.arrowDown);
      await _key(tester, LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(log, ['open:false', 'run:logs']);
      expect(find.byKey(_panel), findsNothing);
    });

    testWidgets('Enter on no match runs nothing and stays open', (
      tester,
    ) async {
      final log = <String>[];
      await _open(tester, log, query: 'xyz');
      await _key(tester, LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(log, isEmpty);
      expect(find.byKey(_panel), findsOneWidget);
    });

    testWidgets('Escape closes and focus returns to the opener', (
      tester,
    ) async {
      final log = <String>[];
      await tester.pumpWidget(_app(_Harness(log: log)));
      await tester.pumpAndSettle();
      await _key(tester, LogicalKeyboardKey.tab);
      final opener = FocusManager.instance.primaryFocus;
      expect(
        opener?.context?.findAncestorWidgetOfExactType<CloudyButton>(),
        isNotNull,
      );
      await _key(tester, LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(_fieldFocused(tester), isTrue);
      await _key(tester, LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(log, ['open:false']);
      expect(find.byKey(_panel), findsNothing);
      expect(FocusManager.instance.primaryFocus, same(opener));
    });

    testWidgets('Ctrl+K and Cmd+K open it from anywhere', (tester) async {
      for (final modifier in [
        LogicalKeyboardKey.controlLeft,
        LogicalKeyboardKey.metaLeft,
      ]) {
        final log = <String>[];
        await tester.pumpWidget(_app(_Harness(log: log, key: UniqueKey())));
        await tester.pumpAndSettle();
        await tester.sendKeyDownEvent(modifier);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
        await tester.sendKeyUpEvent(modifier);
        await tester.pumpAndSettle();
        expect(log, ['open:true'], reason: modifier.keyLabel);
        expect(_fieldFocused(tester), isTrue, reason: modifier.keyLabel);
      }
    });

    testWidgets("the doc example's clear on open reopens empty after a typed "
        'close', (tester) async {
      var open = false;
      var query = '';
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, setState) => CloudyCommandPalette(
              open: open,
              // The dartdoc example's handler, verbatim in shape.
              onOpenChanged: (value) => setState(() {
                open = value;
                if (value) query = '';
              }),
              query: query,
              onQueryChanged: (value) => setState(() => query = value),
              groups: _groups(_sink()),
              placeholder: _placeholder,
            ),
          ),
        ),
      );
      Future<void> commandK() async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
        await tester.pumpAndSettle();
      }

      await commandK();
      await tester.enterText(find.byType(EditableText), 'logs');
      await tester.pumpAndSettle();
      await _key(tester, LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(open, isFalse);
      await commandK();
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        '',
      );
    });

    testWidgets('a reopen mid-exit stays open, mounted once, field focused', (
      tester,
    ) async {
      final log = <String>[];
      await _open(tester, log);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(CloudyMotion.outNear ~/ 2);
      final opacity = find.byKey(const ValueKey('cloudyPanelOpacity'));
      expect(tester.widget<Opacity>(opacity).opacity, lessThan(1));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      // A zero-length frame: settling's first 100ms would finish the exit
      // before the reopen lands.
      await tester.pump();
      await tester.pumpAndSettle();
      expect(log, ['open:false', 'open:true']);
      expect(find.byKey(_panel), findsOneWidget);
      expect(find.byType(CloudyPopover), findsOneWidget);
      expect(tester.widget<Opacity>(opacity).opacity, 1);
      expect(_fieldFocused(tester), isTrue);
    });

    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      for (final (name, query, groups) in [
        ('no rows, no word', '', const <CloudyPaletteGroup>[]),
        ('no rows, a typed word', 'zz', const <CloudyPaletteGroup>[]),
        ('rows and no match', 'zz', null),
      ]) {
        testWidgets('soft-keyboard Go with nothing to run keeps the field and '
            'the panel: $name (${platform.name})', (tester) async {
          final log = <String>[];
          await tester.pumpWidget(
            _app(
              _Harness(log: log, open: true, query: query, groups: groups),
              platform: platform,
            ),
          );
          await tester.pumpAndSettle();
          await tester.showKeyboard(find.byType(EditableText));
          await tester.testTextInput.receiveAction(TextInputAction.go);
          await tester.pumpAndSettle();
          expect(log, isEmpty);
          expect(find.byKey(_panel), findsOneWidget);
          expect(_fieldFocused(tester), isTrue);
        });
      }

      testWidgets('soft-keyboard Go runs the active row, closes and returns '
          'focus to the opener (${platform.name})', (tester) async {
        final log = <String>[];
        await tester.pumpWidget(_app(_Harness(log: log), platform: platform));
        await tester.pumpAndSettle();
        await _key(tester, LogicalKeyboardKey.tab);
        final opener = FocusManager.instance.primaryFocus;
        expect(
          opener?.context?.findAncestorWidgetOfExactType<CloudyButton>(),
          isNotNull,
        );
        await _key(tester, LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(_fieldFocused(tester), isTrue);
        await _key(tester, LogicalKeyboardKey.arrowDown);
        await tester.showKeyboard(find.byType(EditableText));
        await tester.testTextInput.receiveAction(TextInputAction.go);
        await tester.pumpAndSettle();
        expect(log, ['open:false', 'run:logs']);
        expect(find.byKey(_panel), findsNothing);
        expect(FocusManager.instance.primaryFocus, same(opener));
      });
    }

    testWidgets('an app emptying its rows and restoring them restarts on the '
        'first row', (tester) async {
      final log = <String>[];
      final announced = _announcements(tester);
      final rows = _many(log, 30);
      final groups = ValueNotifier<List<CloudyPaletteGroup>>(rows);
      addTearDown(groups.dispose);
      await tester.pumpWidget(_app(_LiveGroups(groups: groups, log: log)));
      await tester.pumpAndSettle();
      await _key(tester, LogicalKeyboardKey.end);
      await tester.pumpAndSettle();
      groups.value = const [];
      await tester.pumpAndSettle();
      groups.value = rows;
      await tester.pumpAndSettle();
      expect(announced, ['Row 0', 'Row 29', 'Row 0']);
      await _key(tester, LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(log, ['open:false', 'run:0']);
    });

    testWidgets('an app shrinking its rows past the active one lands on the '
        'first row', (tester) async {
      final log = <String>[];
      final announced = _announcements(tester);
      final groups = ValueNotifier<List<CloudyPaletteGroup>>(_many(log, 10));
      addTearDown(groups.dispose);
      await tester.pumpWidget(_app(_LiveGroups(groups: groups, log: log)));
      await tester.pumpAndSettle();
      await _key(tester, LogicalKeyboardKey.end);
      await tester.pumpAndSettle();
      groups.value = _many(log, 5);
      await tester.pumpAndSettle();
      expect(announced, ['Row 0', 'Row 9', 'Row 0']);
      await _key(tester, LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(log, ['open:false', 'run:0']);
    });
  });

  group('pointer', () {
    testWidgets('a tap on a row runs it and closes', (tester) async {
      final log = <String>[];
      await _open(tester, log);
      await tester.tap(find.text('New project'));
      await tester.pumpAndSettle();
      expect(log, ['open:false', 'run:project']);
    });

    testWidgets('a pointer over a row makes it the active row', (tester) async {
      await _open(tester, <String>[]);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(find.text('Invite teammate')));
      await tester.pumpAndSettle();
      expect(await _active(tester), 'Invite teammate');
      expect(_fieldFocused(tester), isTrue);
    });

    testWidgets('a tap on the scrim closes without running', (tester) async {
      _window(tester, const Size(800, 600));
      final log = <String>[];
      await _open(tester, log);
      await tester.tapAt(const Offset(10, 590));
      await tester.pumpAndSettle();
      expect(log, ['open:false']);
    });
  });

  group('layout and surface', () {
    testWidgets('top centre at 10% of the height, min(640, width - 32) wide', (
      tester,
    ) async {
      _window(tester, const Size(800, 600));
      await _open(tester, <String>[]);
      final rect = tester.getRect(find.byKey(_panel));
      expect(rect.top, 60);
      expect(rect.width, 640);
      expect(rect.center.dx, 400);

      _window(tester, const Size(400, 800));
      await tester.pumpWidget(
        _app(_Harness(log: _sink(), open: true, key: UniqueKey())),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(_panel), findsOneWidget);
      final narrow = tester.getRect(find.byKey(_panel));
      expect(narrow.top, 80);
      expect(narrow.width, 368);
      expect(narrow.left, 16);
    });

    testWidgets('the list scrolls inside 60% of the height', (tester) async {
      _window(tester, const Size(800, 300));
      await tester.pumpWidget(_app(_Harness(log: _sink(), open: true)));
      await tester.pumpAndSettle();
      expect(find.byKey(_panel), findsOneWidget);
      expect(tester.getSize(find.byKey(_panel)).height, 180);
      await _key(tester, LogicalKeyboardKey.end);
      await tester.pumpAndSettle();
      final row = tester.getRect(find.text('Invite teammate'));
      final panel = tester.getRect(find.byKey(_panel));
      expect(row.bottom, lessThanOrEqualTo(panel.bottom));
      expect(row.top, greaterThanOrEqualTo(panel.top));
    });

    testWidgets('the scrim is the flat backdrop under the panel', (
      tester,
    ) async {
      _window(tester, const Size(800, 600));
      await _open(tester, <String>[]);
      final scrim = tester.widget<ColoredBox>(find.byKey(_scrim));
      expect(scrim.color, cloudyMocha.backdrop);
      expect(
        tester.getRect(find.byKey(_scrim)),
        Offset.zero & const Size(800, 600),
      );
      expect(find.byType(BackdropFilter), findsNothing);
      expect(
        find.ancestor(of: find.byKey(_panel), matching: find.byKey(_scrim)),
        findsNothing,
      );
    });

    testWidgets(
      'iOS glass: the panel is a CloudyPopover on its own native view',
      (tester) async {
        final native = GlassNative(tester)..install();
        await _open(tester, <String>[]);
        expect(
          find.descendant(
            of: find.byKey(_panel),
            matching: find.byType(CloudyPopover),
          ),
          findsOneWidget,
        );
        expect(glassViews, findsOneWidget);
        expect(find.byType(BackdropFilter), findsNothing);

        native.transparency!.success(true);
        await tester.pumpAndSettle();
        expect(glassViews, findsNothing);
        expect(await _active(tester), 'Go to deployments');
        native.transparency!.success(false);
        await tester.pumpAndSettle();
        expect(glassViews, findsOneWidget);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets('semantics: a dialog named for the palette, rows selected', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _open(tester, <String>[]);
      final dialog = tester.getSemantics(find.byKey(_panel));
      expect(dialog.getSemanticsData().role, SemanticsRole.dialog);
      expect(dialog.label, 'Command palette');
      expect(
        tester.getSemantics(find.bySemanticsLabel('Go to deployments')),
        isSemantics(isButton: true, isSelected: true, hasTapAction: true),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Go to logs')),
        isSemantics(isSelected: false),
      );
      handle.dispose();
    });

    // ui.js `filter`: `aria-expanded` is whether any row shows.
    testWidgets('semantics: the field reads expanded only while a row shows', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _open(tester, <String>[]);
      final field = find.byType(EditableText);
      expect(
        tester.getSemantics(field),
        isSemantics(
          isTextField: true,
          isFocused: true,
          hasExpandedState: true,
          isExpanded: true,
        ),
      );
      await tester.enterText(field, 'zz');
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(field),
        isSemantics(
          isTextField: true,
          isFocused: true,
          hasExpandedState: true,
          isExpanded: false,
        ),
      );
      await tester.enterText(field, '');
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(field),
        isSemantics(hasExpandedState: true, isExpanded: true),
      );
      handle.dispose();
    });

    testWidgets('rows draw 40 and the field floors at 44 on touch, their '
        'rings both guidelines', (tester) async {
      final handle = tester.ensureSemantics();
      for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
        await tester.pumpWidget(
          routedApp(
            platform,
            _Harness(log: _sink(), open: true, key: UniqueKey()),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(_panel), findsOneWidget);
        for (final label in _all) {
          expect(
            tester
                .getSize(find.byKey(ValueKey('cloudyPaletteRow:$label')))
                .height,
            40,
            reason: '$label ${platform.name}',
          );
        }
        expect(tester.getSize(find.byType(TextField)).height, 44);
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        if (platform == TargetPlatform.android) {
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        }
      }
      handle.dispose();
    });
  });

  group('motion', () {
    Transform translate(WidgetTester tester) => tester.widget<Transform>(
      find.byKey(const ValueKey('cloudyPanelTranslate')),
    );
    Transform scale(WidgetTester tester) => tester.widget<Transform>(
      find.byKey(const ValueKey('cloudyPanelScale')),
    );
    double opacity(WidgetTester tester) {
      expect(find.byKey(const ValueKey('cloudyPanelOpacity')), findsOneWidget);
      return tester
          .widget<Opacity>(find.byKey(const ValueKey('cloudyPanelOpacity')))
          .opacity;
    }

    testWidgets('popover-in from 4px up at 0.98, lift-out to 4px up at 0.99', (
      tester,
    ) async {
      final log = <String>[];
      await tester.pumpWidget(
        _app(_Harness(log: log), platform: TargetPlatform.macOS),
      );
      await tester.tap(find.byType(CloudyButton));
      await tester.pump();
      await tester.pump(CloudyMotion.near ~/ 2);
      final e = CloudyMotion.easeOut.transform(0.5);
      expect(opacity(tester), closeTo(e, 0.02));
      expect(
        translate(tester).transform.getTranslation().y,
        closeTo(-4 * (1 - e), 0.05),
      );
      expect(
        scale(tester).transform.storage[0],
        closeTo(0.98 + 0.02 * e, 1e-3),
      );
      await tester.pumpAndSettle();
      expect(opacity(tester), 1);
      expect(translate(tester).transform.getTranslation().y, 0);
      expect(scale(tester).transform.storage[0], 1);

      await _key(tester, LogicalKeyboardKey.escape);
      await tester.pump(CloudyMotion.outNear - const Duration(milliseconds: 1));
      expect(scale(tester).transform.storage[0], closeTo(0.99, 0.001));
      expect(translate(tester).transform.getTranslation().y, closeTo(-4, 0.05));
      expect(opacity(tester), closeTo(0, 0.02));
      await tester.pumpAndSettle();
      expect(find.byType(CloudyPopover), findsNothing);
    });

    testWidgets('android: the open moves on the fast spring and fades over '
        'dur-near; the close keeps the web exit', (tester) async {
      await tester.pumpWidget(
        _app(_Harness(log: _sink()), platform: TargetPlatform.android),
      );
      // The scrim is a fade: --dur-near on the web's standard ease, beside
      // the panel, whatever the spring's clock runs to.
      final backdrop = buildCloudyTheme()
          .extension<CloudyTokens>()!
          .palette
          .backdrop
          .a;
      double scrim() => tester
          .widget<ColoredBox>(find.byKey(const ValueKey('cloudyScrim')))
          .color
          .a;
      await tester.tap(find.byType(CloudyButton));
      await tester.pump();
      var elapsed = Duration.zero;
      for (final step in const [30, 30, 60, 60]) {
        final d = Duration(milliseconds: step);
        await tester.pump(d);
        elapsed += d;
        final x = springAt(m3Fast, elapsed);
        final ms = elapsed.inMilliseconds;
        expect(
          opacity(tester),
          closeTo(webEaseOut.transform(math.min(1, ms / 180)), 1e-6),
          reason: 'opacity at ${ms}ms',
        );
        expect(
          scrim(),
          closeTo(
            backdrop * webStandard.transform(math.min(1, ms / 180)),
            1e-6,
          ),
          reason: 'scrim at ${ms}ms',
        );
        expect(
          translate(tester).transform.getTranslation().y,
          closeTo(-4 * (1 - x), 1e-6),
          reason: 'translate at ${ms}ms',
        );
        expect(
          scale(tester).transform.storage[0],
          closeTo(0.98 + 0.02 * x, 1e-6),
          reason: 'scale at ${ms}ms',
        );
      }
      await tester.pumpAndSettle();
      await _key(tester, LogicalKeyboardKey.escape);
      await tester.pump(const Duration(milliseconds: 54));
      // Half the 108ms exit on the web's standard ease, no spring.
      final e = webStandard.transform(0.5);
      expect(opacity(tester), closeTo(1 - e, 1e-6));
      expect(scale(tester).transform.storage[0], closeTo(1 - 0.01 * e, 1e-6));
      expect(scrim(), closeTo(backdrop * (1 - e), 1e-6), reason: 'scrim out');
      await tester.pumpAndSettle();
      expect(find.byType(CloudyPopover), findsNothing);
    });

    for (final os in [false, true]) {
      testWidgets('reduced motion keeps the fade and drops the move'
          '${os ? ' (the OS flag)' : ''}', (tester) async {
        if (os) osRemoveAnimations(tester);
        await tester.pumpWidget(_app(_Harness(log: _sink()), reduce: true));
        await tester.tap(find.byType(CloudyButton));
        await tester.pump();
        await tester.pump(CloudyMotion.near ~/ 2);
        expect(opacity(tester), greaterThan(0.05));
        expect(opacity(tester), lessThan(0.95));
        expect(translate(tester).transform.getTranslation().y, 0);
        expect(scale(tester).transform.storage[0], 1);
      });
    }

    Map<String, double> pose(WidgetTester tester) => {
      'opacity': opacity(tester),
      'dy': translate(tester).transform.getTranslation().y,
      'scale': scale(tester).transform.storage[0],
      'scrim': tester.widget<ColoredBox>(find.byKey(_scrim)).color.a,
    };

    Future<void> ctrlK(WidgetTester tester) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    }

    for (final platform in [TargetPlatform.macOS, TargetPlatform.android]) {
      testWidgets('a close 60ms into the entrance leaves from the pose on '
          'screen (${platform.name})', (tester) async {
        await tester.pumpWidget(
          _app(_Harness(log: _sink()), platform: platform),
        );
        await tester.tap(find.byType(CloudyButton));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        final shown = pose(tester);
        expect(shown['opacity'], allOf(greaterThan(0.05), lessThan(0.99)));
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        expectSamePose(pose(tester), shown, when: 'on the close frame');
        // lift-out: 4px up at 0.99, the scrim to clear.
        await expectPoseRun(
          tester,
          () => pose(tester),
          from: shown,
          to: const {'opacity': 0, 'dy': -4, 'scale': 0.99, 'scrim': 0},
          share: exitShare,
          phase: 'exit',
        );
        expect(find.byType(CloudyPopover), findsOneWidget);
        await tester.pumpAndSettle();
        expect(find.byType(CloudyPopover), findsNothing);
      });

      testWidgets('a reopen 50ms into the exit carries on from the pose on '
          'screen (${platform.name})', (tester) async {
        await tester.pumpWidget(
          _app(_Harness(log: _sink(), open: true), platform: platform),
        );
        await tester.pumpAndSettle();
        final rest = pose(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        final shown = pose(tester);
        expect(shown['opacity'], allOf(greaterThan(0.05), lessThan(0.99)));
        await ctrlK(tester);
        await tester.pump();
        expectSamePose(pose(tester), shown, when: 'on the reopen frame');
        await expectPoseRun(
          tester,
          () => pose(tester),
          from: shown,
          to: rest,
          share: entranceShare(platform),
          phase: 'entrance',
          steps: const [16, 44, 60],
        );
        await tester.pumpAndSettle();
        expectSamePose(pose(tester), rest, when: 'at rest');
      });
    }

    testWidgets('a close and a reopen inside one entrance keep the pose', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(_Harness(log: _sink()), platform: TargetPlatform.macOS),
      );
      await tester.tap(find.byType(CloudyButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      final shown = pose(tester);
      await ctrlK(tester);
      await tester.pump();
      expectSamePose(pose(tester), shown, when: 'on the reopen frame');
      final rest = {
        'opacity': 1.0,
        'dy': 0.0,
        'scale': 1.0,
        'scrim': cloudyMocha.backdrop.a,
      };
      await expectPoseRun(
        tester,
        () => pose(tester),
        from: shown,
        to: rest,
        share: entranceShare(TargetPlatform.macOS),
        phase: 'entrance',
        steps: const [16, 44, 60],
      );
      await tester.pumpAndSettle();
      expectSamePose(pose(tester), rest, when: 'at rest');
    });

    for (final os in [false, true]) {
      testWidgets('reduced motion: a close mid-fade leaves from the fade on '
          'screen${os ? ' (the OS flag)' : ''}', (tester) async {
        if (os) osRemoveAnimations(tester);
        await tester.pumpWidget(_app(_Harness(log: _sink()), reduce: true));
        await tester.tap(find.byType(CloudyButton));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        final shown = pose(tester);
        expect(shown['opacity'], allOf(greaterThan(0.05), lessThan(0.99)));
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        expectSamePose(pose(tester), shown, when: 'on the close frame');
        // The fade alone: no move, no scale.
        await expectPoseRun(
          tester,
          () => pose(tester),
          from: shown,
          to: const {'opacity': 0, 'dy': 0, 'scale': 1, 'scrim': 0},
          share: exitShare,
          phase: 'exit',
        );
      });
    }
  });

  group('every text tier on the panel clears 4.5:1', () {
    for (final brightness in Brightness.values) {
      final p = brightness == Brightness.dark ? cloudyMocha : cloudyLatte;
      testWidgets('tonal ${brightness.name}', (tester) async {
        for (final query in ['', 'xyz']) {
          await tester.pumpWidget(
            _app(
              _Harness(
                log: _sink(),
                open: true,
                query: query,
                key: UniqueKey(),
              ),
              brightness: brightness,
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byKey(_panel), findsOneWidget);
          final texts = paintedTexts(
            tester,
            find.byKey(_panel),
            p.surface1,
          ).toList();
          expect(texts.map((t) => t.text), contains(_placeholder));
          for (final t in texts) {
            expect(t.ratio, greaterThanOrEqualTo(4.5), reason: '$t');
          }
        }
      });

      testWidgets('glass ${brightness.name}, over white and over black', (
        tester,
      ) async {
        GlassNative(tester).install();
        for (final query in ['', 'xyz']) {
          await tester.pumpWidget(
            _app(
              _Harness(
                log: _sink(),
                open: true,
                query: query,
                key: UniqueKey(),
              ),
              brightness: brightness,
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byKey(_panel), findsOneWidget);
          for (final plate in const [Color(0xFFFFFFFF), Color(0xFF000000)]) {
            final texts = paintedTexts(
              tester,
              find.byKey(_panel),
              Color.alphaBlend(p.glassTint, plate),
              skip: {p.glassTint},
            );
            expect(texts, isNotEmpty);
            for (final t in texts) {
              expect(t.ratio, greaterThanOrEqualTo(4.5), reason: '$t');
            }
          }
        }
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
    }
  });
}
