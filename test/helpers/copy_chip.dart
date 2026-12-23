// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The copy chip's finders and beat readings, shared by its look pins and its
// failed-write pins.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The chip anywhere on the page.
final Finder copyChipFinder = find.byType(CloudyCopyChip);

/// [icon] inside the chip.
Finder copyChipIcon(CloudyIcons icon) => find.descendant(
  of: copyChipFinder,
  matching: find.byWidgetPredicate((w) => w is CloudyIcon && w.icon == icon),
);

/// [icon]'s drawn opacity: every [Opacity] above it, multiplied.
double copyChipOpacity(WidgetTester tester, CloudyIcons icon) {
  var opacity = 1.0;
  for (final o in tester.widgetList<Opacity>(
    find.ancestor(of: copyChipIcon(icon), matching: find.byType(Opacity)),
  )) {
    opacity *= o.opacity;
  }
  return opacity;
}

/// [icon]'s drawn x scale: the pop's own [Transform] above it.
double copyChipScale(WidgetTester tester, CloudyIcons icon) {
  final transform = tester
      .element(copyChipIcon(icon))
      .findAncestorWidgetOfExactType<Transform>();
  return transform?.transform.storage[0] ?? 1;
}
