// The select trigger rest, disabled, invalid and open states, both
// brightnesses, both text scales, on the page and card grounds, under a fine
// pointer (macOS) so the 36px ladder shows; one coarse row (iOS) renders the
// 44px floor.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

void _noop() {}

Widget _bounded(Widget child) => SizedBox(width: 220, child: child);

void main() {
  goldenTest(
    'select trigger rest, disabled, invalid and open',
    fileName: 'select_trigger_static',
    builder: () => GoldenTestGroup(
      columns: 6,
      children: [
        ...cloudyCorners(
          namePrefix: 'rest',
          platform: TargetPlatform.macOS,
          childBuilder: () => _bounded(
            const CloudySelectTrigger(value: 'Production', onPressed: _noop),
          ),
        ),
        ...cloudyCorners(
          namePrefix: 'disabled',
          platform: TargetPlatform.macOS,
          childBuilder: () => _bounded(
            const CloudySelectTrigger(value: 'Production', onPressed: null),
          ),
        ),
        ...cloudyCorners(
          namePrefix: 'invalid',
          platform: TargetPlatform.macOS,
          childBuilder: () => _bounded(
            const CloudySelectTrigger(
              value: 'Production',
              onPressed: _noop,
              invalid: true,
            ),
          ),
        ),
        ...cloudyCorners(
          namePrefix: 'open',
          platform: TargetPlatform.macOS,
          childBuilder: () => _bounded(
            const CloudySelectTrigger(
              value: 'Production',
              onPressed: _noop,
              expanded: true,
            ),
          ),
        ),
        cloudyScenario(
          name: 'coarse dark 1.0x',
          brightness: Brightness.dark,
          textScaler: TextScaler.noScaling,
          platform: TargetPlatform.iOS,
          childBuilder: () => _bounded(
            const CloudySelectTrigger(value: 'Production', onPressed: _noop),
          ),
        ),
      ],
    ),
  );
}
