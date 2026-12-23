// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyFilterBar's picker, components.md §Filter bar: "A picker sits
// beside the search so filters can be added back as well as removed: a
// `.btn-secondary .btn-sm` button inside `.filter-menu-wrap` opens a
// `.popover.popover-menu.filter-menu` of `.menu-item.checkbox-label` rows,
// anchored under the button. [...] The menu's checkboxes and the chips read
// the same state object, so the two can never drift." The reference sheet's
// button carries the `i-filter` glyph before its label.
//
// The shape: `options` (null = no picker) are every filter the picker
// offers; `filters` stays the ticked set (the chips); ticking a row calls
// `onAdd` with its option, unticking calls `onRemove` with the chip's filter;
// `pickerLabel` names the button, 'Filters' by default. The picker is a
// CloudyMenu of checkable rows, so on iOS 26+ it is Apple's menu.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/bar_item.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

const _live = CloudyFilter(id: 'live', label: 'live');
const _pending = CloudyFilter(id: 'pending', label: 'pending');
const _failed = CloudyFilter(id: 'failed', label: 'failed');
const List<CloudyFilter> _options = [_live, _pending, _failed];

const ValueKey<String> _panel = ValueKey('cloudyMenuPanel');
Finder _row(String label) => find.byKey(ValueKey('cloudyMenuRow:$label'));
final Finder _search = find.byKey(const ValueKey('cloudyFilterSearch'));
Finder _chip(Object id) => find.byKey(ValueKey(('cloudyFilterChip', id)));

/// A fresh log for a test that reads none of it.
List<String> _sink() => <String>[];

/// The app: the ticked set is its own.
class _Harness extends StatefulWidget {
  const new({required this.log, this.options = _options, this.pickerLabel});

  final List<String> log;
  final List<CloudyFilter>? options;
  final String? pickerLabel;

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  final List<CloudyFilter> ticked = [_live];

  @override
  Widget build(BuildContext context) {
    final label = widget.pickerLabel;
    return label == null
        ? CloudyFilterBar(
            filters: ticked,
            options: widget.options,
            onAdd: _add,
            onRemove: _remove,
          )
        : CloudyFilterBar(
            filters: ticked,
            options: widget.options,
            onAdd: _add,
            onRemove: _remove,
            pickerLabel: label,
          );
  }

  void _add(CloudyFilter f) {
    widget.log.add('add:${f.id}');
    setState(() => ticked.add(f));
  }

  void _remove(CloudyFilter f) {
    widget.log.add('remove:${f.id}');
    setState(() => ticked.removeWhere((t) => t.id == f.id));
  }
}

Widget _app(Widget child, {TargetPlatform? platform = TargetPlatform.macOS}) {
  final theme = buildCloudyTheme();
  return MaterialApp(
    theme: platform == null ? theme : theme.copyWith(platform: platform),
    home: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: 760, child: child),
      ),
    ),
  );
}

Finder _picker(String label) =>
    find.byWidgetPredicate((w) => w is CloudyButton && w.label == label);

