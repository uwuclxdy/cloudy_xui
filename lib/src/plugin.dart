// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

import 'package:cloudy_xui/src/glass.dart';

/// The package's Dart plugin class: on iOS, Flutter's plugin registrant
/// calls [registerWith] before `main`, so the glass probe is out before any
/// widget mounts and a family with a native path on a later screen is
/// Apple's from its first frame.
abstract final class CloudyXuiPlugin {
  /// Starts the glass probe, unless it already started.
  static void registerWith() => cloudyStartGlassProbe();
}
