// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyMenu's checkbox rows beyond menu_checkable_test.dart's pins: the row's
// two-callback asserts, the drawn row's box, focus, padding and haptic, and
// Apple's menu's toggle rule at its edges (a flip of a state Dart never sent, a
// second toggle before the app's rebuild, an app rebuilding with the old state,
// an app taking a toggle after an await, a pick naming a checkbox row, a
// malformed report, a row past the sent rows, a reorder still waiting on a
// glyph, no echo of a toggle the app took).
import 'dart:async';
import 'dart:ui' show CheckedState, SemanticsRole;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/bar_item.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

const ValueKey<String> _boundary = ValueKey('menuBoundary');

Finder _row(String label) => find.byKey(ValueKey('cloudyMenuRow:$label'));

/// The painted RGBA of the scene, which sits at the view's origin.
Future<(ByteData, int)> _pixels(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_boundary),
  );
  final width = boundary.size.width.round();
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData();
    image.dispose();
    return data!;
  });
  return (bytes!, width);
}

Color _at(ByteData bytes, int width, Offset at) {
  final i = (at.dy.floor() * width + at.dx.floor()) * 4;
  return Color.fromARGB(
    bytes.getUint8(i + 3),
    bytes.getUint8(i),
    bytes.getUint8(i + 1),
    bytes.getUint8(i + 2),
  );
}

/// The sRGB channel distance between two colours, 0..255.
int _distance(Color a, Color b) {
  int ch(double v) => (v * 255).round();
  return [
    (ch(a.r) - ch(b.r)).abs(),
    (ch(a.g) - ch(b.g)).abs(),
    (ch(a.b) - ch(b.b)).abs(),
  ].reduce((m, v) => v > m ? v : m);
}

/// How the app takes a toggle it hears.
enum _Take {
  /// Flips the row in the same call.
  now,

  /// Keeps the old state and rebuilds.
  reject,

  /// Flips the row 100 ms later, as an app awaiting a save does.
  later,
}

/// The app: it owns the open state and the ticked set, and takes each toggle
/// as [take] says.
class _App extends StatefulWidget {
  /// Constructs the app.
  // ignore: unnecessary_type_name_in_constructor
  const _App({required this.log, this.take = _Take.now, this.open = false});

  final List<String> log;
  final _Take take;
  final bool open;

  @override
  State<_App> createState() => _AppState();
}

class _AppState extends State<_App> {
  late bool open = widget.open;
  final Set<String> ticked = {'live'};

