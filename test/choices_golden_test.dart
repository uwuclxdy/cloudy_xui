// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyChoices in a block, its notes under the labels and at the ends of the
// lines, where a note with no room goes under its label.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

Widget _list({required bool atEnd}) => CloudyBlock(
  children: [
    CloudyBlockRow(
      padding: const EdgeInsets.all(CloudySpace.nested),
      child: CloudyChoices<int>(
        value: 1,
        onChanged: (_) {},
        semanticLabel: 'Mode',
        notesAtEnd: atEnd,
        options: const [
          CloudySelectOption(
            value: 0,
            label: 'Ask first',
            note: 'Every edit',
            leading: CloudyIcon(CloudyIcons.settings),
          ),
          CloudySelectOption(
            value: 1,
            label: 'Plan only',
            note: 'Reads and plans, and changes nothing at all',
            leading: CloudyIcon(CloudyIcons.file),
          ),
          CloudySelectOption(
            value: 2,
            label: 'Allow all',
            note: 'Nothing asks',
            leading: CloudyIcon(CloudyIcons.info),
            enabled: false,
          ),
        ],
      ),
    ),
  ],
);

void main() {
  goldenTest(
    'choices',
    fileName: 'choices',
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        for (final brightness in Brightness.values)
          for (final (label, scaler) in cloudyGoldenScales)
            cloudyScenario(
              name: '${brightness.name} $label',
              brightness: brightness,
              textScaler: scaler,
              singleGround: true,
              childBuilder: () => SizedBox(
                width: 340,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: CloudySpace.between,
                  children: [_list(atEnd: false), _list(atEnd: true)],
                ),
              ),
            ),
      ],
    ),
  );
}
