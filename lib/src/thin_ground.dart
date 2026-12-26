// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The thin ground under a few words that say something by their colour: a pill,
// a line that stands out, words that came or went.
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/widgets.dart';

/// [colour] laid thinly over whatever lies under it. Every colour stands out
/// from one ground by about as much, and none is lost on a block of its own.
/// Internal.
Color cloudyThinGround(Color colour, CloudyPalette p) {
  final dark = p.well.computeLuminance() < 0.1;
  // The inks of words are too pale on a dark page and too dark on a light one
  // to tint with: thinned out they are all one grey. It takes a full colour of
  // the same hue.
  final full = cloudyOklchToColor(
    0.7,
    dark ? 0.14 : 0.16,
    cloudyColorHue(colour),
  );
  return CloudyMix.tint(full, dark ? 0.15 : 0.24, p.tintGround, p);
}
