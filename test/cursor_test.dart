// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The mouse cursor each family resolves under a mouse at its centre, enabled,
// busy and disabled, against the web rule it ports (components.css):
//   clickable: `cursor: pointer` on .btn, .close, .toggle, .checkbox-label /
//   .radio-label, .tab-box, .tab, .setting-row with an
//   enabled toggle, .select-trigger, .legend-toggle, .nav-item,
//   .disclosure summary, .th-sort, .code-copy, .slider, .swatch,
//   .card-interactive, a table row holding an enabled select box (the port
//   keys the swatch, the card and the row off their tap callback: a static
//   one defers);
//   a busy `.btn-loading` (a `<button>` with no `disabled`) keeps the
//   pointer, so a busy button resolves the click hand like an enabled one;
//   disabled: `cursor: not-allowed; pointer-events: none` on .btn:disabled,
//   .toggle:disabled, .input:disabled, .select-trigger:disabled, so the
//   cursor is whatever sits beneath: here a help-cursor region under every
//   sample, which a deferring control shows through.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/chart_samples.dart';

const MouseCursor _beneath = SystemMouseCursors.help;

Widget _table({ValueChanged<Set<Object>>? onSelectionChanged}) =>
    CloudyDataTable(
      columns: const [
        CloudyTableColumn(label: 'Service'),
        CloudyTableColumn(label: 'Region'),
      ],
      rows: const [
        CloudyTableRow(key: 'api', cells: [Text('api'), Text('us-east-1')]),
      ],
      onSelectionChanged: onSelectionChanged,
    );

Future<MouseCursor?> _cursorOver(
  WidgetTester tester,
  Widget sample,
  Finder target,
) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
      home: Scaffold(
        body: MouseRegion(
          cursor: _beneath,
          child: SizedBox.expand(
            child: Center(child: SingleChildScrollView(child: sample)),
          ),
        ),
      ),
    ),
  );
  final gesture = await tester.createGesture(
    kind: PointerDeviceKind.mouse,
    pointer: 1,
  );
  await gesture.addPointer(location: Offset.zero);
  addTearDown(gesture.removePointer);
  await gesture.moveTo(tester.getCenter(target.first));
  await tester.pump();
  return RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1);
}

