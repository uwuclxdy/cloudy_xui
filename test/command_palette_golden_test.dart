// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyCommandPalette off glass (Android here): the flat scrim, the panel
// 10% down at its top centre, the search head with the Esc keycap, two groups
// under tracked labels with the first row active and keycap hints on
// surface-2; and the no-match line. Both brightnesses, both text scales. The
// open palette paints in an Overlay, so each sample carries its own, with
// the window pinned through MediaQuery (the 10% and 60% rules read it).
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

const Size _window = Size(420, 480);

class _Sample extends StatelessWidget {
  /// Constructs one open palette in its own overlay.
  // ignore: unnecessary_type_name_in_constructor
  const _Sample({required this.query});

  final String query;

  @override
  Widget build(BuildContext context) {
    return SizedBox.fromSize(
      size: _window,
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(size: _window),
        child: Overlay(
          initialEntries: [
            OverlayEntry(
              builder: (context) => CloudyCommandPalette(
                open: true,
                onOpenChanged: (_) {},
                query: query,
                onQueryChanged: (_) {},
                placeholder: 'Search commands',
                groups: [
                  CloudyPaletteGroup('Navigate', [
                    CloudyPaletteItem(
                      label: 'Go to deployments',
                      icon: CloudyIcons.arrowRight,
                      keys: const ['G', 'D'],
                      onPressed: () {},
                    ),
                    CloudyPaletteItem(
                      label: 'Go to logs',
                      icon: CloudyIcons.arrowRight,
                      keys: const ['G', 'L'],
                      onPressed: () {},
                    ),
                  ]),
                  CloudyPaletteGroup('Create', [
                    CloudyPaletteItem(
                      label: 'New project',
                      icon: CloudyIcons.plus,
                      keys: const ['⌘', 'N'],
                      onPressed: () {},
                    ),
                  ]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void main() {
  goldenTest(
    'command palette, tonal',
    fileName: 'command_palette_tonal',
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        for (final brightness in Brightness.values)
          for (final (label, scaler) in cloudyGoldenScales)
            for (final query in ['', 'deploy logs'])
              cloudyScenario(
                name:
                    '${query.isEmpty ? 'rest' : 'no match'} '
                    '${brightness.name} $label',
                brightness: brightness,
                textScaler: scaler,
                singleGround: true,
                childBuilder: () => _Sample(query: query),
              ),
      ],
    ),
  );
}
