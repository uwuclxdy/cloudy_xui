// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// One key rule for every package control: a held Enter (the keypad's
// included) or Space fires the control once per key press, and none of its
// repeats climbs to an ancestor (an app shortcut, a scroll), even once the
// press has moved focus elsewhere; a link fires on Enter only and keeps its
// Space, firing nothing. Each control is mounted alone under an ancestor
// that records every key event reaching it, and focused with one Tab.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

const _control = 'cloudy_xui/control';

const Map<String, Object?> _measured = {
  'available': true,
  'reduceTransparency': false,
  'controls': {
    'switch': {'width': 63.0, 'height': 28.0},
  },
};

/// One control under test: how to build it with its fire counter, and
/// whether it is a link (Enter only).
typedef _Case = ({
  String name,
  bool native,
  bool link,
  Widget Function(VoidCallback fire) build,
  bool focusOwn,
});

final List<_Case> _cases = [
  (
    name: 'drawn CloudyButton',
    native: false,
    link: false,
    focusOwn: false,
    build: (fire) => CloudyButton(label: 'Save', onPressed: fire),
  ),
  (
    name: 'drawn CloudyCheckbox',
    native: false,
    link: false,
    focusOwn: false,
    build: (fire) =>
        CloudyCheckbox(value: false, onChanged: (_) => fire(), label: 'Ship'),
  ),
  (
    name: 'tappable CloudyCard',
    native: false,
    link: false,
    focusOwn: false,
    build: (fire) => CloudyCard(
      onTap: fire,
      semanticLabel: 'Open',
      child: const Text('Open'),
    ),
  ),
  (
    name: "CloudyCodeBlock's copy button",
    native: false,
    link: false,
    // One Tab does not land on the copy button; focus its own node, as the
    // block's own key tests do.
    focusOwn: true,
    build: (fire) => CloudyCodeBlock(code: 'ls', onCopy: fire),
  ),
  (
    name: 'CloudyBreadcrumb link',
    native: false,
    link: true,
    focusOwn: false,
    build: (fire) => CloudyBreadcrumb(
      items: const ['Home', 'Docs', 'Page'],
      onSelected: (_) => fire(),
    ),
  ),
  (
    name: "CloudyNavRail's brand link",
    native: false,
    link: true,
    focusOwn: false,
    build: (fire) => SizedBox(
      height: 400,
      child: CloudyNavRail(
        brand: CloudyNavBrand(name: 'cloudy', onPressed: fire),
        groups: const [
          CloudyNavGroup(items: [CloudyNavItem('Overview')]),
        ],
        selectedIndex: 0,
        onSelected: (_) {},
      ),
    ),
  ),
  (
    name: "Apple's CloudyButton",
    native: true,
    link: false,
    focusOwn: false,
    build: (fire) => CloudyButton(label: 'Save', onPressed: fire),
  ),
  (
    name: "Apple's CloudyToggle",
    native: true,
    link: false,
    focusOwn: false,
    build: (fire) => CloudyToggle(
      value: false,
      onChanged: (_) => fire(),
      semanticLabel: 'Wi-Fi',
    ),
  ),
  (
    name: "Apple's CloudySegmented segment",
    native: true,
    link: false,
    focusOwn: false,
    build: (fire) => CloudySegmented(
      segments: const ['Day', 'Week'],
      selectedIndex: 0,
      onSelected: (_) => fire(),
    ),
  ),
];

const List<(String, LogicalKeyboardKey)> _keys = [
  ('Enter', LogicalKeyboardKey.enter),
  ('Numpad Enter', LogicalKeyboardKey.numpadEnter),
  ('Space', LogicalKeyboardKey.space),
];

Widget _host(Widget child, List<KeyEvent> heard) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onKeyEvent: (node, event) {
      heard.add(event);
      return KeyEventResult.ignored;
    },
    child: Center(child: child),
  ),
);

/// Holds [key]: one down, two repeats, one up. [settle] off pumps a fixed
/// half second instead, for a tree that never settles (a busy spinner).
Future<void> _hold(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  bool settle = true,
}) async {
  await tester.sendKeyDownEvent(key);
  await tester.pump();
  await tester.sendKeyRepeatEvent(key);
  await tester.pump();
  await tester.sendKeyRepeatEvent(key);
  await tester.pump();
  await tester.sendKeyUpEvent(key);
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(const Duration(milliseconds: 500));
  }
}

