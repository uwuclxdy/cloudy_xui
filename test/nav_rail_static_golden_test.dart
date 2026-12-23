// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The rest states (expanded: group labels, the active row's band and grown
// dot, a dimmed glyph; folded: the 66px rail, every dot 6px, the active
// row's band as its pill): both brightnesses, both text scales, plus one
// coarse column (iOS) with its rows at the 44px floor. The rail is its own
// surface, so each sample sits on the page ground alone. The head's golden adds
// the mark, the wordmark, the chevron and the row badges at rest and on the
// active band, open and folded, at the coarse floor, with no chevron, and with
// every text longer than its slot. The edges golden mirrors the rail right to
// left, its border staying on the right, and clips a column shorter than its
// head.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';
import 'helpers/nav_rail_samples.dart';

List<Widget> _corners(String prefix, Widget Function() child) => [
  for (final brightness in Brightness.values)
    for (final (label, scaler) in cloudyGoldenScales)
      cloudyScenario(
        name: '$prefix ${brightness.name} $label',
        brightness: brightness,
        textScaler: scaler,
        platform: TargetPlatform.macOS,
        singleGround: true,
        childBuilder: child,
      ),
];

void main() {
  goldenTest(
    'nav rail rest',
    fileName: 'nav_rail_static',
    builder: () => GoldenTestGroup(
      columns: 5,
      children: [
        ..._corners('expanded', cloudyNavRailSample),
        cloudyScenario(
          name: 'expanded coarse dark 1.0x',
          brightness: Brightness.dark,
          textScaler: TextScaler.noScaling,
          platform: TargetPlatform.iOS,
          singleGround: true,
          childBuilder: () =>
              SizedBox(height: 360, child: cloudyNavRailSample()),
        ),
        ..._corners('rail', () => cloudyNavRailSample(collapsed: true)),
      ],
    ),
  );

  goldenTest(
    'nav rail head',
    fileName: 'nav_rail_head',
    builder: () => GoldenTestGroup(
      columns: 4,
      children: [
        ..._corners('open', cloudyNavRailHeadSample),
        ..._corners('folded', () => cloudyNavRailHeadSample(collapsed: true)),
        for (final collapsed in [false, true])
          cloudyScenario(
            name: '${collapsed ? 'folded' : 'open'} coarse dark 1.0x',
            brightness: Brightness.dark,
            textScaler: TextScaler.noScaling,
            platform: TargetPlatform.iOS,
            singleGround: true,
            childBuilder: () => cloudyNavRailHeadSample(collapsed: collapsed),
          ),
        cloudyScenario(
          name: 'no chevron dark 1.0x',
          brightness: Brightness.dark,
          textScaler: TextScaler.noScaling,
          platform: TargetPlatform.macOS,
          singleGround: true,
          childBuilder: () => cloudyNavRailHeadSample(chevron: false),
        ),
        cloudyScenario(
          name: 'overflow dark 1.0x',
          brightness: Brightness.dark,
          textScaler: TextScaler.noScaling,
          platform: TargetPlatform.macOS,
          singleGround: true,
          childBuilder: () => cloudyNavRailHeadSample(
            name: 'A wordmark longer than the column',
            groups: cloudyNavOverflowFixture,
          ),
        ),
      ],
    ),
  );

  goldenTest(
    'nav rail head edges',
    fileName: 'nav_rail_head_edges',
    builder: () => GoldenTestGroup(
      columns: 4,
      children: [
        for (final brightness in Brightness.values)
          for (final collapsed in [false, true])
            cloudyScenario(
              name: 'rtl ${collapsed ? 'folded' : 'open'} ${brightness.name}',
              brightness: brightness,
              textScaler: TextScaler.noScaling,
              platform: TargetPlatform.macOS,
              singleGround: true,
              childBuilder: () => Directionality(
                textDirection: TextDirection.rtl,
                child: cloudyNavRailHeadSample(collapsed: collapsed),
              ),
            ),
        cloudyScenario(
          name: 'rtl plain folded dark',
          brightness: Brightness.dark,
          textScaler: TextScaler.noScaling,
          platform: TargetPlatform.macOS,
          singleGround: true,
          childBuilder: () => Directionality(
            textDirection: TextDirection.rtl,
            child: cloudyNavRailSample(collapsed: true),
          ),
        ),
        for (final (height, collapsed) in [
          (120.0, false),
          (60.0, false),
          (60.0, true),
        ])
          cloudyScenario(
            name: '$height tall ${collapsed ? 'folded' : 'open'} dark',
            brightness: Brightness.dark,
            textScaler: TextScaler.noScaling,
            platform: TargetPlatform.macOS,
            singleGround: true,
            childBuilder: () =>
                cloudyNavRailHeadSample(collapsed: collapsed, height: height),
          ),
      ],
    ),
  );
}
