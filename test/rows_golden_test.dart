// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Rows and what holds them, on a phone's width: a group in its tray, the
// cards, an open disclosure, the tabs, the trail and the side menu.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

Widget _column(List<Widget> children) => SizedBox(
  width: 377,
  child: Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: CloudySpace.between,
    children: children,
  ),
);

Widget _rows() => _column([
  CloudyGroup(
    'Notifications',
    leading: const CloudyIcon(CloudyIcons.bell),
    value: '3',
    children: [
      CloudySettingRow(
        label: 'A backup fails',
        description: 'Also when the app is closed',
        value: true,
        onChanged: (_) {},
      ),
      const CloudySettingRow(label: 'A disk is full', value: false),
      CloudySettingRow(
        label: 'Keep for',
        slider: CloudySlider(value: 30, onChanged: (_) {}),
      ),
      CloudySettingRow(
        label: 'Export',
        control: CloudyButton(label: 'Export', onPressed: () {}),
      ),
      CloudySettingRow(
        label: 'What to export',
        control: CloudyButton(
          label: 'Everything of the last twelve months',
          onPressed: () {},
        ),
      ),
      CloudyRow(
        'kitchen',
        leading: const CloudyIcon(CloudyIcons.user),
        value: 'Online',
        opens: true,
        onPressed: () {},
      ),
      const CloudyDisclosure(title: 'Advanced', child: Text('Port 8443')),
    ],
  ),
  CloudyRow('Disconnect', danger: true, note: 'Asks first', onPressed: () {}),
]);

Widget _cards() => _column([
  const CloudyCard(
    child: CloudyCardTitle(
      'nightly',
      note: 'Every day at 3:00',
      pills: [Text('live')],
    ),
  ),
  const CloudyCard(
    child: CloudyCardTitle(
      'documents and pictures',
      large: true,
      pills: [Text('running since this morning'), Text('2 waiting')],
    ),
  ),
  CloudyShortcutCard(
    'Backups',
    leading: const CloudyIcon(CloudyIcons.upload),
    figure: '1 needs you',
    aside: '4 h ago',
    line: 'photos: the disk is full',
    tone: CloudyTone.needsYou,
    onPressed: () {},
  ),
  CloudyTabs(
    tabs: const [
      CloudyTab('Newest'),
      CloudyTab('Folders', badge: '3'),
    ],
    selectedIndex: 1,
    onSelected: (_) {},
  ),
]);

void main() {
  for (final (name, sample) in [('rows', _rows), ('cards', _cards)]) {
    goldenTest(
      '$name at rest',
      fileName: 'phone_$name',
      builder: () => GoldenTestGroup(
        columns: 4,
        children: [
          for (final brightness in Brightness.values)
            for (final (label, scaler) in cloudyGoldenScales)
              cloudyScenario(
                name: '${brightness.name} $label',
                brightness: brightness,
                textScaler: scaler,
                singleGround: true,
                childBuilder: sample,
              ),
        ],
      ),
    );
  }
}