/// The down and repeat events for [key] that reached the ancestor.
List<KeyEvent> _climbed(List<KeyEvent> heard, LogicalKeyboardKey key) =>
    heard.where((e) => e.logicalKey == key && e is! KeyUpEvent).toList();

void main() {
  tearDown(CloudyGlassSupport.debugReset);

  for (final c in _cases) {
    final variant = c.native
        ? TargetPlatformVariant.only(TargetPlatform.iOS)
        : TargetPlatformVariant.only(TargetPlatform.android);
    for (final (label, key) in _keys) {
      final takes = !c.link || key != LogicalKeyboardKey.space;
      testWidgets(
        takes
            ? '${c.name}: a held $label fires once and no repeat '
                  'climbs'
            : '${c.name}: a held $label fires nothing and none of it climbs',
        (tester) async {
          if (c.native) {
            (GlassNative(tester)..support = _measured).install();
          }
          var fired = 0;
          final heard = <KeyEvent>[];
          await tester.pumpWidget(_host(c.build(() => fired++), heard));
          await tester.pumpAndSettle();
          if (c.native) expect(find.byType(UiKitView), findsOneWidget);
          if (c.focusOwn) {
            tester
                .widget<Focus>(
                  find.descendant(
                    of: find.byType(CloudyCodeBlock),
                    matching: find.byType(Focus),
                  ),
                )
                .focusNode!
                .requestFocus();
          } else {
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          }
          await tester.pump();
          heard.clear();
          await _hold(tester, key);
          if (takes) {
            expect(fired, 1, reason: 'one press per key press');
            expect(
              _climbed(heard, key),
              isEmpty,
              reason: 'the control swallows its own key, repeats included',
            );
          } else {
            expect(fired, 0, reason: 'a link fires on Enter only');
            expect(
              _climbed(heard, key),
              isEmpty,
              reason: 'a link keeps its Space, repeats included',
            );
            // Focus sat on the link all along: its Enter fires it.
            await tester.sendKeyEvent(LogicalKeyboardKey.enter);
            await tester.pumpAndSettle();
            expect(fired, 1);
          }
        },
        variant: variant,
      );
    }
  }

  // Apple's select asks its button to open the menu: one ask per key press.
  for (final (label, key) in _keys) {
    testWidgets("Apple's CloudySelect: a held $label asks once and no repeat "
        'climbs', (tester) async {
      final native = GlassNative(tester)..install();
      final heard = <KeyEvent>[];
      await tester.pumpWidget(
        _host(
          CloudySelect<int>(
            value: 0,
            options: const [
              CloudySelectOption(value: 0, label: 'Production'),
              CloudySelectOption(value: 1, label: 'Staging'),
            ],
            onChanged: (_) {},
            semanticLabel: 'Environment',
          ),
          heard,
        ),
      );
      await tester.pumpAndSettle();
      final id =
          (native.viewCalls
                  .lastWhere(
                    (c) =>
                        c.method == 'create' &&
                        (c.arguments as Map<Object?, Object?>)['viewType'] ==
                            _control,
                  )
                  .arguments
              as Map<Object?, Object?>)['id']!;
      final asked = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        MethodChannel('$_control/$id'),
        (call) async {
          asked.add(call.method);
          return null;
        },
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      heard.clear();
      await _hold(tester, key);
      expect(asked, ['primaryAction']);
      expect(_climbed(heard, key), isEmpty);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }

  // A press that turns its button busy, or moves focus away from it (the
  // button leaves the tree, or opens an alert), keeps that key's remaining
  // repeats: none reaches an app shortcut bound above the whole app. The
  // busy button keeps focus and refuses its own key, so the hold swallows
  // the repeats there; where focus left, the next press of the key, once it
  // is up, is the app's again.
  for (final (label, key) in _keys) {
    for (final (how, act) in <(String, _FocusMove)>[
      ('turns busy', _FocusMove.busy),
      ('leaves the tree', _FocusMove.leave),
      ('opens an alert', _FocusMove.alert),
    ]) {
      testWidgets(
        'a held $label on a button that $how fires once and no repeat '
        'reaches an app shortcut',
        (tester) async {
          var fired = 0;
          var shortcut = 0;
          await tester.pumpWidget(
            CallbackShortcuts(
              bindings: {SingleActivator(key): () => shortcut++},
              child: MaterialApp(
                theme: buildCloudyTheme(),
                home: _MovingButton(act: act, onFired: () => fired++),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          await _hold(tester, key, settle: act != _FocusMove.busy);
          expect(fired, 1, reason: 'one press per key press');
          expect(shortcut, 0, reason: "the press's repeats stay the control's");
          if (act == _FocusMove.leave) {
            // Nothing holds focus now: a fresh press is the app's.
            await tester.sendKeyEvent(key);
            await tester.pump();
            expect(shortcut, 1, reason: 'the next press is the app shortcut');
          }
        },
      );
    }
  }

  // The keys outside CloudyPress that act on Enter hold it too: the command
  // palette's run hands focus back to its opener, and a drawn select's pick
  // can move focus where the app sends it.
  for (final (label, key) in _keys.where(
    (k) => k.$2 != LogicalKeyboardKey.space,
  )) {
    testWidgets(
      "a held $label running the palette's row fires once and no repeat "
      'reaches an app shortcut',
      (tester) async {
        var ran = 0;
        var shortcut = 0;
        var open = false;
        await tester.pumpWidget(
          CallbackShortcuts(
            bindings: {SingleActivator(key): () => shortcut++},
            child: MaterialApp(
              theme: buildCloudyTheme(),
              home: Center(
                child: StatefulBuilder(
                  builder: (context, setState) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CloudyButton(
                        label: 'Open palette',
                        onPressed: () => setState(() => open = true),
                      ),
                      CloudyCommandPalette(
                        open: open,
                        onOpenChanged: (value) => setState(() => open = value),
                        query: '',
                        onQueryChanged: (_) {},
                        groups: [
                          CloudyPaletteGroup('Go', [
                            CloudyPaletteItem(
                              label: 'Settings',
                              onPressed: () => ran++,
                            ),
                          ]),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        // Opened from the keyboard, so the run hands focus back to the
        // opener.
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(open, isTrue);
        await _hold(tester, key);
        expect(ran, 1, reason: 'one run per key press');
        expect(open, isFalse, reason: 'the repeats never reopen it');
        expect(shortcut, 0, reason: "the run's repeats stay the palette's");
      },
    );

    testWidgets(
      "a held $label picking a drawn select's row that moves focus fires once "
      'and no repeat reaches an app shortcut',
      (tester) async {
        final picks = <int>[];
        var shortcut = 0;
        final elsewhere = FocusNode();
        addTearDown(elsewhere.dispose);
        await tester.pumpWidget(
          CallbackShortcuts(
            bindings: {SingleActivator(key): () => shortcut++},
            child: MaterialApp(
              theme: buildCloudyTheme(),
              home: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CloudySelect<int>(
                      value: 0,
                      options: const [
                        CloudySelectOption(value: 0, label: 'Production'),
                        CloudySelectOption(value: 1, label: 'Staging'),
                      ],
                      onChanged: (value) {
                        picks.add(value);
                        elsewhere.requestFocus();
                      },
                      semanticLabel: 'Environment',
                    ),
                    Focus(
                      focusNode: elsewhere,
                      child: const SizedBox.square(dimension: 40),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        await _hold(tester, key);
        expect(picks, [1], reason: 'one pick per key press');
        expect(elsewhere.hasPrimaryFocus, isTrue);
        expect(shortcut, 0, reason: "the pick's repeats stay the select's");
      },
    );
  }
}

enum _FocusMove { busy, leave, alert }

/// A button whose press turns it busy or moves focus off it, as [act] names.
class _MovingButton extends StatefulWidget {
  /// Constructs the button.
  // ignore: unnecessary_type_name_in_constructor
  const _MovingButton({required this.act, required this.onFired});

  final _FocusMove act;
  final VoidCallback onFired;

  @override
  State<_MovingButton> createState() => _MovingButtonState();
}

class _MovingButtonState extends State<_MovingButton> {
  bool _pressed = false;

  void _press() {
    widget.onFired();
    switch (widget.act) {
      case _FocusMove.busy:
      case _FocusMove.leave:
        setState(() => _pressed = true);
      case _FocusMove.alert:
        unawaited(
          showCloudyAlert<void>(
            context: context,
            title: 'Delete it?',
            actions: const [CloudyAlertAction(label: 'Cancel', value: null)],
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) => Center(
    child: _pressed && widget.act == _FocusMove.leave
        ? const SizedBox()
        : CloudyButton(
            label: 'Delete',
            loading: _pressed && widget.act == _FocusMove.busy,
            onPressed: _press,
          ),
  );
}
