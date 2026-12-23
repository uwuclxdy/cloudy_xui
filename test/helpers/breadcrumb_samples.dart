// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The breadcrumb golden sample and the interactions that settle a state
// before the golden captures.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The web's own example trail (components.md "Breadcrumb").
const List<String> cloudyBreadcrumbTrail = [
  'Projects',
  'api-service',
  'Deployments',
];

/// A [CloudyBreadcrumb] over [cloudyBreadcrumbTrail].
Widget cloudyBreadcrumbSample() =>
    CloudyBreadcrumb(items: cloudyBreadcrumbTrail, onSelected: (_) {});

/// Hovers [finder] with a mouse pointer and settles the colour's tint, so the
/// golden pins the hover colour, not the rest frame.
Interaction hoverCrumb(Finder finder) => (tester) async {
  final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await gesture.addPointer(location: Offset.zero);
  await gesture.moveTo(tester.getCenter(finder));
  await tester.pump();
  await tester.pump(CloudyMotion.tint + const Duration(milliseconds: 40));
  return () async {
    await gesture.removePointer();
  };
};

/// Focuses the first link's own node under the traditional highlight mode
/// (the web's `:focus-visible`).
Interaction focusFirstCrumb() => (tester) async {
  FocusManager.instance.highlightStrategy =
      FocusHighlightStrategy.alwaysTraditional;
  tester
      .widget<CloudyPress>(find.byType(CloudyPress).first)
      .focusNode
      .requestFocus();
  await tester.pumpAndSettle();
  return () async {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
  };
};
