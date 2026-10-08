// The toggle's focused state (keyboard focus on the row, the ring on the
// track). Focus is single-primary, so each golden holds one control on a fine
// pointer (macOS); the corner (brightness x text scale) is part of the file
// name. The on state also shows the page keyline separating the accent track
// from the accent ring.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

class _FocusedToggle extends StatefulWidget {
  /// Constructs the auto-focused sample.
  // ignore: unnecessary_type_name_in_constructor
  const _FocusedToggle({required this.on, required this.labelled});

  final bool on;
  final bool labelled;

  @override
  State<_FocusedToggle> createState() => _FocusedToggleState();
}

class _FocusedToggleState extends State<_FocusedToggle> {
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
    return CloudyToggle(
      value: widget.on,
      onChanged: (_) {},
      label: widget.labelled ? 'Auto-scale' : null,
      semanticLabel: widget.labelled ? null : 'Auto-scale',
      focusNode: _node,
      autofocus: true,
    );
  }
}

void main() {
  for (final on in [false, true]) {
    for (final labelled in [false, true]) {
      for (final brightness in Brightness.values) {
        for (final (scaleLabel, scaler) in cloudyGoldenScales) {
          goldenTest(
            'toggle ${labelled ? 'labelled' : 'bare'} ${on ? 'on' : 'off'} '
            'focused ${brightness.name} $scaleLabel',
            fileName:
                'toggle_focused_${labelled ? 'labelled' : 'bare'}_'
                '${on ? 'on' : 'off'}_${brightness.name}_$scaleLabel',
            builder: () => GoldenTestGroup(
              children: [
                cloudyScenario(
                  name: 'focused',
                  brightness: brightness,
                  textScaler: scaler,
                  platform: TargetPlatform.macOS,
                  singleGround: true,
                  childBuilder: () =>
                      _FocusedToggle(on: on, labelled: labelled),
                ),
              ],
            ),
          );
        }
      }
    }
  }
}
