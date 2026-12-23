// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyMenu, the web's popover menu (components.css `.popover-menu`,
// `.menu-item`, overlays.md §Popover / menu, ui.js `initPopovers`): placed 4px
// under its anchor on the start edge, at least 180 wide, flipped up with no
// room below; the WAI-ARIA menu-button keys with real focus in the rows; the
// focused row's band and inset ring; motion, semantics, the touch floor and
// every text tier on the panel. On iOS 26+ it is Apple's menu
// (native_menu_test.dart), so the panel never wears glass.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/bar_item.dart';
import 'package:cloudy_xui/src/menu.dart' show debugCloudyMenuHistory;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show RenderParagraph;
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

const ValueKey<String> _panel = ValueKey('cloudyMenuPanel');

Finder _row(String label) => find.byKey(ValueKey('cloudyMenuRow:$label'));

/// The app: the open state is its own, a button before and after the menu.
class _Harness extends StatefulWidget {
  const new({
    required this.log,
    super.key,
    this.open = false,
    this.bottom = false,
    this.items,
  });

  final List<String> log;
  final bool open;

  /// Puts the anchor at the window's bottom edge.
  final bool bottom;

  /// Replaces the sample rows.
  final List<CloudyMenuEntry>? items;

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  late bool _open = widget.open;

  void _set(bool open) {
    widget.log.add('open:$open');
    setState(() => _open = open);
  }

  @override
  Widget build(BuildContext context) {
    final menu = CloudyMenu(
      open: _open,
      onOpenChanged: _set,
      anchor: CloudyButton(label: 'Actions', onPressed: () => _set(!_open)),
      items:
          widget.items ??
          [
            CloudyMenuItem(
              label: 'Rename',
              icon: CloudyIcons.edit,
              onPressed: () => widget.log.add('run:rename'),
            ),
            CloudyMenuItem(
              label: 'Duplicate',
              icon: CloudyIcons.copy,
              onPressed: () => widget.log.add('run:duplicate'),
            ),
            const CloudyMenuDivider(),
            CloudyMenuItem(
              label: 'Delete',
              icon: CloudyIcons.trash,
              danger: true,
              onPressed: () => widget.log.add('run:delete'),
            ),
            const CloudyMenuItem(label: 'Archive'),
          ],
    );
    return Align(
      alignment: widget.bottom ? Alignment.bottomLeft : Alignment.topLeft,
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            CloudyButton(label: 'Before', onPressed: () {}),
            menu,
            CloudyButton(label: 'After', onPressed: () {}),
          ],
        ),
      ),
    );
  }
}

/// The app's menu with a [CloudyTooltip] on its anchor, or around the whole
/// menu when [around].
class _TipHarness extends StatefulWidget {
  const new({required this.log, required this.around});

  final List<String> log;
  final bool around;

  @override
  State<_TipHarness> createState() => _TipHarnessState();
}

class _TipHarnessState extends State<_TipHarness> {
  bool _open = false;

  void _set(bool open) {
    widget.log.add('open:$open');
    setState(() => _open = open);
  }

  @override
  Widget build(BuildContext context) {
    final button = CloudyButton(
      label: 'Actions',
      onPressed: () => _set(!_open),
    );
    Widget tip(Widget child) =>
        CloudyTooltip(message: 'More actions', child: child);
    final menu = CloudyMenu(
      open: _open,
      onOpenChanged: _set,
      anchor: widget.around ? button : tip(button),
      items: [CloudyMenuItem(label: 'Rename', onPressed: () {})],
    );
    return Align(
      alignment: Alignment.topLeft,
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: widget.around ? tip(menu) : menu,
      ),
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
    home: Scaffold(body: child),
  );
}

void _window(WidgetTester tester, [Size size = const Size(800, 600)]) {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  addTearDown(tester.view.reset);
}

/// The label of whatever control holds primary focus.
String? _focused() {
  final context = FocusManager.instance.primaryFocus?.context;
  return context?.findAncestorWidgetOfExactType<CloudyMenuItem>()?.label ??
      context?.findAncestorWidgetOfExactType<CloudyButton>()?.label;
}

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

/// Tabs onto the anchor (Before, then Actions).
Future<void> _focusAnchor(WidgetTester tester) async {
  await _key(tester, LogicalKeyboardKey.tab);
  await _key(tester, LogicalKeyboardKey.tab);
  expect(_focused(), 'Actions');
}

Future<void> _pump(WidgetTester tester, Widget app) async {
  _window(tester);
  await tester.pumpWidget(app);
  await tester.pumpAndSettle();
}

/// A fresh log for a test that reads none of it.
List<String> _sink() => <String>[];

/// Stands in for the glyph renderer, which runs on the real clock, so
/// Apple's menu can take the rows' icons.
void _stubGlyphs() {
  debugCloudyGlyphRenderer = (icon) async => Uint8List.fromList([icon.index]);
  addTearDown(() {
    debugCloudyGlyphRenderer = null;
    debugCloudyGlyphsReset();
  });
}

/// Every [method] call the plugin's channel heard.
Iterable<MethodCall> _calls(GlassNative native, String method) =>
    native.supportCalls.where((c) => c.method == method);

/// The arguments of the one [method] call the plugin's channel heard.
Map<Object?, Object?> _args(GlassNative native, String method) =>
    _calls(native, method).single.arguments! as Map<Object?, Object?>;

const ValueKey<String> _liveAnchor = ValueKey('liveAnchor');

/// An app whose open state, Delete row and anchor scale it drives from
/// outside.
class _LiveHarness extends StatelessWidget {
  const new({
    required this.open,
    required this.deleteEnabled,
    required this.log,
    this.scale = 1,
    this.tick,
  });

  final ValueNotifier<bool> open;
  final ValueNotifier<bool> deleteEnabled;
  final List<String> log;
  final double scale;

