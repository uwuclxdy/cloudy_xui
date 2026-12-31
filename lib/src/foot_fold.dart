// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// How a page's foot folds: it gives under the scroll, then it snaps. Here are
// the two numbers its pieces move by and what each piece makes of them, the
// count of what a person scrolls, and what holds the foot open. A page has one;
// its foot says how high it stands and reads the numbers. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind, lerpDouble;

import 'package:cloudy_xui/src/foundations.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/press.dart' show cloudyKeyFiring;
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/tokens.dart' show CloudyPalette;
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The space between the typing box and the tabs, over or beside them.
const double cloudyFootGap = CloudySpace.between;

/// How far a page's foot is folded, and how far it has given under the scroll.
class CloudyFootFold extends ChangeNotifier {
  /// The fold of the page with this state. [pages] says whether a list is the
  /// page's own.
  CloudyFootFold(
    this._page, {
    required TickerProvider vsync,
    required this.pages,
  }) : _way = CloudyGlide(vsync: vsync),
       _give = CloudyGlide(vsync: vsync) {
    _way.addListener(notifyListeners);
    _give.addListener(notifyListeners);
    FocusManager.instance.addEarlyKeyEventHandler(_onKey);
  }

  // Each lands once with a little jelly, the open foot with less.
  static const SpringDescription _shuts = SpringDescription(
    mass: 1,
    stiffness: 900,
    damping: 48,
  );
  static const SpringDescription _opens = SpringDescription(
    mass: 1,
    stiffness: 900,
    damping: 51,
  );

  final State _page;

  /// Whether a list is the page's own now.
  final bool Function(ScrollableState list) pages;

  // From 0, open, to 1, folded.
  final CloudyGlide _way;

  // Up to 1 in the open foot, as the page is read on, and down to -1 in the
  // folded one, as it is scrolled back.
  final CloudyGlide _give;

  // Where nothing may travel the pieces go out, stand at the other end, and
  // come back in.
  bool _still = false;

  /// How strongly the pieces show.
  double get strength =>
      _still ? (2 * _way.value - 1).abs().clamp(0.0, 1.0) : 1;

  /// Whether it is folded or on its way there.
  ValueListenable<bool> get shut => _shut;
  final ValueNotifier<bool> _shut = ValueNotifier(false);

  /// Whether it is on its way between open and folded.
  bool get moves => _way.moving;

  // MARK: What the pieces make of it

  // It lands a little past its end: widths go along, and nothing else.
  double get _past => _still ? (_way.value < 0.5 ? 0 : 1) : _way.value;

  /// How far it is folded: 0 open, 1 folded.
  double get value => clampDouble(_past, 0, 1);

  // The box is out of the way of the first tab's drawing by this much of it.
  static const double _clear = 0.4;

  /// How far the typing box has gone aside for the round button: it does that
  /// first, and comes down behind it.
  double get aside {
    final left = 1 - _past / _clear;
    return left < 0 ? 1 : 1 - left * left;
  }

  /// How far the box has come down.
  double get down => math.pow(value, 1.5).toDouble();

  /// How far the open tab's drawing has come to the round button, and its light
  /// with it: ahead of the box, which would come down on it.
  double get along => 1 - (1 - value) * (1 - value);

  // How far the open pieces come in at each end, and how much wider the round
  // button gets, once it gives no more.
  static const double _in = 6;
  static const double _out = 5;

  /// How far the open pieces have come in at each end.
  double get inset => _in * math.max(0, _give.value);

  /// How wide the round button is.
  double get button => slim - _out * math.min(0, _give.value);

  /// Both ends of the tabs in a foot this [wide], from its start.
  (double, double) tabsIn(double wide) => _between(
    lerpDouble(inset, 0, _past)!,
    lerpDouble(wide - inset, button, _past)!,
  );

  /// Those of the typing box.
  (double, double) boxIn(double wide) => _between(
    lerpDouble(inset, button + cloudyFootGap, aside)!,
    lerpDouble(wide - inset, wide, value)!,
  );

  // A window can be narrower than what a piece leaves free.
  static (double, double) _between(double from, double to) =>
      (from, math.max(from, to));

  // MARK: Where the foot stands

