// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The CloudySelect trigger's focus state (keyboard focus): the shut
// trigger's 1px accent border plus 3px accent halo, and the invalid focus
// with its danger halo. Focus is single-primary, so each golden holds one
// focused trigger.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

void _noPick(String value) {}

class _FocusedTrigger extends StatefulWidget {
  /// Constructs the auto-focused sample.
  // ignore: unnecessary_type_name_in_constructor
  const _FocusedTrigger({required this.invalid});

  final bool invalid;

  @override
  State<_FocusedTrigger> createState() => _FocusedTriggerState();
}

class _FocusedTriggerState extends State<_FocusedTrigger> {
  final FocusNode _node = FocusNode();

  @override
  void initState() {
    super.initState();
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  }

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CloudySelect<String>(
      value: 'Production',
      options: const [
        CloudySelectOption(value: 'Production', label: 'Production'),
      ],
      onChanged: _noPick,
      invalid: widget.invalid,
      focusNode: _node,
      autofocus: true,
    );
  }
}

void main() {
  for (final invalid in [false, true]) {
    for (final brightness in Brightness.values) {
      for (final (scaleLabel, scaler) in cloudyGoldenScales) {
        goldenTest(
          'select trigger ${invalid ? 'invalid ' : ''}focus '
          '${brightness.name} $scaleLabel',
          fileName:
              'select_trigger_${invalid ? 'invalid_' : ''}focus_'
              '${brightness.name}_$scaleLabel',
          builder: () => GoldenTestGroup(
            children: [
              cloudyScenario(
                name: 'focus',
                brightness: brightness,
                textScaler: scaler,
                platform: TargetPlatform.macOS,
                singleGround: true,
                childBuilder: () => SizedBox(
                  width: 220,
                  child: _FocusedTrigger(invalid: invalid),
                ),
              ),
            ],
          ),
        );
      }
    }
  }
}
