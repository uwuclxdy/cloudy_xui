// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// Caret as an app places him: his small head, and the place of its large one.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/caret_eye.dart';
import 'package:cloudy_xui/src/caret_figure.dart';
import 'package:cloudy_xui/src/caret_pose.dart';
import 'package:cloudy_xui/src/mark_drawing.dart';
import 'package:cloudy_xui/src/mascot.dart';
import 'package:cloudy_xui/src/state_mark.dart';
import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/widgets.dart';

/// Caret, the mascot: his head alone, small, beside a line of text.
///
/// ```dart
/// CloudyCaret(mood: CloudyCaretMood.working)
/// CloudyCaret(rests: true, turns: account.id)
/// ```
///
/// In a list each thing has a `CloudyStateMark`, whose shapes tell the states
/// apart; he stands for the one who is at work, once on a page: on the
/// `CloudyNowLine` of a chat, beside the account in use. He never stands on a
/// button.
///
/// Given another [mood] he goes on from where every part of him stands. He
/// moves in each: all of him at work or waiting in step, the others now and
/// then, each when he likes. One that [rests] stands. Under reduced motion all
/// of him stand and their moods fade. Where a `CloudyMascot` turns him off,
/// [fallback] stands there.
class CloudyCaret extends StatelessWidget {
  /// His head in a [mood].
  const CloudyCaret({
    super.key,
    this.mood = CloudyCaretMood.idle,
    this.size = 16,
    this.rests = false,
    this.turns,
    this.fallback,
    this.semanticLabel,
  }) : _eye = null,
       assert(size >= 12 && size <= 32, 'Caret is drawn for 12 to 32.');

  @internal
  /// Him on a line under words that his eye writes. Internal.
  const CloudyCaret.writes({
    required this.mood,
    required this.size,
    required this._eye,
    super.key,
  }) : rests = false,
       turns = null,
       fallback = null,
       semanticLabel = null;

  final CloudyCaretEye? _eye;

  /// How he feels.
  final CloudyCaretMood mood;

  /// The edge of his box at the usual text size, 12 to 32; he grows with the
  /// text beside him.
  final double size;

  /// Whether he stands still in his mood, for a place that is always there and
  /// has nothing to tell. Another [mood] and other [turns] still move him.
  final bool rests;

  /// Whose or what he stands for: an account, a model, a person. When it
  /// changes, his face goes round once.
  final Object? turns;

  /// What stands in his place where the app turned him off. Null is the
  /// generic mark of the same state, or nothing while he is idle.
  final Widget? fallback;

  /// What a screen reader says for him: the state, never the cat. Null says
  /// nothing, for one beside words that already do.
  final String? semanticLabel;

  CloudyMarkState? get _state => switch (mood) {
    CloudyCaretMood.idle => null,
    CloudyCaretMood.working || CloudyCaretMood.tool => CloudyMarkState.working,
    CloudyCaretMood.waiting => CloudyMarkState.waiting,
    CloudyCaretMood.done => CloudyMarkState.done,
    CloudyCaretMood.unread => CloudyMarkState.unread,
    CloudyCaretMood.stopped => CloudyMarkState.stopped,
    CloudyCaretMood.ended => CloudyMarkState.ended,
    CloudyCaretMood.unknown => CloudyMarkState.unknown,
  };

  @override
  Widget build(BuildContext context) {
    final edge = MediaQuery.textScalerOf(context).scale(size);
    final state = _state;
    final plain =
        fallback ?? (state == null ? null : CloudyStateMark(state, size: size));
    final him = ExcludeSemantics(
      child: SizedBox.square(
        dimension: edge,
        child: CloudyDrawingCross<bool>(
          hand: CloudyMascotChoice.maybeOf(context)?.small ?? true
              ? true
              : null,
          draw: (context, shown) => shown == null
              ? Center(child: plain)
              : CloudyCaretFigure(
                  mood: mood,
                  size: edge,
                  rests: rests,
                  turns: turns,
                  eye: _eye,
                ),
        ),
      ),
    );
    final label = semanticLabel;
    if (label == null) return him;
    return Semantics(label: label, image: true, child: him);
  }
}

/// The place of an app's own large Caret: an empty page, a first start, the
/// row with the app's version.
///
/// ```dart
/// CloudyBigCaret(size: 120, fallback: CloudyIcon(CloudyIcons.search))
/// ```
///
/// It shows what the nearest `CloudyMascot` has as its `big`, and [fallback]
/// where there is none. One on a page is enough.
class CloudyBigCaret extends StatelessWidget {
  /// The app's Caret in a square of [size].
  const CloudyBigCaret({
    required this.size,
    super.key,
    this.mood = CloudyCaretMood.idle,
    this.fallback,
    this.semanticLabel,
  });

  /// The edge of his box.
  final double size;

  /// How he feels.
  final CloudyCaretMood mood;

  /// What stands there while the app has no large Caret; null is an empty
  /// place.
  final Widget? fallback;

  /// What a screen reader says for him. Null says nothing.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final big = CloudyMascotChoice.maybeOf(context)?.big;
    final him = ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: Center(child: big?.call(context, size, mood) ?? fallback),
      ),
    );
    final label = semanticLabel;
    if (label == null) return him;
    return Semantics(label: label, image: true, child: him);
  }
}
