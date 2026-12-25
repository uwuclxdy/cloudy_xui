// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Two things drawn over whatever text stands under them: the light that runs
// through the words of something at work, and the marks on found words. Neither
// of them builds or lays out a thing.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/endless.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Every paragraph under [root], in reading order as the tree has it.
Iterable<RenderParagraph> _paragraphs(RenderObject root) {
  final found = <RenderParagraph>[];
  void look(RenderObject at) {
    if (at is RenderParagraph) found.add(at);
    at.visitChildren(look);
  }

  root.visitChildren(look);
  return found;
}

String _plain(RenderParagraph paragraph) =>
    paragraph.text.toPlainText(includeSemanticsLabels: false);

/// A band of light that runs through the words of something at work.
///
/// Every one on the screen runs in step. It rests out of sight and in the
/// background; under reduced motion the words stand in the accent instead.
/// Give the words a quiet colour: the light is the text's own.
class CloudyLightSweep extends StatelessWidget {
  /// Lights [child] while [active].
  const CloudyLightSweep({
    required this.child,
    required this.active,
    super.key,
  });

  /// The words.
  final Widget child;

  /// Whether what they name is at work. The band that is on its way when it
  /// ends still leaves at the far side.
  final bool active;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return _Light(
      active: active,
      goesOut: _goesOut,
      still: cloudyReduceMotion(context),
      runs: TickerMode.valuesOf(context).enabled,
      light: p.text,
      accent: p.accentText,
      child: child,
    );
  }

  bool get _goesOut => false;
}

/// The light over words that turn into others: one for both of them. Once the
/// new ones have none it goes out where it is, for they are not at work.
/// Internal.
class CloudyTurnLight extends CloudyLightSweep {
  /// Lights [child] while [active].
  const CloudyTurnLight({
    required super.child,
    required super.active,
    super.key,
  });

  @override
  bool get _goesOut => true;
}

/// What a light runs over where that is not just the box of its child.
/// Internal.
abstract interface class CloudyLit {
  /// What the light runs through, from one side to the other.
  Rect get litSpan;

  /// All it may fall on.
  Rect get litRect;
}

class _Light extends SingleChildRenderObjectWidget {
  const _Light({
    required this.active,
    required this.goesOut,
    required this.still,
    required this.runs,
    required this.light,
    required this.accent,
    required super.child,
  });

  final bool active;
  final bool goesOut;
  final bool still;
  final bool runs;
  final Color light;
  final Color accent;

  @override
  _RenderLight createRenderObject(BuildContext context) =>
      _RenderLight()..take(this);

  @override
  void updateRenderObject(BuildContext context, _RenderLight renderObject) =>
      renderObject.take(this);
}

class _RenderLight extends RenderProxyBox implements CloudyEndless {
  bool _runs = false;
  bool _active = false;
  bool _still = false;
  Color _light = const Color(0x00000000);
  Color _accent = const Color(0x00000000);

  void take(_Light light) {
    if (light.active != _active) {
      // The time of this frame is known once it is drawn.
      _strongAt = _active || _leaving ? _strong : 0;
      _turnedAt = null;
    }
    if (light.active) _leaving = false;
    if (_active && !light.active) _leaving = true;
    _active = light.active;
    _goesOut = light.goesOut;
    _still = light.still;
    _runs = light.runs;
    _light = light.light;
    _accent = light.accent;
    markNeedsPaint();
  }

  // The band's last way once the work has ended.
  bool _leaving = false;

  // Work may begin while the band is half way through every other: the light
  // comes up where it stands then. How strong it is, how strong it was when the
  // work last began or ended, and when that was.
  double _strong = 0;
  double _strongAt = 0;
  double? _turnedAt;
  static const double _comesUp = 250;

  // The band leaves at its far side; under reduced motion nothing does, nor
  // where it has to go out at once.
  bool _goesOut = false;
  bool get _fades => _still || _goesOut;
  double get _heads => _active || !_fades ? 1 : 0;

  Rect get _span => switch (child) {
    CloudyLit(:final litSpan) => litSpan,
    _ => Offset.zero & size,
  };

  void _comeUp(double now) {
    final way = (now - (_turnedAt ??= now)) / _comesUp;
    _strong = (_strongAt + (_heads > _strongAt ? way : -way)).clamp(
      math.min(_strongAt, _heads),
      math.max(_strongAt, _heads),
    );
  }

  static const double _across = 1800;
  static const double _rest = 600;
  static const double _band = 110;

  // The time of its last paint.
  double _shown = 0;

  // Its share of the way at [ms]; past 1 it rests.
  static double _share(double ms) => ms % (_across + _rest) / _across;

  // From the quietest words of a theme to the light a person tells at most so
  // many steps of colour apart.
  static const double _shades = 12;

  @override
  bool get isQuick => _strong != _heads && (_still || _share(_shown) < 1);

  @override
  double movesAgain(double now) {
    if (_still) return double.infinity;
    final since = now % (_across + _rest);
    return since < _across || _share(_shown) < 1
        ? now
        : now - since + _across + _rest;
  }

