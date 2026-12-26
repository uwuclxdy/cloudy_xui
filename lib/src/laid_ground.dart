// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The ground of something that is no block and lies as one does: a quote, the
// place of a picture.
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/widgets.dart';

/// The ground a thing laid at [context] has: a block's on the page, a nested
/// block's inside one, and one step more inside that. Internal.
CloudyGround cloudyLaidGround(
  BuildContext context, {
  Widget child = const SizedBox.shrink(),
}) {
  final under = CloudyGround.maybeOf(context);
  return CloudyGround(
    tone: switch (under) {
      null => CloudyTone.plain,
      CloudyGround(tone: CloudyTone.plain, nested: true) => CloudyTone.chosen,
      CloudyGround(:final tone) => tone,
    },
    nested: under != null,
    child: child,
  );
}

/// The colour of [cloudyLaidGround]. Internal.
Color cloudyLaidColour(BuildContext context) =>
    cloudyLaidGround(context).fills(CloudyTokens.of(context).palette).rest;