  void reopen() => setState(() => open = true);

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topLeft,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(40, 60, 0, 0),
      child: CloudyMenu(
        open: open,
        onOpenChanged: (value) {
          widget.log.add('open:$value');
          setState(() => open = value);
        },
        anchor: CloudyButton(label: 'Status', onPressed: () {}),
        items: [
          for (final o in const ['live', 'pending'])
            CloudyMenuItem(
              label: o,
              checked: ticked.contains(o),
              onToggled: (value) {
                widget.log.add('toggle:$o:$value');
                void flip() =>
                    setState(() => value ? ticked.add(o) : ticked.remove(o));
                switch (widget.take) {
                  case _Take.now:
                    flip();
                  case _Take.reject:
                    setState(() {});
                  case _Take.later:
                    unawaited(
                      Future<void>.delayed(
                        const Duration(milliseconds: 100),
                        flip,
                      ),
                    );
                }
              },
            ),
          const CloudyMenuItem(label: 'failed', checked: false),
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

Future<List<String>> _mountDrawn(
  WidgetTester tester, {
  TargetPlatform platform = TargetPlatform.macOS,
}) async {
  final log = <String>[];
  await tester.pumpWidget(
    RepaintBoundary(
      key: _boundary,
      child: MaterialApp(
        theme: buildCloudyTheme().copyWith(platform: platform),
        home: Scaffold(body: _App(log: log, open: true)),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return log;
}

Future<({GlassNative native, List<String> log, Object? id})> _openNative(
  WidgetTester tester, {
  _Take take = _Take.now,
}) async {
  final native = GlassNative(tester)
    ..support = {'available': true, 'reduceTransparency': false}
    ..install()
    ..menuReply = Completer<Object?>();
  final log = <String>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme(),
      home: Scaffold(
        body: _App(log: log, take: take),
      ),
    ),
  );
  await tester.pumpAndSettle();
  tester.state<_AppState>(find.byType(_App)).reopen();
  await tester.pumpAndSettle();
  final present = native.supportCalls.lastWhere(
    (c) => c.method == 'presentMenu',
  );
  return (
    native: native,
    log: log,
    id: (present.arguments! as Map<Object?, Object?>)['id'],
  );
}

Iterable<Map<Object?, Object?>> _updates(GlassNative native) => native
    .supportCalls
    .where((c) => c.method == 'updateMenu')
    .map((c) => c.arguments! as Map<Object?, Object?>);

Object? _checkedAt(Map<Object?, Object?> update, int index) =>
    ((update['items']! as List<Object?>)[index]!
        as Map<Object?, Object?>)['checked'];

Future<void> _toggle(
  WidgetTester tester,
  Object? id,
  int index,
  bool checked, {
  int version = 0,
}) => tester.binding.defaultBinaryMessenger.handlePlatformMessage(
  'cloudy_xui',
  const StandardMethodCodec().encodeMethodCall(
    MethodCall('menuToggled', {
      'id': id,
      'index': index,
      'version': version,
      'checked': checked,
    }),
  ),
  (_) {},
);

void main() {
  group('the row', () {
    test('a checkbox row takes no onPressed', () {
      expect(
        () => CloudyMenuItem(label: 'live', checked: true, onPressed: () {}),
        throwsAssertionError,
      );
    });

    test('onToggled needs a checked state', () {
      expect(
        () => CloudyMenuItem(label: 'live', onToggled: (_) {}),
        throwsAssertionError,
      );
    });
  });

  group('the drawn menu', () {
    testWidgets("the box is the checkbox family's, under the row's one node "
        'and focus stop', (tester) async {
      final handle = tester.ensureSemantics();
      await _mountDrawn(tester);
      final box = tester.widget<CloudyCheckbox>(
        find.descendant(
          of: _row('live'),
          matching: find.byType(CloudyCheckbox),
        ),
      );
      expect(box.value, isTrue);
      expect(box.onChanged, isNotNull);
      final inert = tester.widget<CloudyCheckbox>(
        find.descendant(
          of: _row('failed'),
          matching: find.byType(CloudyCheckbox),
        ),
      );
      expect(inert.value, isFalse);
      expect(inert.onChanged, isNull);
      // The row is the one focus stop: the box's own node never takes focus.
      final focusable = [
        for (final e in tester.elementList(
          find.descendant(of: _row('live'), matching: find.byType(Focus)),
        ))
          if ((e.widget as Focus).focusNode case final node?
              when node.canRequestFocus)
            node.debugLabel,
      ];
      expect(focusable, ['CloudyMenuItem']);
      final checkable = tester.semantics
          .simulatedAccessibilityTraversal()
          .map((n) => n.getSemanticsData())
          .where((d) => d.flagsCollection.isChecked != CheckedState.none)
          .map((d) => (d.label, d.role))
          .toList();
      expect(checkable, [
        ('live', SemanticsRole.menuItemCheckbox),
        ('pending', SemanticsRole.menuItemCheckbox),
        ('failed', SemanticsRole.menuItemCheckbox),
      ]);
      handle.dispose();
    });

    testWidgets('a tap leaves focus on the toggled row', (tester) async {
      await _mountDrawn(tester);
      await tester.tap(_row('pending'));
      await tester.pumpAndSettle();
      final focused = FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<CloudyMenuItem>();
      expect(focused?.label, 'pending');
    });

    testWidgets('a checkbox row gives 2px of its block padding back', (
      tester,
    ) async {
      await _mountDrawn(tester);
      final check = tester.getSize(_row('pending')).height;
      final plain = tester.getSize(_row('Clear all')).height;
      expect(check, plain - 4);
    });

    testWidgets('an unavailable checkbox row paints its box at half opacity '
        'over the panel, a live one whole', (tester) async {
      const p = cloudyMocha;
      await _mountDrawn(tester);
      Finder box(String label) => find.descendant(
        of: _row(label),
        matching: find.byKey(const ValueKey('cloudyCheckboxBox')),
      );
      final row = tester.getRect(_row('failed'));
      final dead = tester.getRect(box('failed'));
      final live = tester.getRect(box('pending'));
      final (bytes, width) = await _pixels(tester);
      expect(
        _distance(
          _at(bytes, width, Offset(row.right - 4, row.center.dy)),
          p.surface1,
        ),
        lessThanOrEqualTo(1),
        reason: "the panel's ground",
      );
      expect(
        _distance(
          _at(bytes, width, dead.center),
          Color.alphaBlend(p.well.withValues(alpha: 0.5), p.surface1),
        ),
        lessThanOrEqualTo(1),
        reason: 'the dead fill at half over the panel',
      );
      expect(
        _distance(_at(bytes, width, live.center), p.well),
        lessThanOrEqualTo(1),
        reason: 'the live fill',
      );
    });

    testWidgets('a toggle plays the selection tick on a touch platform', (
      tester,
    ) async {
      await _mountDrawn(tester, platform: TargetPlatform.android);
      final ticks = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method.startsWith('HapticFeedback')) {
            ticks.add('${call.arguments}');
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await tester.tap(_row('pending'));
      await tester.pump();
      expect(ticks, ['HapticFeedbackType.selectionClick']);
    });
  });

  group("Apple's menu", () {
    setUp(CloudyGlassSupport.debugReset);
    tearDown(CloudyGlassSupport.debugReset);

    testWidgets('a toggle the app takes sends no update back', (tester) async {
      final (:native, :log, :id) = await _openNative(tester);
      log.clear();
      await _toggle(tester, id, 1, true);
      await tester.pumpAndSettle();
      expect(log, ['toggle:pending:true']);
      expect(_updates(native), isEmpty);
    }, variant: _iOS);

    testWidgets('a toggle flipping a state Dart never sent runs nothing and '
        "sends the app's rows again", (tester) async {
      final (:native, :log, :id) = await _openNative(tester);
      log.clear();
      // Dart sent live ticked; a flip of it can only untick it.
      await _toggle(tester, id, 0, true);
      await tester.pumpAndSettle();
      expect(log, isEmpty);
      expect(_updates(native), hasLength(1));
      expect(_updates(native).single['version'], 1);
      expect(_checkedAt(_updates(native).single, 0), isTrue);
    }, variant: _iOS);

    testWidgets('a second toggle of one row before the rebuild runs too', (
      tester,
    ) async {
      final (native: _, :log, :id) = await _openNative(tester);
      log.clear();
      await _toggle(tester, id, 1, true);
      await _toggle(tester, id, 1, false);
      await tester.pumpAndSettle();
      expect(log, ['toggle:pending:true', 'toggle:pending:false']);
      expect(tester.state<_AppState>(find.byType(_App)).ticked, {'live'});
    }, variant: _iOS);

    testWidgets('an app rebuilding with the old state puts native back on '
        'its rows', (tester) async {
      final (:native, :log, :id) = await _openNative(
        tester,
        take: _Take.reject,
      );
      log.clear();
      await _toggle(tester, id, 1, true);
      await tester.pumpAndSettle();
      expect(log, ['toggle:pending:true']);
      expect(_updates(native), hasLength(1));
      expect(_checkedAt(_updates(native).single, 1), isFalse);
    }, variant: _iOS);

    testWidgets('an app taking a toggle after an await sends no update: '
        'the check never blinks off', (tester) async {
      final (:native, :log, :id) = await _openNative(tester, take: _Take.later);
      log.clear();
      await _toggle(tester, id, 1, true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();
      expect(log, ['toggle:pending:true']);
      expect(tester.state<_AppState>(find.byType(_App)).ticked, {
        'live',
        'pending',
      });
      expect(_updates(native), isEmpty);
    }, variant: _iOS);

    testWidgets('a pick naming a checkbox row runs nothing and closes', (
      tester,
    ) async {
      final (:native, :log, id: _) = await _openNative(tester);
      log.clear();
      native.menuReply!.complete({'index': 1, 'version': 0});
      await tester.pumpAndSettle();
      expect(tester.takeException(), isA<FormatException>());
      expect(log, ['open:false']);
    }, variant: _iOS);

    testWidgets('a malformed toggle is reported and runs nothing', (
      tester,
    ) async {
      final (:native, :log, :id) = await _openNative(tester);
      log.clear();
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        'cloudy_xui',
        const StandardMethodCodec().encodeMethodCall(
          MethodCall('menuToggled', {'id': id, 'index': 1, 'version': 0}),
        ),
        (_) {},
      );
      await tester.pumpAndSettle();
      final error = tester.takeException();
      expect(error, isA<FormatException>());
      expect(
        (error! as FormatException).message,
        'menuToggled sent {"id": $id, "index": 1, "version": 0}, not {id: '
        'int, index: int, version: int, checked: bool}',
      );
      expect(log, isEmpty);
      expect(_updates(native), isEmpty);
    }, variant: _iOS);

    testWidgets('a toggle landing while a reorder waits on a glyph runs no '
        'other row', (tester) async {
      final gate = Completer<void>();
      debugCloudyGlyphRenderer = (icon) async {
        if (icon == CloudyIcons.filter) await gate.future;
        return Uint8List.fromList([icon.index]);
      };
      addTearDown(() {
        debugCloudyGlyphRenderer = null;
        debugCloudyGlyphsReset();
      });
      final (:native, :log, :id) = await _openOrdered(tester);
      // The app reorders and gives a row a glyph still rendering: the update
      // waits on it, so native still shows version 0's order.
      _ordered(tester).set(() {
        _ordered(tester)
          ..order = ['failed', 'pending', 'live']
          ..failedIcon = CloudyIcons.filter;
      });
      await tester.pump();
      expect(_updates(native), isEmpty);
      // The user unticks `live`, row 0 of the rows native still shows.
      await _toggle(tester, id, 0, false);
      await tester.pump();
      expect(log, isEmpty);
      gate.complete();
      await tester.pumpAndSettle();
    }, variant: _iOS);

    testWidgets('a toggle naming a row past the sent rows throws nothing and '
        "sends the app's rows again", (tester) async {
      debugCloudyGlyphRenderer = (icon) async =>
          Uint8List.fromList([icon.index]);
      addTearDown(() {
        debugCloudyGlyphRenderer = null;
        debugCloudyGlyphsReset();
      });
      final (:native, :log, :id) = await _openOrdered(tester);
      await _toggle(tester, id, 9, true);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(log, isEmpty);
      expect(_updates(native), hasLength(1));
    }, variant: _iOS);
  });
}

/// An app whose rows the test reorders and decorates while Apple's menu is
/// up.
class _Ordered extends StatefulWidget {
  /// Constructs the app.
  // ignore: unnecessary_type_name_in_constructor
  const _Ordered({required this.log});

  final List<String> log;

  @override
  State<_Ordered> createState() => _OrderedState();
}

class _OrderedState extends State<_Ordered> {
  bool open = false;
  final Set<String> ticked = {'live'};
  List<String> order = ['live', 'pending', 'failed'];
  CloudyIcons? failedIcon;

  void set(VoidCallback change) => setState(change);

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topLeft,
    child: CloudyMenu(
      open: open,
      onOpenChanged: (value) => setState(() => open = value),
      anchor: CloudyButton(label: 'Status', onPressed: () {}),
      items: [
        for (final o in order)
          CloudyMenuItem(
            label: o,
            icon: o == 'failed' ? failedIcon : null,
            checked: ticked.contains(o),
            onToggled: (value) {
              widget.log.add('toggle:$o:$value');
              setState(() => value ? ticked.add(o) : ticked.remove(o));
            },
          ),
      ],
    ),
  );
}

_OrderedState _ordered(WidgetTester tester) =>
    tester.state<_OrderedState>(find.byType(_Ordered));

Future<({GlassNative native, List<String> log, Object? id})> _openOrdered(
  WidgetTester tester,
) async {
  final native = GlassNative(tester)
    ..support = {'available': true, 'reduceTransparency': false}
    ..install()
    ..menuReply = Completer<Object?>();
  final log = <String>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme(),
      home: Scaffold(body: _Ordered(log: log)),
    ),
  );
  await tester.pumpAndSettle();
  _ordered(tester).set(() => _ordered(tester).open = true);
  await tester.pumpAndSettle();
  final present = native.supportCalls.lastWhere(
    (c) => c.method == 'presentMenu',
  );
  return (
    native: native,
    log: log,
    id: (present.arguments! as Map<Object?, Object?>)['id'],
  );
}
