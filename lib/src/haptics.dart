// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The haptics, on iOS and Android only (the theme's platform), in Flutter's
// own HapticFeedback kinds and no native code: a selection the user changes
// through a control plays the selection click (Android CLOCK_TICK, the iOS
// selection generator); a sheet settling on a new stop, and a list that a hand
// brings past its end, play the light impact (Android VIRTUAL_KEY, the iOS
// light impact); the answer to a code that was handed in plays the notification
// of how it went. Internal: the families call the first two from their own
// press and scroll paths, so an app-driven change plays nothing.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

bool _touch(BuildContext context) {
  final platform = Theme.of(context).platform;
  return platform == TargetPlatform.iOS || platform == TargetPlatform.android;
}

/// The selection click, for a user's change through a selection control.
void cloudySelectionTick(BuildContext context) {
  if (_touch(context)) unawaited(HapticFeedback.selectionClick());
}

/// The answer to a code somebody handed in: whether it was [taken].
void cloudyAnswerTick(BuildContext context, {required bool taken}) {
  if (!_touch(context)) return;
  unawaited(
    taken
        ? HapticFeedback.successNotification()
        : HapticFeedback.errorNotification(),
  );
}

/// The light impact, for a sheet settling on a stop other than its own and for
/// a list at its end.
void cloudyStopImpact(BuildContext context) {
  if (_touch(context)) unawaited(HapticFeedback.lightImpact());
}
