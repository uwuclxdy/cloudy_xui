// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The tones a block speaks in, and what a pressed part of each turns to.
// Colours only: the shapes live in block.dart and pressable.dart.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/widgets.dart';

/// What a block says by its tone, before a word of it is read.
enum CloudyTone {
  /// Nothing to say: a running session, a group of settings.
  plain,

  /// It waits for the person: a question, a request.
  needsYou,

  /// It broke off and will not go on by itself.
  stopped,

  /// The picked one of several.
  chosen,
}

/// The tones of what a hand moves inside a block, beside [CloudyPalette.ink],
/// the hand's own: a switch that is on, the thumb of a pick and the line of a
/// slider are ink, never the accent.
extension CloudyHandTones on CloudyPalette {
  bool get _dark => well.computeLuminance() < 0.1;

  /// The groove a thumb slides in, and a field inside a row.
  Color get track => _dark ? bg : surface2;

  /// What lies on [CloudyPalette.ink]: a picked word, a switch's knob.
  Color get onInk => _dark ? bg : surface1;

  /// What the person said in a chat.
  Color get said => _dark ? surface2 : surface3;
}

/// One tone up from [fill], for a ground that is none of the palette's
/// surfaces: a little of [ink], what is written on it, laid over it. As far as
/// one surface is from the next. Internal.
Color cloudyOneUp(Color fill, Color ink, CloudyPalette p) =>
    CloudyMix.tint(ink, 0.08, fill, p);

/// The tone of a control sunk into what it lies on, under a finger. On a dark
/// page a step up from [fill] would be the very tone round it, and the control
/// would be gone: it takes the ground everything else shows there. Internal.
Color cloudySunkUp(BuildContext context, Color fill, CloudyPalette p) =>
    p._dark ? CloudyGround.up(context, p) : cloudyOneUp(fill, p.ink, p);

/// The fills one tone takes. Internal: the block and the part read them.
@immutable
class CloudyToneFills {
  /// The fills of a groove: what lies in one goes up by one step.
  factory CloudyToneFills.groove(CloudyPalette p) =>
      CloudyToneFills._(p.track, p._dark ? p.surface1 : p.surface3);

  /// The fills of [tone] in [p]: its block's, or with [nested] those of a
  /// block lying inside that block.
  factory CloudyToneFills.of(
    CloudyTone tone,
    CloudyPalette p, {
    required bool nested,
  }) => switch (tone) {
    CloudyTone.plain when nested => CloudyToneFills._(p.surface2, p.surface3),
    CloudyTone.plain => CloudyToneFills._(p.surface1, p.surface2),
    // Half a step: a whole one would cost the fourth ink its contrast.
    CloudyTone.chosen when nested => CloudyToneFills._(
      p.surface3,
      CloudyMix.tint(p.ink, _step / 2, p.surface3, p),
    ),
    CloudyTone.chosen => CloudyToneFills._(p.surface2, p.surface3),
    CloudyTone.needsYou when nested => CloudyToneFills._status(
      _nested(p.warningQuiet, p.warning, p),
      p.warning,
      p,
    ),
    CloudyTone.needsYou => CloudyToneFills._status(
      p.warningQuiet,
      p.warning,
      p,
    ),
    CloudyTone.stopped when nested => CloudyToneFills._status(
      _nested(p.dangerQuiet, p.danger, p),
      p.danger,
      p,
    ),
    CloudyTone.stopped => CloudyToneFills._status(p.dangerQuiet, p.danger, p),
  };

  const CloudyToneFills._(this.rest, this.up);

  factory CloudyToneFills._status(Color rest, Color status, CloudyPalette p) =>
      CloudyToneFills._(rest, CloudyMix.tint(status, _step, rest, p));

  /// At rest.
  final Color rest;

  /// One tone up: pressed, or under a mouse.
  final Color up;

  // One tone up on a status ground is a tenth of the status colour over it.
  static const double _step = 0.10;

  // A dark page lifts what lies on a status ground toward the status; a light
  // one lifts it toward the white of its blocks.
  static Color _nested(Color quiet, Color status, CloudyPalette p) => p._dark
      ? CloudyMix.tint(status, _step, quiet, p)
      : CloudyMix.tint(p.surface1, 0.75, quiet, p);
}

/// What a widget lies on: the page, or a block of some tone. It decides the
/// tone a part with no fill of its own takes under a finger, and whether a
/// block is a nested one. An [InheritedTheme], so what grows out of a row
/// keeps the row's ground. Internal.
class CloudyGround extends InheritedTheme {
  /// Lays [child] on a block of [tone]; a null [tone] lays it on the page.
  const CloudyGround({
    required this.tone,
    required super.child,
    super.key,
    this.nested = false,
    this.inGroove = false,
  });

  /// Lays [child] in a groove, on [CloudyHandTones.track]: what stands inside
  /// a field that lies in a block.
  const CloudyGround.groove({required super.child, super.key})
    : tone = CloudyTone.plain,
      nested = true,
      inGroove = true;

  /// The block's tone; null on the page.
  final CloudyTone? tone;

  /// Whether that block lies inside another.
  final bool nested;

  /// Whether it is a groove, sunk into its block, and no block.
  final bool inGroove;

  /// The fills of this ground; the page has none.
  CloudyToneFills fills(CloudyPalette p) => inGroove
      ? CloudyToneFills.groove(p)
      : CloudyToneFills.of(tone!, p, nested: nested);

  /// The ground at [context]; null on the page.
  static CloudyGround? maybeOf(BuildContext context) {
    final ground = context.dependOnInheritedWidgetOfExactType<CloudyGround>();
    return ground?.tone == null ? null : ground;
  }

  /// The fill of what a part at [context] lies on.
  static Color under(BuildContext context, CloudyPalette p) =>
      maybeOf(context)?.fills(p).rest ?? p.bg;

  /// The fill a part without one of its own takes under a finger at
  /// [context]: one tone above what it lies on.
  static Color up(BuildContext context, CloudyPalette p) =>
      maybeOf(context)?.fills(p).up ?? p.surface1;

  @override
  Widget wrap(BuildContext context, Widget child) => CloudyGround(
    tone: tone,
    nested: nested,
    inGroove: inGroove,
    child: child,
  );

  @override
  bool updateShouldNotify(CloudyGround oldWidget) =>
      tone != oldWidget.tone ||
      nested != oldWidget.nested ||
      inGroove != oldWidget.inGroove;
}