void main() {
  testWidgets('no options, no picker', (tester) async {
    await tester.pumpWidget(_app(_Harness(log: _sink(), options: null)));
    expect(find.byType(CloudyMenu), findsNothing);
    expect(_picker('Filters'), findsNothing);
  });

  testWidgets(
    'the picker is a small secondary filter button between the search and '
    'the chips',
    (tester) async {
      await tester.pumpWidget(_app(_Harness(log: _sink())));
      expect(_picker('Filters'), findsOneWidget);
      final button = tester.widget<CloudyButton>(_picker('Filters'));
      expect(button.variant, CloudyButtonVariant.secondary);
      expect(button.size, CloudyButtonSize.sm);
      expect(button.icon, CloudyIcons.filter);
      final search = tester.getRect(_search);
      final picker = tester.getRect(_picker('Filters'));
      final chip = tester.getRect(_chip('live'));
      expect(picker.left, greaterThan(search.right));
      expect(chip.left, greaterThan(picker.right));
    },
  );

  testWidgets("pickerLabel is the app's word", (tester) async {
    await tester.pumpWidget(
      _app(_Harness(log: _sink(), pickerLabel: 'Status')),
    );
    expect(_picker('Status'), findsOneWidget);
    expect(_picker('Filters'), findsNothing);
  });

  testWidgets('the picker opens a checkbox row per option, ticked as the '
      'chips', (tester) async {
    await tester.pumpWidget(_app(_Harness(log: _sink())));
    await tester.tap(_picker('Filters'));
    await tester.pumpAndSettle();
    expect(find.byKey(_panel), findsOneWidget);
    final menu = tester.widget<CloudyMenu>(find.byType(CloudyMenu));
    final rows = menu.items.whereType<CloudyMenuItem>().toList();
    expect(rows.map((r) => r.label), ['live', 'pending', 'failed']);
    expect(rows.map((r) => r.checked), [true, false, false]);
  });

  testWidgets('ticking adds, unticking removes, and the picker stays open', (
    tester,
  ) async {
    final log = <String>[];
    await tester.pumpWidget(_app(_Harness(log: log)));
    await tester.tap(_picker('Filters'));
    await tester.pumpAndSettle();
    await tester.tap(_row('failed'));
    await tester.pumpAndSettle();
    expect(log, ['add:failed']);
    expect(find.byKey(_panel), findsOneWidget);
    expect(_chip('failed'), findsOneWidget);
    await tester.tap(_row('live'));
    await tester.pumpAndSettle();
    expect(log, ['add:failed', 'remove:live']);
    expect(find.byKey(_panel), findsOneWidget);
    final menu = tester.widget<CloudyMenu>(find.byType(CloudyMenu));
    expect(menu.items.whereType<CloudyMenuItem>().map((r) => r.checked), [
      false,
      false,
      true,
    ]);
  });

  testWidgets("removing a chip unticks the picker's row", (tester) async {
    final log = <String>[];
    await tester.pumpWidget(_app(_Harness(log: log)));
    await tester.tap(_picker('Filters'));
    await tester.pumpAndSettle();
    // Escape closes; the chip's close button removes.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: _chip('live'),
        matching: find.bySemanticsLabel('Remove live filter'),
      ),
    );
    await tester.pumpAndSettle();
    expect(log, ['remove:live']);
    final menu = tester.widget<CloudyMenu>(find.byType(CloudyMenu));
    expect(menu.items.whereType<CloudyMenuItem>().map((r) => r.checked), [
      false,
      false,
      false,
    ]);
  });

  group('on iOS 26+', () {
    setUp(CloudyGlassSupport.debugReset);
    tearDown(CloudyGlassSupport.debugReset);

    testWidgets("the picker is Apple's menu with checked rows", (tester) async {
      // A native button holding a glyph creates no view, and holds the first
      // frame, until the glyph has rendered.
      debugCloudyGlyphRenderer = (icon) async =>
          Uint8List.fromList([icon.index]);
      addTearDown(() {
        debugCloudyGlyphRenderer = null;
        debugCloudyGlyphsReset();
      });
      await tester.runAsync(() => cloudyBarGlyphs([CloudyIcons.filter]));
      final native = GlassNative(tester)
        ..support = {'available': true, 'reduceTransparency': false}
        ..install()
        ..menuReply = Completer<Object?>();
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_app(_Harness(log: _sink()), platform: null));
      await tester.pumpAndSettle();
      // Apple's button takes the touch natively; its own Flutter node carries
      // the tap a screen reader sends.
      tester.semantics.tap(find.semantics.byLabel('Filters'));
      await tester.pumpAndSettle();
      handle.dispose();
      final presents = native.supportCalls.where(
        (c) => c.method == 'presentMenu',
      );
      expect(presents, hasLength(1));
      expect(find.byKey(_panel), findsNothing);
      final items =
          (presents.single.arguments! as Map<Object?, Object?>)['items']!
              as List<Object?>;
      expect(
        [for (final i in items) (i! as Map<Object?, Object?>)['checked']],
        [true, false, false],
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });
}
