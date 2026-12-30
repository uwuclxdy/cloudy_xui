// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The end of a list. Pulled past it, the whole content comes away from the edge
// with the finger, heavier as it goes, and goes home in one soft move; a flick
// that arrives with speed left makes one small bump. Between the rows of the
// package's own lists the gaps open a little, the widest beside the edge. On
// iOS and macOS an end stays Apple's; only the ticks are told from here.
// Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/foundations.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/haptics.dart' show cloudyStopImpact;
import 'package:cloudy_xui/src/reduce_motion.dart' show cloudyMaybeReduceMotion;
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

/// Which lists give at their ends. Internal.
enum CloudyEnds {
  /// Every one; one that goes up and down is pulled though all of it fits.
  all,

  /// Those with more than fits: in a menu or a dialog a finger on what fits
  /// means something else.
  long,

  /// None: they end as the platform has it.
  none,
}

/// Whether the ends of the lists at [context] are Apple's own. Internal.
bool cloudyEndsAsApple(BuildContext context) => const [
  TargetPlatform.iOS,
  TargetPlatform.macOS,
].contains(Theme.of(context).platform);

/// Whether a refresh over a list parts its rows at [context]: a Mac's does
/// not. Internal.
bool cloudyRefreshParts(BuildContext context) =>
    Theme.of(context).platform != TargetPlatform.macOS;

/// A list that a surface keeps for itself: it gives at its ends though it
/// fits. Internal.
mixin CloudyOwnList on ScrollPosition;

/// Gives the lists in [child] their ends; one inside another only says what is
/// different there. A list whose app says itself how it ends keeps that, and
/// so does every text field. Internal.
class CloudyListEnds extends StatelessWidget {
  /// The lists in [child] give at their ends.
  const CloudyListEnds({required this.child, super.key, this.ends});

  /// Those with more than fits do.
  const CloudyListEnds.long({required this.child, super.key})
    : ends = CloudyEnds.long;

  /// Which of them; null is as it is round here.
  final CloudyEnds? ends;

  /// Holds the lists.
  final Widget child;

  /// How the lists at [context] scroll once this is round them.
  static ScrollBehavior behaviorOf(BuildContext context) {
    final round = ScrollConfiguration.of(context);
    if (_Scope.of(context) != null) return round;
    final own = round.getScrollPhysics(context);
    final apple = cloudyEndsAsApple(context);
    if (!_plain(own, apple: apple)) return round;
    return round.copyWith(
      physics: _EndPhysics(apple: apple, parent: own),
    );
  }

  // Whether [its] is the platform's physics as it comes, not one an app gave.
  static bool _plain(ScrollPhysics? its, {required bool apple}) =>
      its is RangeMaintainingScrollPhysics && its.parent == null ||
      (apple ? its is BouncingScrollPhysics : its is ClampingScrollPhysics) &&
          _plain(its?.parent, apple: apple);

  @override
  Widget build(BuildContext context) => ScrollConfiguration(
    behavior: behaviorOf(context),
    child: _Scope(
      ends ?? _Scope.of(context)?.ends ?? CloudyEnds.all,
      child: child,
    ),
  );
}

class _Scope extends InheritedWidget {
  const _Scope(this.ends, {required super.child});

  final CloudyEnds ends;

  static _Scope? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Scope>();

  @override
  bool updateShouldNotify(_Scope oldWidget) => ends != oldWidget.ends;
}

/// The end of one list: how far its content has come away from the edge. It
/// tells whoever listens when what is pulled down over the list parts its rows.
/// Internal.
class CloudyEnd extends ChangeNotifier {
  CloudyEnd._(this._list);

  /// The end of [list].
  factory CloudyEnd.of(ScrollContext list) =>
      _ends[list] ??= CloudyEnd._(list as ScrollableState);

  static final Expando<CloudyEnd> _ends = Expando();

  final ScrollableState _list;

