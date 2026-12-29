// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// [child] under a `Directionality` of [direction] inside a left-to-right
/// app, in a 700px slot on a `Scaffold`.
Widget rtlSubtree(
  Widget child, {
  TargetPlatform? platform,
  TextDirection direction = TextDirection.rtl,
}) => MaterialApp(
  theme: platform == null
      ? buildCloudyTheme()
      : buildCloudyTheme().copyWith(platform: platform),
  home: Scaffold(
    body: Directionality(
      textDirection: direction,
      child: Center(child: SizedBox(width: 700, child: child)),
    ),
  ),
);

class _RtlLocalizations extends DefaultWidgetsLocalizations {
  /// Constructs the localizations.
  // ignore: unnecessary_type_name_in_constructor
  const _RtlLocalizations();

  @override
  TextDirection get textDirection => TextDirection.rtl;
}

class _RtlDelegate extends LocalizationsDelegate<WidgetsLocalizations> {
  /// Constructs the delegate.
  // ignore: unnecessary_type_name_in_constructor
  const _RtlDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<WidgetsLocalizations> load(Locale locale) =>
      SynchronousFuture(const _RtlLocalizations());

  @override
  bool shouldReload(_RtlDelegate old) => false;
}

/// [child] in a whole right-to-left app: its localizations read right to
/// left from the root down, in a 700px slot on a `Scaffold`.
Widget rtlApp(Widget child, {TargetPlatform? platform}) => MaterialApp(
  theme: platform == null
      ? buildCloudyTheme()
      : buildCloudyTheme().copyWith(platform: platform),
  localizationsDelegates: const [
    _RtlDelegate(),
    DefaultMaterialLocalizations.delegate,
  ],
  home: Scaffold(
    body: Center(child: SizedBox(width: 700, child: child)),
  ),
);

/// Every non-empty node label in the order a screen reader visits them.
List<String> readOrder(WidgetTester tester) => [
  for (final node in tester.semantics.simulatedAccessibilityTraversal())
    if (node.label.isNotEmpty) node.label,
];