void main() {
  const click = SystemMouseCursors.click;

  final cases = <(String, Widget, Finder, MouseCursor)>[
    (
      'button',
      CloudyButton(label: 'Save', onPressed: () {}),
      find.byType(CloudyButton),
      click,
    ),
    (
      'button disabled',
      const CloudyButton(label: 'Save'),
      find.byType(CloudyButton),
      _beneath,
    ),
    (
      'button busy',
      CloudyButton(label: 'Save', onPressed: () {}, loading: true),
      find.byType(CloudyButton),
      click,
    ),
    (
      'removable tag',
      CloudyTag('rust', onRemove: () {}, removeLabel: 'Remove rust'),
      find.byType(CloudyTag),
      click,
    ),
    (
      'toggle',
      CloudyToggle(value: true, onChanged: (_) {}, semanticLabel: 'Sync'),
      find.byType(CloudyToggle),
      click,
    ),
    (
      'toggle disabled',
      const CloudyToggle(value: true, onChanged: null, semanticLabel: 'Sync'),
      find.byType(CloudyToggle),
      _beneath,
    ),
    (
      'checkbox',
      CloudyCheckbox(value: false, onChanged: (_) {}, label: 'Email me'),
      find.byType(CloudyCheckbox),
      click,
    ),
    (
      'checkbox disabled',
      const CloudyCheckbox(value: false, onChanged: null, label: 'Email me'),
      find.byType(CloudyCheckbox),
      _beneath,
    ),
    (
      'radio',
      CloudyCheckbox(
        value: false,
        onChanged: (_) {},
        label: 'Daily',
        variant: CloudyCheckboxVariant.radio,
      ),
      find.byType(CloudyCheckbox),
      click,
    ),
    (
      'segmented',
      CloudySegmented(
        segments: const ['Day', 'Week'],
        selectedIndex: 0,
        onSelected: (_) {},
      ),
      find.text('Week'),
      click,
    ),
    (
      'tabs',
      CloudyTabs(
        tabs: const [CloudyTab('Overview'), CloudyTab('Logs')],
        selectedIndex: 0,
        onSelected: (_) {},
      ),
      find.text('Logs'),
      click,
    ),
    (
      'setting row with a switch',
      CloudySettingRow(label: 'Sync', value: true, onChanged: (_) {}),
      find.byType(CloudySettingRow),
      click,
    ),
    (
      'setting row with a switch, disabled',
      const CloudySettingRow(label: 'Sync', value: true),
      find.byType(CloudySettingRow),
      _beneath,
    ),
    (
      'select trigger',
      CloudySelect<String>(
        value: 'Weekly',
        options: const [CloudySelectOption(value: 'Weekly', label: 'Weekly')],
        onChanged: (_) {},
        semanticLabel: 'Interval',
      ),
      find.byType(CloudySelect<String>),
      click,
    ),
    (
      'select trigger disabled',
      const CloudySelect<String>(
        value: 'Weekly',
        options: [CloudySelectOption(value: 'Weekly', label: 'Weekly')],
        onChanged: null,
        semanticLabel: 'Interval',
      ),
      find.byType(CloudySelect<String>),
      _beneath,
    ),
    (
      'chart legend toggle',
      SizedBox(width: 600, child: chartLineSample()),
      find.text('errors'),
      click,
    ),
    (
      'disclosure summary',
      const CloudyDisclosure(title: 'Details', child: Text('Body')),
      find.text('Details'),
      click,
    ),
    (
      'data table sort header',
      CloudyDataTable(
        columns: const [
          CloudyTableColumn(label: 'Service', sortKey: 'name'),
          CloudyTableColumn(label: 'Region'),
        ],
        rows: const [
          CloudyTableRow(key: 'api', cells: [Text('api'), Text('us-east-1')]),
        ],
        onSortChanged: (_) {},
      ),
      find.text('Service'),
      click,
    ),
    (
      'input',
      const SizedBox(
        width: 240,
        child: CloudyInput(placeholder: 'Search', semanticLabel: 'Search'),
      ),
      find.byType(CloudyInput),
      SystemMouseCursors.text,
    ),
    (
      'input disabled',
      const SizedBox(
        width: 240,
        child: CloudyInput(
          placeholder: 'Search',
          enabled: false,
          semanticLabel: 'Search',
        ),
      ),
      find.byType(CloudyInput),
      _beneath,
    ),
    (
      'code block copy',
      SizedBox(
        width: 400,
        child: CloudyCodeBlock(code: 'cargo build', onCopy: () {}),
      ),
      find.byKey(const ValueKey('cloudyCodeCopy')),
      click,
    ),
    (
      'slider',
      SizedBox(width: 240, child: CloudySlider(value: 40, onChanged: (_) {})),
      find.byType(CloudySlider),
      click,
    ),
    (
      'swatch',
      CloudySwatch(
        color: const Color(0xFF3A88C9),
        onTap: () {},
        semanticLabel: 'pick',
      ),
      find.byKey(const ValueKey('cloudySwatchBody')),
      click,
    ),
    (
      'swatch with no tap',
      const CloudySwatch(color: Color(0xFF3A88C9)),
      find.byKey(const ValueKey('cloudySwatchBody')),
      _beneath,
    ),
    (
      'interactive card',
      CloudyCard(onTap: () {}, child: const Text('Deployment')),
      find.text('Deployment'),
      click,
    ),
    (
      'static card',
      const CloudyCard(child: Text('Deployment')),
      find.text('Deployment'),
      _beneath,
    ),
    (
      'selectable table row',
      _table(onSelectionChanged: (_) {}),
      find.text('us-east-1'),
      click,
    ),
    (
      'selectable table row, on its select box',
      _table(onSelectionChanged: (_) {}),
      find.byType(CloudyCheckbox),
      click,
    ),
    ('table row with no selection', _table(), find.text('us-east-1'), _beneath),
  ];

  for (final (name, sample, target, expected) in cases) {
    testWidgets(
      '$name resolves ${expected == _beneath ? 'what sits beneath' : expected}',
      (tester) async {
        expect(await _cursorOver(tester, sample, target), expected);
      },
    );
  }
}
