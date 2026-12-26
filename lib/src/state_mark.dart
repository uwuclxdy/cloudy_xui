// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The mark of how something stands: its place, its size and what a screen
// reader says. How it looks is the drawing's.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/mark_drawing.dart';
import 'package:cloudy_xui/src/plain_marks.dart';
import 'package:flutter/widgets.dart';

/// How a thing with a mark stands.
enum CloudyMarkState {
  /// It waits for the person: a question, a request.
  waiting,

  /// It is at work now. Its mark turns.
  working,

  /// It is done, and the person knows.
  done,

  /// It is done, or has something new, and the person has not seen it.
  unread,

  /// It broke off and will not go on by itself.
  stopped,

  /// It is over and cannot go on.
  ended,

  /// How it stands is not known.
  unknown,
}

/// The mark before a name that says how the thing stands: a session, an
/// upload, a call.
///
/// ```dart
/// CloudyListRow(
///   title: session.name,
///   mark: const CloudyStateMark(CloudyMarkState.working),
/// )
/// ```
///
/// Given another [state] it turns into that one's mark where it is. Every mark
/// at work turns in step with every other, so one that travels from a row into
/// its page never skips. It grows with the text beside it.
class CloudyStateMark extends StatelessWidget {
  /// The mark of [state].
  const CloudyStateMark(
    this.state, {
    super.key,
    this.stale = false,
    this.size = 20,
    this.semanticLabel,
  });

  /// How the thing stands.
  final CloudyMarkState state;

  /// Whether [state] is not from now, as without a connection: the mark goes
  /// grey and stands still, so nothing looks alive that may not be.
  final bool stale;

  /// The edge of its place at the usual text size; the mark lies in the middle.
  final double size;

  /// What a screen reader says for it. Null says nothing, for a mark in a row
  /// whose own label already does.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final edge = MediaQuery.textScalerOf(context).scale(size);
    final mark = RepaintBoundary(
      child: SizedBox.square(
        dimension: edge,
        child: CloudyDrawingCross(
          hand: CloudyMarkDrawing.maybeOf(context)?.mark,
          draw: (context, draws) =>
              draws?.call(context, state, edge, stale: stale) ??
              CloudyPlainMark(state, stale: stale),
        ),
      ),
    );
    return Semantics(
      label: semanticLabel,
      image: semanticLabel == null ? null : true,
      child: ExcludeSemantics(child: mark),
    );
  }
}