  /// How far the content has come away, less than 0 past the scroll's start.
  /// Only a finger and a way of ours bring it away, and whoever brings it back
  /// to the edge ends that. 0 also where the end is not ours.
  double get out => _out != 0 && _EndPhysics._givesAt(_list) ? _out : 0;
  double _out = 0;
  set out(double value) {
    _out = value;
    if (value != 0 && _away.add(this)) _watch();
  }

  // Those that have come away, to be asked of their own places.
  static final Set<CloudyEnd> _away = {};

  // Looks after every picture of a list that is away whether it still is held
  // or on its way, and if not sends it home: whoever moves it can leave it
  // there, and so can physics that an app gives it meanwhile.
  void _watch() => SchedulerBinding.instance.addPostFrameCallback((_) {
    if (!_list.mounted || _out == 0) {
      _away.remove(this);
      return;
    }
    _watch();
    final at = _list.position;
    if (out != 0) {
      // Protected, yet nothing public tells a list at rest from one held.
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      if (at.activity is! IdleScrollActivity) return;
      if (at is ScrollPositionWithSingleContext) at.goBallistic(0);
      return;
    }
    _out = 0;
    if (!at.outOfRange) return;
    final edge = at.pixels.clamp(at.minScrollExtent, at.maxScrollExtent);
    unawaited(
      at.animateTo(
        edge,
        duration: CloudyMotion.near,
        curve: Curves.easeOutCubic,
      ),
    );
  });

  /// The first gap that a refresh over the list opens between its rows.
  double get pulled => _pulled;
  double _pulled = 0;
  set pulled(double value) {
    if (value == _pulled) return;
    _pulled = value;
    if (value == 0) lag = 0;
    notifyListeners();
  }

  /// How far the first row then stays behind, as the list says: its window
  /// comes down by so much less, or that would cut the row.
  double lag = 0;

  // The finger's way past the edge, where the place of the list does not tell.
  double _way = 0;

  // Whether it has ticked since the last finger let go.
  bool _ticked = false;

  static Stopwatch? _since;

  // One clock for every list there is: ticks closer than this are a rattle.
  void _tick() {
    _ticked = true;
    if ((_since?.elapsedMilliseconds ?? 40) < 40) return;
    _since = Stopwatch()..start();
    cloudyStopImpact(_list.context);
  }
}

// How light the pull is at first, against the length of the list, and the way
// that makes it half as light by itself. The content comes away by the mean.
const double _light = 0.52;
const double _stiff = 36;

double _awayFor(double way, double view) =>
    _light * view * way / (view + _light * way) / 2 +
    _stiff * way / (_stiff + way) / 2;

double _wayFor(double away, double view) {
  const near = 1 / _stiff;
  final far = _light / view;
  final a = math.max(_light * near + far - 2 * away * near * far, 1e-9);
  final b = 1 + _light - 2 * away * (near + far);
  return 4 * away / (b + math.sqrt(b * b + 8 * a * away));
}

// Whether the pull has become half as light as it is at the edge.
bool _isHeavy(double way, double view) {
  final (far, near) = (1 + _light * way / view, 1 + way / _stiff);
  return _light / (far * far) + 1 / (near * near) <= (_light + 1) / 2;
}

double _edge(ScrollMetrics list, double side) =>
    side > 0 ? list.maxScrollExtent : list.minScrollExtent;

// How far [pixels] lies past an end of [list], less than 0 past its start.
double _past(ScrollMetrics list, double pixels) =>
    math.min<double>(0, pixels - list.minScrollExtent) +
    math.max(0, pixels - list.maxScrollExtent);

class _EndPhysics extends ScrollPhysics {
  const _EndPhysics({required this.apple, super.parent});

  final bool apple;

  @override
  _EndPhysics applyTo(ScrollPhysics? ancestor) =>
      _EndPhysics(apple: apple, parent: buildParent(ancestor));

