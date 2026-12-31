// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// What happens between a press on a copy sign and the moment it is itself
// again: one write at a time, how that write went, and the sign that shows it.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';
import 'dart:developer' as developer;
import 'dart:math' as math;

import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// How a copy stands. Internal.
enum CloudyCopyBeatState {
  /// Nothing was copied a moment ago.
  rest,

  /// It is on the clipboard.
  copied,

  /// It is not: the write failed.
  failed,
}

/// The press on a copy sign and what came of it. The state of the widget with
/// the sign holds one, so a rebuild between the press and the end of its write
/// changes nothing. Internal.
final class CloudyCopyBeat extends ChangeNotifier {
  /// Constructs the beat; [logName] is who a failed write is logged under.
  CloudyCopyBeat({required this.logName});

  /// Who a failed write is logged under.
  final String logName;

  /// How the last copy stands, for [CloudyMotion.copied] after its write.
  CloudyCopyBeatState get state => _state;
  CloudyCopyBeatState _state = CloudyCopyBeatState.rest;

  bool _writing = false;
  bool _gone = false;
  Timer? _stands;

  /// What a screen reader calls the sign now; [rest] at rest.
  String label(String rest) => switch (_state) {
    CloudyCopyBeatState.rest => rest,
    CloudyCopyBeatState.copied => 'Copied',
    CloudyCopyBeatState.failed => "Couldn't copy",
  };

  /// Runs [write] for one press. Nothing runs without one, nor while the last
  /// one is still under way.
  void copy(FutureOr<void> Function()? write) {
    if (write == null || _writing) return;
    _writing = true;
    unawaited(_run(write));
  }

  Future<void> _run(FutureOr<void> Function() write) async {
    var went = CloudyCopyBeatState.copied;
    try {
      await write();
    } on Object catch (error, stack) {
      went = CloudyCopyBeatState.failed;
      developer.log(
        'onCopy failed',
        name: logName,
        error: error,
        stackTrace: stack,
      );
    }
    if (_gone) return;
    _writing = false;
    _stands?.cancel();
    _stands = Timer(CloudyMotion.copied, () => _say(CloudyCopyBeatState.rest));
    _say(went);
  }

  void _say(CloudyCopyBeatState state) {
    _state = state;
    notifyListeners();
  }

  @override
  void dispose() {
    _gone = true;
    _stands?.cancel();
    super.dispose();
  }
}

/// The copy sign as [state] has it: its two sheets slide into one and a check
/// is drawn in their place, or an error sign; then they come apart again. A
/// good copy comes apart in the accent, holds it for half a second once the
/// sheets are whole, and fades to the colour of the place round it; a failed
/// one comes apart in that colour. It takes the colour and the size of the
/// icon theme round it. Under reduced motion one sign fades into the other.
/// Internal.
class CloudyCopyGlyph extends StatefulWidget {
  /// Constructs the sign.
  const CloudyCopyGlyph({required this.state, super.key, this.tone});

  /// How the copy stands.
  final CloudyCopyBeatState state;

  /// The palette colour of the sheets; null takes the ambient [IconTheme]'s,
  /// else `text3`.
  final CloudyIconTone? tone;

  @override
  State<CloudyCopyGlyph> createState() => _CloudyCopyGlyphState();
}

class _CloudyCopyGlyphState extends State<CloudyCopyGlyph>
    with TickerProviderStateMixin {
  late final CloudyGlide _told = CloudyGlide(
    vsync: this,
    value: widget.state == CloudyCopyBeatState.rest ? 0 : 1,
  );

  // How far the sheets wear the accent: 1 after a good copy, 0 their own.
  late final CloudyGlide _glow = CloudyGlide(vsync: this);

  // What the sheets turn into, and out of again once the state is at rest.
  late bool _failed = widget.state == CloudyCopyBeatState.failed;

  // Whether the sheets are coming apart from a check and still owe their blue.
  bool _glowing = false;
  Timer? _hold;

  // How long the sheets hold the accent once they are whole.
  static const Duration _blueFor = Duration(milliseconds: 500);

  // The two sheets look whole once their layers paint at full 8-bit alpha:
  // the paint fades each in by going² (going = t / merged), leaving going⁴.
  static final double _whole = _RenderSign._merged * math.pow(0.5 / 255, 0.25);

  @override
  void initState() {
    super.initState();
    _told.addListener(_onTold);
  }

  // Counts the blue hold from the picture where the sheets look whole.
  void _onTold() {
    if (!_glowing || _hold != null || _told.value > _whole) return;
    _glowing = false;
    _hold = Timer(_blueFor, () {
      _hold = null;
      if (mounted) _glow.go(context, 0, moves: false);
    });
  }

  @override
  void didUpdateWidget(CloudyCopyGlyph oldWidget) {
    super.didUpdateWidget(oldWidget);
    final now = widget.state;
    if (now == oldWidget.state) return;
    _hold?.cancel();
    _hold = null;
    if (now == CloudyCopyBeatState.rest) {
      if (oldWidget.state == CloudyCopyBeatState.copied) {
        _glowing = true;
        _glow.hold(1);
      } else if (oldWidget.state == CloudyCopyBeatState.failed) {
        _glowing = false;
        _glow.go(context, 0, moves: false);
      }
    } else {
      _glowing = false;
      final failed = now == CloudyCopyBeatState.failed;
      if (failed) _glow.go(context, 0, moves: false);
      // The other sign is drawn anew.
      if (failed != _failed) _told.hold(0);
      _failed = failed;
    }
    _told.go(context, now == CloudyCopyBeatState.rest ? 0 : 1, moves: false);
    // Sheets already whole with no frame to cross the mark still owe their
    // hold: a covered page or a hidden tab draws no tick to start it.
    if (_glowing) _onTold();
  }

  @override
  void dispose() {
    _hold?.cancel();
    _told.dispose();
    _glow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final theme = IconTheme.of(context);
    return _Sign(
      told: _told,
      glow: _glow,
      sheets: switch (widget.tone) {
        final tone? => cloudyIconTone(tone, p),
        null => theme.color ?? p.text3,
      },
      blue: p.accent,
      declared: p.declared,
      sign: _failed ? CloudyIcons.error : CloudyIcons.check,
      ink: _failed ? p.danger : p.success,
      still: cloudyReduceMotion(context),
      side: theme.size ?? CloudyControls.glyphInText,
    );
  }
}

