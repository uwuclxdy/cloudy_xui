// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A shut menu anchored on [child]: what counts the controls under it.
Widget menuAround(Widget child) => CloudyMenu(
  open: false,
  onOpenChanged: (_) {},
  anchor: child,
  items: const [CloudyMenuItem(label: 'Rename')],
);

/// The menu's own refusal of an anchor with two controls, never another error.
final Matcher refusesAnchor = isA<FlutterError>().having(
  (e) => e.message,
  'message',
  startsWith('CloudyMenu takes exactly one anchor control.\n'),
);
