// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyMenu's checkable rows: `CloudyMenuItem.checked` non-null makes
// a checkbox row (`.menu-item.checkbox-label`, `role="menuitemcheckbox"`
// with `aria-checked`, components.md §Filter bar's picker), and a toggle
// keeps the menu open: "Enter/Space toggle the checkbox without closing;
// outside click, Escape and Tab close it". `onToggled` hears the new state;
// `checked` stays the app's.
//
// On iOS 26+ the rows go to Apple's menu as data, a checkable row's map
// carrying `checked` (a plain row's carries none, as before); native draws
// the flip itself inside the action and reports `menuToggled {id, index,
// version, checked}` on the plugin's channel, the presentMenu reply staying
// open until the menu closes.
import 'dart:async';
import 'dart:ui' show CheckedState, SemanticsRole, Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

const ValueKey<String> _panel = ValueKey('cloudyMenuPanel');

Finder _row(String label) => find.byKey(ValueKey('cloudyMenuRow:$label'));

const _options = ['live', 'pending', 'failed'];

/// The app: it owns the open state and the ticked set.
class _Harness extends StatefulWidget {
  const new({required this.log});

  final List<String> log;

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  bool open = false;
  final Set<String> ticked = {'live'};

  /// Opens the menu as the app would, from outside its own callbacks.
  void show() => setState(() => open = true);

  /// Ticks [option] as the app would while the menu is up.
  void tick(String option) => setState(() => ticked.add(option));

  void _open(bool value) {
    widget.log.add('open:$value');
    setState(() => open = value);
  }

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topLeft,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(40, 60, 0, 0),
      child: CloudyMenu(
        open: open,
        onOpenChanged: _open,
        anchor: CloudyButton(label: 'Status', onPressed: () => _open(!open)),
        items: [
          for (final o in _options)
            CloudyMenuItem(
              label: o,
              checked: ticked.contains(o),
              onToggled: (value) {
                widget.log.add('toggle:$o:$value');
                setState(() => value ? ticked.add(o) : ticked.remove(o));
              },
            ),
          const CloudyMenuDivider(),
          CloudyMenuItem(
            label: 'Clear all',
            onPressed: () => widget.log.add('run:clear'),
          ),
        ],
      ),
    ),
  );
}

_HarnessState _state(WidgetTester tester) =>
    tester.state<_HarnessState>(find.byType(_Harness));

Future<void> _openMenu(WidgetTester tester) async {
  _state(tester).show();
  await tester.pumpAndSettle();
}

Future<List<String>> _mountDrawn(WidgetTester tester) async {
  final log = <String>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
      home: Scaffold(body: _Harness(log: log)),
    ),
  );
  await _openMenu(tester);
  return log;
}

Future<({GlassNative native, List<String> log})> _mountNative(
  WidgetTester tester,
) async {
  final native = GlassNative(tester)
    ..support = {'available': true, 'reduceTransparency': false}
    ..install();
  final log = <String>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme(),
      home: Scaffold(body: _Harness(log: log)),
    ),
  );
  await tester.pumpAndSettle();
  return (native: native, log: log);
}

Iterable<MethodCall> _calls(GlassNative native, String method) =>
    native.supportCalls.where((c) => c.method == method);

Map<Object?, Object?> _lastArgs(GlassNative native, String method) =>
    _calls(native, method).last.arguments! as Map<Object?, Object?>;

String? _focused() {
  final context = FocusManager.instance.primaryFocus?.context;
  return context?.findAncestorWidgetOfExactType<CloudyMenuItem>()?.label ??
      context?.findAncestorWidgetOfExactType<CloudyButton>()?.label;
}

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

Future<void> _nativeSends(WidgetTester tester, String method, Object? args) =>
    tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'cloudy_xui',
      const StandardMethodCodec().encodeMethodCall(MethodCall(method, args)),
      (_) {},
    );

