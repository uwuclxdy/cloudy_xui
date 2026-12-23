// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The haptics, on iOS and Android only (the theme's platform), in Flutter's
// own HapticFeedback kinds and no native code: a selection the user changes
// through a control plays the selection click (Android CLOCK_TICK, the iOS
// selection generator); a sheet settling on a new stop plays the light
// impact (Android VIRTUAL_KEY, the iOS light impact). Internal: the families
// call these from their own press paths, so an app-driven change plays
// nothing.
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

/// The light impact, for a sheet settling on a stop other than its own.
void cloudyStopImpact(BuildContext context) {
  if (_touch(context)) unawaited(HapticFeedback.lightImpact());
}
