// The callout family: all four variants, both brightnesses, both text scales,
// on the page and card grounds.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';

import 'helpers/golden_harness.dart';
import 'helpers/sample_icons.dart';

void main() {
  goldenTest(
    'callout variants',
    fileName: 'callout',
    builder: () => GoldenTestGroup(
      children: [
        for (final variant in CloudyCalloutVariant.values)
          ...cloudyCorners(
            namePrefix: variant.name,
            childBuilder: () => CloudyCallout(
              title: 'Heads up',
              body: 'Your free trial ends in 3 days.',
              variant: variant,
              icon: const SampleGlyph(),
            ),
          ),
      ],
    ),
  );
}
