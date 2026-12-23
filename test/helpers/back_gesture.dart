// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The OS back gesture through Flutter's own channel, from the left edge or,
// with [button], as Android's back button reports it.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Sends [method] of the predictive back gesture and pumps once. [button]
/// sends the button-shaped event, which carries no touch offset.
Future<void> backGesture(
  WidgetTester tester,
  String method, {
  double progress = 0,
  bool button = false,
}) async {
  final arguments =
      method == 'startBackGesture' || method == 'updateBackGestureProgress'
      ? <String, Object?>{
          'touchOffset': button ? null : <double>[4, 300],
          'progress': progress,
          'swipeEdge': 0,
        }
      : null;
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/backgesture',
    const StandardMethodCodec().encodeMethodCall(MethodCall(method, arguments)),
    (_) {},
  );
  await tester.pump();
}