  /// How high the safe area under the foot is, a keyboard over it or not, and
  /// how high the tabs stand over the screen's lower edge. The page says so.
  double under = 0;

  /// See [under].
  double low = 0;

  /// How high both pieces are folded: as a typing box of one row at rest.
  double slim = 0;

  /// How high the open tabs are; 0 while there are none that float. This and
  /// the rest says the foot.
  double circle = 0;

  /// How much higher than the open tabs the round button is, at large text; the
  /// bar keeps that free over them.
  double spare = 0;

  /// The size of the bar's own capsule when it was last laid out, [spare]
  /// included: a tabs cell larger than it has room of the app's own round the
  /// tabs.
  Size? capsule;

  /// The open tab of the bar last seen: a bar built anew opens the foot when
  /// its tab is another.
  int? tab;

  /// The bar is on [tab]: it opens the foot when the bar last seen was on
  /// another.
  void standOn(int tab) {
    if (this.tab case final had? when had != tab) open();
    this.tab = tab;
  }

  /// How much higher than the tabs the open foot is, with nothing in its typing
  /// box and no keyboard.
  double above = 0;

  /// How much of what stands over the tabs is there, and how far over their
  /// foot it stands in the open foot.
  ({double share, double lift}) box = (share: 0, lift: 0);

  /// Whether a part of the foot is on its way in or out.
  bool settling = false;

  /// Whether what stands over them is on its way in or out.
  bool get comes => above > 0 && box.share < 1;

  /// The least a list keeps free at its end for the foot, open or folded.
  double get rest => low + circle + math.max(above, spare);

  /// The tabs do not float, or not any more.
  void stand() => circle = 0;

  // MARK: What holds it open

  final Set<Object> _holds = {};

  /// Holds it open for [reason], or lets go of it. It opens at once, and one
  /// that is let go of stays open until somebody scrolls on.
  void hold(Object reason, {required bool on}) {
    on ? _holds.add(reason) : _holds.remove(reason);
    if (on && (_shut.value || _give.goal != 0)) open();
  }

  /// Opens it. A list that rolls meanwhile does not fold it again.
  void open() {
    if (_list case final list?
        when list.mounted && list.position.isScrollingNotifier.value) {
      _calm = list.position;
    }
    _go(shut: false);
  }

  // [scroll] is how fast a person's scroll that sends it goes, in px a second;
  // null when something else does.
  void _go({required bool shut, double? scroll}) {
    // Who hears of it may build.
    cloudyOutOfBuild(() {
      if (!_page.mounted) return;
      if (shut == _shut.value) return _goHome();
      _rests?.cancel();
      _run = 0;
      final context = _page.context;
      if (scroll != null) cloudyVibrateImpact(context);
      double? speed;
      if (!_way.moving) {
        _still = cloudyReduceMotion(context);
        // The piece gets narrower on as fast as it has given.
        final give = shut ? _in : _out;
        final left = capsule!.width - 2 * inset - button;
        // In a narrow window there is next to no way left, or none.
        speed = 2 * (scroll ?? 0) * give / _reach / math.max(button, left);
      }
      final spring = _still
          ? CloudyMotion.fingerDown
          : shut
          ? _shuts
          : _opens;
      _shut.value = shut;
      _way.go(
        context,
        shut ? 1 : 0,
        speed: speed,
        spring: spring,
        moves: false,
      );
      _give.go(context, 0, spring: spring);
      _watch();
    });
  }

  // What has given goes back.
  void _goHome() {
    _rests?.cancel();
    _run = 0;
    if (_page.mounted && _give.goal != 0) _give.go(_page.context, 0);
  }

  // What holds a give is a scroll that runs, and for a while one that has. The
  // list itself says that it ends: an app may keep the notification of it.
  ScrollPosition? _held;

  void _heed(ScrollPosition? at) {
    if (identical(at, _held)) return;
    _held?.isScrollingNotifier.removeListener(_ends);
    _held = at?..isScrollingNotifier.addListener(_ends);
    if (at != null) _ends();
  }

  void _ends() {
    if (_held!.isScrollingNotifier.value) return;
    _byHand = _sent = false;
    _calm = null;
    _rests?.cancel();
    _finger ? _goHome() : _rests = Timer(_rest, _goHome);
  }

