// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The nav-rail golden sample and the hover interaction that settles its tints
// before the golden captures.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Two groups after the web's own sidebar example (references/shells.md
/// "Sidebar"), the second row carrying a glyph.
const List<CloudyNavGroup> cloudyNavFixture = [
  CloudyNavGroup(
    label: 'Foundation',
    items: [
      CloudyNavItem('Colors'),
      CloudyNavItem('Typography', icon: CloudyIcons.grid),
      CloudyNavItem('Motion'),
    ],
  ),
  CloudyNavGroup(
    label: 'Components',
    items: [CloudyNavItem('Buttons'), CloudyNavItem('Inputs')],
  ),
];

/// A [CloudyNavRail] over [cloudyNavFixture] in a 300px tall slot, row
/// [selectedIndex] active, folded when [collapsed].
Widget cloudyNavRailSample({int selectedIndex = 0, bool collapsed = false}) {
  return SizedBox(
    height: 300,
    child: CloudyNavRail(
      groups: cloudyNavFixture,
      selectedIndex: selectedIndex,
      onSelected: (_) {},
      collapsed: collapsed,
    ),
  );
}

/// The head's sample rows: an active row with a badge over a resting one.
const List<CloudyNavGroup> cloudyNavBadgeFixture = [
  CloudyNavGroup(
    label: 'Foundation',
    items: [
      CloudyNavItem('Colors', badge: '12'),
      CloudyNavItem('Inputs', badge: '4'),
      CloudyNavItem('Motion'),
    ],
  ),
];

/// A label, a badge and a wordmark each longer than the column holds.
const List<CloudyNavGroup> cloudyNavOverflowFixture = [
  CloudyNavGroup(
    items: [
      CloudyNavItem(
        'A label longer than the column',
        icon: CloudyIcons.grid,
        badge: '1,024',
      ),
      CloudyNavItem(
        'Short',
        badge: 'A badge wider than its whole row can hold',
      ),
    ],
  ),
];

/// A [CloudyNavRail] with its head over [groups], in the same 300px slot as
/// [cloudyNavRailSample] unless [height] says less; [chevron] off leaves the
/// brand alone.
Widget cloudyNavRailHeadSample({
  bool collapsed = false,
  bool chevron = true,
  String name = 'Acme',
  List<CloudyNavGroup> groups = cloudyNavBadgeFixture,
  double height = 300,
}) {
  return SizedBox(
    height: height,
    child: CloudyNavRail(
      brand: CloudyNavBrand(name: name, onPressed: () {}),
      groups: groups,
      selectedIndex: 0,
      onSelected: (_) {},
      collapsed: collapsed,
      onCollapsedChanged: chevron ? (_) {} : null,
    ),
  );
}

/// Hovers [finder] with a mouse pointer and settles the row's tints, so the
/// golden pins the hover colours, not the rest frame.
Interaction hoverNavRow(Finder finder) => (tester) async {
  final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await gesture.addPointer(location: Offset.zero);
  await gesture.moveTo(tester.getCenter(finder));
  await tester.pump();
  await tester.pump(CloudyMotion.near + const Duration(milliseconds: 40));
  return () async {
    await gesture.removePointer();
  };
};
