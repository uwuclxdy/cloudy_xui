// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyPopover off glass (Android here, and everywhere native glass is off):
// surface1 on r2 with the float coats and the lit-2 edge (a top edge dark, a
// bottom edge light), menu-like rows in the 4px gutter, and full-bleed bands
// cut to the r2 corners. Both brightnesses, both text scales, page and card.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

class _Popovers extends StatelessWidget {
  /// Constructs the two-popover sample.
  // ignore: unnecessary_type_name_in_constructor
  const _Popovers();

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final scaler = MediaQuery.textScalerOf(context);
    final text = CloudyType.scaled(CloudyType.base, scaler);
    Widget row(String label, Color color) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
      child: Text(label, style: text.copyWith(color: color)),
    );
    Widget band(String label) => ColoredBox(
      color: p.surface2,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: CloudySpace.s2,
          horizontal: 14,
        ),
        child: Text(label, style: text.copyWith(color: p.text)),
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: CloudySpace.s5,
      children: [
        SizedBox(
          width: 180,
          child: CloudyPopover(
            child: Padding(
              padding: const EdgeInsets.all(CloudySpace.s1),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  row('Rename', p.text2),
                  row('Duplicate', p.text2),
                  row('Delete', p.danger),
                ],
              ),
            ),
          ),
        ),
        SizedBox(
          width: 180,
          child: CloudyPopover(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                band('Search'),
                row('Go to logs', p.text2),
                band('2 results'),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

void main() {
  goldenTest(
    'popover, tonal',
    fileName: 'popover_tonal',
    builder: () => GoldenTestGroup(
      children: [
        ...cloudyCorners(
          namePrefix: 'tonal',
          childBuilder: () => const _Popovers(),
        ),
      ],
    ),
  );
}