  /// Counts into the Rename row's label, as a live value would.
  final ValueNotifier<int>? tick;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([open, deleteEnabled, ?tick]),
    builder: (context, _) => Align(
      alignment: Alignment.topLeft,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(40, 60, 0, 0),
        child: Transform.scale(
          scale: scale,
          alignment: Alignment.topLeft,
          child: CloudyMenu(
            open: open.value,
            onOpenChanged: (value) {
              log.add('open:$value');
              open.value = value;
            },
            anchor: CloudyButton(
              key: _liveAnchor,
              label: 'Actions',
              onPressed: () => open.value = !open.value,
            ),
            items: [
              CloudyMenuItem(
                label: switch (tick) {
                  final tick? => 'Rename ${tick.value}',
                  null => 'Rename',
                },
                onPressed: () => log.add('run:rename'),
              ),
              const CloudyMenuDivider(),
              CloudyMenuItem(
                label: 'Delete',
                danger: true,
                onPressed: deleteEnabled.value
                    ? () => log.add('run:delete')
                    : null,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Mounts [_LiveHarness] on iOS 26+ with the fake native side.
Future<
  ({
    GlassNative native,
    ValueNotifier<bool> open,
    ValueNotifier<bool> deleteEnabled,
    List<String> log,
  })
>
_mountLive(
  WidgetTester tester, {
  double scale = 1,
  ValueNotifier<int>? tick,
}) async {
  final native = GlassNative(tester)..install();
  final open = ValueNotifier(false);
  final deleteEnabled = ValueNotifier(true);
  addTearDown(open.dispose);
  addTearDown(deleteEnabled.dispose);
  final log = <String>[];
  await tester.pumpWidget(
    _app(
      _LiveHarness(
        open: open,
        deleteEnabled: deleteEnabled,
        log: log,
        scale: scale,
        tick: tick,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (native: native, open: open, deleteEnabled: deleteEnabled, log: log);
}

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  group('placement', () {
    testWidgets('4px under the anchor on its start edge, 180 wide at least', (
      tester,
    ) async {
      await _pump(tester, _app(_Harness(log: _sink(), open: true)));
      expect(find.byKey(_panel), findsOneWidget);
      final anchor = tester.getRect(
        find.widgetWithText(CloudyButton, 'Actions'),
      );
      final panel = tester.getRect(find.byKey(_panel));
      expect(panel.top, anchor.bottom + 4);
      expect(panel.left, anchor.left);
      expect(panel.width, 180);
    });

    testWidgets('with no room below it flips up, 4px over the anchor', (
      tester,
    ) async {
      await _pump(
        tester,
        _app(_Harness(log: _sink(), open: true, bottom: true)),
      );
      expect(find.byKey(_panel), findsOneWidget);
      final anchor = tester.getRect(
        find.widgetWithText(CloudyButton, 'Actions'),
      );
      final panel = tester.getRect(find.byKey(_panel));
      expect(panel.bottom, anchor.top - 4);
      expect(panel.left, anchor.left);
    });
  });

  group('keys from the anchor', () {
    for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.space]) {
      testWidgets('${key.keyLabel} opens on the first row', (tester) async {
        final log = <String>[];
        await _pump(tester, _app(_Harness(log: log)));
        await _focusAnchor(tester);
        await _key(tester, key);
        expect(log, ['open:true']);
        expect(_focused(), 'Rename');
      });
    }

    testWidgets('ArrowDown opens on the first row, ArrowUp on the last', (
      tester,
    ) async {
      final log = <String>[];
      await _pump(tester, _app(_Harness(log: log)));
      await _focusAnchor(tester);
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(_focused(), 'Rename');
      await _key(tester, LogicalKeyboardKey.escape);
      expect(_focused(), 'Actions');
      await _key(tester, LogicalKeyboardKey.arrowUp);
      // The disabled Archive is skipped, as the walk skips it.
      expect(_focused(), 'Delete');
      expect(log, ['open:true', 'open:false', 'open:true']);
    });

    testWidgets('a pointer open leaves focus on the anchor; ArrowDown enters', (
      tester,
    ) async {
      final log = <String>[];
      await _pump(tester, _app(_Harness(log: log)));
      await _focusAnchor(tester);
      await tester.tap(find.widgetWithText(CloudyButton, 'Actions'));
      await tester.pumpAndSettle();
      expect(log, ['open:true']);
      expect(find.byKey(_panel), findsOneWidget);
      expect(_focused(), 'Actions');
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(_focused(), 'Rename');
    });

    testWidgets('an empty menu opens and closes without error, keys inert', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final log = <String>[];
      await _pump(tester, _app(_Harness(log: log, items: const [])));
      await _focusAnchor(tester);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(log, ['open:true']);
      expect(find.byKey(_panel), findsOneWidget);
      for (final key in [
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.arrowUp,
        LogicalKeyboardKey.home,
        LogicalKeyboardKey.end,
      ]) {
        await _key(tester, key);
        expect(_focused(), 'Actions', reason: key.keyLabel);
      }
      expect(log, ['open:true']);
      expect(tester.takeException(), isNull);
      await _key(tester, LogicalKeyboardKey.escape);
      expect(log, ['open:true', 'open:false']);
      expect(find.byKey(_panel), findsNothing);
      // Closed, an arrow opens it with no row to land on.
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(log, ['open:true', 'open:false', 'open:true']);
      expect(_focused(), 'Actions');
      expect(tester.takeException(), isNull);
      handle.dispose();
    });

    testWidgets(
      'a reopen mid-exit stays open, mounted once, on the first row',
      (tester) async {
        final log = <String>[];
        await _pump(tester, _app(_Harness(log: log)));
        await _focusAnchor(tester);
        await _key(tester, LogicalKeyboardKey.enter);
        expect(_focused(), 'Rename');
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        await tester.pump(CloudyMotion.outNear ~/ 2);
        final opacity = find.byKey(const ValueKey('cloudyPanelOpacity'));
        expect(tester.widget<Opacity>(opacity).opacity, lessThan(1));
        expect(_focused(), 'Actions');
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        // A zero-length frame: settling's first 100ms would finish the exit
        // before the reopen lands.
        await tester.pump();
        await tester.pumpAndSettle();
        expect(log, ['open:true', 'open:false', 'open:true']);
        expect(find.byKey(_panel), findsOneWidget);
        expect(find.byType(CloudyPopover), findsOneWidget);
        expect(tester.widget<Opacity>(opacity).opacity, 1);
        expect(_focused(), 'Rename');
      },
    );
  });

  group('keys in the rows', () {
    testWidgets('arrows walk and wrap past the divider and the disabled row, '
        'Home and End jump', (tester) async {
      await _pump(tester, _app(_Harness(log: _sink())));
      await _focusAnchor(tester);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(_focused(), 'Rename');
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(_focused(), 'Duplicate');
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(_focused(), 'Delete');
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(_focused(), 'Rename');
      await _key(tester, LogicalKeyboardKey.arrowUp);
      expect(_focused(), 'Delete');
      await _key(tester, LogicalKeyboardKey.home);
      expect(_focused(), 'Rename');
      await _key(tester, LogicalKeyboardKey.end);
      expect(_focused(), 'Delete');
    });

    for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.space]) {
      testWidgets('${key.keyLabel} fires the row once, closes, focus back', (
        tester,
      ) async {
        final log = <String>[];
        await _pump(tester, _app(_Harness(log: log)));
        await _focusAnchor(tester);
        await _key(tester, LogicalKeyboardKey.arrowDown);
        await _key(tester, LogicalKeyboardKey.arrowDown);
        await _key(tester, key);
        expect(log, ['open:true', 'open:false', 'run:duplicate']);
        expect(find.byKey(_panel), findsNothing);
        expect(_focused(), 'Actions');
      });
    }

    testWidgets('Escape closes and returns focus to the anchor', (
      tester,
    ) async {
      final log = <String>[];
      await _pump(tester, _app(_Harness(log: log)));
      await _focusAnchor(tester);
      await _key(tester, LogicalKeyboardKey.arrowDown);
      await _key(tester, LogicalKeyboardKey.escape);
      expect(log, ['open:true', 'open:false']);
      expect(find.byKey(_panel), findsNothing);
      expect(_focused(), 'Actions');
    });

    testWidgets('Tab closes and moves on, Shift+Tab closes and moves back', (
      tester,
    ) async {
      final log = <String>[];
      await _pump(tester, _app(_Harness(log: log)));
      await _focusAnchor(tester);
      await _key(tester, LogicalKeyboardKey.arrowDown);
      await _key(tester, LogicalKeyboardKey.tab);
      expect(log, ['open:true', 'open:false']);
      expect(find.byKey(_panel), findsNothing);
      expect(_focused(), 'After');

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await _key(tester, LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(_focused(), 'Actions');
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(_focused(), 'Rename');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await _key(tester, LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(log, ['open:true', 'open:false', 'open:true', 'open:false']);
      expect(_focused(), 'Before');
      expect(find.byKey(_panel), findsNothing);
    });
  });

  group('pointer', () {
    testWidgets('a tap on a row fires it and closes; a disabled row does not', (
      tester,
    ) async {
      final log = <String>[];
      await _pump(tester, _app(_Harness(log: log, open: true)));
      expect(_row('Archive'), findsOneWidget);
      await tester.tap(_row('Archive'));
      await tester.pumpAndSettle();
      expect(log, isEmpty);
      await tester.tap(_row('Delete'));
      await tester.pumpAndSettle();
      expect(log, ['open:false', 'run:delete']);
      expect(find.byKey(_panel), findsNothing);
    });

    testWidgets('a tap outside closes; focus in the rows goes to the anchor', (
      tester,
    ) async {
      final log = <String>[];
      await _pump(tester, _app(_Harness(log: log)));
      await _focusAnchor(tester);
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(_focused(), 'Rename');
      await tester.tapAt(const Offset(700, 500));
      await tester.pumpAndSettle();
      expect(log, ['open:true', 'open:false']);
      expect(_focused(), 'Actions');
    });
  });

  group('the row costume', () {
    const p = cloudyMocha;

    BoxDecoration band(WidgetTester tester, String label) {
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

    Color text(WidgetTester tester, String label) => tester
        .renderObject<RenderParagraph>(
          find.descendant(of: _row(label), matching: find.text(label)),
        )
        .text
        .style!
        .color!;

    testWidgets('rest: text-2 on the panel, danger, disabled, r1 rows', (
      tester,
    ) async {
      await _pump(
        tester,
        _app(
          _Harness(log: _sink(), open: true),
          platform: TargetPlatform.macOS,
        ),
      );
      expect(band(tester, 'Rename').color, isNull);
      // `--r-1` 12 between rows; the first row's top and the last row's
      // bottom at `--r-2` less the 4px gutter, 20 - 4 = 16.
      expect(
        band(tester, 'Rename').borderRadius,
        const BorderRadius.vertical(
          top: Radius.circular(16),
          bottom: Radius.circular(12),
        ),
      );
      expect(band(tester, 'Duplicate').borderRadius, BorderRadius.circular(12));
      expect(
        band(tester, 'Archive').borderRadius,
        const BorderRadius.vertical(
          top: Radius.circular(12),
          bottom: Radius.circular(16),
        ),
      );
      expect(text(tester, 'Rename'), p.text2);
      expect(text(tester, 'Delete'), p.danger);
      expect(text(tester, 'Archive'), p.textDisabled);
      // The 4px gutter, the 2px lane, 8px / 10px padding, a 1px divider.
      final panel = tester.getRect(find.byKey(_panel));
      final rename = tester.getRect(_row('Rename'));
      final duplicate = tester.getRect(_row('Duplicate'));
      expect(rename.left - panel.left, 4);
      expect(rename.top - panel.top, 4);
      expect(duplicate.top - rename.bottom, 2);
      expect(
        tester.getRect(_row('Delete')).top - duplicate.bottom,
        2 + 1 + 1 + 1 + 2,
      );
    });

    testWidgets('a keyboard-focused row: the hover band plus the inset ring', (
      tester,
    ) async {
      await _pump(
        tester,
        _app(_Harness(log: _sink()), platform: TargetPlatform.macOS),
      );
      await _focusAnchor(tester);
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(band(tester, 'Rename').color, p.surface2);
      expect(text(tester, 'Rename'), p.text);
      final size = tester.getSize(_row('Rename'));
      // The first row: 16 on top where it meets the panel's corners, 12
      // below; the ring traces both.
      final outer = RRect.fromRectAndCorners(
        Offset.zero & size,
        topLeft: const Radius.circular(16),
        topRight: const Radius.circular(16),
        bottomLeft: const Radius.circular(12),
        bottomRight: const Radius.circular(12),
      );
      expect(
        tester.renderObject(_row('Rename')),
        // the ring over the band, as the web's outline paints over its box
        paints
          ..rrect(rrect: outer, color: p.surface2)
          ..drrect(outer: outer, inner: outer.deflate(2), color: p.accent),
      );
      await _key(tester, LogicalKeyboardKey.arrowDown);
      final middle = RRect.fromRectAndRadius(
        Offset.zero & tester.getSize(_row('Duplicate')),
        const Radius.circular(12),
      );
      expect(
        tester.renderObject(_row('Duplicate')),
        paints
          ..rrect(rrect: middle, color: p.surface2)
          ..drrect(outer: middle, inner: middle.deflate(2), color: p.accent),
      );
      await _key(tester, LogicalKeyboardKey.arrowUp);
      expect(band(tester, 'Duplicate').color, isNull);

      await _key(tester, LogicalKeyboardKey.end);
      // The danger row keeps its own tint, never the neutral band.
      expect(band(tester, 'Delete').color, p.danger.withValues(alpha: 0.10));
      expect(text(tester, 'Delete'), p.dangerText);
    });

    testWidgets('a pointer hover paints the band without the ring', (
      tester,
    ) async {
      await _pump(
        tester,
        _app(
          _Harness(log: _sink(), open: true),
          platform: TargetPlatform.macOS,
        ),
      );
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      expect(_row('Duplicate'), findsOneWidget);
      await mouse.moveTo(tester.getCenter(_row('Duplicate')));
      await tester.pumpAndSettle();
      expect(band(tester, 'Duplicate').color, p.surface2);
      expect(text(tester, 'Duplicate'), p.text);
      await mouse.moveTo(tester.getCenter(_row('Archive')));
      await tester.pumpAndSettle();
      expect(band(tester, 'Archive').color, isNull);
    });
  });

  group('surface', () {
    testWidgets('semantics: a menu of menu items, the disabled one disabled', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, _app(_Harness(log: _sink(), open: true)));
      expect(find.byKey(_panel), findsOneWidget);
      expect(
        tester.getSemantics(find.byKey(_panel)).getSemanticsData().role,
        SemanticsRole.menu,
      );
      for (final label in ['Rename', 'Duplicate', 'Delete']) {
        final node = tester.getSemantics(find.bySemanticsLabel(label));
        expect(node.getSemanticsData().role, SemanticsRole.menuItem);
        expect(node, isSemantics(isEnabled: true, hasTapAction: true));
      }
      final archive = tester.getSemantics(find.bySemanticsLabel('Archive'));
      expect(archive.getSemanticsData().role, SemanticsRole.menuItem);
      expect(archive, isSemantics(isEnabled: false, hasTapAction: false));
      handle.dispose();
    });

    testWidgets('the anchor reads collapsed closed, expanded open', (
      tester,
    ) async {
      // The web's menu button flips `aria-expanded` on open and on close
      // (ui.js initPopovers); the anchor's one node carries it.
      final handle = tester.ensureSemantics();
      final log = <String>[];
      await _pump(tester, _app(_Harness(log: log)));
      final anchor = find.widgetWithText(CloudyButton, 'Actions');
      Matcher reads({required bool expanded}) => isSemantics(
        label: 'Actions',
        isButton: true,
        hasTapAction: true,
        hasExpandedState: true,
        isExpanded: expanded,
      );
      expect(tester.getSemantics(anchor), reads(expanded: false));
      await tester.tap(anchor);
      await tester.pumpAndSettle();
      expect(log, ['open:true']);
      expect(tester.getSemantics(anchor), reads(expanded: true));
      await tester.tap(anchor);
      await tester.pump();
      expect(log, ['open:true', 'open:false']);
      // Collapsed from the close on, while the panel is still leaving.
      expect(find.byKey(_panel), findsOneWidget);
      expect(tester.getSemantics(anchor), reads(expanded: false));
      handle.dispose();
    });

    testWidgets('a small anchor draws 36, its ring 44 on iOS and 48 on '
        'Android', (tester) async {
      // The anchor's node is the merged one, so it takes the control's ring
      // as its rect, as CloudyTooltip's does.
      final handle = tester.ensureSemantics();
      for (final (platform, guideline) in [
        (TargetPlatform.iOS, iOSTapTargetGuideline),
        (TargetPlatform.android, androidTapTargetGuideline),
      ]) {
        await tester.pumpWidget(
          routedApp(
            platform,
            CloudyMenu(
              key: UniqueKey(),
              open: false,
              onOpenChanged: (_) {},
              anchor: CloudyButton(
                label: 'More',
                size: CloudyButtonSize.sm,
                onPressed: () {},
              ),
              items: [CloudyMenuItem(label: 'Rename', onPressed: () {})],
            ),
          ),
        );
        await tester.pumpAndSettle();
        final anchor = find.widgetWithText(CloudyButton, 'More');
        expect(tester.getSize(anchor).height, 36, reason: '$platform');
        expect(
          tester.getSemantics(anchor),
          isSemantics(label: 'More', hasExpandedState: true),
        );
        await expectLater(tester, meetsGuideline(guideline));
      }
      handle.dispose();
    });

    testWidgets('an anchor holding two controls fails loudly in debug', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          CloudyMenu(
            open: false,
            onOpenChanged: (_) {},
            anchor: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CloudyButton(label: 'Alpha', onPressed: () {}),
                CloudyButton(label: 'Beta', onPressed: () {}),
              ],
            ),
            items: [CloudyMenuItem(label: 'Rename', onPressed: () {})],
          ),
        ),
      );
      final error = tester.takeException();
      expect(error, isA<FlutterError>());
      expect(
        (error as FlutterError).message,
        'CloudyMenu takes exactly one anchor control.\n'
        'Its anchor holds 2 controls, which would merge into one node under '
        'one expanded state.\n'
        'Pass one control as the anchor; put any others beside the menu.',
      );
      handle.dispose();
    });

    // A tooltip's node merges its button too, so the tooltip and the button
    // under it are one control, wherever the tooltip sits.
    for (final around in [false, true]) {
      testWidgets(
        around
            ? 'a tooltip around the menu: one node, the tip and the state'
            : 'a tooltip on the anchor: one node, the tip and the state',
        (tester) async {
          final handle = tester.ensureSemantics();
          final log = <String>[];
          await _pump(tester, _app(_TipHarness(log: log, around: around)));
          expect(tester.takeException(), isNull);
          final anchor = find.widgetWithText(CloudyButton, 'Actions');
          Matcher reads({required bool expanded}) => isSemantics(
            label: 'Actions',
            tooltip: 'More actions',
            hasTapAction: true,
            hasExpandedState: true,
            isExpanded: expanded,
          );
          expect(tester.getSemantics(anchor), reads(expanded: false));
          await tester.tap(anchor);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(log, ['open:true']);
          expect(tester.getSemantics(anchor), reads(expanded: true));
          handle.dispose();
        },
      );
    }

    testWidgets('two tooltip-wrapped controls as the anchor still fail', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          CloudyMenu(
            open: false,
            onOpenChanged: (_) {},
            anchor: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final label in ['Alpha', 'Beta'])
                  CloudyTooltip(
                    message: label,
                    child: CloudyButton(label: label, onPressed: () {}),
                  ),
              ],
            ),
            items: [CloudyMenuItem(label: 'Rename', onPressed: () {})],
          ),
        ),
      );
      final error = tester.takeException();
      expect(error, isA<FlutterError>());
      expect(
        (error as FlutterError).message,
        'CloudyMenu takes exactly one anchor control.\n'
        'Its anchor holds 2 controls, which would merge into one node under '
        'one expanded state.\n'
        'Pass one control as the anchor; put any others beside the menu.',
      );
      handle.dispose();
    });

    testWidgets('rows draw 40 on touch, their rings both tap guidelines', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      _window(tester);
      for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
        await tester.pumpWidget(
          routedApp(
            platform,
            SizedBox(
              width: 800,
              height: 600,
              child: _Harness(log: _sink(), open: true, key: UniqueKey()),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(_panel), findsOneWidget);
        for (final label in ['Rename', 'Duplicate', 'Delete', 'Archive']) {
          expect(tester.getSize(_row(label)).height, 40, reason: label);
        }
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        if (platform == TargetPlatform.android) {
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        }
      }
      handle.dispose();
    });

    testWidgets(
      'iOS glass: a menu mounted open before the probe answers hands the open '
      "to Apple's menu, the panel gone",
      (tester) async {
        _stubGlyphs();
        final native = GlassNative(tester)..install();
        await _pump(tester, _app(_Harness(log: _sink(), open: true)));
        expect(_calls(native, 'presentMenu'), hasLength(1));
        expect(find.byKey(_panel), findsNothing);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      "iOS glass: the anchor's keys open and close Apple's menu, a pick from "
      'an earlier open runs nothing, and a pick hands focus back to the anchor',
      (tester) async {
        _stubGlyphs();
        final native = GlassNative(tester)..install();
        final log = <String>[];
        await _pump(tester, _app(_Harness(log: log)));
        await _focusAnchor(tester);
        final first = native.menuReply = Completer<Object?>();
        await _key(tester, LogicalKeyboardKey.arrowDown);
        await _key(tester, LogicalKeyboardKey.escape);
        expect(_calls(native, 'dismissMenu'), hasLength(1));
        final second = native.menuReply = Completer<Object?>();
        await _key(tester, LogicalKeyboardKey.space);
        expect(_calls(native, 'presentMenu'), hasLength(2));
        first.complete({'index': 1, 'version': 0});
        await tester.pumpAndSettle();
        expect(log, ['open:true', 'open:false', 'open:true']);
        FocusManager.instance.primaryFocus!.unfocus();
        await tester.pumpAndSettle();
        second.complete({'index': 0, 'version': 0});
        await tester.pumpAndSettle();
        expect(log, [
          'open:true',
          'open:false',
          'open:true',
          'open:false',
          'run:rename',
        ]);
        expect(_focused(), 'Actions');
        expect(_calls(native, 'dismissMenu'), hasLength(1));
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    // A row's own throw is the app's error: it arrives on the present's
    // reply, outside any gesture, so the menu reports it once, as a gesture
    // recognizer reports a throwing onTap, and still closes.
    testWidgets(
      "iOS glass: a row picked in Apple's menu whose onPressed throws is "
      'reported once, naming the pick, and the menu closes',
      (tester) async {
        _stubGlyphs();
        final native = GlassNative(tester)..install();
        final log = <String>[];
        final error = StateError('rename failed');
        final reply = native.menuReply = Completer<Object?>();
        await _pump(
          tester,
          _app(
            _Harness(
              log: log,
              open: true,
              items: [
                CloudyMenuItem(label: 'Rename', onPressed: () => throw error),
              ],
            ),
          ),
        );
        expect(_calls(native, 'presentMenu'), hasLength(1));
        final reported = <FlutterErrorDetails>[];
        final previous = FlutterError.onError;
        FlutterError.onError = reported.add;
        reply.complete({'index': 0, 'version': 0});
        await tester.pumpAndSettle();
        FlutterError.onError = previous;
        expect(reported, hasLength(1));
        expect(reported.single.exception, same(error));
        expect(reported.single.library, 'cloudy_xui');
        expect(
          reported.single.context.toString(),
          "while running the row picked in Apple's menu",
        );
        expect(log, ['open:false']);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      "iOS glass: unmounting the menu dismisses Apple's, and its late pick "
      'runs nothing',
      (tester) async {
        _stubGlyphs();
        final native = GlassNative(tester)..install();
        final log = <String>[];
        final reply = native.menuReply = Completer<Object?>();
        await _pump(tester, _app(_Harness(log: log, open: true)));
        expect(_calls(native, 'presentMenu'), hasLength(1));
        await tester.pumpWidget(_app(const SizedBox.shrink()));
        expect(_calls(native, 'dismissMenu'), hasLength(1));
        reply.complete({'index': 0, 'version': 0});
        await tester.pumpAndSettle();
        expect(log, isEmpty);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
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

    for (final bottom in [false, true]) {
      testWidgets(
        bottom
            ? 'flipped up: rises in from 4px below, sinks out to it'
            : 'popover-in from 4px up at 0.98 on the start-top, popover-out',
        (tester) async {
          final log = <String>[];
          await _pump(
            tester,
            _app(
              _Harness(log: log, bottom: bottom),
              platform: TargetPlatform.macOS,
            ),
          );
          await tester.tap(find.widgetWithText(CloudyButton, 'Actions'));
          await tester.pump();
          await tester.pump();
          await tester.pump(CloudyMotion.near ~/ 2);
          final e = CloudyMotion.easeOut.transform(0.5);
          final dy = bottom ? 4.0 : -4.0;
          expect(opacity(tester), closeTo(e, 0.03));
          expect(
            translate(tester).transform.getTranslation().y,
            closeTo(dy * (1 - e), 0.1),
          );
          expect(
            scale(tester).transform.storage[0],
            closeTo(0.98 + 0.02 * e, 1e-3),
          );
          expect(
            scale(tester).alignment,
            bottom
                ? AlignmentDirectional.bottomStart
                : AlignmentDirectional.topStart,
          );
          await tester.pumpAndSettle();
          await tester.tap(find.widgetWithText(CloudyButton, 'Actions'));
          await tester.pump();
          await tester.pump(
            CloudyMotion.outNear - const Duration(milliseconds: 1),
          );
          expect(opacity(tester), closeTo(0, 0.02));
          expect(
            translate(tester).transform.getTranslation().y,
            closeTo(dy, 0.1),
          );
          expect(
            scale(tester).transform.storage[0],
            closeTo(bottom ? 0.99 : 0.98, 1e-3),
          );
          await tester.pumpAndSettle();
          expect(find.byKey(_panel), findsNothing);
        },
      );
    }

    testWidgets('android: the open moves on the fast spring and fades over '
        'dur-near; the close keeps the web exit', (tester) async {
      await _pump(
        tester,
        _app(_Harness(log: _sink()), platform: TargetPlatform.android),
      );
      await tester.tap(find.widgetWithText(CloudyButton, 'Actions'));
      await tester.pump();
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
      await tester.tap(find.widgetWithText(CloudyButton, 'Actions'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 54));
      // Half the 108ms exit on the web's standard ease, no spring.
      final e = webStandard.transform(0.5);
      expect(opacity(tester), closeTo(1 - e, 1e-6));
      expect(
        translate(tester).transform.getTranslation().y,
        closeTo(-4 * e, 1e-6),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(_panel), findsNothing);
    });

    for (final os in [false, true]) {
      testWidgets('reduced motion keeps the fade and drops the move'
          '${os ? ' (the OS flag)' : ''}', (tester) async {
        if (os) osRemoveAnimations(tester);
        await _pump(tester, _app(_Harness(log: _sink()), reduce: true));
        await tester.tap(find.widgetWithText(CloudyButton, 'Actions'));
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
    };

    // The anchor toggles the app's open state.
    Future<void> toggle(WidgetTester tester) async {
      await tester.tap(find.widgetWithText(CloudyButton, 'Actions'));
      await tester.pump();
      await tester.pump();
    }

    for (final platform in [TargetPlatform.macOS, TargetPlatform.android]) {
      testWidgets('a close 60ms into the entrance leaves from the pose on '
          'screen (${platform.name})', (tester) async {
        await _pump(tester, _app(_Harness(log: _sink()), platform: platform));
        await toggle(tester);
        await tester.pump(const Duration(milliseconds: 60));
        final shown = pose(tester);
        expect(shown['opacity'], allOf(greaterThan(0.05), lessThan(0.99)));
        await toggle(tester);
        expectSamePose(pose(tester), shown, when: 'on the close frame');
        // popover-out: 4px up at 0.98.
        await expectPoseRun(
          tester,
          () => pose(tester),
          from: shown,
          to: const {'opacity': 0, 'dy': -4, 'scale': 0.98},
          share: exitShare,
          phase: 'exit',
        );
        expect(find.byKey(_panel), findsOneWidget);
        await tester.pumpAndSettle();
        expect(find.byKey(_panel), findsNothing);
      });

      testWidgets('a reopen 50ms into the exit carries on from the pose on '
          'screen (${platform.name})', (tester) async {
        await _pump(tester, _app(_Harness(log: _sink()), platform: platform));
        await toggle(tester);
        await tester.pumpAndSettle();
        final rest = pose(tester);
        await toggle(tester);
        await tester.pump(const Duration(milliseconds: 50));
        final shown = pose(tester);
        expect(shown['opacity'], allOf(greaterThan(0.05), lessThan(0.99)));
        await toggle(tester);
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
  });

  group('every text tier on the panel', () {
    for (final brightness in Brightness.values) {
      final p = brightness == Brightness.dark ? cloudyMocha : cloudyLatte;
      void check(List<PaintedText> texts) {
        expect(texts, hasLength(4));
        for (final t in texts) {
          // The disabled label takes the 3:1 graphics floor (the web's
          // --text-disabled); every other text the 4.5:1 one.
          expect(
            t.ratio,
            greaterThanOrEqualTo(t.text == 'Archive' ? 3 : 4.5),
            reason: '$t',
          );
        }
      }

      for (final focus in ['', 'Rename', 'Delete']) {
        final on = focus.isEmpty ? 'none' : focus;
        testWidgets('tonal ${brightness.name}, focus on $on', (tester) async {
          await _pump(
            tester,
            _app(
              _Harness(log: _sink(), open: focus.isEmpty),
              brightness: brightness,
              platform: TargetPlatform.macOS,
            ),
          );
          if (focus.isNotEmpty) {
            await _focusAnchor(tester);
            await _key(
              tester,
              focus == 'Delete'
                  ? LogicalKeyboardKey.arrowUp
                  : LogicalKeyboardKey.arrowDown,
            );
          }
          expect(find.byKey(_panel), findsOneWidget);
          check(paintedTexts(tester, find.byKey(_panel), p.surface1));
        });
      }
    }
  });

  group("Apple's menu (iOS 26+)", () {
    final iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

    testWidgets(
      "a row the app disables while Apple's menu is up never runs: Apple's "
      'menu gets the live rows, and a pick of the rows before closes quietly',
      (tester) async {
        final (:native, :open, :deleteEnabled, :log) = await _mountLive(tester);
        final reply = native.menuReply = Completer<Object?>();
        open.value = true;
        await tester.pumpAndSettle();
        final id = _args(native, 'presentMenu')['id'];
        deleteEnabled.value = false;
        await tester.pumpAndSettle();
        expect(_args(native, 'updateMenu'), {
          'id': id,
          'version': 1,
          'items': [
            {
              'label': 'Rename',
              'destructive': false,
              'enabled': true,
              'icon': null,
            },
            {'divider': true},
            {
              'label': 'Delete',
              'destructive': true,
              'enabled': false,
              'icon': null,
            },
          ],
        });
        // The user tapped Delete while it still acted.
        reply.complete({'index': 2, 'version': 0});
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(log, ['open:false']);
      },
      variant: iOS,
    );

    Future<({GlassNative native, List<String> log})> tickWhileUp(
      WidgetTester tester,
      int ticks,
    ) async {
      final tick = ValueNotifier(0);
      addTearDown(tick.dispose);
      final (:native, :open, deleteEnabled: _, :log) = await _mountLive(
        tester,
        tick: tick,
      );
      native.menuReply = Completer<Object?>();
      open.value = true;
      await tester.pumpAndSettle();
      for (var i = 1; i <= ticks; i++) {
        tick.value = i;
        await tester.pump();
      }
      expect(_calls(native, 'updateMenu'), hasLength(ticks));
      return (native: native, log: log);
    }

    testWidgets(
      "a label updating 100 times while Apple's menu is up keeps one entry of "
      'earlier rows, and a pick from them closes quietly',
      (tester) async {
        final (:native, :log) = await tickWhileUp(tester, 100);
        expect(
          debugCloudyMenuHistory(tester.state(find.byType(CloudyMenu))),
          1,
        );
        native.menuReply!.complete({'index': 2, 'version': 3});
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(log, ['open:false']);
      },
      variant: iOS,
    );

    testWidgets(
      'a pick naming no enabled row of the earlier version it names still '
      'reports one error',
      (tester) async {
        final (:native, :log) = await tickWhileUp(tester, 100);
        native.menuReply!.complete({'index': 1, 'version': 3});
        await tester.pumpAndSettle();
        expect(tester.takeException(), isA<FormatException>());
        expect(tester.takeException(), isNull);
        expect(log, ['open:false']);
      },
      variant: iOS,
    );

    testWidgets(
      "an updateMenu failing leaves the rows Apple's menu still shows as the "
      'last ones: a pick of them runs its row',
      (tester) async {
        final tick = ValueNotifier(0);
        addTearDown(tick.dispose);
        final (:native, :open, deleteEnabled: _, :log) = await _mountLive(
          tester,
          tick: tick,
        );
        final reply = native.menuReply = Completer<Object?>();
        open.value = true;
        await tester.pumpAndSettle();
        native.updateMenuError = PlatformException(code: 'gone');
        tick.value = 1;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isA<PlatformException>());
        // Delete, unchanged, in the rows Apple's menu still shows.
        reply.complete({'index': 2, 'version': 0});
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(log, unorderedEquals(['open:false', 'run:delete']));
      },
      variant: iOS,
    );

    testWidgets(
      'an update failing after one native showed leaves the shown rows the '
      'last: a pick of them runs its row',
      (tester) async {
        final tick = ValueNotifier(0);
        addTearDown(tick.dispose);
        final (:native, :open, deleteEnabled: _, :log) = await _mountLive(
          tester,
          tick: tick,
        );
        final reply = native.menuReply = Completer<Object?>();
        open.value = true;
        await tester.pumpAndSettle();
        tick.value = 1;
        await tester.pumpAndSettle();
        native.updateMenuError = PlatformException(code: 'gone');
        tick.value = 2;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isA<PlatformException>());
        reply.complete({'index': 2, 'version': 1});
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(log, unorderedEquals(['open:false', 'run:delete']));
      },
      variant: iOS,
    );

    testWidgets(
      'a pick naming a version whose update failed reports one error, as a '
      'version never sent',
      (tester) async {
        final tick = ValueNotifier(0);
        addTearDown(tick.dispose);
        final (:native, :open, deleteEnabled: _, :log) = await _mountLive(
          tester,
          tick: tick,
        );
        final reply = native.menuReply = Completer<Object?>();
        open.value = true;
        await tester.pumpAndSettle();
        native.updateMenuError = PlatformException(code: 'gone');
        tick.value = 1;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isA<PlatformException>());
        native.updateMenuError = null;
        tick.value = 2;
        await tester.pumpAndSettle();
        expect(_calls(native, 'updateMenu'), hasLength(2));
        // Delete, enabled in every version, named under the failed one.
        reply.complete({'index': 2, 'version': 1});
        await tester.pumpAndSettle();
        expect(tester.takeException(), isA<FormatException>());
        expect(tester.takeException(), isNull);
        expect(log, ['open:false']);
      },
      variant: iOS,
    );

    testWidgets(
      'an updateMenu failing reports one error and keeps the menu open',
      (tester) async {
        final (:native, :open, :deleteEnabled, :log) = await _mountLive(tester);
        native
          ..menuReply = Completer<Object?>()
          ..updateMenuError = PlatformException(code: 'gone');
        open.value = true;
        await tester.pumpAndSettle();
        deleteEnabled.value = false;
        await tester.pumpAndSettle();
        expect(_calls(native, 'updateMenu'), hasLength(1));
        expect(tester.takeException(), isA<PlatformException>());
        expect(tester.takeException(), isNull);
        expect(log, isEmpty);
      },
      variant: iOS,
    );

    for (final (name, items) in <(String, List<CloudyMenuEntry>)>[
      ('no entry', const []),
      ('dividers only', const [CloudyMenuDivider(), CloudyMenuDivider()]),
    ]) {
      testWidgets('a menu with $name never presents and asks to close', (
        tester,
      ) async {
        final native = GlassNative(tester)..install();
        final log = <String>[];
        await tester.pumpWidget(
          _app(
            CloudyMenu(
              open: true,
              onOpenChanged: (value) => log.add('open:$value'),
              anchor: CloudyButton(label: 'Actions', onPressed: () {}),
              items: items,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(_calls(native, 'presentMenu'), isEmpty);
        expect(log, ['open:false']);
      }, variant: iOS);
    }

    testWidgets(
      "the anchor rect sent is the anchor's painted rect under a scale",
      (tester) async {
        final (:native, :open, deleteEnabled: _, log: _) = await _mountLive(
          tester,
          scale: 0.5,
        );
        open.value = true;
        await tester.pumpAndSettle();
        final rect = tester.getRect(find.byKey(_liveAnchor));
        expect(_args(native, 'presentMenu')['anchor'], {
          'x': rect.left,
          'y': rect.top,
          'width': rect.width,
          'height': rect.height,
        });
      },
      variant: iOS,
    );

    testWidgets("the app's close dismisses the present it names", (
      tester,
    ) async {
      final (:native, :open, deleteEnabled: _, log: _) = await _mountLive(
        tester,
      );
      native.menuReply = Completer<Object?>();
      open.value = true;
      await tester.pumpAndSettle();
      final id = _args(native, 'presentMenu')['id'];
      expect(id, isA<int>());
      open.value = false;
      await tester.pumpAndSettle();
      expect(_args(native, 'dismissMenu'), {'id': id});
    }, variant: iOS);

    testWidgets('a closed menu on iOS never starts the glass probe', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          CloudyMenu(
            open: false,
            onOpenChanged: (_) {},
            anchor: const Text('Actions'),
            items: [CloudyMenuItem(label: 'Rename', onPressed: () {})],
          ),
        ),
      );
      await tester.pumpAndSettle();
    }, variant: iOS);

    testWidgets(
      'a presentMenu failing reports one error, runs nothing and closes',
      (tester) async {
        final (:native, :open, deleteEnabled: _, :log) = await _mountLive(
          tester,
        );
        final reply = native.menuReply = Completer<Object?>();
        open.value = true;
        await tester.pump();
        reply.completeError(PlatformException(code: 'no-view'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isA<PlatformException>());
        expect(tester.takeException(), isNull);
        expect(log, ['open:false']);
      },
      variant: iOS,
    );

    testWidgets('a dismissMenu failing reports one error and runs nothing', (
      tester,
    ) async {
      final (:native, :open, deleteEnabled: _, :log) = await _mountLive(tester);
      native
        ..menuReply = Completer<Object?>()
        ..dismissMenuError = PlatformException(code: 'gone');
      open.value = true;
      await tester.pumpAndSettle();
      open.value = false;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isA<PlatformException>());
      expect(tester.takeException(), isNull);
      expect(log, isEmpty);
    }, variant: iOS);

    testWidgets(
      'the probe answering during the drawn exit takes the panel down at once',
      (tester) async {
        final native = GlassNative(tester);
        final gate = native.supportGate = Completer<void>();
        native.install();
        _window(tester);
        await tester.pumpWidget(_app(_Harness(log: _sink(), open: true)));
        await tester.pump();
        expect(find.byKey(_panel), findsOneWidget);
        await tester.tap(find.widgetWithText(CloudyButton, 'Actions'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
        expect(find.byKey(_panel), findsOneWidget);
        gate.complete();
        await tester.pump();
        expect(find.byKey(_panel), findsNothing);
        await tester.pumpAndSettle();
      },
      variant: iOS,
    );

    testWidgets(
      'a close with no pick leaves focus where it was; only a pick takes it '
      'back to the anchor',
      (tester) async {
        _stubGlyphs();
        final native = GlassNative(tester)..install();
        final log = <String>[];
        await _pump(tester, _app(_Harness(log: log)));
        await _focusAnchor(tester);
        final reply = native.menuReply = Completer<Object?>();
        await _key(tester, LogicalKeyboardKey.arrowDown);
        FocusManager.instance.primaryFocus!.unfocus();
        await tester.pumpAndSettle();
        reply.complete();
        await tester.pumpAndSettle();
        expect(log, ['open:true', 'open:false']);
        expect(_focused(), isNull);
      },
      variant: iOS,
    );

    // The app's onOpenChanged runs off the present's reply, or after the
    // frame Apple's menu would have presented on, outside any gesture: its
    // throw is reported once, naming the close.
    for (final (moment, rows, stale, context) in [
      (
        'closes with no pick',
        true,
        false,
        "while closing the menu with no row of Apple's menu run",
      ),
      (
        'replies with a pick of rows that changed since',
        true,
        true,
        "while closing the menu with no row of Apple's menu run",
      ),
      (
        'has no row to show',
        false,
        false,
        "while closing a menu with no row for Apple's menu to show",
      ),
    ]) {
      testWidgets("an onOpenChanged that throws as Apple's menu $moment is "
          'reported once, naming the close', (tester) async {
        final native = GlassNative(tester)..install();
        final label = ValueNotifier('Rename');
        addTearDown(label.dispose);
        final error = StateError('close failed');
        final reply = native.menuReply = Completer<Object?>();
        final reported = <FlutterErrorDetails>[];
        final previous = FlutterError.onError;
        FlutterError.onError = reported.add;
        await tester.pumpWidget(
          _app(
            ListenableBuilder(
              listenable: label,
              builder: (context, _) => CloudyMenu(
                open: true,
                onOpenChanged: (_) => throw error,
                anchor: CloudyButton(label: 'Actions', onPressed: () {}),
                items: [
                  if (rows)
                    CloudyMenuItem(label: label.value, onPressed: () {}),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final presents = _calls(native, 'presentMenu').length;
        var updates = 0;
        if (rows) {
          if (stale) {
            label.value = 'Rename 1';
            await tester.pumpAndSettle();
            updates = _calls(native, 'updateMenu').length;
          }
          reply.complete(stale ? {'index': 0, 'version': 0} : null);
          await tester.pumpAndSettle();
        }
        FlutterError.onError = previous;
        expect(presents, rows ? 1 : 0);
        expect(updates, stale ? 1 : 0);
        expect(reported, hasLength(1));
        expect(reported.single.exception, same(error));
        expect(reported.single.library, 'cloudy_xui');
        expect(reported.single.context.toString(), context);
      }, variant: iOS);
    }

    testWidgets(
      "a row picked in Apple's menu that throws still hands focus back to the "
      'anchor',
      (tester) async {
        _stubGlyphs();
        final native = GlassNative(tester)..install();
        final log = <String>[];
        final error = StateError('rename failed');
        await _pump(
          tester,
          _app(
            _Harness(
              log: log,
              items: [
                CloudyMenuItem(label: 'Rename', onPressed: () => throw error),
              ],
            ),
          ),
        );
        await _focusAnchor(tester);
        final reply = native.menuReply = Completer<Object?>();
        await _key(tester, LogicalKeyboardKey.arrowDown);
        // Focus elsewhere, so only the pick's own focus return lands it.
        FocusManager.instance.primaryFocus!.unfocus();
        await tester.pumpAndSettle();
        expect(_focused(), isNull);
        final reported = <FlutterErrorDetails>[];
        final previous = FlutterError.onError;
        FlutterError.onError = reported.add;
        reply.complete({'index': 0, 'version': 0});
        await tester.pumpAndSettle();
        FlutterError.onError = previous;
        expect(reported, hasLength(1));
        expect(reported.single.exception, same(error));
        expect(log, ['open:true', 'open:false']);
        expect(_focused(), 'Actions');
      },
      variant: iOS,
    );
  });
}
