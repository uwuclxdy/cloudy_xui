// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The input focus state (keyboard focus): the 1px accent border plus the 3px
// accent halo, and the invalid focus with its danger halo. Focus is
// single-primary, so each golden holds one focused input; the corner
// (brightness x text scale) is part of the file name.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';
import 'helpers/input_samples.dart';

class _FocusedInput extends StatefulWidget {
  /// Constructs the auto-focused sample.
  // ignore: unnecessary_type_name_in_constructor
  const _FocusedInput({required this.invalid});

  final bool invalid;

  @override
  State<_FocusedInput> createState() => _FocusedInputState();
}

class _FocusedInputState extends State<_FocusedInput> {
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
    return InputSample(
      value: widget.invalid ? 'not-an-email' : 'my-project',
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
          'input ${invalid ? 'invalid ' : ''}focus '
          '${brightness.name} $scaleLabel',
          fileName:
              'input_${invalid ? 'invalid_' : ''}focus_'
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
                  child: _FocusedInput(invalid: invalid),
                ),
              ),
            ],
          ),
        );
      }
    }
  }
}
