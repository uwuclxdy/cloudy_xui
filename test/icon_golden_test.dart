// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The icon family: every sprite glyph at the base rung, then one glyph on
// each rung of the ladder, in the ambient text-2 colour. Both brightnesses,
// both text scales, on the page and card grounds.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

class _Sheet extends StatelessWidget {
  /// Constructs the sheet.
  // ignore: unnecessary_type_name_in_constructor
  const _Sheet();

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return IconTheme(
      data: IconThemeData(color: p.text2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: CloudySpace.s3,
        children: [
          SizedBox(
            width: 14 * 16 + 13 * CloudySpace.s2,
            child: Wrap(
              spacing: CloudySpace.s2,
              runSpacing: CloudySpace.s2,
              children: [
                for (final glyph in CloudyIcons.values)
                  CloudyIcon(glyph, size: CloudyIconSize.base),
              ],
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: CloudySpace.s3,
            children: [
              for (final rung in CloudyIconSize.values)
                CloudyIcon(CloudyIcons.settings, size: rung),
            ],
          ),
        ],
      ),
    );
  }
}

void main() {
  goldenTest(
    'icon set and ladder',
    fileName: 'icon',
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        ...cloudyCorners(namePrefix: 'set', childBuilder: () => const _Sheet()),
      ],
    ),
  );
}
