// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The menu off glass, open over its anchor: rows, a cut, a row that cannot
// be undone, one that cannot be used. The open menu paints in an Overlay, so
// each sample carries its own.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/menu.dart' show CloudyAnchoredMenu;
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

class _Sample extends StatefulWidget {
  /// Constructs one menu in its own overlay.
  // ignore: unnecessary_type_name_in_constructor
  const _Sample();

  @override
  State<_Sample> createState() => _SampleState();
}

class _SampleState extends State<_Sample> {
  bool _open = true;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 260,
      height: 300,
      child: Overlay(
        initialEntries: [
          OverlayEntry(
            builder: (context) => Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.all(CloudySpace.inset),
                child: CloudyAnchoredMenu(
                  open: _open,
                  onOpenChanged: (open) => setState(() => _open = open),
                  anchor: CloudyButton(
                    label: 'Actions',
                    onPressed: () => setState(() => _open = !_open),
                  ),
                  items: [
                    CloudyMenuItem(
                      label: 'Rename',
                      icon: CloudyIcons.edit,
                      onPressed: () {},
                    ),
                    CloudyMenuItem(
                      label: 'Duplicate',
                      icon: CloudyIcons.copy,
                      onPressed: () {},
                    ),
                    const CloudyMenuDivider(),
                    CloudyMenuItem(
                      label: 'Delete',
                      icon: CloudyIcons.trash,
                      danger: true,
                      onPressed: () {},
                    ),
                    const CloudyMenuItem(label: 'Archive'),
                  ],
                ),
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
    'menu, tonal, open',
    fileName: 'menu_tonal',
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        for (final brightness in Brightness.values)
          for (final (label, scaler) in cloudyGoldenScales)
            cloudyScenario(
              name: 'open ${brightness.name} $label',
              brightness: brightness,
              textScaler: scaler,
              platform: TargetPlatform.macOS,
              singleGround: true,
              childBuilder: () => const _Sample(),
            ),
      ],
    ),
  );
}
