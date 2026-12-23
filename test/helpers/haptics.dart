// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Records the haptics a test plays: Flutter's HapticFeedback calls go out on
// SystemChannels.platform as `HapticFeedback.vibrate` carrying the kind's
// name (services/haptic_feedback.dart).
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// `HapticFeedback.selectionClick`: Android CLOCK_TICK, the iOS selection
/// generator.
const String tick = 'HapticFeedbackType.selectionClick';

/// `HapticFeedback.lightImpact`: Android VIRTUAL_KEY, the iOS light impact.
const String snap = 'HapticFeedbackType.lightImpact';

/// The platforms the haptics play on.
const List<TargetPlatform> touchPlatforms = [
  TargetPlatform.iOS,
  TargetPlatform.android,
];

/// The platforms they never play on.
const List<TargetPlatform> quietPlatforms = [
  TargetPlatform.macOS,
  TargetPlatform.linux,
  TargetPlatform.windows,
  TargetPlatform.fuchsia,
];

/// Every haptic played from now to the test's end, in order.
List<Object?> recordHaptics(WidgetTester tester) {
  final played = <Object?>[];
  final messenger = tester.binding.defaultBinaryMessenger
    ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') played.add(call.arguments);
      return null;
    });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return played;
}
