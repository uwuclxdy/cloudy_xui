// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyAvatar: a round face for a person or an account: a photo, or initials
// on a colour that is theirs, with a mark for whether they are there.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/glued_text.dart' show cloudyQuietInk;
import 'package:cloudy_xui/src/moving.dart';
import 'package:cloudy_xui/src/pose.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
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

/// A round face: a photo, or initials on a colour that is the person's own.
///
/// ```dart
/// CloudyAvatar(
///   label: 'RO',
///   semanticLabel: 'Riva Okonkwo',
///   presence: CloudyAvatarPresence.online,
/// )
/// ```
///
/// The colour comes from [label] and stays with it, on every page and in every
/// size: a person is known in a list before a letter is read. The smallest face
/// has room for the first letter alone.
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

  // The letters' size, two of them and one, and the room round them, as shares
  // of the disc.
  static const double _two = 0.4;
  static const double _one = 0.5;
  static const double _room = 0.12;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final more = variant == CloudyAvatarVariant.more;
    final letters = size == CloudyAvatarSize.sm && !more
        ? label.characters.take(1).string
        : label;
    final (:fill, :ink) = more
        ? (fill: cloudyQuietInk(p), ink: p.text2)
        : cloudyFaceColours(p, label);
    return Semantics(
      label: semanticLabel ?? label,
      child: ExcludeSemantics(
        child: SizedBox.square(
          key: const ValueKey('cloudyAvatarBody'),
          dimension: size.px,
          child: _Face(
            presence: presence,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(
                  color: fill,
                  child: Padding(
                    padding: EdgeInsets.all(size.px * _room),
                    // Larger text stays inside the disc.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        letters,
                        maxLines: 1,
                        style: CloudyType.group.copyWith(
                          fontSize:
                              size.px *
                              // A count shrinks into the disc where it is long.
                              (more || letters.characters.length == 1
                                  ? _one
                                  : _two),
                          height: 1,
                          color: ink,
                        ),
                      ),
                    ),
                  ),
                ),
                if (image != null) cloudyPhoto(image!),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The colours of a face that says [label]. Internal.
({Color fill, Color ink}) cloudyFaceColours(CloudyPalette p, String label) {
  // A sum of its own: a string's hash code may differ from one run of the app
  // to the next.
  final sum = label.trim().runes.fold(
    7,
    (sum, sign) => (sum * 31 + sign) % 9973,
  );
  final hue = cloudyFaceHues[sum % cloudyFaceHues.length];
  return p.well.computeLuminance() < 0.1
      ? (fill: cloudyOklchToColor(0.77, 0.08, hue), ink: p.well)
      : (fill: cloudyOklchToColor(0.53, 0.115, hue), ink: p.surface1);
}

/// The hues faces have. None is a state's: no green, no yellow, no red.
/// Internal.
const List<double> cloudyFaceHues = [235, 275, 315, 55, 190];

/// A disc of [child], and the mark of who is there at its lower right. The mark
/// lies in a bite out of the disc: whatever lies under both shows round it.
class _Face extends StatefulWidget {
  const _Face({required this.presence, required this.child});

  final CloudyAvatarPresence? presence;
  final Widget child;

  @override
  State<_Face> createState() => _FaceState();
}

class _FaceState extends State<_Face> with TickerProviderStateMixin {
  // Made when first needed: most faces never have a mark.
  CloudyGlide? _there;
  CloudyGlide? _way;
  late CloudyAvatarPresence? _last = widget.presence;
  late Size _from = _cutOf(_last);

  // What is cut out of the middle of a mark, as shares of its width: nothing, a
  // hole or a dash, so that no two are told apart by their colour alone.
  static Size _cutOf(CloudyAvatarPresence? presence) => switch (presence) {
    null || CloudyAvatarPresence.online => Size.zero,
    CloudyAvatarPresence.away ||
    CloudyAvatarPresence.offline => const Size.square(0.5),
    CloudyAvatarPresence.busy => const Size(0.6, 0.2),
  };

  Size _now() =>
      Size.lerp(_from, _cutOf(_last), (_way?.value ?? 1).clamp(0.0, 1.0))!;

  @override
  void didUpdateWidget(_Face oldWidget) {
    super.didUpdateWidget(oldWidget);
    final now = widget.presence;
    if (now == oldWidget.presence) return;
    final stood = oldWidget.presence == null ? 0.0 : 1.0;
    if (now != null) {
      _from = _now();
      _last = now;
      // One that was out of sight comes as it is.
      final seen = (_there?.value ?? stood) > 0;
      final way = (_way ??= CloudyGlide(vsync: this))..hold(seen ? 0 : 1);
      if (seen) way.go(context, 1);
    }
    final there = now == null ? 0.0 : 1.0;
    if (there == stood) return;
    (_there ??= CloudyGlide(
      vsync: this,
      value: stood,
    )).go(context, there, moves: false);
  }

  @override
  void dispose() {
    _there?.dispose();
    _way?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return _Disc(
      vsync: this,
      there: _there,
      way: _way,
      stands: widget.presence != null,
      cut: _now,
      colour: switch (_last) {
        CloudyAvatarPresence.online => p.success,
        CloudyAvatarPresence.away => p.warning,
        CloudyAvatarPresence.busy => p.danger,
        null || CloudyAvatarPresence.offline => p.text4,
      },
      still: cloudyReduceMotion(context),
      child: widget.child,
    );
  }
}

class _Disc extends SingleChildRenderObjectWidget {
  const _Disc({
    required this.vsync,
    required this.there,
    required this.way,
    required this.stands,
    required this.cut,
    required this.colour,
    required this.still,
    required super.child,
  });

  final TickerProvider vsync;

  /// How much of the mark is there; null while it never came or went.
  final ValueListenable<double>? there;

  /// The way of one mark into the next.
  final ValueListenable<double>? way;

  /// Whether there is a mark now.
  final bool stands;

  /// See [_FaceState._cutOf].
  final Size Function() cut;
  final Color colour;
  final bool still;

  @override
  _RenderDisc createRenderObject(BuildContext context) =>
      _RenderDisc(vsync, this)..take(context, this);

  @override
  void updateRenderObject(BuildContext context, _RenderDisc renderObject) =>
      renderObject.take(context, this);
}

class _RenderDisc extends RenderCloudyTinted {
  _RenderDisc(super.vsync, this._disc);

  _Disc _disc;

  void take(BuildContext context, _Disc disc) {
    if (attached) _hear(on: false);
    final seen = _share > 0;
    _disc = disc;
    if (attached) _hear(on: true);
    // One that comes has its own colour from the start.
    tint.take(context, disc.colour, at: !seen);
  }

  /// How much of the mark is there.
  double get _share =>
      (_disc.there?.value ?? (_disc.stands ? 1 : 0)).clamp(0.0, 1.0);

  void _hear({required bool on}) {
    for (final glide in [_disc.there, _disc.way]) {
      on
          ? glide?.addListener(markNeedsPaint)
          : glide?.removeListener(markNeedsPaint);
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _hear(on: true);
  }

  @override
  void detach() {
    _hear(on: false);
    super.detach();
  }

  final LayerHandle<ClipPathLayer> _clip = LayerHandle<ClipPathLayer>();

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  // The mark's width as a share of the disc's, what it is at the least, and how
  // far across and down its middle stands: over the disc's rim, a little out
  // of its box, or its bite would reach the letters.
  static const double _mark = 0.28;
  static const double _least = 8;
  static const double _out = 0.9;

  @override
  void paint(PaintingContext context, Offset offset) {
    final there = _share;
    // It grows out of its middle; under reduced motion it fades in its place.
    final grown = _disc.still ? there.ceilToDouble() : there;
    final middle = Offset(size.width, size.height) * _out;
    final radius = math.max(_least, size.width * _mark) / 2;
    Rect round(double wide) => Rect.fromCircle(center: middle, radius: wide);

    var disc = Path()..addOval(Offset.zero & size);
    if (grown > 0) {
      disc = Path.combine(
        PathOperation.difference,
        disc,
        Path()..addOval(round((radius + CloudySpace.cut) * grown)),
      );
    }
    _clip.layer = context.pushClipPath(
      needsCompositing,
      offset,
      Offset.zero & size,
      disc,
      (context, offset) => context.paintChild(child!, offset),
      oldLayer: _clip.layer,
    );
    if (there == 0) return;
    final cut = _disc.cut() * (2 * radius * grown);
    final mark = Path()
      ..fillType = PathFillType.evenOdd
      ..addOval(round(radius * grown))
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: middle, width: cut.width, height: cut.height),
          Radius.circular(cut.shortestSide / 2),
        ),
      );
    final colour = _disc.colour;
    tint.paint(
      context,
      round(radius + 1).shift(offset),
      () => context.canvas.drawPath(
        mark.shift(offset),
        Paint()
          ..color = colour.withValues(
            alpha: _disc.still ? colour.a * there : colour.a,
          ),
      ),
    );
  }
}
