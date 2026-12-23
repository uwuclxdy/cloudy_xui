// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The filter bar with its picker: closed (the search, the `.btn-secondary
// .btn-sm` filter button, the chips) at both scales on a fine pointer, and on
// a coarse one; then open, its checkbox rows ticked as the chips read. Both
// brightnesses, on the page and card grounds; the open picker paints in an
// Overlay, so each open sample carries its own.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

void _noop(CloudyFilter _) {}

const _options = [
  CloudyFilter(id: 'live', label: 'live'),
  CloudyFilter(id: 'pending', label: 'pending'),
  CloudyFilter(id: 'failed', label: 'failed'),
];

const _filters = [
  CloudyFilter(id: 'live', label: 'live'),
  CloudyFilter(id: 'failed', label: 'failed'),
];

Widget _bar() => const SizedBox(
  width: 520,
  child: CloudyFilterBar(
    filters: _filters,
    options: _options,
    onAdd: _noop,
    onRemove: _noop,
    pickerLabel: 'Status',
    searchPlaceholder: 'search services',
    searchLabel: 'Search services',
  ),
);

Widget _inOverlay() => SizedBox(
  width: 520,
  height: 200,
  child: Overlay(
    initialEntries: [
      OverlayEntry(
        builder: (context) =>
            Align(alignment: Alignment.topLeft, child: _bar()),
      ),
    ],
  ),
);

void main() {
  goldenTest(
    'filter bar with its picker, closed',
    fileName: 'filter_picker',
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        ...cloudyCorners(
          namePrefix: 'fine',
          platform: TargetPlatform.macOS,
          childBuilder: _bar,
        ),
        for (final brightness in Brightness.values)
          cloudyScenario(
            name: 'coarse ${brightness.name} 1.0x',
            brightness: brightness,
            textScaler: TextScaler.noScaling,
            platform: TargetPlatform.iOS,
            childBuilder: _bar,
          ),
      ],
    ),
  );
  goldenTest(
    'filter bar with its picker, open',
    fileName: 'filter_picker_open',
    whilePerforming: (tester) async {
      for (final button in tester.widgetList<CloudyButton>(
        find.byType(CloudyButton),
      )) {
        button.onPressed?.call();
      }
      await tester.pumpAndSettle();
      // A keyboard-less open focuses the last picker's first row: the
      // samples rest unfocused alike.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      return null;
    },
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        for (final brightness in Brightness.values)
          cloudyScenario(
            name: 'open ${brightness.name} 1.0x',
            brightness: brightness,
            textScaler: TextScaler.noScaling,
            platform: TargetPlatform.macOS,
            childBuilder: _inOverlay,
          ),
      ],
    ),
  );
}