  @override
  double wayTo(double at) {
    final resting = _share(_shown) >= 1;
    final then = _share(at);
    // Its rest begins with a picture that holds nothing of it.
    if (then >= 1) return resting ? 0 : double.infinity;
    // Resting, the band is as good as far before the words.
    final share = resting ? -1.0 : _share(_shown);
    const half = _band / 2;
    final width = _span.width;
    final wide = width + _band;
    double lit(double x, double share) =>
        math.max(0, 1 - (x + half - share * wide).abs() / half);
    // Both bands are made of straight lines: they are farthest apart at one of
    // their corners, or where the words end.
    var most = 0.0;
    for (final x in [
      0.0,
      width,
      for (final share in [share, then])
        for (final corner in [-_band, -half, 0.0]) share * wide + corner,
    ]) {
      if (x < 0 || x > width) continue;
      most = math.max(most, (lit(x, share) - lit(x, then)).abs());
    }
    return most * _shades;
  }

  final LayerHandle<ShaderMaskLayer> _mask = LayerHandle<ShaderMaskLayer>();

  @override
  bool get alwaysNeedsCompositing => child != null;

  @override
  void detach() {
    CloudyEndlessClock.forget(this);
    _mask.layer = null;
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final span = _span;
    final rect = switch (child) {
      CloudyLit(:final litRect) => litRect,
      _ => span,
    };
    if (!_active && !_leaving || rect.isEmpty) {
      _mask.layer = null;
      return super.paint(context, offset);
    }
    final Shader shader;
    final now = _shown = CloudyEndlessClock.now;
    _comeUp(now);
    if (_leaving && (_fades && _strong == 0 || !_still && _share(now) >= 1)) {
      _leaving = false;
      _mask.layer = null;
      return super.paint(context, offset);
    }
    if (_runs) CloudyEndlessClock.painted(this);
    if (_still) {
      final accent = _accent.withValues(alpha: _accent.a * _strong);
      shader = LinearGradient(colors: [accent, accent])
          .createShader(Offset.zero & rect.size);
    } else {
      final share = _share(now);
      if (share >= 1) {
        _mask.layer = null;
        return super.paint(context, offset);
      }
      // The shader starts where the rect does.
      final x = span.left - rect.left - _band + share * (span.width + _band);
      shader = LinearGradient(
        colors: [
          _light.withValues(alpha: 0),
          _light.withValues(alpha: _light.a * _strong),
          _light.withValues(alpha: 0),
        ],
      ).createShader(Rect.fromLTWH(x, 0, _band, rect.height));
    }
    final layer = (_mask.layer ??= ShaderMaskLayer())
      ..shader = shader
      ..maskRect = rect.shift(offset)
      ..blendMode = BlendMode.srcATop;
    context.pushLayer(layer, super.paint, offset);
  }
}

/// Marks every place where [text] stands in the text under it, whatever its
/// case.
///
/// ```dart
/// CloudyFindHighlight(text: query, child: MessageRow(message))
/// ```
///
/// It finds words in what is there to see; which message holds them is the
/// app's to know, as only it has those the chat has not built.
class CloudyFindHighlight extends StatelessWidget {
  /// Marks [text] in [child].
  const CloudyFindHighlight({
    required this.text,
    required this.child,
    super.key,
    this.current,
  });

  /// What is looked for; empty marks nothing.
  final String text;

  /// Which of the places in [child] the reader stands at, counted from 0: it
  /// is marked stronger. Null is none of them.
  final int? current;

  /// Where it is looked for.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final dark = p.well.computeLuminance() < 0.1;
    return _FindHighlight(
      text: text.toLowerCase(),
      current: current,
      // As strong as the letters over them can bear, 4.8:1 at the least.
      mark: CloudyMix.tint(p.warning, 0.22, p.bg, p),
      strong: CloudyMix.tint(p.warning, dark ? 0.42 : 0.62, p.bg, p),
      dark: dark,
      child: child,
    );
  }
}

class _FindHighlight extends SingleChildRenderObjectWidget {
  const _FindHighlight({
    required this.text,
    required this.current,
    required this.mark,
    required this.strong,
    required this.dark,
    required super.child,
  });

  final String text;
  final int? current;
  final Color mark;
  final Color strong;
  final bool dark;

  @override
  _RenderFindHighlight createRenderObject(BuildContext context) =>
      _RenderFindHighlight()..take(this);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderFindHighlight renderObject,
  ) => renderObject.take(this);
}

class _RenderFindHighlight extends RenderProxyBox {
  late _FindHighlight _find;

  void take(_FindHighlight find) {
    _find = find;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    final text = _find.text;
    if (text.isEmpty) return;
    var place = 0;
    for (final paragraph in _paragraphs(this)) {
      final words = _plain(paragraph).toLowerCase();
      var from = words.indexOf(text);
      if (from < 0) continue;
      final at = paragraph.getTransformTo(this);
      while (from >= 0) {
        final color = place++ == _find.current ? _find.strong : _find.mark;
        for (final box in paragraph.getBoxesForSelection(
          TextSelection(baseOffset: from, extentOffset: from + text.length),
        )) {
          // Only the ground takes the colour: over a dark page the lighter of
          // the two shows, over a light one the darker, so the letters keep
          // theirs.
          context.canvas.drawRRect(
            RRect.fromRectAndRadius(
              MatrixUtils.transformRect(
                at,
                box.toRect(),
              ).inflate(1).shift(offset),
              const Radius.circular(CloudySpace.joined),
            ),
            Paint()
              ..color = color
              ..blendMode = _find.dark ? BlendMode.lighten : BlendMode.darken,
          );
        }
        from = words.indexOf(text, from + text.length);
      }
    }
  }
}
