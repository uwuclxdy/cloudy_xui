// CloudyMenu, the web's popover menu (components.css `.popover-menu`,
// `.menu-item`, overlays.md §Popover / menu, ui.js `initPopovers`): placed 4px
// under its anchor on the start edge, at least 180 wide, flipped up with no
// room below; the WAI-ARIA menu-button keys with real focus in the rows; the
// focused row's band and inset ring; the row states mixed opaque on glass;
// motion, semantics, the touch floor and every text tier on the panel.
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/contrast.dart';
import 'helpers/glass_native.dart';
import 'helpers/hit_ring.dart';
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
  final List<Widget>? items;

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
      expect(band(tester, 'Rename').borderRadius, CloudyRadii.all);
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
      final outer = RRect.fromRectAndRadius(
        Offset.zero & size,
        const Radius.circular(CloudyRadii.r1),
      );
      expect(
        tester.renderObject(_row('Rename')),
        // the ring over the band, as the web's outline paints over its box
        paints
          ..rrect(rrect: outer, color: p.surface2)
          ..drrect(outer: outer, inner: outer.deflate(2), color: p.accent),
      );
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

    testWidgets('on glass the danger tint mixes opaque onto the panel tone', (
      tester,
    ) async {
      GlassNative(tester).install();
      await _pump(tester, _app(_Harness(log: _sink())));
      await _focusAnchor(tester);
      await _key(tester, LogicalKeyboardKey.arrowUp);
      expect(_focused(), 'Delete');
      final fill = band(tester, 'Delete').color!;
      expect(fill.a, 1.0);
      expect(
        fill,
        Color.alphaBlend(p.glassDanger.withValues(alpha: 0.10), p.surface1),
      );
      expect(text(tester, 'Delete'), p.glassDangerText);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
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

    testWidgets('a small anchor keeps 44 on iOS and its 48 ring on Android', (
      tester,
    ) async {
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
        expect(tester.getSize(anchor).height, 44, reason: '$platform');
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

    testWidgets('rows floor at 44 on touch, both tap guidelines', (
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
          expect(tester.getSize(_row(label)).height, 44, reason: label);
        }
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        if (platform == TargetPlatform.android) {
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        }
      }
      handle.dispose();
    });

    testWidgets('iOS glass: a CloudyPopover on its own view, swapped live', (
      tester,
    ) async {
      final native = GlassNative(tester)..install();
      await _pump(tester, _app(_Harness(log: _sink(), open: true)));
      expect(
        find.descendant(
          of: find.byKey(_panel),
          matching: find.byType(CloudyPopover),
        ),
        findsOneWidget,
      );
      expect(find.byType(UiKitView), findsOneWidget);
      expect(find.byType(BackdropFilter), findsNothing);
      native.transparency!.success(true);
      await tester.pumpAndSettle();
      expect(find.byType(UiKitView), findsNothing);
      expect(find.byKey(_panel), findsOneWidget);
      native.transparency!.success(false);
      await tester.pumpAndSettle();
      expect(find.byType(UiKitView), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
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

    testWidgets('reduced motion keeps the fade and drops the move', (
      tester,
    ) async {
      await _pump(tester, _app(_Harness(log: _sink()), reduce: true));
      await tester.tap(find.widgetWithText(CloudyButton, 'Actions'));
      await tester.pump();
      await tester.pump(CloudyMotion.near ~/ 2);
      expect(opacity(tester), greaterThan(0.05));
      expect(opacity(tester), lessThan(0.95));
      expect(translate(tester).transform.getTranslation().y, 0);
      expect(scale(tester).transform.storage[0], 1);
    });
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

        testWidgets(
          'glass ${brightness.name} over white and black, focus on $on',
          (tester) async {
            GlassNative(tester).install();
            await _pump(
              tester,
              _app(
                _Harness(log: _sink(), open: focus.isEmpty),
                brightness: brightness,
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
            for (final plate in const [Color(0xFFFFFFFF), Color(0xFF000000)]) {
              check(
                paintedTexts(
                  tester,
                  find.byKey(_panel),
                  Color.alphaBlend(p.glassTint, plate),
                  skip: {p.glassTint},
                ),
              );
            }
          },
          variant: TargetPlatformVariant.only(TargetPlatform.iOS),
        );
      }
    }
  });
}
