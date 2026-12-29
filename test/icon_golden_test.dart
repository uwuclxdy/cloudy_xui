// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The icon family: every sprite glyph at the text size, then one glyph at
// each size, in the ambient text-2 colour. Both brightnesses, both text
// scales, on the page and card grounds.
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
        spacing: CloudySpace.part,
        children: [
          SizedBox(
            width: 14 * 16 + 13 * CloudySpace.between,
            child: Wrap(
              spacing: CloudySpace.between,
              runSpacing: CloudySpace.between,
              children: [
                for (final glyph in CloudyIcons.values)
                  CloudyIcon(glyph, size: CloudyIconSize.text),
              ],
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: CloudySpace.part,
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