  // A rebuild round the lists makes no new ones of them.
  @override
  bool operator ==(Object other) =>
      other is _EndPhysics && other.apple == apple && other.parent == parent;

  @override
  int get hashCode => Object.hash(apple, parent);

  // Whether an app's physics say nothing of an end.
  static bool _isOpen(ScrollPhysics? its) =>
      its == null ||
      (its is AlwaysScrollableScrollPhysics ||
              its is RangeMaintainingScrollPhysics ||
              its.runtimeType == ScrollPhysics) &&
          _isOpen(its.parent);

  static CloudyEnds? _endsAt(ScrollableState? list) =>
      list?.context.getInheritedWidgetOfExactType<_Scope>()?.ends;

  // The end of [list]; null where that is not ours to say.
  static CloudyEnd? _of(ScrollMetrics list) => switch (list) {
    ScrollPosition(context: final ScrollableState at)
        when _isOpen(at.widget.physics) &&
            _endsAt(at) != CloudyEnds.none &&
            _hasEnd(at, list) =>
      CloudyEnd.of(at),
    _ => null,
  };

  // Whether [it] gives at its ends where [at] stands.
  static bool _hasEnd(ScrollableState at, ScrollMetrics it) {
    final context = at.context;
    var off = false;
    ScrollView? view;
    context.visitAncestorElements((e) {
      final w = e.widget;
      if (w is ScrollView) view ??= w;
      off =
          w is EditableText ||
          w is RefreshIndicator ||
          w is DraggableScrollableSheet ||
          w is NestedScrollView;
      return !off;
    });
    if (off) return false;
    // A list that fits gives only as a page's or a sheet's own list.
    if (it.maxScrollExtent > it.minScrollExtent || it is CloudyOwnList) {
      return true;
    }
    // One part of a column has as much room as it likes.
    final room = (context.findRenderObject()! as RenderBox).constraints;
    return _endsAt(at) != CloudyEnds.long &&
        context.findAncestorStateOfType<ScrollableState>() == null &&
        !(view?.shrinkWrap ?? false) &&
        room.hasBoundedHeight;
  }

  // Under reduced motion the end holds.
  bool _gives(CloudyEnd? end) =>
      end != null && !apple && !cloudyMaybeReduceMotion(end._list.context);

  // Whether [list] still has an end of ours, and that gives.
  static bool _givesAt(ScrollableState list) {
    final at = list.position;
    ScrollPhysics? its = at.physics;
    while (its != null && its is! _EndPhysics) {
      its = its.parent;
    }
    return its is _EndPhysics && its._gives(_of(at));
  }