/// The row's band: the row face's DecoratedBox.
BoxDecoration _band(WidgetTester tester, String label) {
  expect(_row(label), findsOneWidget);
  return tester
          .widget<DecoratedBox>(
            find
                .descendant(
                  of: _row(label),
                  matching: find.byType(DecoratedBox),
                )
                .first,
          )
          .decoration
      as BoxDecoration;
}

void main() {
  group('the drawn menu', () {
    testWidgets('a checkable row is a menu item checkbox mirroring checked', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _mountDrawn(tester);
      final live = tester.getSemantics(_row('live')).getSemanticsData();
      expect(live.role, SemanticsRole.menuItemCheckbox);
      expect(live.flagsCollection.isChecked, CheckedState.isTrue);
      expect(live.label, 'live');
      final pending = tester.getSemantics(_row('pending')).getSemanticsData();
      expect(pending.role, SemanticsRole.menuItemCheckbox);
      expect(pending.flagsCollection.isChecked, CheckedState.isFalse);
      // A plain row stays a menu item with no checked state.
      final clear = tester.getSemantics(_row('Clear all')).getSemanticsData();
      expect(clear.role, SemanticsRole.menuItem);
      expect(clear.flagsCollection.isChecked, CheckedState.none);
      handle.dispose();
    });

    testWidgets('a tap toggles the row and the menu stays open', (
      tester,
    ) async {
      final log = await _mountDrawn(tester);
      log.clear();
      await tester.tap(_row('pending'));
      await tester.pumpAndSettle();
      expect(log, ['toggle:pending:true']);
      expect(find.byKey(_panel), findsOneWidget);
      await tester.tap(_row('live'));
      await tester.pumpAndSettle();
      expect(log, ['toggle:pending:true', 'toggle:live:false']);
      expect(find.byKey(_panel), findsOneWidget);
      expect(_state(tester).ticked, {'pending'});
    });

    testWidgets('Space and Enter toggle the focused row and keep it focused', (
      tester,
    ) async {
      final log = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
          home: Scaffold(body: _Harness(log: log)),
        ),
      );
      await tester.pumpAndSettle();
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_focused(), 'Status');
      // ArrowDown on the anchor opens on the first row; the next walks on.
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(_focused(), 'live');
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(_focused(), 'pending');
      log.clear();
      await _key(tester, LogicalKeyboardKey.space);
      expect(log, ['toggle:pending:true']);
      expect(_focused(), 'pending');
      await _key(tester, LogicalKeyboardKey.enter);
      expect(log, ['toggle:pending:true', 'toggle:pending:false']);
      expect(find.byKey(_panel), findsOneWidget);
      expect(_focused(), 'pending');
      // Escape still closes, back to the anchor.
      await _key(tester, LogicalKeyboardKey.escape);
      expect(log, [
        'toggle:pending:true',
        'toggle:pending:false',
        'open:false',
      ]);
      expect(_focused(), 'Status');
    });

    testWidgets('a plain row in the same menu still closes', (tester) async {
      final log = await _mountDrawn(tester);
      log.clear();
      await tester.tap(_row('Clear all'));
      await tester.pumpAndSettle();
      expect(log, unorderedEquals(['open:false', 'run:clear']));
      expect(find.byKey(_panel), findsNothing);
    });

    testWidgets('a checkable row with no onToggled is inert', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
          home: Scaffold(
            body: CloudyMenu(
              open: true,
              onOpenChanged: (_) {},
              anchor: CloudyButton(label: 'Status', onPressed: () {}),
              items: const [CloudyMenuItem(label: 'live', checked: true)],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final data = tester.getSemantics(_row('live')).getSemanticsData();
      expect(data.flagsCollection.isChecked, CheckedState.isTrue);
      expect(data.flagsCollection.isEnabled, Tristate.isFalse);
      handle.dispose();
    });

    testWidgets('a touch-toggled row paints its rest fill afterwards', (
      tester,
    ) async {
      final log = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
          home: Scaffold(body: _Harness(log: log)),
        ),
      );
      await _openMenu(tester);
      log.clear();
      await tester.tap(_row('pending'));
      await tester.pumpAndSettle();
      expect(log, ['toggle:pending:true']);
      // Focus still lands on the row a pointer toggled, the band does not;
      // the web's .focus class follows every focusin on a row (ui.js).
      expect(_focused(), 'pending');
      expect(_band(tester, 'pending').color, isNull);
    });

    testWidgets('the arrow-keyed row and the hovered row paint the '
        'band', (tester) async {
      await _mountDrawn(tester);
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_focused(), 'Status');
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(_focused(), 'live');
      expect(_band(tester, 'live').color, cloudyMocha.surface2);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(_row('pending')));
      await tester.pumpAndSettle();
      // The hovered row bands beside the keyboard-focused one.
      expect(_band(tester, 'pending').color, cloudyMocha.surface2);
      expect(_band(tester, 'live').color, cloudyMocha.surface2);

      await mouse.moveTo(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(_band(tester, 'pending').color, isNull);
      expect(_band(tester, 'live').color, cloudyMocha.surface2);
    });

    testWidgets('arrow keys still move from a touch-toggled row', (
      tester,
    ) async {
      final log = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
          home: Scaffold(body: _Harness(log: log)),
        ),
      );
      await _openMenu(tester);
      await tester.tap(_row('pending'));
      await tester.pumpAndSettle();
      expect(log, ['toggle:pending:true']);
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(_focused(), 'failed');
    });
  });

  group("Apple's menu", () {
    setUp(CloudyGlassSupport.debugReset);
    tearDown(CloudyGlassSupport.debugReset);

    testWidgets('a checkable row goes as data with its checked state', (
      tester,
    ) async {
      final (:native, log: _) = await _mountNative(tester);
      native.menuReply = Completer<Object?>();
      await _openMenu(tester);
      expect(_calls(native, 'presentMenu'), hasLength(1));
      expect(find.byKey(_panel), findsNothing);
      final items = _lastArgs(native, 'presentMenu')['items']! as List<Object?>;
      Map<Object?, Object?> row(int i) => items[i]! as Map<Object?, Object?>;
      expect(row(0)['label'], 'live');
      expect(row(0)['checked'], isTrue);
      expect(row(0)['enabled'], isTrue);
      expect(row(1)['checked'], isFalse);
      expect(row(2)['checked'], isFalse);
      expect(row(3), {'divider': true});
      // A plain row's map is unchanged: no checked key.
      expect(row(4).containsKey('checked'), isFalse);
    }, variant: _iOS);

    testWidgets("native's toggle runs onToggled and the menu stays open", (
      tester,
    ) async {
      final (:native, :log) = await _mountNative(tester);
      final reply = native.menuReply = Completer<Object?>();
      await _openMenu(tester);
      log.clear();
      final id = _lastArgs(native, 'presentMenu')['id'];
      await _nativeSends(tester, 'menuToggled', {
        'id': id,
        'index': 1,
        'version': 0,
        'checked': true,
      });
      await tester.pumpAndSettle();
      expect(log, ['toggle:pending:true']);
      expect(_state(tester).open, isTrue);
      expect(_calls(native, 'dismissMenu'), isEmpty);
      // The close comes later, as the presentMenu reply.
      reply.complete();
      await tester.pumpAndSettle();
      expect(log, ['toggle:pending:true', 'open:false']);
    }, variant: _iOS);

    testWidgets('five toggles in a row each run once', (tester) async {
      final (:native, :log) = await _mountNative(tester);
      native.menuReply = Completer<Object?>();
      await _openMenu(tester);
      log.clear();
      final id = _lastArgs(native, 'presentMenu')['id'];
      // Each toggle names the version Dart last sent: the app's rebuild after
      // a toggle may send an update, and native's next toggle names it.
      var expectedTicked = {'live'};
      for (final (index, label) in [
        (0, 'live'),
        (2, 'failed'),
        (0, 'live'),
        (1, 'pending'),
        (2, 'failed'),
      ]) {
        final version = _calls(native, 'updateMenu').isEmpty
            ? 0
            : _lastArgs(native, 'updateMenu')['version'];
        final value = !expectedTicked.contains(label);
        await _nativeSends(tester, 'menuToggled', {
          'id': id,
          'index': index,
          'version': version,
          'checked': value,
        });
        await tester.pumpAndSettle();
        expectedTicked = value
            ? {...expectedTicked, label}
            : ({...expectedTicked}..remove(label));
      }
      expect(log, [
        'toggle:live:false',
        'toggle:failed:true',
        'toggle:live:true',
        'toggle:pending:true',
        'toggle:failed:false',
      ]);
      expect(_state(tester).ticked, expectedTicked);
      expect(_state(tester).open, isTrue);
    }, variant: _iOS);

    for (final (name, args)
        in <(String, Map<String, Object?> Function(Object?))>[
          (
            'another present',
            (id) => {
              'id': (id! as int) + 1,
              'index': 1,
              'version': 0,
              'checked': true,
            },
          ),
          (
            'a version never sent',
            (id) => {'id': id, 'index': 1, 'version': 5, 'checked': true},
          ),
          (
            'a plain row',
            (id) => {'id': id, 'index': 4, 'version': 0, 'checked': true},
          ),
          (
            'the divider',
            (id) => {'id': id, 'index': 3, 'version': 0, 'checked': true},
          ),
        ]) {
      testWidgets('a toggle naming $name runs nothing and keeps the menu up', (
        tester,
      ) async {
        final (:native, :log) = await _mountNative(tester);
        native.menuReply = Completer<Object?>();
        await _openMenu(tester);
        log.clear();
        final id = _lastArgs(native, 'presentMenu')['id'];
        await _nativeSends(tester, 'menuToggled', args(id));
        await tester.pumpAndSettle();
        // A malformed or stale report may be reported; it never runs a row.
        while (tester.takeException() != null) {}
        expect(log, isEmpty);
        expect(_state(tester).ticked, {'live'});
        expect(_state(tester).open, isTrue);
      }, variant: _iOS);
    }

    testWidgets('a dropped toggle on a row native already flipped resends '
        "Dart's rows at the next version", (tester) async {
      // Native draws the flip before it reports. A toggle Dart drops (it names
      // a version an update in flight has already superseded) leaves native
      // showing a check the app never took, and Dart's rows did not move, so
      // only a forced update puts native back on the app's rows.
      final (:native, :log) = await _mountNative(tester);
      native.menuReply = Completer<Object?>();
      await _openMenu(tester);
      final id = _lastArgs(native, 'presentMenu')['id'];
      // The app changes a row while the menu is up: version 1 goes out.
      _state(tester).tick('failed');
      await tester.pumpAndSettle();
      expect(_calls(native, 'updateMenu'), hasLength(1));
      expect(_lastArgs(native, 'updateMenu')['version'], 1);
      log.clear();
      // Native's toggle names version 0: Dart drops it.
      await _nativeSends(tester, 'menuToggled', {
        'id': id,
        'index': 1,
        'version': 0,
        'checked': true,
      });
      await tester.pumpAndSettle();
      while (tester.takeException() != null) {}
      expect(log, isEmpty);
      expect(_calls(native, 'updateMenu'), hasLength(2));
      final resent = _lastArgs(native, 'updateMenu');
      expect(resent['version'], 2);
      final rows = resent['items']! as List<Object?>;
      expect((rows[1]! as Map<Object?, Object?>)['checked'], isFalse);
      expect((rows[2]! as Map<Object?, Object?>)['checked'], isTrue);
    }, variant: _iOS);
  });
}