  // Folded, or given, it is looked at after every frame: the tabs may float no
  // more, and the list be gone, have grown short, lie at its start or have
  // another position without a word.
  bool _watches = false;

  void _watch() {
    if (_watches) return;
    _watches = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _watches = false;
      if (!_page.mounted || !_shut.value && _give.goal == 0) return;
      final list = _list!;
      if (circle == 0 ||
          !pages(list) ||
          !_isLong(list.position) ||
          _isAtStart(list.position)) {
        return _shut.value ? open() : _goHome();
      }
      _heed(list.position);
      _watch();
    });
  }

  // MARK: The count

  // So far a person scrolls one way until it snaps, and where nothing may
  // travel.
  static const double _reach = 96;
  static const double _least = 8;

  // How far they have, up in the open foot and down in the folded one.
  double _run = 0;
  ScrollableState? _list;

  // The list that rolled as the foot was opened.
  ScrollPosition? _calm;

  // Whether a finger scrolls, whose end is one. A wheel, a trackpad and a key
  // go by steps, each with an end of its own: they are over after a while.
  bool _finger = false;
  Timer? _rests;
  static const Duration _rest = Duration(milliseconds: 400);

  // When the finger was last heard of.
  Duration? _when;

  /// A finger comes down on the page.
  void touch(PointerDownEvent event) {
    _calm = null;
    _byHand = event.kind == PointerDeviceKind.mouse && _onScrollbar(event);
  }

  static bool _onScrollbar(PointerDownEvent event) {
    final hit = HitTestResult();
    WidgetsBinding.instance.hitTestInView(hit, event.position, event.viewId);
    for (final BoxHitTestEntry(:target, :localPosition)
        in hit.path.whereType<BoxHitTestEntry>()) {
      final bar = target is RenderCustomPaint ? target.foregroundPainter : null;
      if (bar is ScrollbarPainter) return bar.hitTest(localPosition) ?? false;
    }
    return false;
  }

  /// Hears the page's lists.
  void hear(ScrollNotification of) {
    final list = of.context?.findAncestorStateOfType<ScrollableState>();
    if (circle == 0 || list == null) return;
    if (list.axisDirection != AxisDirection.down || !pages(list)) return;
    if (!identical(list, _list)) _goHome();
    _list = list;
    final at = list.position;
    final hers = _isHers(at);
    if (of is ScrollStartNotification) {
      _finger = switch (of.dragDetails?.kind) {
        null || PointerDeviceKind.trackpad => false,
        _ => true,
      };
      _when = null;
    }
    _heed(at);
    if (of is! ScrollUpdateNotification) return;
    if (!hers || identical(at, _calm)) return;
    _rests?.cancel();
    // Past its ends a list only bounces.
    double within(double at) =>
        clampDouble(at, of.metrics.minScrollExtent, of.metrics.maxScrollExtent);
    final now = of.metrics.pixels;
    final by = within(now) - within(now - (of.scrollDelta ?? 0));
    final speed = _speedOf(of, at, by);
    if (by == 0) return;
    final shut = _shut.value;
    if (!shut && (_holds.isNotEmpty || !_isLong(at))) return _goHome();
    // On its way home it is caught where it stands.
    if (_give.moving && !_way.moving) _run = _give.value * _reach;
    double here(double run) => shut ? math.min(0, run) : math.max(0, run);
    _run = here(_run + by);
    final still = cloudyReduceMotion(_page.context);
    if (_run.abs() >= (still ? _least : _reach) || shut && _isAtStart(at)) {
      return _go(shut: !shut, scroll: speed);
    }
    // On its way between its ends it only counts.
    if (still || _way.moving) return;
    _give.hold(here(_give.value + by / _reach));
    _watch();
  }

  // How fast a finger or its roll moves the list, in px a second; a step of a
  // wheel or a key has no speed.
  double _speedOf(ScrollUpdateNotification of, ScrollPosition at, double by) {
    // Nothing public tells it.
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    if (at.activity case final BallisticScrollActivity roll) {
      return roll.velocity;
    }
    final (before, now) = (_when, of.dragDetails?.sourceTimeStamp);
    _when = now;
    if (before == null || now == null || now <= before) return 0;
    return by / ((now - before).inMicroseconds / 1e6);
  }

  static bool _isAtStart(ScrollPosition at) =>
      at.pixels < at.minScrollExtent + 0.5;

  // Whether there is enough to scroll for it to fold.
  static bool _isLong(ScrollPosition at) =>
      at.maxScrollExtent - at.minScrollExtent >= _reach;

  // MARK: Whose hand moves a list

  // Whether a key is pressed right now, or a mouse was last on a scrollbar; and
  // whether that has sent the list off, which goes on from one key to another.
  bool _byHand = false;
  bool _sent = false;

  // A finger, its roll, a wheel and the thumb of a scrollbar say which way they
  // go. A key and a press beside that thumb send the list off on a run, as an
  // app does: theirs is the one that begins on them, but for a key that has
  // pressed a button of the app's.
  bool _isHers(ScrollPosition at) {
    // Nothing public tells an app's run from the roll that it has cut off.
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    return at.activity is DrivenScrollActivity
        ? _sent = _sent || _byHand && !cloudyKeyFiring
        : at.userScrollDirection != ScrollDirection.idle;
  }

  static final Set<LogicalKeyboardKey> _keys = {
    LogicalKeyboardKey.arrowUp,
    LogicalKeyboardKey.arrowDown,
    LogicalKeyboardKey.pageUp,
    LogicalKeyboardKey.pageDown,
    LogicalKeyboardKey.space,
  };

  KeyEventResult _onKey(KeyEvent event) {
    if (event is! KeyUpEvent && _keys.contains(event.logicalKey)) {
      _byHand = true;
      scheduleMicrotask(() => _byHand = false);
    }
    return KeyEventResult.ignored;
  }

  @override
  void dispose() {
    FocusManager.instance.removeEarlyKeyEventHandler(_onKey);
    _heed(null);
    _rests?.cancel();
    _give.dispose();
    _way.dispose();
    _shut.dispose();
    super.dispose();
  }
}