  // A list that fits is pulled only as a page's or a sheet's own.
  @override
  bool shouldAcceptUserOffset(ScrollMetrics position) {
    if (super.shouldAcceptUserOffset(position)) return true;
    return !apple && position.axis == Axis.vertical && _of(position) != null;
  }

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) {
    final end = _of(position);
    if (end == null) return super.applyPhysicsToUserOffset(position, offset);
    // The window can fold shut under the finger.
    final view = math.max<double>(1, position.viewportDimension);
    final side = -offset.sign;
    final edge = _edge(position, side);
    // Less than nothing with more to scroll before it.
    final away = (position.pixels - edge) * side;
    final push = math.max<double>(0, offset.abs() + math.min(0, away));
    final gives = _gives(end);
    final from = !gives && end._way > 0
        ? end._way
        : _wayFor(math.max(0, away), view);
    final way = end._way = push > 0 ? from + push : 0;
    if (!end._ticked && !_isHeavy(from, view) && _isHeavy(way, view)) {
      end._tick();
    }
    if (apple) return super.applyPhysicsToUserOffset(position, offset);
    if (push == 0) return offset;
    if (!gives) return math.min(0, away) * side;
    end.out = side * math.max(away, _awayFor(way, view));
    return position.pixels - edge - end.out;
  }

  // Only where a finger or a move of ours has just put the list does it lie
  // past its end: whoever else moves it stops there, and parts no row. One that
  // has come away already is so until it is back, whoever takes it there.
  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) {
    final end = _of(position);
    if (end == null || !_gives(end)) {
      return super.applyBoundaryConditions(position, value);
    }
    final past = _past(position, value);
    if (past != 0 && (past - end._out).abs() < 1e-6) return 0;
    final kept = super.applyBoundaryConditions(position, value);
    end.out = end._out * past > 0 ? _past(position, value - kept) : 0;
    return kept;
  }

  // What a finger holds away stays as far away as a row goes, a keyboard comes
  // or the phone is turned. Rows that come past the held end take the room that
  // is open there and go on below it: to go along with the end would skip them
  // all. On its way home the list goes along with its window, but no row that
  // comes moves what is read. Each list is known by its own place.
  @override
  double adjustPositionForNewDimensions({
    required ScrollMetrics oldPosition,
    required ScrollMetrics newPosition,
    required bool isScrolling,
    required double velocity,
  }) {
    for (final end in CloudyEnd._away) {
      if (!end._list.mounted) continue;
      final at = end._list.position;
      if (at.pixels != newPosition.pixels ||
          at.minScrollExtent != newPosition.minScrollExtent ||
          at.maxScrollExtent != newPosition.maxScrollExtent ||
          at.viewportDimension != newPosition.viewportDimension) {
        continue;
      }
      final out = end.out;
      final edge = _edge(newPosition, out);
      final turns =
          oldPosition.viewportDimension != newPosition.viewportDimension;
      if (out == 0 || velocity != 0 && !turns) break;
      // How much longer the content is there: a window that changes with it
      // hides that from the edge.
      double foot(ScrollMetrics list) =>
          list.maxScrollExtent + list.viewportDimension;
      final longer = out < 0
          ? oldPosition.minScrollExtent - newPosition.minScrollExtent
          : newPosition.maxScrollExtent > newPosition.minScrollExtent
          ? foot(newPosition) - foot(oldPosition)
          : 0.0;
      if (longer <= 0) return edge + out;
      final place = turns ? edge + out - longer * out.sign : newPosition.pixels;
      // One on its way home tells the way itself how far it still is.
      if (velocity == 0) end.out = _past(newPosition, place);
      return place;
    }
    return super.adjustPositionForNewDimensions(
      oldPosition: oldPosition,
      newPosition: newPosition,
      isScrolling: isScrolling,
      velocity: velocity,
    );
  }

  // The speed at which the spring that takes things home comes to rest without
  // passing it, for each px it is away.
  static final double _home = math.sqrt(CloudyMotion.travel.stiffness);

  // No flick bumps farther than 32 px.
  static final double _most = 32 * _home * math.e;

  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double speed) {
    final slide = super.createBallisticSimulation(position, speed);
    final end = _of(position);
    if (end == null) return slide;
    const travel = CloudyMotion.travel;
    final gives = _gives(end);
    final ScrollMetrics(:pixels, :viewportDimension) = position;
    final (was, past) = (end._out, _past(position, pixels));
    final out = gives && was * past > 0 ? past : 0.0;
    if (gives) end.out = out;
    end
      .._way = 0
      .._ticked = false;
    if (out != 0) {
      final (away, side) = (out.abs(), out.sign);
      final farther = (viewportDimension + _stiff) / 2 - away;
      final most = math.max<double>(0, farther) * _home * math.e;
      final left = (speed * side).clamp(-_home * away, most) * side;
      final home = CloudySpringRun(travel, pixels, pixels - out, left);
      return _Way(end, pixels - out, home, null, 0, 0);
    }
    // Rows have filled the way home: its speed was for that alone.
    if (was != 0 && past == 0) return null;
    if (slide == null || position.outOfRange) return slide;
    final edge = _edge(position, speed);
    final meets = _meets(slide, edge, speed.sign);
    if (meets == null) return slide;
    final left = slide.dx(meets).abs();
    final bump = gives ? _most * (1 - math.exp(-left / _most)) : 0;
    final bumps = SpringSimulation(travel, edge, edge, bump * speed.sign);
    return _Way(end, edge, apple ? null : bumps, slide, meets, left);
  }

  // When [slide] comes to [edge]; null when it ends before that.
  static double? _meets(Simulation slide, double edge, double side) {
    bool there(double time) => (slide.x(time) - edge) * side >= 0;
    var (from, to) = (0.0, 1 / 64);
    while (!there(to)) {
      if (slide.isDone(to)) return null;
      to *= 2;
    }
    for (var i = 0; i < 40; i++) {
      final middle = (from + to) / 2;
      there(middle) ? to = middle : from = middle;
    }
    return to;
  }
}

