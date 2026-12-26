// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The one place an app decides about Caret: whether his small head stands for
// the generic marks, and what his large picture is.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/caret_figure.dart';
import 'package:cloudy_xui/src/caret_pose.dart';
import 'package:cloudy_xui/src/caret_way.dart';
import 'package:cloudy_xui/src/mark_drawing.dart';
import 'package:cloudy_xui/src/state_mark.dart';
import 'package:flutter/foundation.dart' show ValueListenable, setEquals;
import 'package:flutter/widgets.dart';

/// Draws an app's own large Caret in a square of `size`, in a `mood`.
typedef CloudyBigCaretBuilder = Widget Function(
  BuildContext context,
  double size,
  CloudyCaretMood mood,
);

/// Decides about Caret, the mascot, for everything under it.
///
/// ```dart
/// CloudyThemeBuilder(
///   builder: (context, theme) => CloudyMascot(
///     small: settings.mascot,
///     big: (context, size, mood) => MyCaret(size: size, mood: mood),
///     child: MaterialApp(theme: theme, home: const HomePage()),
///   ),
/// )
/// ```
///
/// `CloudyThemeBuilder` brings one with his [small] head on, so an app adds its
/// own only to turn him off or to give a [big] one; the nearest one counts. An
/// app that takes `buildCloudyTheme` alone puts one over its navigator itself,
/// and has the generic marks until then.
///
/// A change in a running app crosses over in place.
///
/// While an answer comes slowly into a chat with a `CloudyNowLine`, his block
/// eye writes it as the cursor, and he goes one of the [ways] meanwhile. For a
/// fast one he just goes out, and is there again at its end.
///
/// ```dart
/// CloudyMascot(ways: const {CloudyCaretWay.ducks}, child: app)
/// ```
class CloudyMascot extends StatelessWidget {
  /// Decides for everything under [child].
  const CloudyMascot({
    required this.child,
    super.key,
    this.small = true,
    this.marks = false,
    this.big,
    this.ways = const {
      CloudyCaretWay.ducks,
      CloudyCaretWay.backsOut,
      CloudyCaretWay.isWiped,
    },
  });

  /// Whether his small head is seen at all: in every `CloudyPullToRefresh`,
  /// `CloudyNowLine` and `CloudyCaret`. False leaves a pull to refresh and a
  /// `CloudyCaret` their generic drawing, and a `CloudyNowLine` none.
  final bool small;

  /// Whether his head stands for the shapes of every `CloudyStateMark` too. In
  /// a list the shapes tell the states apart at a glance, so he is off there
  /// unless an app asks for him.
  final bool marks;

  /// The app's own large picture of him, for every `CloudyBigCaret`. The
  /// package has none.
  final CloudyBigCaretBuilder? big;

  /// The ways he may go while his eye writes an answer, one for each answer:
  /// chance takes them in turn, so that each of them comes before one comes
  /// again and none comes twice in a row. A single one is the way every time.
  /// He goes [CloudyCaretWay.ducks] when there is none.
  final Set<CloudyCaretWay> ways;

  /// The app.
  final Widget child;

  static Widget _mark(
    BuildContext context,
    CloudyMarkState state,
    double size, {
    required bool stale,
  }) => Center(
    child: CloudyCaretFigure(
      mood: switch (state) {
        CloudyMarkState.waiting => CloudyCaretMood.waiting,
        CloudyMarkState.working => CloudyCaretMood.working,
        CloudyMarkState.done => CloudyCaretMood.done,
        CloudyMarkState.unread => CloudyCaretMood.unread,
        CloudyMarkState.stopped => CloudyCaretMood.stopped,
        CloudyMarkState.ended => CloudyCaretMood.ended,
        CloudyMarkState.unknown => CloudyCaretMood.unknown,
      },
      // 16 in a place of 20: his ears need the air.
      size: size * 0.8,
      stale: stale,
    ),
  );

  static Widget _pull(
    BuildContext context,
    ValueListenable<CloudyPull> pull,
    double size,
  ) => Center(
    child: CloudyCaretFigure.pulled(pull: pull, size: size),
  );

  @override
  Widget build(BuildContext context) => CloudyMascotChoice(
    small: small,
    big: big,
    ways: ways,
    child: CloudyMarkDrawing(
      mark: small && marks ? _mark : null,
      pull: small ? _pull : null,
      child: child,
    ),
  );
}

/// What the nearest [CloudyMascot] decided. Internal.
class CloudyMascotChoice extends InheritedWidget {
  /// Hands the choice to [child].
  const CloudyMascotChoice({
    required this.small,
    required this.big,
    required this.ways,
    required super.child,
    super.key,
  });

  /// See [CloudyMascot.ways].
  final Set<CloudyCaretWay> ways;

  /// See [CloudyMascot.small].
  final bool small;

  /// See [CloudyMascot.big].
  final CloudyBigCaretBuilder? big;

  /// The choice at [context]; null where nobody decided.
  static CloudyMascotChoice? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CloudyMascotChoice>();

  @override
  bool updateShouldNotify(CloudyMascotChoice oldWidget) =>
      small != oldWidget.small ||
      big != oldWidget.big ||
      !setEquals(ways, oldWidget.ways);
}
