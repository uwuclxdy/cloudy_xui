// The setting rows' pointer and keyboard states, one per golden (a mouse
// hovers one row, focus sits on one control): the hover fill on a switch row,
// on a control row and on the edge row's corners, and the focus ring on a
// switch row's track. The hover fill fades on the tint clock, so each golden
// captures it settled. Fine pointer (macOS), page ground; the corner is in the
// file name.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/button_samples.dart' show hoverAll;
import 'helpers/golden_harness.dart';
import 'helpers/setting_row_samples.dart';

Interaction _hoverSettled(Finder finder) => (tester) async {
  final restore = await hoverAll(finder)(tester);
  await tester.pump(CloudyMotion.tint);
  return restore;
};

class _Focused extends StatefulWidget {
  /// Constructs the auto-focused sample.
  // ignore: unnecessary_type_name_in_constructor
  const _Focused();

  @override
  State<_Focused> createState() => _FocusedState();
}

class _FocusedState extends State<_Focused> {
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
  Widget build(BuildContext context) =>
      windowSample(1280, settingRowsSample(focusNode: _node, autofocus: true));
}

void main() {
  const hovers = <(String, String)>[
    ('switch', 'Auto-scale instances'),
    ('control', 'Default region'),
    ('disabled', 'Telemetry'),
  ];
  for (final brightness in Brightness.values) {
    for (final (scaleLabel, scaler) in cloudyGoldenScales) {
      for (final (name, label) in hovers) {
        goldenTest(
          'setting row hover $name ${brightness.name} $scaleLabel',
          fileName: 'setting_row_hover_${name}_${brightness.name}_$scaleLabel',
          whilePerforming: _hoverSettled(find.text(label)),
          builder: () => GoldenTestGroup(
            children: [
              cloudyScenario(
                name: 'hover $name',
                brightness: brightness,
                textScaler: scaler,
                platform: TargetPlatform.macOS,
                singleGround: true,
                childBuilder: () => windowSample(1280, settingRowsSample()),
              ),
            ],
          ),
        );
      }
      goldenTest(
        'setting row focused ${brightness.name} $scaleLabel',
        fileName: 'setting_row_focused_${brightness.name}_$scaleLabel',
        builder: () => GoldenTestGroup(
          children: [
            cloudyScenario(
              name: 'focused',
              brightness: brightness,
              textScaler: scaler,
              platform: TargetPlatform.macOS,
              singleGround: true,
              childBuilder: () => const _Focused(),
            ),
          ],
        ),
      );
    }
  }
}
