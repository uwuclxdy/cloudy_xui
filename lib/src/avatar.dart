// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyAvatar: the avatar family (components.css "---- Avatar ----").
// A pill disc: the initials form wears the accent-quiet fill and accent-line
// edge, the overflow ("more") form wears the neutral fill and mono count, a
// photo covers the disc over the initials (a broken one falls back to them),
// and an optional presence dot rides the bottom-right corner.
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/widgets.dart';

/// The avatar size ladder, 24 / 32 / 40 / 48 against the base 32.
enum CloudyAvatarSize {
  /// `.avatar-sm`: 24px.
  sm,

  /// `.avatar`: 32px, the default.
  md,

  /// `.avatar-lg`: 40px.
  lg,

  /// `.avatar-xl`: 48px.
  xl,
}

/// The presence mark on the avatar's corner.
enum CloudyAvatarPresence {
  /// `.avatar-presence.online`.
  online,

  /// `.avatar-presence.away`.
  away,

  /// `.avatar-presence.busy`.
  busy,

  /// `.avatar-presence.offline`.
  offline,
}

/// Which disc this is.
enum CloudyAvatarVariant {
  /// The initials disc on the accent fill.
  initials,

  /// `.avatar-more`: the overflow count, mono on the neutral fill.
  more,
}

/// One widget for the avatar family.
///
/// ```dart
/// CloudyAvatar(
///   label: 'RO',
///   semanticLabel: 'Riva Okonkwo',
///   presence: CloudyAvatarPresence.online,
/// )
/// ```
class CloudyAvatar extends StatelessWidget {
  /// Constructs a [CloudyAvatar].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyAvatar({
    required this.label,
    super.key,
    this.size = CloudyAvatarSize.md,
    this.variant = CloudyAvatarVariant.initials,
    this.image,
    this.presence,
    this.semanticLabel,
  });

  /// The initials (or the `+N` overflow count).
  final String label;

  /// The disc size.
  final CloudyAvatarSize size;

  /// Which disc this is.
  final CloudyAvatarVariant variant;

  /// A photo that covers the disc over the initials; a broken one reveals them.
  final ImageProvider? image;

  /// The corner presence mark.
  final CloudyAvatarPresence? presence;

  /// The accessible name; defaults to [label].
  final String? semanticLabel;

  double get _disc => switch (size) {
    CloudyAvatarSize.sm => CloudySpace.s6,
    CloudyAvatarSize.md => CloudySpace.s8,
    CloudyAvatarSize.lg => CloudySpace.s10,
    CloudyAvatarSize.xl => CloudySpace.s12,
  };

  double get _fontSize => switch (size) {
    CloudyAvatarSize.sm => 10,
    CloudyAvatarSize.md => CloudyType.sm.fontSize!,
    CloudyAvatarSize.lg => CloudyType.base.fontSize!,
    CloudyAvatarSize.xl => CloudyType.md.fontSize!,
  };

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final isMore = variant == CloudyAvatarVariant.more;
    final fill = isMore ? p.surface2 : p.accentQuiet;
    final edge = isMore ? p.line : p.accentLine;
    final textColor = isMore ? p.text3 : CloudyMix.accentLabel(p);
    final presenceColor = switch (presence) {
      null => null,
      CloudyAvatarPresence.online => p.success,
      CloudyAvatarPresence.away => p.warning,
      CloudyAvatarPresence.busy => p.danger,
      CloudyAvatarPresence.offline => p.text4,
    };
    final textStyle = (isMore ? CloudyType.kbd : CloudyType.sm).copyWith(
      fontWeight: CloudyType.w600,
      height: 1,
      fontSize: _fontSize,
      color: textColor,
    );
    final disc = Container(
      key: const ValueKey('cloudyAvatarBody'),
      width: _disc,
      height: _disc,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(CloudyRadii.pill),
        border: Border.all(color: edge),
      ),
      child: Stack(
        children: [
          Center(child: Text(label, style: textStyle)),
          if (image != null)
            Positioned.fill(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(CloudyRadii.pill),
                child: Image(
                  image: image!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ),
          if (presenceColor != null)
            Positioned(
              bottom: 0,
              right: 0,
              child: Container(
                key: const ValueKey('cloudyAvatarPresence'),
                // 30 percent of the padding box (the disc minus its 1px border
                // on each side), not of the border box.
                width: (_disc - 2) * 0.3,
                height: (_disc - 2) * 0.3,
                decoration: BoxDecoration(
                  color: presenceColor,
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: p.bg, spreadRadius: 2)],
                ),
              ),
            ),
        ],
      ),
    );
    return Semantics(
      label: semanticLabel ?? label,
      child: ExcludeSemantics(child: disc),
    );
  }
}
