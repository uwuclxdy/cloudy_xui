// The empty state family, both brightnesses, both text scales, on the page and
// card grounds.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';

import 'helpers/golden_harness.dart';
import 'helpers/sample_icons.dart';

void main() {
  goldenTest(
    'empty state',
    fileName: 'empty_state',
    builder: () => GoldenTestGroup(
      children: [
        ...cloudyCorners(
          namePrefix: 'no deploys',
          childBuilder: () => CloudyEmptyState(
            title: 'No deploys yet',
            lede: 'Push a branch to see one here.',
            icon: const SampleGlyph(),
            action: CloudyButton(label: 'Deploy now', onPressed: () {}),
          ),
        ),
      ],
    ),
  );
}
