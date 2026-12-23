// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Whether the platform shows its own confirmation after a clipboard write:
// Android 13 (API 33) draws its clipboard overlay, so the example shows no
// toast of its own there. The level comes from the example's own activity.
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugPrint, defaultTargetPlatform;
import 'package:flutter/services.dart';

/// The activity's channel: `MainActivity.kt` answers `apiLevel` with
/// `Build.VERSION.SDK_INT`.
const MethodChannel _channel = MethodChannel('cloudy_xui_example/android');

/// Whether the platform confirms a copy itself, so the app adds no toast:
/// Android 13 and later do. Every other platform gets the app's toast, and so
/// does an Android that answers no level, which is a build whose activity
/// lacks the handler rather than a different platform rule.
Future<bool> platformConfirmsCopy() async {
  if (defaultTargetPlatform != TargetPlatform.android) return false;
  try {
    final level = await _channel.invokeMethod<int>('apiLevel');
    return level != null && level >= 33;
  } on MissingPluginException catch (error) {
    debugPrint(
      'copy confirmation: the activity answered no API level ($error)',
    );
    return false;
  }
}
