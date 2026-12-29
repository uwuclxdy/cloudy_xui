// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The menu as Apple's UIMenu on iOS 26+: opening it asks the plugin's
// channel to present Apple's menu from the anchor's rect with the rows as
// data, and the call's reply is the pick (`{index, version}`: the row's index
// in the rows native showed, version 0 at the present and one more per
// `updateMenu`; or null when the menu closed with no pick). No Liquid Glass
// draws ours; Reduce Transparency
// keeps Apple's, which follows the setting itself.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/bar_item.dart';
import 'package:cloudy_xui/src/menu.dart' show CloudyAnchoredMenu;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

const ValueKey<String> _anchor = ValueKey('anchor');
const ValueKey<String> _panel = ValueKey('cloudyMenuPanel');

/// The app: the open state is its own, driven by [open] and the menu.
class _Harness extends StatefulWidget {
  const new({required this.open, required this.log});

  final ValueNotifier<bool> open;
  final List<String> log;

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: widget.open,
    builder: (context, open, _) => Align(
      alignment: Alignment.topLeft,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(40, 60, 0, 0),
        child: CloudyAnchoredMenu(
          open: open,
          onOpenChanged: (value) {
            widget.log.add('open:$value');
            widget.open.value = value;
          },
          anchor: CloudyButton(
            key: _anchor,
            label: 'Actions',
            onPressed: () => widget.open.value = !widget.open.value,
          ),
          items: [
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
        ),
      ),
    ),
  );
}

Uint8List _stubGlyph(CloudyIcons icon) => Uint8List.fromList([icon.index]);

/// Mounts the harness on iOS with the glyphs pre-rendered by a stub.
Future<({GlassNative native, ValueNotifier<bool> open, List<String> log})>
_mount(
  WidgetTester tester, {
  bool available = true,
  bool reduce = false,
}) async {
  debugCloudyGlyphRenderer = (icon) async => _stubGlyph(icon);
  addTearDown(() {
    debugCloudyGlyphRenderer = null;
    debugCloudyGlyphsReset();
  });
  await tester.runAsync(
    () => cloudyBarGlyphs(const [
      CloudyIcons.edit,
      CloudyIcons.copy,
      CloudyIcons.trash,
    ]),
  );
  final native = GlassNative(tester)
    ..support = {'available': available, 'reduceTransparency': reduce}
    ..install();
  final open = ValueNotifier(false);
  addTearDown(open.dispose);
  final log = <String>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme(),
      home: Scaffold(
        body: _Harness(open: open, log: log),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (native: native, open: open, log: log);
}

Iterable<MethodCall> _presents(GlassNative native) =>
    native.supportCalls.where((c) => c.method == 'presentMenu');

Future<void> _open(WidgetTester tester, ValueNotifier<bool> open) async {
  open.value = true;
  await tester.pumpAndSettle();
}

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets(
    "opening presents Apple's menu from the anchor's rect, the rows as data",
    (tester) async {
      final (:native, :open, log: _) = await _mount(tester);
      await _open(tester, open);

      expect(_presents(native), hasLength(1));
      final args = _presents(native).single.arguments as Map<Object?, Object?>;
      final rect = tester.getRect(find.byKey(_anchor));
      expect(args['anchor'], {
        'x': rect.left,
        'y': rect.top,
        'width': rect.width,
        'height': rect.height,
      });
      expect(args['items'], [
        {
          'label': 'Rename',
          'destructive': false,
          'enabled': true,
          'icon': _stubGlyph(CloudyIcons.edit),
        },
        {
          'label': 'Duplicate',
          'destructive': false,
          'enabled': true,
          'icon': _stubGlyph(CloudyIcons.copy),
        },
        {'divider': true},
        {
          'label': 'Delete',
          'destructive': true,
          'enabled': true,
          'icon': _stubGlyph(CloudyIcons.trash),
        },
        {
          'label': 'Archive',
          'destructive': false,
          'enabled': false,
          'icon': null,
        },
      ]);
      expect(find.byKey(_panel), findsNothing);
    },
    variant: _iOS,
  );

  testWidgets('a pick runs its row once and closes the menu', (tester) async {
    final (:native, :open, :log) = await _mount(tester);
    final reply = native.menuReply = Completer<Object?>();
    await _open(tester, open);
    reply.complete({'index': 3, 'version': 0});
    await tester.pumpAndSettle();

    expect(log, unorderedEquals(['run:delete', 'open:false']));
    expect(open.value, isFalse);
  }, variant: _iOS);

  testWidgets('a close with no pick runs nothing', (tester) async {
    final (:native, :open, :log) = await _mount(tester);
    final reply = native.menuReply = Completer<Object?>();
    await _open(tester, open);
    reply.complete();
    await tester.pumpAndSettle();

    expect(log, ['open:false']);
    expect(open.value, isFalse);
  }, variant: _iOS);

  testWidgets(
    "the app closing the menu dismisses Apple's and hears no close back",
    (tester) async {
      final (:native, :open, :log) = await _mount(tester);
      final reply = native.menuReply = Completer<Object?>();
      await _open(tester, open);
      open.value = false;
      await tester.pumpAndSettle();

      expect(
        native.supportCalls.where((c) => c.method == 'dismissMenu'),
        hasLength(1),
      );
      // A pick racing the app's close: Apple's menu was still up when the
      // user tapped Rename.
      reply.complete({'index': 0, 'version': 0});
      await tester.pumpAndSettle();
      expect(log, isEmpty);
    },
    variant: _iOS,
  );

  for (final bad in <Object>[
    {'index': 2, 'version': 0},
    {'index': 4, 'version': 0},
    {'index': 9, 'version': 0},
    {'index': -1, 'version': 0},
    {'index': 'Rename', 'version': 0},
    {'index': 1.0, 'version': 0},
    {'index': 1, 'version': 7},
    {'index': 1, 'version': -1},
    {'index': 1},
    3,
    'Rename',
  ]) {
    testWidgets(
      'a reply naming no enabled row (${bad.runtimeType} $bad) reports one '
      'error, runs nothing and closes',
      (tester) async {
        final (:native, :open, :log) = await _mount(tester);
        final reply = native.menuReply = Completer<Object?>();
        await _open(tester, open);
        reply.complete(bad);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isA<FormatException>());
        expect(tester.takeException(), isNull);
        expect(log, ['open:false']);
      },
      variant: _iOS,
    );
  }

  testWidgets("Reduce Transparency keeps Apple's menu", (tester) async {
    final (:native, :open, log: _) = await _mount(tester, reduce: true);
    await _open(tester, open);

    expect(_presents(native), hasLength(1));
    expect(find.byKey(_panel), findsNothing);
  }, variant: _iOS);

  testWidgets('no Liquid Glass (iOS under 26) draws ours', (tester) async {
    final (:native, :open, log: _) = await _mount(tester, available: false);
    await _open(tester, open);

    expect(_presents(native), isEmpty);
    expect(find.byKey(_panel), findsOneWidget);
  }, variant: _iOS);
}