/// Hands a page's foot its [fold], and says whether it [floats] over the page.
class CloudyFootScope extends InheritedWidget {
  /// Tells [child].
  const CloudyFootScope({
    required this.fold,
    required this.floats,
    required super.child,
    super.key,
  });

  /// One for the life of the page.
  final CloudyFootFold fold;

  /// Whether the foot floats.
  final bool floats;

  /// The one round [context].
  static CloudyFootScope? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CloudyFootScope>();

  @override
  bool updateShouldNotify(CloudyFootScope oldWidget) =>
      floats != oldWidget.floats;
}

/// Paints the shadow of [piece], one of a foot that floats, [share] of it. It
/// falls on the page alone: it is there before any of the pieces is.
void cloudyPaintLift(Canvas to, RRect piece, CloudyPalette p, double share) {
  if (piece.isEmpty) return;
  for (final BoxShadow(:color, :offset, :spreadRadius, :toPaint)
      in p.elevFloat) {
    final paint = toPaint()..color = color.withValues(alpha: color.a * share);
    to.drawRRect(piece.shift(offset).inflate(spreadRadius), paint);
  }
}

/// All that lies beside [piece], farther than any screen reaches.
Path cloudyBeside(RRect piece) => Path()
  ..fillType = PathFillType.evenOdd
  ..addRect(piece.outerRect.inflate(10000))
  ..addRRect(piece);

/// Paints the line round such a piece.
void cloudyPaintLine(Canvas canvas, RRect shape, CloudyPalette palette) =>
    canvas.drawDRRect(shape, shape.deflate(1), Paint()..color = palette.line);

/// Paints such a piece: its [fill], [content] within its [shape], and the line
/// round it over all of that where it is [lined].
void cloudyPaintPiece(
  PaintingContext context,
  Offset offset,
  RRect shape, {
  required CloudyPalette palette,
  required Color fill,
  required PaintingContextCallback content,
  bool lined = true,
}) {
  final at = shape.shift(offset);
  context.canvas.drawRRect(at, Paint()..color = fill);
  context.pushClipRRect(true, offset, shape.outerRect, shape, content);
  if (lined) cloudyPaintLine(context.canvas, at, palette);
}
