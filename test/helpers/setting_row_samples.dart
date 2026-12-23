// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The setting-row golden samples: the web reference's four rows (a switch, an
// input, a select, a disabled switch) in one card, a card with a header and
// footer around two rows, and a card of slider rows, at the 480px the Chrome
// measurement used.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'input_samples.dart';

void _noop(bool value) {}

void _noPick(String value) {}

/// The regions a sample select offers.
const List<CloudySelectOption<String>> sampleRegions = [
  CloudySelectOption(value: 'eu-west-2', label: 'eu-west-2'),
  CloudySelectOption(value: 'us-east-1', label: 'us-east-1'),
  CloudySelectOption(value: 'ap-south-1', label: 'ap-south-1'),
];

/// The four-row settings card.
Widget settingRowsSample({FocusNode? focusNode, bool autofocus = false}) {
  return SizedBox(
    width: 480,
    child: CloudySettingsCard(
      rows: [
        CloudySettingRow(
          label: 'Auto-scale instances',
          description: 'Add workers when queue depth passes 100.',
          value: true,
          onChanged: _noop,
          focusNode: focusNode,
          autofocus: autofocus,
        ),
        const CloudySettingRow(
          label: 'Instance limit',
          description: 'Hard cap for the worker pool.',
          control: InputSample(value: '12', variant: CloudyInputVariant.number),
        ),
        const CloudySettingRow(
          label: 'Default region',
          description: 'Where new services deploy.',
          control: CloudySelect<String>(
            value: 'eu-west-2',
            options: sampleRegions,
            onChanged: _noPick,
          ),
        ),
        const CloudySettingRow(
          label: 'Telemetry',
          description: 'Off until the trial resumes.',
          value: false,
        ),
      ],
    ),
  );
}

/// A card whose title and save line keep the 20px gutter around two rows.
Widget settingCardSample() {
  return SizedBox(
    width: 480,
    child: CloudySettingsCard(
      header: Builder(
        builder: (context) => Text(
          'Scaling',
          style: CloudyType.lg.copyWith(
            color: CloudyTokens.of(context).palette.text,
          ),
        ),
      ),
      rows: const [
        CloudySettingRow(
          label: 'Scale to zero',
          description: 'Stop every worker when the queue is empty.',
          value: false,
          onChanged: _noop,
        ),
        CloudySettingRow(
          label: 'Warm pool',
          description: 'Workers kept ready between bursts.',
          control: InputSample(value: '2', variant: CloudyInputVariant.number),
        ),
      ],
      footer: Builder(
        builder: (context) => Text(
          'Saved 2 minutes ago',
          style: CloudyType.sm.copyWith(
            color: CloudyTokens.of(context).palette.text3,
          ),
        ),
      ),
    ),
  );
}

void _noSlide(double value) {}

/// A card of two slider rows: one with an app's formatter and a
/// description, one with the plain number.
Widget settingSliderSample() {
  return SizedBox(
    width: 480,
    child: CloudySettingsCard(
      rows: [
        CloudySettingRow(
          label: 'Most instances in a spike',
          description: 'Workers added when traffic jumps.',
          slider: CloudySlider(
            value: 6,
            min: 1,
            max: 20,
            format: (v) => '${v.round()} instances',
            onChanged: _noSlide,
          ),
        ),
        const CloudySettingRow(
          label: 'Volume',
          slider: CloudySlider(value: 40, onChanged: _noSlide),
        ),
      ],
    ),
  );
}

/// [child] laid out in a window [width] wide: the rows sit beside their text
/// over 768px and stack at or under it, whatever size the golden renders at.
Widget windowSample(double width, Widget child) {
  return Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(size: Size(width, 900)),
      child: child,
    ),
  );
}
