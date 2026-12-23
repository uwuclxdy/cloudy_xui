// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The button-family golden samples: one deterministic CloudyButton per
// appearance/size/state, plus the pointer interactions that pin hover and
// press. Internal-only (tests import src/button.dart for the appearance enum).
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/button.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Every appearance the button family maps onto, in web-css order.
const List<CloudyButtonAppearance> cloudyButtonAppearances = [
  CloudyButtonAppearance.primary,
  CloudyButtonAppearance.fill,
  CloudyButtonAppearance.secondary,
  CloudyButtonAppearance.danger,
  CloudyButtonAppearance.icon,
];

/// The control ladder (the icon form's goldens run at md, 36 x 36).
const List<CloudyButtonSize> cloudyButtonSizes = [
  CloudyButtonSize.sm,
  CloudyButtonSize.md,
  CloudyButtonSize.lg,
];

/// A label form for each non-icon appearance; the icon form is label-less.
CloudyButton cloudyButtonSample({
  required CloudyButtonAppearance appearance,
  CloudyButtonSize size = CloudyButtonSize.md,
  bool disabled = false,
  bool loading = false,
  FocusNode? focusNode,
  bool autofocus = false,
}) {
  final onPressed = disabled ? null : () {};
  if (appearance == CloudyButtonAppearance.icon) {
    return CloudyButton(
      onPressed: onPressed,
      loading: loading,
      icon: CloudyIcons.settings,
      semanticLabel: 'Settings',
      focusNode: focusNode,
      autofocus: autofocus,
    );
  }
  return CloudyButton(
    label: 'Deploy',
    variant: switch (appearance) {
      CloudyButtonAppearance.primary => CloudyButtonVariant.primary,
      CloudyButtonAppearance.fill => CloudyButtonVariant.fill,
      CloudyButtonAppearance.secondary => CloudyButtonVariant.secondary,
      CloudyButtonAppearance.danger => CloudyButtonVariant.danger,
      CloudyButtonAppearance.icon => CloudyButtonVariant.primary,
    },
    size: size,
    onPressed: onPressed,
    loading: loading,
    focusNode: focusNode,
    autofocus: autofocus,
  );
}

/// Hovers every widget [finder] matches with its own mouse pointer, so a whole
/// row of hovered states renders in one golden.
Interaction hoverAll(Finder finder) => (tester) async {
  final gestures = <TestGesture>[];
  final count = finder.evaluate().length;
  for (var i = 0; i < count; i++) {
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    await gesture.moveTo(tester.getCenter(finder.at(i)));
    gestures.add(gesture);
  }
  await tester.pump();
  return () async {
    for (final gesture in gestures) {
      await gesture.removePointer();
    }
  };
};

/// Presses every widget [finder] matches (touch: the squash without a hover).
Interaction pressAll(Finder finder) => (tester) async {
  final gestures = <TestGesture>[];
  final count = finder.evaluate().length;
  for (var i = 0; i < count; i++) {
    gestures.add(await tester.startGesture(tester.getCenter(finder.at(i))));
  }
  await tester.pump();
  // Hold past the spring settle so the golden pins the held squash, not a
  // mid-spring frame.
  await tester.pump(CloudyMotion.press + const Duration(milliseconds: 100));
  return () async {
    for (final gesture in gestures) {
      await gesture.up();
    }
  };
};
