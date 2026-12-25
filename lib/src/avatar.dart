// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyAvatar: a round face for a person or an account: a photo, or initials
// on a quiet tone, with a dot for whether they are there.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/glued_text.dart' show cloudyQuietInk;
import 'package:cloudy_xui/src/moving.dart';
import 'package:cloudy_xui/src/pose.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// How large the disc is.
enum CloudyAvatarSize {
  /// 24px, as high as a pill: beside a line of text.
  sm(24),

  /// 32px, the default: in a row.
  md(32),

  /// 40px: over a card.
  lg(40),

  /// 48px: at the head of a page.
  xl(48);

  CloudyAvatarSize(this.px);

  /// The disc's side in logical pixels.
  final double px;
}

/// The presence mark on the avatar's corner.
enum CloudyAvatarPresence {
  /// There.
  online,

  /// There, but not looking.
  away,

  /// There, and not to be disturbed.
  busy,

  /// Not there.
  offline,
}

/// Which disc this is.
enum CloudyAvatarVariant {
  /// The initials disc.
  initials,

  /// How many more there are than are shown.
  more,
}

/// A round face: a photo, or initials.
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

  // The initials' size and the mark's side, as shares of the disc.
  static const double _letters = 0.4;
  static const double _mark = 0.3;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final more = variant == CloudyAvatarVariant.more;
    final presenceColor = switch (presence) {
      null => null,
      CloudyAvatarPresence.online => p.success,
      CloudyAvatarPresence.away => p.warning,
      CloudyAvatarPresence.busy => p.danger,
      CloudyAvatarPresence.offline => p.text4,
    };
    final disc = SizedBox.square(
      key: const ValueKey('cloudyAvatarBody'),
      dimension: size.px,
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: more ? cloudyQuietInk(p) : p.accentQuiet,
              shape: BoxShape.circle,
            ),
            child: Padding(
              padding: const EdgeInsets.all(2),
              // Larger text stays inside the disc.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: CloudyType.group.copyWith(
                    fontSize: size.px * _letters,
                    height: 1,
                    color: more ? p.text2 : CloudyMix.accentLabel(p),
                    fontFeatures: more ? CloudyType.tnum : null,
                  ),
                ),
              ),
            ),
          ),
          if (image != null) ClipOval(child: cloudyPhoto(image!)),
          _Presence(
            key: const ValueKey('cloudyAvatarPresence'),
            color: presenceColor,
            ground: CloudyGround.under(context, p),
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

/// The dot at the disc's lower right, cut out of it by what lies under both.
/// It grows out of its centre and back into it, and goes over into another
/// colour where it stands.
class _Presence extends StatefulWidget {
  const _Presence({required this.color, required this.ground, super.key});

  /// Null draws none.
  final Color? color;
  final Color ground;

  @override
  State<_Presence> createState() => _PresenceState();
}

class _PresenceState extends State<_Presence> with TickerProviderStateMixin {
  // Made with the first dot: most faces never have one.
  CloudyGlide? _there;
  late Color? _color = widget.color;

  @override
  void didUpdateWidget(_Presence oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.color case final color?) _color = color;
    final there = widget.color == null ? 0.0 : 1.0;
    if (there == (oldWidget.color == null ? 0 : 1)) return;
    (_there ??= CloudyGlide(
      vsync: this,
      value: 1 - there,
    )).go(context, there, moves: false);
  }

  @override
  void dispose() {
    _there?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => switch (_color) {
    null => const SizedBox.shrink(),
    final color => _Dot(
      vsync: this,
      there: _there ??= CloudyGlide(vsync: this, value: 1),
      color: color,
      ground: widget.ground,
    ),
  };
}

class _Dot extends LeafRenderObjectWidget {
  const _Dot({
    required this.vsync,
    required this.there,
    required this.color,
    required this.ground,
  });

  final TickerProvider vsync;
  final ValueListenable<double> there;
  final Color color;
  final Color ground;

  @override
  _RenderDot createRenderObject(BuildContext context) =>
      _RenderDot(vsync, there)..take(context, this);

  @override
  void updateRenderObject(BuildContext context, _RenderDot renderObject) =>
      renderObject.take(context, this);
}

class _RenderDot extends RenderCloudyTinted {
  _RenderDot(super.vsync, this._there);

  final ValueListenable<double> _there;
  late Color _color;
  late Color _ground;
  bool _still = false;

  void take(BuildContext context, _Dot dot) {
    _still = cloudyReduceMotion(context);
    _color = dot.color;
    _ground = dot.ground;
    tint.take(context, dot.color);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _there.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _there.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final there = _there.value.clamp(0.0, 1.0);
    if (!_still) return _paintDot(context, offset, there);
    cloudyPaintFaded(
      context,
      offset,
      this,
      there,
      (context, offset) => _paintDot(context, offset, 1),
    );
  }

  void _paintDot(PaintingContext context, Offset offset, double there) {
    if (there == 0) return;
    final radius = size.width * CloudyAvatar._mark / 2;
    final centre = size.bottomRight(offset) - Offset(radius, radius);
    context.canvas.drawCircle(
      centre,
      (radius + CloudySpace.cut) * there,
      Paint()..color = _ground,
    );
    tint.paint(
      context,
      Rect.fromCircle(center: centre, radius: radius + 1),
      () => context.canvas.drawCircle(
        centre,
        radius * there,
        Paint()..color = _color,
      ),
    );
  }
}
