// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The glass panes off glass (Android here, and everywhere native glass is
// off): a bar pane on its tonal surface with the web's bottom hairline, a
// panel pane on its block corners with none, the text inside reading the
// unre-floored steps. Both brightnesses, both text scales, page and card.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

// The room beside the bar pane's text, in px.
const double _barPad = 16;

class _Panes extends StatelessWidget {
  /// Constructs the two-pane sample.
  // ignore: unnecessary_type_name_in_constructor
  const _Panes();

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final scaler = MediaQuery.textScalerOf(context);
    return CloudyGlassHost(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: CloudySpace.part,
        children: [
          CloudyGlassPane(
            material: CloudyGlassMaterial.bar,
            shape: const CloudyGlassShape.capsule(),
            tonal: p.surface1,
            tonalRadius: BorderRadius.zero,
            tonalBorder: Border(bottom: BorderSide(color: p.lineSoft)),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: _barPad,
                vertical: CloudySpace.inset,
              ),
              child: Text(
                'Library',
                style: CloudyType.scaled(
                  CloudyType.name,
                  scaler,
                ).copyWith(color: p.text),
              ),
            ),
          ),
          CloudyGlassPane(
            material: CloudyGlassMaterial.panel,
            shape: const CloudyGlassShape.radius(CloudyRadii.block),
            tonal: p.surface1,
            tonalRadius: CloudyRadii.allBlock,
            child: Padding(
              padding: const EdgeInsets.all(CloudySpace.inset),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Rename',
                    style: CloudyType.row.copyWith(color: p.text2),
                  ),
                  Text(
                    'Ctrl R',
                    style: CloudyType.note.copyWith(color: p.text3),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

void main() {
  goldenTest(
    'glass panes, tonal',
    fileName: 'glass_tonal',
    builder: () => GoldenTestGroup(
      children: [
        ...cloudyCorners(
          namePrefix: 'tonal',
          childBuilder: () => const _Panes(),
        ),
      ],
    ),
  );
}
