// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The controls side by side, each in the states an app shows it in, on the page
// and on the blocks they lie on.
import 'dart:async';

import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

void _noop([Object? _]) {}

Widget _row(List<Widget> children) =>
    Wrap(spacing: 8, runSpacing: 8, children: children);

Widget _buttons({VoidCallback? onPressed = _noop, bool loading = false}) =>
    _row([
      for (final variant in CloudyButtonVariant.values) ...[
        CloudyButton(
          label: 'Deploy',
          variant: variant,
          loading: loading,
          onPressed: onPressed,
        ),
        CloudyButton(
          icon: CloudyIcons.copy,
          semanticLabel: 'Copy',
          round: variant == CloudyButtonVariant.fill,
          variant: variant,
          loading: loading,
          onPressed: onPressed,
        ),
      ],
    ]);

Widget _controls() => Column(
  mainAxisSize: MainAxisSize.min,
  crossAxisAlignment: CrossAxisAlignment.start,
  spacing: 12,
  children: [
    _buttons(),
    _buttons(onPressed: null),
    _buttons(loading: true),
    _row([
      for (final size in CloudyButtonSize.values)
        CloudyButton(label: size.name, size: size, onPressed: _noop),
      const CloudyButton(label: 'Pill', round: true, onPressed: _noop),
    ]),
    CloudyBlock(
      children: [
        for (final live in [true, false])
          CloudyBlockRow(
            child: _row([
              for (final on in [true, false])
                CloudyToggle(
                  value: on,
                  semanticLabel: 'Sync',
                  onChanged: live ? _noop : null,
                ),
              for (final value in [true, false, null])
                CloudyCheckbox(
                  value: value,
                  semanticLabel: 'All',
                  onChanged: live ? _noop : null,
                ),
              for (final value in [true, false])
                CloudyCheckbox(
                  variant: CloudyCheckboxVariant.radio,
                  value: value,
                  semanticLabel: 'One',
                  onChanged: live ? _noop : null,
                ),
            ]),
          ),
        const CloudyBlockRow(
          padding: EdgeInsets.symmetric(horizontal: CloudySpace.inset),
          child: CloudyCheckbox(
            value: true,
            label: 'Weekly report',
            onChanged: _noop,
          ),
        ),
        CloudyBlockRow(
          child: CloudySegmented(
            segments: const ['Off', '22 to 8', '0 to 9'],
            selectedIndex: 1,
            onSelected: _noop,
          ),
        ),
        for (final live in [true, false])
          CloudyBlockRow(
            padding: const EdgeInsets.symmetric(horizontal: CloudySpace.inset),
            child: CloudySlider(value: 80, enabled: live, onChanged: _noop),
          ),
        const CloudyBlockRow(
          child: Row(
            spacing: 12,
            children: [
              Expanded(child: CloudyProgress(value: 0.6)),
              CloudySpinner(),
            ],
          ),
        ),
        CloudyBlockRow(
          child: _row([
            const CloudySendButton(onSend: null),
            const CloudySendButton(onSend: _noop),
            const CloudySendButton(onSend: null, onStop: _noop),
            const CloudySendButton(onSend: _noop, onStop: _noop),
            CloudyUnavailable(
              why: 'desktop is offline.',
              onWhy: _noop,
              child: CloudyButton(
                label: 'Restart',
                variant: CloudyButtonVariant.fill,
                onPressed: () {},
              ),
            ),
          ]),
        ),
      ],
    ),
    for (final tone in [CloudyTone.needsYou, CloudyTone.stopped])
      CloudyBlock(
        tone: tone,
        children: [CloudyBlockRow(child: _buttons())],
      ),
  ],
);

void main() {
  for (final brightness in Brightness.values) {
    for (final (label, scaler) in cloudyGoldenScales) {
      unawaited(
        goldenTest(
          'controls ${brightness.name} $label',
          fileName: 'controls_${brightness.name}_$label',
          builder: () => cloudyScenario(
            name: 'controls',
            brightness: brightness,
            textScaler: scaler,
            disableAnimations: true,
            singleGround: true,
            childBuilder: () => SizedBox(width: 377, child: _controls()),
          ),
        ),
      );
    }
  }
}
