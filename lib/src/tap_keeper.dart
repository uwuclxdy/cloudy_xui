// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Keeps a tap back from what lies under it, and nothing but a tap: the second
// half of a double tap lands on whatever the first half has just uncovered. A
// drag that starts there goes on as if nothing were in its way. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:flutter/gestures.dart';

/// Asked as a finger lands: null leaves its tap alone, else what answers, as
/// the finger leaves, whether the tap is kept back.
typedef CloudyTapWatch = bool Function()? Function(PointerDownEvent event);

/// Wins a tap over everything under it when [watch] says so. It waits for the
/// finger to leave before it claims, so a scroll or a drag takes the finger
/// first.
class CloudyTapKeeper extends OneSequenceGestureRecognizer {
  /// Keeps back the taps [watch] names.
  CloudyTapKeeper({required this.watch, super.debugOwner});

  /// Which taps it keeps back.
  CloudyTapWatch watch;

  final Map<int, bool Function()> _asks = {};

  @override
  bool isPointerAllowed(PointerDownEvent event) {
    final ask = watch(event);
    if (ask == null || !super.isPointerAllowed(event)) return false;
    _asks[event.pointer] = ask;
    return true;
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is! PointerUpEvent && event is! PointerCancelEvent) return;
    final keeps =
        event is PointerUpEvent && (_asks[event.pointer]?.call() ?? false);
    resolvePointer(
      event.pointer,
      keeps ? GestureDisposition.accepted : GestureDisposition.rejected,
    );
    _forget(event.pointer);
  }

  void _forget(int pointer) {
    _asks.remove(pointer);
    stopTrackingPointer(pointer);
  }

  @override
  void acceptGesture(int pointer) {}

  @override
  void rejectGesture(int pointer) => _forget(pointer);

  @override
  void didStopTrackingLastPointer(int pointer) {}

  @override
  String get debugDescription => 'tap keeper';
}