// A list on its way by itself: until it [meets] the [edge] it slides as the
// platform has it, and goes on from there by [past], or where that is null as
// it slid.
class _Way extends Simulation {
  _Way(this.end, this.edge, this.past, this.slide, this.meets, this.left);

  final CloudyEnd end;
  final double edge;
  final Simulation? past;
  final Simulation? slide;
  final double meets;

  /// The speed it has [left] there, until that is told; a slow one is not.
  double left;

  bool _isPast(double time) => time >= meets && past != null;

  @override
  double x(double time) {
    if (time >= meets && left >= 100) {
      left = 0;
      end._tick();
    }
    if (!_isPast(time)) return slide!.x(time);
    // Whatever waits for the list to rest does not wait for less than is seen.
    final at = isDone(time) ? edge : past!.x(time - meets);
    end.out = at - edge;
    return at;
  }

  @override
  double dx(double time) =>
      _isPast(time) ? past!.dx(time - meets) : slide!.dx(time);

  @override
  bool isDone(double time) => _isPast(time)
      ? (past!.x(time - meets) - edge).abs() < 0.1 && dx(time).abs() < 3
      : past == null && slide!.isDone(time);
}

/// The gap that opens beside the edge once the content has come [away].
/// Internal.
double cloudyFirstGap(double away) {
  final t = math.min<double>(1, away / 60);
  return 0.088 * t * t * (3 - 2 * t) * away;
}

/// How the rows of a list part: the first gap lies beside the edge, and each
/// one further in is so much smaller than the one before. A row keeps its
/// number until the gaps are shut, so none that comes or goes meanwhile moves
/// another. Internal.
class CloudyGaps {
  static const double _next = 0.6;

  // Further in nothing is seen to open.
  static const int _seen = 24;

  final Map<Object, int> _numbers = {};
  double _gap = 0;
  int _many = 0;
  bool _atTop = false;

  /// Opens the first one to [gap]. [rows] are those from the pulled edge
  /// inward, which is the upper one when [atTop]; there are [many].
  void open(double gap, Iterable<Object> rows, int many, {bool atTop = false}) {
    _gap = gap;
    if (gap <= 0) return _numbers.clear();
    if (atTop != _atTop) _numbers.clear();
    _atTop = atTop;
    final fresh = _numbers.isEmpty;
    if (fresh) _many = many;
    var behind = _seen;
    for (final (i, row) in rows.take(_seen).indexed.toList().reversed) {
      // What came in between goes with the row behind it.
      behind = _numbers[row] ??= fresh ? i : behind;
    }
  }

  /// How far the outermost row stays behind the content.
  double get most => _behind(0);

  /// How much farther down [row] lies than the upper edge of the rows says,
  /// which is the outermost row's when that is the upper one.
  double of(Object row) {
    final behind = _behind(_numbers[row] ?? _seen);
    return _atTop ? most - behind : behind;
  }

  double _behind(int number) =>
      math.max(0, math.pow(_next, number) - math.pow(_next, _many - 1)) *
      _gap /
      (1 - _next);
}
