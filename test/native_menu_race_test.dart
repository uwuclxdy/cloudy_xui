// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Apple's menu while the app's rows change under it: native replies the
// pick as `{index, version}`, the version the rows had when the user tapped
// (0 at the present, one more per `updateMenu`); a pick from any version but
// the last one sent runs nothing and closes the menu without an error, since
// the rows changed under the user's finger.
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

typedef _Rows = List<(String, CloudyIcons?)>;

/// The app's rows come from [rows]; each row logs `run:<label>`.
class _Harness extends StatelessWidget {
  const new({required this.open, required this.rows, required this.log});

  final ValueNotifier<bool> open;
  final ValueNotifier<_Rows> rows;
  final List<String> log;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([open, rows]),
    builder: (context, _) => Align(
      alignment: Alignment.topLeft,
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: CloudyAnchoredMenu(
          open: open.value,
          onOpenChanged: (value) {
            log.add('open:$value');
            open.value = value;
          },
          anchor: CloudyButton(
            label: 'Actions',
            onPressed: () => open.value = !open.value,
          ),
          items: [
            for (final (label, icon) in rows.value)
              CloudyMenuItem(
                label: label,
                icon: icon,
                onPressed: () => log.add('run:$label'),
              ),
          ],
        ),
      ),
    ),
  );
}

Future<
  ({
    GlassNative native,
    ValueNotifier<bool> open,
    ValueNotifier<_Rows> rows,
    List<String> log,
  })
>
_mount(WidgetTester tester, _Rows initial) async {
  final native = GlassNative(tester)..install();
  final open = ValueNotifier(false);
  final rows = ValueNotifier(initial);
  addTearDown(open.dispose);
  addTearDown(rows.dispose);
  final log = <String>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme(),
      home: Scaffold(
        body: _Harness(open: open, rows: rows, log: log),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (native: native, open: open, rows: rows, log: log);
}

Iterable<MethodCall> _calls(GlassNative native, String method) =>
    native.supportCalls.where((c) => c.method == method);

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(() async {
    debugCloudyGlyphRenderer = null;
    debugCloudyGlyphsReset();
    await CloudyGlassSupport.debugReset();
  });

  testWidgets(
    'a pick of old row 0 racing a reorder runs nothing and closes quietly',
    (tester) async {
      final (:native, :open, :rows, :log) = await _mount(tester, const [
        ('Archive', null),
        ('Delete', null),
      ]);
      final reply = native.menuReply = Completer<Object?>();
      open.value = true;
      await tester.pumpAndSettle();
      // The user taps Archive (row 0 of the rows Apple shows) while the app
      // reorders; the update goes out before the pick lands in Dart.
      rows.value = const [('Delete', null), ('Archive', null)];
      await tester.pumpAndSettle();
      expect(_calls(native, 'updateMenu'), hasLength(1));
      reply.complete({'index': 0, 'version': 0});
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(log, ['open:false']);
    },
    variant: _iOS,
  );

  testWidgets(
    'a pick of the rows the update sent runs the row the user tapped',
    (tester) async {
      final (:native, :open, :rows, :log) = await _mount(tester, const [
        ('Archive', null),
        ('Delete', null),
      ]);
      final reply = native.menuReply = Completer<Object?>();
      open.value = true;
      await tester.pumpAndSettle();
      rows.value = const [('Delete', null), ('Archive', null)];
      await tester.pumpAndSettle();
      reply.complete({'index': 1, 'version': 1});
      await tester.pumpAndSettle();

      expect(log, unorderedEquals(['open:false', 'run:Archive']));
    },
    variant: _iOS,
  );

  testWidgets(
    'a row changed while its new glyph renders never runs from the old rows',
    (tester) async {
      final glyph = Completer<Uint8List>();
      debugCloudyGlyphRenderer = (icon) => glyph.future;
      final (:native, :open, :rows, :log) = await _mount(tester, const [
        ('Rename', null),
      ]);
      final reply = native.menuReply = Completer<Object?>();
      open.value = true;
      await tester.pumpAndSettle();
      rows.value = const [('Erase all', CloudyIcons.trash)];
      await tester.pumpAndSettle();
      expect(_calls(native, 'updateMenu'), isEmpty);
      reply.complete({'index': 0, 'version': 0});
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(log, ['open:false']);
    },
    variant: _iOS,
  );

  testWidgets("rows emptied while Apple's menu is up dismiss it and close", (
    tester,
  ) async {
    final (:native, :open, :rows, :log) = await _mount(tester, const [
      ('Rename', null),
    ]);
    native.menuReply = Completer<Object?>();
    open.value = true;
    await tester.pumpAndSettle();
    rows.value = const [];
    await tester.pumpAndSettle();

    expect(_calls(native, 'dismissMenu'), hasLength(1));
    expect(log, ['open:false']);
  }, variant: _iOS);

  testWidgets(
    'two updates failing in flight: a pick of an unchanged row Apple still '
    'shows runs it',
    (tester) async {
      final (:native, :open, :rows, :log) = await _mount(tester, const [
        ('Rename', null),
        ('Delete', null),
      ]);
      final reply = native.menuReply = Completer<Object?>();
      open.value = true;
      await tester.pumpAndSettle();
      // Both updates wait on native, then both fail: Apple's menu still
      // shows version 0.
      final gate = native.supportGate = Completer<void>();
      rows.value = const [('Rename 1', null), ('Delete', null)];
      await tester.pump();
      rows.value = const [('Rename 2', null), ('Delete', null)];
      await tester.pump();
      expect(_calls(native, 'updateMenu'), hasLength(2));
      native
        ..updateMenuError = PlatformException(code: 'gone')
        ..supportGate = null;
      final reported = <Object>[];
      final report = FlutterError.onError;
      FlutterError.onError = (details) => reported.add(details.exception);
      gate.complete();
      await tester.pumpAndSettle();
      FlutterError.onError = report;
      expect(reported, [isA<PlatformException>(), isA<PlatformException>()]);
      reply.complete({'index': 1, 'version': 0});
      await tester.pumpAndSettle();

      expect(log, unorderedEquals(['open:false', 'run:Delete']));
    },
    variant: _iOS,
  );
}
