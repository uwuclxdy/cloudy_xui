// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Who draws the small living marks: the state before a name and the pull over
// a list. Their widgets decide the place, the size, the words and the moment;
// how it looks is one choice for everything under a CloudyMarkDrawing.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/fade.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/state_mark.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Where a pull to refresh stands. Internal.
enum CloudyPullPhase {
  /// The finger has not pulled far enough yet, or has gone back again.
  pulling,

  /// Far enough: letting go starts it.
  armed,

  /// It runs.
  running,

  /// It has run, and it worked.
  succeeded,

  /// It has run, and it did not work.
  failed,

  /// The room closes after it has run.
  closing,
}

/// A pull to refresh in one frame. Internal.
@immutable
class CloudyPull {
  /// A pull at [share] of its way.
  const CloudyPull(this.phase, this.share);

  /// Where it stands.
  final CloudyPullPhase phase;

  /// 0 at rest, 1 where the pull arms; above 1 when pulled on.
  final double share;
}

/// Chooses who draws the marks under it. Internal.
///
/// A drawing is told apart by its function, so hand over one that stays the
/// same between builds: a static or a top-level one. When it changes in a
/// running app the old and the new drawing cross over.
class CloudyMarkDrawing extends InheritedWidget {
  /// Draws the marks under [child].
  const CloudyMarkDrawing({
    required super.child,
    this.mark,
    this.pull,
    super.key,
  });

  /// Draws a state in place of the generic mark; null keeps the generic one.
  /// One that is `stale` is not from now: the drawing goes grey and still.
  final Widget Function(
    BuildContext context,
    CloudyMarkState state,
    double size, {
    required bool stale,
  })?
  mark;

  /// Draws a pull in place of the generic drawing. Reads the pull itself, so a
  /// frame of the finger builds nothing.
  final Widget Function(
    BuildContext context,
    ValueListenable<CloudyPull> pull,
    double size,
  )?
  pull;

  /// The choice at [context]; null for the generic drawings.
  static CloudyMarkDrawing? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CloudyMarkDrawing>();

  @override
  bool updateShouldNotify(CloudyMarkDrawing oldWidget) =>
      mark != oldWidget.mark || pull != oldWidget.pull;
}

/// Shows what [draw] builds with [hand], and crosses over when that is another
/// one. Internal.
class CloudyDrawingCross<H extends Object> extends StatefulWidget {
  /// Shows the drawing of [hand]; null is the generic one.
  const CloudyDrawingCross({required this.hand, required this.draw, super.key});

  /// Who draws.
  final H? hand;

  /// Builds the drawing of a hand.
  final Widget Function(BuildContext context, H? hand) draw;

  @override
  State<CloudyDrawingCross<H>> createState() => _CloudyDrawingCrossState<H>();
}

class _CloudyDrawingCrossState<H extends Object>
    extends State<CloudyDrawingCross<H>>
    with SingleTickerProviderStateMixin {
  late final CloudyGlide _way = CloudyGlide(vsync: this, value: 1)
    ..addListener(_onWay);
  // The hands on the screen by their number, the newest last.
  late List<(int, H?)> _hands = [(0, widget.hand)];

  @override
  void didUpdateWidget(CloudyDrawingCross<H> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.hand == widget.hand) return;
    _hands = [_hands.last, (_hands.last.$1 + 1, widget.hand)];
    _way
      ..hold(0)
      ..go(context, 1, moves: false);
  }

  void _onWay() {
    if (_way.value < 1 || _hands.length == 1) return;
    setState(() => _hands = [_hands.last]);
  }

  @override
  void dispose() {
    _way.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      for (final (i, (number, hand)) in _hands.indexed)
        CloudyFade(
          key: ValueKey(number),
          on: _way,
          shows: i == _hands.length - 1
              ? () => _way.value
              : () => 1 - _way.value,
          child: widget.draw(context, hand),
        ),
    ],
  );
}