class _Sign extends LeafRenderObjectWidget {
  const _Sign({
    required this.told,
    required this.glow,
    required this.sheets,
    required this.blue,
    required this.declared,
    required this.sign,
    required this.ink,
    required this.still,
    required this.side,
  });

  /// 0 shows the two sheets, 1 the [sign].
  final CloudyGlide told;

  /// How far the sheets wear [blue] rather than [sheets].
  final CloudyGlide glow;
  final Color sheets;
  final Color blue;
  final Map<int, CloudyChannels> declared;
  final CloudyIcons sign;
  final Color ink;
  final bool still;
  final double side;

  @override
  _RenderSign createRenderObject(BuildContext context) => _RenderSign(this);

  @override
  void updateRenderObject(BuildContext context, _RenderSign renderObject) =>
      renderObject.take(this);
}

class _RenderSign extends RenderBox {
  _RenderSign(this._sign);

  _Sign _sign;

  void take(_Sign sign) {
    final other = sign.side != _sign.side;
    _sign = sign;
    other ? markNeedsLayout() : markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _sign.told.addListener(markNeedsPaint);
    _sign.glow.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _sign.told.removeListener(markNeedsPaint);
    _sign.glow.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  double computeMinIntrinsicWidth(double height) => _sign.side;

  @override
  double computeMaxIntrinsicWidth(double height) => _sign.side;

  @override
  double computeMinIntrinsicHeight(double width) => _sign.side;

  @override
  double computeMaxIntrinsicHeight(double width) => _sign.side;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      constraints.constrain(Size.square(_sign.side));

  @override
  void performLayout() => size = computeDryLayout(constraints);

  // Its lower edge, as every icon of the package.
  @override
  double computeDistanceToActualBaseline(TextBaseline baseline) => size.height;

  @override
  double computeDryBaseline(
    covariant BoxConstraints constraints,
    TextBaseline baseline,
  ) => computeDryLayout(constraints).height;

  // The sheets are one and gone when the way is this far; the sign begins a
  // little before that.
  static const double _merged = 0.6;
  static const double _begins = 0.4;

  // How far each sheet slides to lie on the other, in the icon's 16 units.
  static const double _half = 1.5;

  @override
  void paint(PaintingContext context, Offset offset) {
    final _Sign(:told, :glow, :sheets, :blue, :declared, :sign, :ink, :still) =
        _sign;
    final canvas = context.canvas;
    final t = told.value.clamp(0.0, 1.0);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = cloudyIconStrokeWidth(16);
    canvas
      ..save()
      ..translate(offset.dx, offset.dy)
      ..scale(size.width / 16);
    // Standing still they would lie over each other, so one waits for the
    // other.
    final (merged, begins) = still ? (0.5, 0.5) : (_merged, _begins);
    final going = (t / merged).clamp(0.0, 1.0);
    if (going < 1) {
      final sheet = cloudyOklabLerp(
        sheets,
        blue,
        glow.value.clamp(0.0, 1.0),
        declared,
      );
      pen.color = sheet.withValues(alpha: sheet.a * (1 - going * going));
      final [front, back] = cloudyIconPaths(CloudyIcons.copy);
      final by = still ? 0.0 : _half * Curves.easeOut.transform(going);
      canvas
        ..drawPath(front.shift(Offset(-by, -by)), pen)
        ..drawPath(back.shift(Offset(by, by)), pen);
    }
    final come = ((t - begins) / (1 - begins)).clamp(0.0, 1.0);
    if (come > 0) {
      final there = still ? come : math.min(1, come * 4);
      pen.color = ink.withValues(alpha: ink.a * there);
      for (final line in cloudyIconPaths(sign)) {
        for (final part in line.computeMetrics()) {
          canvas.drawPath(
            part.extractPath(0, still ? part.length : part.length * come),
            pen,
          );
        }
      }
    }
    canvas.restore();
  }
}
