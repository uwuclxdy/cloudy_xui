// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyBeads: how many of a few steps are done, one bead a step.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/gauge.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/widgets.dart';

/// How many of up to ten steps are done.
///
/// ```dart
/// CloudyBeads(count: 6, done: 4, semanticLabel: 'Steps')
/// ```
///
/// They take the colour of the block they lie on, so a row that needs somebody
/// says it with its beads as well: the accent on a plain block and on the
/// page, the status colour on a status one. They grow with the text beside
/// them. More than ten share the room of ten and get narrower.
class CloudyBeads extends StatefulWidget {
  /// [done] of [count] steps.
  const CloudyBeads({
    required this.count,
    required this.done,
    required this.semanticLabel,
    super.key,
    this.semanticValue,
    this.tone,
    this.stale = false,
  });

  /// How many steps there are.
  final int count;

  /// How many of them are done.
  final int done;

  /// What a screen reader calls them.
  final String semanticLabel;

  /// What a screen reader says for the state; defaults to `4 / 6`.
  final String? semanticValue;

  /// Whose colour they take; null takes the block's they lie on.
  final CloudyTone? tone;

  /// Whether the state is from before, and nobody knows whether it still
  /// holds: they lose their colour.
  final bool stale;

  @override
  State<CloudyBeads> createState() => _CloudyBeadsState();
}

class _CloudyBeadsState extends State<CloudyBeads>
    with TickerProviderStateMixin {
  CloudyGaugeRun? _run;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _head();
  }

  @override
  void didUpdateWidget(CloudyBeads oldWidget) {
    super.didUpdateWidget(oldWidget);
    _head();
  }

  late Color _color;
  late CloudyPalette _palette;

  void _head() {
    final p = _palette = CloudyTokens.of(context).palette;
    final tone =
        widget.tone ?? CloudyGround.maybeOf(context)?.tone ?? CloudyTone.plain;
    _color = widget.stale
        ? p.text4
        : switch (tone) {
            CloudyTone.plain => p.accent,
            CloudyTone.needsYou => p.warning,
            CloudyTone.stopped => p.danger,
            CloudyTone.chosen => p.ink,
          };
    final state = (tone, widget.stale);
    final done = widget.done.toDouble();
    final run = _run;
    if (run == null) {
      _run = CloudyGaugeRun(this, level: done, color: _color, state: state);
    } else {
      run.head(context, level: done, color: _color, state: state, palette: p);
    }
  }

  @override
  void dispose() {
    _run?.dispose();
    super.dispose();
  }

  // One bead and the gap after it, at the plain text size.
  static const double _pitch = 10;
  static const double _gap = 3;
  static const double _height = 4;

  @override
  Widget build(BuildContext context) {
    final CloudyBeads(:count, :done) = widget;
    final size = CloudyType.note.fontSize!;
    final grown = MediaQuery.textScalerOf(context).scale(size) / size;
    return Semantics(
      container: true,
      label: widget.semanticLabel,
      value: widget.semanticValue ?? '$done / $count',
      child: CustomPaint(
        size: Size(
          math.max(0, math.min(count, 10) * _pitch - _gap) * grown,
          _height * grown,
        ),
        painter: _BeadPainter(
          run: _run!,
          palette: _palette,
          count: count,
          done: done,
          color: _color,
          rtl: Directionality.maybeOf(context) == TextDirection.rtl,
        ),
      ),
    );
  }
}

class _BeadPainter extends CustomPainter {
  _BeadPainter({
    required this.run,
    required this.palette,
    required this.count,
    required this.done,
    required this.color,
    required this.rtl,
  }) : super(repaint: run.repaint);

  final CloudyGaugeRun run;
  final CloudyPalette palette;
  final int count;
  final int done;
  final Color color;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    if (count < 1) return;
    if (rtl) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    final color = run.color(palette);
    final free = Paint()..color = color.withValues(alpha: color.a * 0.25);
    final full = Paint()..color = color;
    // A line of many beads keeps its beads at least as wide as its gaps.
    const gap = _CloudyBeadsState._gap / _CloudyBeadsState._pitch;
    final pitch = size.width / (count - gap);
    final width = pitch * (1 - gap);
    final round = Radius.circular(math.min(size.height, width) / 2);
    for (var i = 0; i < count; i++) {
      final bead = RRect.fromLTRBR(
        i * pitch,
        0,
        i * pitch + width,
        size.height,
        round,
      );
      final filled = (run.level - i).clamp(0.0, 1.0);
      if (filled < 1) canvas.drawRRect(bead, free);
      if (filled == 0) continue;
      if (filled == 1) {
        canvas.drawRRect(bead, full);
        continue;
      }
      // The bead that is being filled, from its start.
      canvas
        ..save()
        ..clipRect(
          Rect.fromLTRB(bead.left, 0, bead.left + width * filled, size.height),
        )
        ..drawRRect(bead, full)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_BeadPainter oldDelegate) =>
      oldDelegate.count != count ||
      oldDelegate.done != done ||
      oldDelegate.color != color ||
      oldDelegate.palette != palette ||
      oldDelegate.rtl != rtl;
}
