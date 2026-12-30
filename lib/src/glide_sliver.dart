// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The machine behind CloudyGlideList: a lazy sliver that knows its rows by id.
//
// Every row has a place, the sum of the heights over it, whether it is built or
// not; one that was never built counts with the height its kind usually has.
// A row that comes or goes takes a growing or shrinking share of its height, so
// the scroll view knows the true length of the list in every frame. A row that
// changes its place does both: the room it leaves closes, the one it goes to
// opens, both bare, and the row itself passes over the others as a card, drawn
// off its place by a shift that glides to nothing; no row is laid out for it.
// A line of a row that a card would cover a piece of, or that has no room yet,
// is not there meanwhile. The first row in sight is the anchor: when what lies
// over it changes, the scroll position goes along.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/block.dart';
import 'package:cloudy_xui/src/keeper.dart';
import 'package:cloudy_xui/src/list_end.dart';
import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/sideways.dart';
import 'package:cloudy_xui/src/spring_run.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:cloudy_xui/src/whole.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show Ticker, TickerProvider;
import 'package:flutter/widgets.dart';

/// Lets the list keep a repeated push even if the viewport is ignoring taps
/// during a fling, or a section heading has moved into the gap. Internal.
class CloudySwipeRegion extends SingleChildRenderObjectWidget {
  /// Stands below the page and menu recognizers, above the scrollable.
  const CloudySwipeRegion({required super.child, super.key});

  @override
  RenderProxyBox createRenderObject(BuildContext context) => _SwipeRegion();
}

class _SwipeRegion extends RenderProxyBox {
  final lists = <_RenderGlides>{};
  late final _RepeatDrag _guard = _RepeatDrag(() => last?.$1.position)
    ..onlyAcceptDragOnThreshold = true
    ..onStart = ((_) => last?.$1._goOn(swiping: true))
    ..onEnd = ((_) => last?.$1._letGo())
    ..onCancel = () => last = null;
  (_RenderGlides, Rect, int)? _last;
  final _fingers = <int>{};
  Timer? _wait;

  /// How long a push stays a repeated one after the list came to rest.
  static const Duration _repeats = Duration(milliseconds: 700);

  /// The push another one here and in its direction would repeat.
  (_RenderGlides, Rect, int)? get last => _last;
  set last((_RenderGlides, Rect, int)? value) {
    _last = value;
    stirs();
  }

  /// A finger or the list of [last] has begun or ended a move.
  void stirs() {
    _wait?.cancel();
    _wait = last != null && _fingers.isEmpty && last!.$1._rests
        ? Timer(_repeats, () => last = null)
        : null;
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    if (!super.hitTestChildren(result, position: position)) return false;
    if (lists.isEmpty) return true;
    bool hit(RenderObject? box) => result.path.any((e) => e.target == box);
    for (final list in lists) {
      final scroll = list.position;
      if (!scroll.shouldIgnorePointer || hit(list)) continue;
      if (!hit(scroll.context.notificationContext?.findRenderObject())) {
        continue;
      }
      // During a fling Flutter only hits the scrollable. Give the row its
      // swipe, never a tap, and only inside that same scrollable's hit path.
      final local = MatrixUtils.transformPoint(getTransformTo(list), position);
      if (list._hit(result, local, swipeOnly: true)) break;
    }
    if (last case (final list, final rect, final direction)) {
      final scroll = list.position;
      if (rect.contains(position) &&
          hit(scroll.context.notificationContext?.findRenderObject())) {
        result.add(_RepeatHit(this, position, direction));
      }
    }
    return true;
  }

  @override
  void handleEvent(PointerEvent event, BoxHitTestEntry entry) {
    if (event is PointerUpEvent || event is PointerCancelEvent) {
      if (_fingers.remove(event.pointer)) stirs();
    }
    if (event is! PointerDownEvent) return;
    if (_fingers.add(event.pointer)) stirs();
    if (entry is _RepeatHit && last != null) {
      _guard
        ..direction = entry.direction
        ..gestureSettings = last?.$1.settings
        ..addPointer(event);
    } else if (last != null && !last!.$2.contains(entry.localPosition)) {
      last = null;
    }
  }

  @override
  void dispose() {
    _guard.dispose();
    super.dispose();
  }
}

class _RepeatHit extends BoxHitTestEntry {
  _RepeatHit(super.target, super.localPosition, this.direction);
  final int direction;
}

// A real row is earlier in the arena. Without one, a repeated push is not
// permission to change tabs or open the menu.
class _RepeatDrag extends HorizontalDragGestureRecognizer with CloudySideways {
  _RepeatDrag(this.list);

  final ScrollPosition? Function() list;
  int direction = 0;

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind kind,
    double? slop,
  ) => begins(
    kind,
    takes:
        sideways &&
        globalDistanceMoved.sign == direction &&
        super.hasSufficientGlobalDistanceToAccept(kind, slop),
  );

  @override
  ScrollPosition? listAt(Offset place) => list();
}

/// The rows of a `CloudyGlideList` as a sliver. Internal.
class CloudyGlideSliver<T> extends StatefulWidget {
  /// Rows for [items].
  const CloudyGlideSliver({
    required this.items,
    required this.idOf,
    required this.builder,
    required this.toneOf,
    required this.same,
    super.key,
  });

  /// See `CloudyGlideList.items`.
  final List<T> items;

  /// See `CloudyGlideList.idOf`.
  final Object Function(T item) idOf;

  /// See `CloudyGlideList.builder`.
  final Widget Function(BuildContext context, T item) builder;

  /// See `CloudyGlideList.toneOf`.
  final CloudyTone? Function(T item)? toneOf;

  /// See `CloudyGlideList.same`.
  final bool Function(T was, T now)? same;

  @override
  State<CloudyGlideSliver<T>> createState() => _CloudyGlideSliverState<T>();
}

class _CloudyGlideSliverState<T> extends State<CloudyGlideSliver<T>>
    with SingleTickerProviderStateMixin {
  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return _Glides<T>(
      list: widget,
      vsync: this,
      still: cloudyReduceMotion(context),
      nested: CloudyGround.maybeOf(context) != null,
      ground: CloudyGround.under(context, p),
      raised: CloudyGround.up(context, p),
      palette: p,
    );
  }
}

/// One row: where it stands, how much of it is there, and what it shows.
class _Entry {
  _Entry(this.id) : hollow = false;

  /// The room [row] leaves behind as it goes to another place: its ground
  /// closes there, with nothing on it.
  _Entry.left(_Entry row) : id = row.id, hollow = true {
    tone = row.tone;
    first = row.first;
    last = row.last;
    leaving = true;
    height = row.height;
    measured = true;
    fold.take(row.fold);
    gap.take(row.gap);
    room.take(row.room);
  }

  final Object id;

  /// Whether it is no row but the room one has left.
  final bool hollow;
  Object? item;
  CloudyTone? tone;
  bool first = true;
  bool last = true;
  int index = 0;

  /// Whether its item is gone and it only folds away.
  bool leaving = false;
  _Push? push;

  /// Draws a row that a far push has folded as high as it stands, until it is
  /// whole again: also once the push is over and it unfolds.
  _Pose? pose;

  /// Whether it passes over the others.
  bool over = false;

  double height = 0;
  bool measured = false;

  /// Whether it was built anew for a changed item, so that a change of its
  /// height is made up for by a glide.
  bool rebuilt = false;

  /// How much of its height it takes.
  final CloudyRun fold = CloudyRun(1);

  /// The space over it.
  final CloudyRun gap = CloudyRun(0);
  double gapGoal = 0;

  /// What it takes beside its height until a change of that is made up for.
  final CloudyRun room = CloudyRun(0);

  /// How far off its place it is drawn, and where that ends: nothing, but for
  /// a row on its way out of sight, which stops just past the edge.
  final CloudyRun shift = CloudyRun(0);
  double away = 0;

  /// How far it is lifted off the list on its way over the others.
  final CloudyRun lift = CloudyRun(0);

  /// How much of it shows: where nothing may travel it fades in, and once it is
  /// gone it goes out, ground and all, before its room has closed.
  final CloudyRun shows = CloudyRun(1);
  double get showsGoal => leaving && !hollow ? 0 : 1;

  /// How far its ground has gone from the one it had before its tone or its
  /// place in a block changed.
  final CloudyRun turn = CloudyRun(1);
  _Ground? before;

  /// Its place in the list, and how fast that moves.
  double offset = 0;
  double pace = 0;

  /// How many rows before it are still changing the room they take.
  int unrest = 0;

  /// What it takes of the list.
  double get extent => fold.value * (height + room.value);

  /// How high it is drawn: a row on its way is whole, however much of its new
  /// room is there already.
  double get shown => over ? height + room.value : extent;

  /// About how much of its words is there while its room opens.
  double get words => over ? 1 : (fold.value * 1.6 - 0.6).clamp(0.0, 1.0);

  // A card comes up at once and lies down over its last few pixels.
  static const double _landing = 16;
  double get liftGoal => over && shift.value.abs() >= _landing ? 1 : 0;

  double get foldGoal => leaving ? 0 : 1;
  bool get folds => fold.value != foldGoal;
  bool get spreads => folds || room.value != 0;
  bool get glides => shift.value != 0;
  bool get unsettled =>
      spreads ||
      glides ||
      over ||
      pose != null ||
      // It can stand at its goal and still be sent elsewhere.
      fold.moving ||
      gap.moving ||
      gap.value != gapGoal ||
      shows.value != showsGoal ||
      turn.value != 1;

  /// How many fields under it hold on to their state.
  int keeps = 0;
  bool inRange = false;

  RenderBox? box;
  Element? element;
  Widget? widget;
  Object? builtItem;
  Object? builtBy;
  (CloudyTone?, bool, bool)? builtPlace;

  final LayerHandle<ClipRRectLayer> clip = LayerHandle<ClipRRectLayer>();
  final LayerHandle<OpacityLayer> fade = LayerHandle<OpacityLayer>();

  void dropLayers() {
    clip.layer = null;
    fade.layer = null;
  }
}

/// What a row lies on: a colour, clear on the page itself, and its corners.
typedef _Ground = ({Color fill, BorderRadius corners});

class _Glides<T> extends RenderObjectWidget {
  const _Glides({
    required this.list,
    required this.vsync,
    required this.still,
    required this.nested,
    required this.ground,
    required this.raised,
    required this.palette,
  });

  final CloudyGlideSliver<T> list;
  final TickerProvider vsync;
  final bool still;
  final bool nested;
  final Color ground;
  final Color raised;
  final CloudyPalette palette;

  @override
  _GlideElement<T> createElement() => _GlideElement<T>(this);

  @override
  _RenderGlides createRenderObject(BuildContext context) =>
      _RenderGlides(vsync, context as _Rows)
        ..position = Scrollable.of(context).position
        ..settings = MediaQuery.maybeGestureSettingsOf(context)
        ..still = still
        ..nested = nested
        ..ground = ground
        ..raised = raised
        ..palette = palette;

  @override
  void updateRenderObject(BuildContext context, _RenderGlides renderObject) {
    renderObject
      ..position = Scrollable.of(context).position
      ..settings = MediaQuery.maybeGestureSettingsOf(context)
      ..still = still
      ..nested = nested
      ..ground = ground
      ..raised = raised
      ..palette = palette
      ..markNeedsPaint();
  }
}

/// What the sliver asks its element for.
abstract interface class _Rows {
  /// Builds the row of [entry], during layout.
  void make(_Entry entry);

  /// Takes the row of [entry] out of the tree, during layout.
  void drop(_Entry entry);

  /// Reads the list's items again: a finger that held them has gone.
  void again();
}

class _GlideElement<T> extends RenderObjectElement implements _Rows {
  _GlideElement(_Glides<T> super.widget);

  @override
  _RenderGlides get renderObject => super.renderObject as _RenderGlides;

  CloudyGlideSliver<T> get _list => (widget as _Glides<T>).list;

  Iterable<_Entry> get _built =>
      renderObject._order.where((entry) => entry.element != null);

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    _sync();
  }

  @override
  void update(_Glides<T> newWidget) {
    super.update(newWidget);
    _sync();
  }

  @override
  void performRebuild() {
    super.performRebuild();
    _sync();
  }

  void _sync() {
    final CloudyGlideSliver(:items, :idOf, :toneOf) = _list;
    renderObject
        .take([
          for (final item in items) (idOf(item), item, toneOf?.call(item)),
        ])
        .forEach(_remove);
    _built.where((entry) => !entry.leaving).toList().forEach(_update);
  }

  void _update(_Entry entry) {
    final old = entry.widget;
    // Read again after a finger: only what waited for it is new.
    if (identical(entry.builtBy, _list) &&
        identical(entry.builtItem, entry.item) &&
        entry.builtPlace == (entry.tone, entry.first, entry.last)) {
      return;
    }
    final now = _widgetOf(entry);
    if (identical(old, now)) return;
    entry
      ..rebuilt = old != null
      ..element = updateChild(entry.element, now, entry);
  }

  Widget _widgetOf(_Entry entry) {
    final place = (entry.tone, entry.first, entry.last);
    final same = _list.same;
    final old = entry.widget;
    entry.builtBy = _list;
    final item = entry.item as T;
    final builder = _list.builder;
    final Widget child;
    // One that came back in the middle of its exit has no place built yet.
    if (old is _GlideRow &&
        entry.builtPlace != null &&
        same != null &&
        same(entry.builtItem as T, item)) {
      if (entry.builtPlace == place) return old;
      // A row may gain a corner without its contents changing.
      child = old.child;
    } else {
      child = Builder(builder: (context) => builder(context, item));
      entry.builtItem = item;
    }
    entry.builtPlace = place;
    return entry.widget = _GlideRow(entry: entry, place: place, child: child);
  }

  void _remove(_Entry entry) {
    updateChild(entry.element, null, entry);
    entry
      ..element = null
      ..widget = null;
  }

  @override
  void make(_Entry entry) => owner!.buildScope(
    this,
    () => entry.element = updateChild(null, _widgetOf(entry), entry),
  );

  @override
  void drop(_Entry entry) => owner!.buildScope(this, () => _remove(entry));

  @override
  void again() => markNeedsBuild();

  @override
  void forgetChild(Element child) {
    for (final entry in _built) {
      if (identical(entry.element, child)) {
        entry.element = null;
        break;
      }
    }
    super.forgetChild(child);
  }

  @override
  void insertRenderObjectChild(RenderBox child, _Entry slot) =>
      renderObject.insert(slot, child);

  @override
  void moveRenderObjectChild(RenderBox child, _Entry from, _Entry to) =>
      throw UnsupportedError('a row keeps its entry');

  @override
  void removeRenderObjectChild(RenderBox child, _Entry slot) =>
      renderObject.remove(slot);

  @override
  void visitChildren(ElementVisitor visitor) {
    for (final entry in _built.toList()) {
      visitor(entry.element!);
    }
  }

  @override
  void debugVisitOnstageChildren(ElementVisitor visitor) {
    for (final entry in _built.toList()) {
      if (renderObject._inSight(entry)) visitor(entry.element!);
    }
  }
}

/// A row in the tree: its place in a block, and the app's widget in it.
class _GlideRow extends StatelessWidget {
  const _GlideRow({
    required this.entry,
    required this.place,
    required this.child,
  });

  final _Entry entry;
  final (CloudyTone?, bool, bool) place;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final (tone, first, last) = place;
    return _RowBox(
      entry: entry,
      child: tone == null
          ? CloudySlot.none(first: first, last: last, child: child)
          : CloudySlot(
              tone: tone,
              nested: CloudyGround.maybeOf(context) != null,
              first: first,
              last: last,
              child: child,
            ),
    );
  }
}

class _RowBox extends SingleChildRenderObjectWidget {
  const _RowBox({required this.entry, required super.child});

  final _Entry entry;

  @override
  _RowBoxElement createElement() => _RowBoxElement(this);

  @override
  _RenderRowBox createRenderObject(BuildContext context) =>
      _RenderRowBox(entry);
}

/// Hears a field that is being typed in, or anything else in the row that asks
/// to live on out of sight.
class _RowBoxElement extends SingleChildRenderObjectElement
    with NotifiableElementMixin {
  _RowBoxElement(_RowBox super.widget);

  final Map<Listenable, VoidCallback> _held = {};

  _Entry get _entry => (widget as _RowBox).entry;

  @override
  bool onNotification(Notification notification) {
    if (notification is! KeepAliveNotification) return false;
    final handle = notification.handle;
    if (_held.containsKey(handle)) return true;
    void release() {
      handle.removeListener(_held.remove(handle)!);
      _entry.keeps--;
    }

    _held[handle] = release;
    handle.addListener(release);
    _entry.keeps++;
    return true;
  }

  @override
  void unmount() {
    for (final MapEntry(key: handle, value: release) in _held.entries) {
      handle.removeListener(release);
    }
    _entry.keeps = 0;
    super.unmount();
  }
}

class _MovingHit extends BoxHitTestEntry {
  _MovingHit(super.target, super.localPosition, {this.direction, this.valid});

  // A push in a closing gap can only continue the action that opened it.
  final int? direction;
  final bool Function()? valid;
}

typedef _Swipe = void Function(
  PointerDownEvent,
  Offset,
  int?,
  bool Function()?,
);

/// Draws a row once, however often it is drawn elsewhere, and says which one of
/// the list it is.
class _RenderRowBox extends RenderProxyBox {
  _RenderRowBox(this.entry);

  final _Entry entry;
  final swipes = <_Swipe>{};

  @override
  void handleEvent(PointerEvent event, BoxHitTestEntry entry) {
    if (event is PointerDownEvent && entry is _MovingHit) {
      final at = localToGlobal(entry.localPosition);
      for (final down in swipes) {
        down(event, at, entry.direction, entry.valid);
      }
    }
  }

  @override
  bool get isRepaintBoundary => true;

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config.indexInParent = entry.index;
  }
}

// How much of the cover is done, or null once the row does not go out any more,
// and how much of its height is left.
typedef _Pose = void Function(double? cover, double height);

// The list owns the clock: a row can leave the tree before its room closes.
class _Push {
  _Push(this.direction, this.cover, this.paint);

  final int direction;
  final double cover;
  final _Pose paint;
  Duration? since;
  double gap = 0;

  // By how much the gap under the row is still wider than it will be, or
  // narrower, for each share of the row that is left.
  double after = 0;
  double height = 1;

  void start(_Entry row) {
    if (since != null) return;
    row.pose = paint;
    since = WidgetsBinding.instance.currentFrameTimeStamp;
    gap = row.gap.value;
    height = row.fold.value;
  }

  bool tick(_Entry row) {
    final time = WidgetsBinding.instance.currentFrameTimeStamp - since!;
    final ms = time.inMicroseconds / 1000;
    final t = ((ms - cover) / 120).clamp(0.0, 1.0);
    final left = 1 - const Cubic(0.30, 0.18, 0.40, 1).transform(t);
    row
      ..fold.stand(height * left)
      ..gap.stand(gap * left)
      ..shows.stand((left * 5).clamp(0.0, 1.0));
    paint(
      cover == 0 ? 1 : math.min(ms / cover, 1),
      // Without a pose the list cuts the row itself.
      row.pose == null ? 1 : row.fold.value,
    );
    return t < 1;
  }
}

/// What a part in a row has to do with the list. Outside of a list it says no
/// and does nothing. Internal.
abstract final class CloudyGlideRow {
  static _RenderRowBox? _of(BuildContext context) =>
      context.findAncestorRenderObjectOfType<_RenderRowBox>();

  /// When a moving row cannot take a tap, its swipe can still compete with
  /// the list's scroll and the page's drag.
  static VoidCallback? listen(
    BuildContext context,
    void Function(PointerDownEvent, Offset, int?, bool Function()?) down,
  ) {
    final box = _of(context);
    if (box == null) return null;
    box.swipes.add(down);
    return () {
      box.swipes.remove(down);
      // Without it the list cuts the row to its height itself.
      box.entry.pose = null;
    };
  }

  /// Whether the row of [context] is gone from the list's items and on its way
  /// out.
  static bool leaves(BuildContext context) =>
      _of(context)?.entry.leaving ?? false;

  /// A sideways drag has its row. Earlier rows can finish leaving even
  /// while the list keeps new items and reorders back until release.
  static void swiping(BuildContext context) {
    if (_of(context)?.parent case final _RenderGlides list) {
      list._goOn(swiping: true);
    }
  }

  /// The finger that has just let go did something with the row of [context]:
  /// what comes of it does not wait for the list's rest.
  static void acts(
    BuildContext context, {
    required Offset down,
    int? direction,
    double cover = 0,
    void Function(double? cover, double height)? paint,
  }) {
    final row = _of(context);
    if (row == null || row.parent is! _RenderGlides) return;
    final list = row.parent! as _RenderGlides.._letGo();
    if (direction == null) return;
    final entry = row.entry..push = _Push(direction, cover, paint!);
    list._pending.add(entry);
    final region = list.region;
    final at = region?.globalToLocal(down);
    final height = row.size.height;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      list._pending.remove(entry);
      if (!entry.leaving) {
        entry.push = null;
      } else if (region != null && region == list.region && at != null) {
        region.last = (
          list,
          Rect.fromCenter(center: at, width: height * 2, height: height),
          direction,
        );
      }
    });
  }
}

class _RowData extends ParentData {
  _Entry? entry;
}

class _RenderGlides extends RenderSliver
    with RenderSliverHelpers
    implements CloudyKeepsPlace {
  _RenderGlides(TickerProvider vsync, this._rows) {
    _ticker = vsync.createTicker(_tick);
  }

  final _Rows _rows;
  late final Ticker _ticker;

  /// Whether nothing may travel.
  bool still = false;

  /// Whether the list lies in a block.
  bool nested = false;

  /// What the list lies on.
  Color ground = const Color(0x00000000);

  /// One tone above that: what a row on its way wears where it has no ground.
  Color raised = const Color(0x00000000);

  CloudyPalette get palette => _palette!;
  CloudyPalette? _palette;
  set palette(CloudyPalette value) {
    if (identical(value, _palette)) return;
    _palette = value;
    // Another theme crosses over by itself, and has other colours than the ones
    // a ground came from.
    for (final entry in _order) {
      entry.turn.stand(1);
    }
  }

  // Every row there is, those that fold away included, by their places.
  List<_Entry> _order = [];
  final Map<Object, _Entry> _byId = {};
  final _pending = <_Entry>{};
  bool _started = false;

  double _now = 0;
  double _scroll = 0;
  double _sight = 0;
  double _width = 0;
  double _total = 0;
  bool _placed = false;
  bool _spreading = false;
  bool _opening = false;

  // The first row in sight that keeps its height, and where it stood.
  _Entry? _anchor;
  double _anchorAt = 0;

  // The row a finger holds.
  _Entry? _grip;

  // --- the rows in the tree

  void insert(_Entry entry, RenderBox box) {
    entry.box = box;
    adoptChild(box);
    (box.parentData! as _RowData).entry = entry;
  }

  void remove(_Entry entry) {
    final box = entry.box;
    if (box == null) return;
    entry
      ..box = null
      ..inRange = false
      ..dropLayers();
    dropChild(box);
  }

  Iterable<RenderBox> get _boxes => _order.map((e) => e.box).nonNulls;

  @override
  void setupParentData(RenderObject child) {
    if (child.parentData is! _RowData) child.parentData = _RowData();
  }

  _SwipeRegion? region;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    for (var ancestor = parent; ancestor != null; ancestor = ancestor.parent) {
      if (ancestor is _SwipeRegion) {
        region = ancestor..lists.add(this);
        break;
      }
    }
    position.isScrollingNotifier.addListener(_stirs);
    _end.addListener(markNeedsLayout);
    for (final box in _boxes) {
      box.attach(owner);
    }
    _goOn();
  }

  @override
  void detach() {
    region?.lists.remove(this);
    if (region?.last?.$1 == this) region?.last = null;
    region = null;
    position.isScrollingNotifier.removeListener(_stirs);
    _end.removeListener(markNeedsLayout);
    _release?.cancel();
    _fingers = 0;
    _held = false;
    _halt();
    super.detach();
    for (final box in _boxes) {
      box.detach();
    }
  }

  @override
  void dispose() {
    _release?.cancel();
    _ticker.dispose();
    for (final entry in _order) {
      entry.dropLayers();
    }
    super.dispose();
  }

  @override
  void redepthChildren() => _boxes.forEach(redepthChild);

  @override
  void visitChildren(RenderObjectVisitor visitor) =>
      _boxes.toList().forEach(visitor);

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    for (final entry in _order) {
      if (entry.box != null && entry.inRange && !entry.leaving) {
        visitor(entry.box!);
      }
    }
  }

  // --- what the list shows

  /// Takes the list's items in their order and says which rows are to leave the
  /// tree at once. Under a finger only what the rows say is taken.
  List<_Entry> take(List<(Object, Object?, CloudyTone?)> next) {
    assert(() {
      final ids = <Object>{};
      for (final (id, _, _) in next) {
        if (ids.add(id)) continue;
        throw FlutterError.fromParts([
          ErrorSummary('CloudyGlideList: two items have the id $id.'),
          ErrorHint('Give every item an id of its own in `idOf`.'),
        ]);
      }
      return true;
    }(), 'every id stands once');
    if (_held) {
      final removed = {..._pending};
      for (final (id, item, _) in next) {
        final entry = _byId[id];
        removed.remove(entry);
        if (entry != null && !entry.leaving) entry.item = item;
      }
      if (removed.isEmpty) return const [];
      // A second finger still holds insertions and reorders, not this exit.
      return _reorder([
        for (final row in _order)
          if (!row.leaving && !removed.contains(row))
            (row.id, row.item, row.tone),
      ]);
    }
    if (!_started) {
      _started = true;
      final live = <_Entry>[];
      for (final (id, item, tone) in next) {
        if (_byId.containsKey(id)) continue;
        live.add(
          _byId[id] = _Entry(id)
            ..item = item
            ..tone = tone,
        );
      }
      _number(live);
      for (final entry in live) {
        entry.gap.stand(entry.gapGoal);
      }
      _order = live;
      _changed();
      return const [];
    }
    if (_sameOrder(next)) return const [];
    return _reorder(next);
  }

  // Whether nothing but what the rows show has changed.
  bool _sameOrder(List<(Object, Object?, CloudyTone?)> next) {
    var i = 0;
    for (final entry in _order) {
      if (entry.leaving) continue;
      if (i >= next.length) return false;
      final (id, _, tone) = next[i++];
      if (entry.id != id || entry.tone != tone) return false;
    }
    if (i != next.length) return false;
    for (final (id, item, _) in next) {
      _byId[id]!.item = item;
    }
    return true;
  }

  // Which corner and which space each row has by what stands beside it.
  void _number(List<_Entry> live) {
    for (final (i, entry) in live.indexed) {
      final before = i == 0 ? null : live[i - 1];
      final after = i == live.length - 1 ? null : live[i + 1];
      final tone = entry.tone;
      final joins = tone != null && before?.tone == tone;
      if (entry.index != i) entry.box?.markNeedsSemanticsUpdate();
      entry
        ..index = i
        ..first = before == null || before.tone != tone
        ..last = after == null || after.tone != tone
        ..gapGoal = before == null
            ? 0
            : joins
            ? CloudySpace.cut
            : tone != null || before.tone != null
            ? CloudySpace.between
            : 0;
    }
  }

  List<_Entry> _reorder(List<(Object, Object?, CloudyTone?)> next) {
    _place();
    final old = _order;
    _opening = !still && old.every((entry) => entry.leaving);
    final stood = {for (final entry in old) entry: entry.offset};
    final paced = {for (final entry in old) entry: entry.pace};
    final showed = {for (final entry in old) entry: (entry.shown, entry.words)};
    final looked = {
      for (final entry in old)
        if (entry.box != null) entry: (_groundNow(entry), _groundOf(entry)),
    };
    final wasAt = {for (final (i, entry) in old.indexed) entry: i};

    final live = <_Entry>[];
    final calm = <_Entry>{};
    final now = <_Entry, (Object?, CloudyTone?)>{};
    for (final (id, item, tone) in next) {
      var entry = _byId[id];
      if (now.containsKey(entry)) continue;
      if (entry == null) {
        entry = _byId[id] = _Entry(id);
      } else if (!entry.over &&
          !entry.leaving &&
          entry.tone == tone &&
          identical(entry.item, item)) {
        calm.add(entry);
      }
      now[entry] = (item, tone);
      live.add(entry);
    }
    final keep = _stay(live, wasAt, calm);
    bool sees(_Entry entry) =>
        _seenAt(stood[entry]! + entry.shift.value, entry.shown);

    // A row that moves leaves its room behind.
    final left = <_Entry, _Entry>{
      if (!still)
        for (final entry in live)
          if (wasAt.containsKey(entry) &&
              !keep.contains(entry) &&
              _seenAt(stood[entry]!, entry.extent))
            entry: _Entry.left(entry),
    };
    // The row that will stand under [entry], past all that go out.
    _Entry? under(_Entry entry) =>
        old.skip(wasAt[entry]! + 1).where(now.containsKey).firstOrNull;
    for (final MapEntry(key: entry, value: (item, tone)) in now.entries) {
      // Undo can bring back the very same item during its exit. Its swipe
      // must hear that it is in the list again even when `same` says yes.
      if (entry.leaving) {
        entry.builtPlace = null;
        if (entry.push case final push?) {
          under(entry)?.gap.value += push.after * entry.fold.value;
          entry.push = null;
        }
        if (entry.fold.value == 1) entry.pose = null;
        if (region?.last?.$1 == this) region?.last = null;
      }
      entry
        ..item = item
        ..tone = tone
        ..leaving = false;
    }

    // What goes closes behind the row it stood behind.
    final gone = <_Entry>[];
    final behind = <_Entry?, List<_Entry>>{};
    _Entry? last;
    for (final entry in old) {
      if (keep.contains(entry)) {
        last = entry;
        continue;
      }
      final closes = left[entry] ?? entry;
      if (entry.hollow) {
        if (still) continue;
      } else if (now.containsKey(entry)) {
        if (identical(closes, entry)) continue;
      } else {
        entry.leaving = true;
        if (still || !sees(entry)) {
          gone.add(entry);
          _byId.remove(entry.id);
          continue;
        }
      }
      closes.gapGoal = 0;
      (behind[last] ??= []).add(closes);
    }
    _number(live);
    _order = [
      ...?behind[null],
      for (final entry in live) ...[
        entry,
        if (keep.contains(entry)) ...?behind[entry],
      ],
    ];

    // The gap to the next row can become another one as the row goes. Let the
    // same fold take it there, without moving the departing row.
    for (final entry in _pending) {
      final push = entry.push;
      if (!entry.leaving || push == null || push.since != null) continue;
      if (!wasAt.containsKey(entry) || entry.fold.value == 0) continue;
      final row = under(entry);
      if (row != null && keep.contains(row)) {
        push.after = (row.gap.value - row.gapGoal) / entry.fold.value;
        row.gap.stand(row.gapGoal);
      }
    }

    // The first row in sight that keeps its place holds the scroll.
    _anchor = null;
    if (_scroll > 0) {
      for (final entry in old) {
        if (!keep.contains(entry) || entry.folds) continue;
        if (stood[entry]! + entry.extent <= _scroll) continue;
        _anchor = entry;
        break;
      }
      if (_anchor case final anchor?) _anchorAt = stood[anchor]!;
    }

    // What comes unfolds where it will be seen, and is just there elsewhere;
    // so does the room for a row on its way.
    final ends = _ends();
    final endsBy = _by(ends);
    for (final entry in live) {
      if (keep.contains(entry)) continue;
      final comes = !wasAt.containsKey(entry);
      if (comes) entry.height = _guess(entry.tone);
      if (!comes && _takeBack(entry, left[entry])) continue;
      if (!still && _seenAt(ends[entry]! - endsBy, entry.height)) {
        entry
          ..fold.stand(0)
          ..gap.stand(0);
      } else {
        entry
          ..fold.stand(1)
          ..gap.stand(entry.gapGoal);
        if (still) entry.shows.stand(0);
      }
    }
    if (still) {
      for (final entry in _order) {
        entry
          ..gap.stand(entry.gapGoal)
          ..fold.stand(1);
      }
    }

    // Whoever has a new place is drawn at the old one, as fast as it was.
    _changed();
    _place();
    final by = _by({for (final entry in _order) entry: entry.offset});
    for (final entry in _order) {
      final from = stood[entry];
      if (from == null || entry.hollow) continue;
      final moves = !entry.leaving && !keep.contains(entry);
      final goes = _shift(
        entry,
        from + entry.shift.value - _scroll,
        by,
        end: moves ? ends[entry]! - endsBy - _scroll : null,
      );
      if (still) {
        entry
          ..over = false
          ..shift.stand(0);
      } else if (moves) {
        // As much of it as was there, if it had not all come yet.
        final (height, words) = showed[entry]!;
        entry.over = goes;
        if (!goes) continue;
        entry
          ..shows.value = math.min(entry.shows.value, words)
          ..room.value = height - entry.height
          ..shift.speed += paced[entry]! - entry.pace;
      }
    }
    for (final entry in live) {
      final before = looked[entry];
      if (before == null || before.$2 == _groundOf(entry)) continue;
      entry
        ..before = before.$1
        ..turn.stand(0);
    }
    _goOn();
    return gone;
  }

  // Lets [entry] go back into the room it has just [left] for another one, if
  // that is still closing where it now belongs.
  bool _takeBack(_Entry entry, _Entry? left) {
    var at = _order.indexOf(entry) - 1;
    while (at >= 0 && _order[at].leaving) {
      final room = _order[at];
      if (room.hollow && room.id == entry.id && !identical(room, left)) {
        entry
          ..fold.take(room.fold)
          ..gap.take(room.gap);
        _order
          ..remove(entry)
          ..[at] = entry;
        return true;
      }
      at--;
    }
    return false;
  }

  // How far the scroll goes along with the anchor.
  double _by(Map<_Entry, double> places) {
    final anchor = _anchor;
    if (anchor == null) return 0;
    return math.max(places[anchor]! - _anchorAt, -_scroll);
  }

  // Draws [entry] at [seen] on the screen and sends it to its place, which the
  // scroll moves [by] and which will lie at [end] once all has come and gone.
  // Ways that begin or end out of sight are cut short to just past the edge, or
  // a row would shoot past. False when nothing of the way is seen.
  bool _shift(_Entry entry, double seen, double by, {double? end}) {
    final to = entry.offset - _scroll - by;
    final past = _sight / 4;
    double near(double at) => at.clamp(-entry.height - past, _sight + past);
    bool hidden(double at) => at >= _sight || at + entry.height <= 0;
    final leaves = hidden(end ?? to);
    if (hidden(seen) && leaves) {
      entry
        ..away = 0
        ..shift.stand(0);
      return false;
    }
    if (end == null && (seen - to).abs() < 0.5) {
      entry
        ..away = 0
        ..shift.stand(0);
      return true;
    }
    entry
      ..away = leaves ? near(to) - to : 0
      ..shift.value = near(seen) - to;
    return true;
  }

  // The places once everything has come and gone.
  Map<_Entry, double> _ends({bool arriving = false}) {
    final ends = <_Entry, double>{};
    var at = 0.0;
    for (final entry in _order) {
      final pending = arriving && _pending.contains(entry);
      if (!pending) at += entry.gapGoal;
      ends[entry] = at;
      if (entry.leaving || pending) continue;
      at += entry.measured ? entry.height : _guess(entry.tone);
    }
    return ends;
  }

  bool _seenAt(double at, double height) =>
      at < _scroll + _sight && at + height > _scroll;

  bool _inSight(_Entry entry) =>
      entry.box != null &&
      _seenAt(entry.offset + entry.shift.value, entry.shown);

  /// The rows of [live] that stand still while the others pass over them: as
  /// many as there can be of the [calm] ones, to which nothing has happened,
  /// and then of the rest.
  static Set<_Entry> _stay(
    List<_Entry> live,
    Map<_Entry, int> wasAt,
    Set<_Entry> calm,
  ) {
    final stay = _longest(live.where(calm.contains).toList(), wasAt);
    var between = <_Entry>[];
    var from = -1;
    final rest = <_Entry>{};
    void close(int to) {
      rest.addAll(
        _longest([
          for (final entry in between)
            if (wasAt[entry]! > from && wasAt[entry]! < to) entry,
        ], wasAt),
      );
      between = [];
      from = to;
    }

    for (final entry in live) {
      if (stay.contains(entry)) {
        close(wasAt[entry]!);
      } else if (wasAt.containsKey(entry)) {
        between.add(entry);
      }
    }
    close(wasAt.length);
    return stay..addAll(rest);
  }

  /// The most rows of [live] that already stood in this order.
  static Set<_Entry> _longest(List<_Entry> live, Map<_Entry, int> wasAt) {
    final ends = <int>[];
    final before = List<int>.filled(live.length, -1);
    for (var i = 0; i < live.length; i++) {
      final at = wasAt[live[i]]!;
      var low = 0;
      var high = ends.length;
      while (low < high) {
        final mid = (low + high) >> 1;
        if (wasAt[live[ends[mid]]]! < at) {
          low = mid + 1;
        } else {
          high = mid;
        }
      }
      if (low > 0) before[i] = ends[low - 1];
      if (low == ends.length) {
        ends.add(i);
      } else {
        ends[low] = i;
      }
    }
    final stay = <_Entry>{};
    for (var i = ends.isEmpty ? -1 : ends.last; i >= 0; i = before[i]) {
      stay.add(live[i]);
    }
    return stay;
  }

  // --- the clock

  void _changed() {
    _placed = false;
    markNeedsLayout();
  }

  // Sends everything that is not where it belongs there.
  void _goOn({bool swiping = false}) {
    if (!attached) return;
    final running = _ticker.isActive;
    if (!running) _now = 0;
    var runs = false;
    for (final entry in _order) {
      if (!entry.unsettled) continue;
      if (entry.leaving && entry.push != null) {
        entry.push!.start(entry);
        runs = true;
        continue;
      }
      if (_held && !swiping) continue;
      runs = true;
      entry
        ..fold.go(entry.foldGoal, _now)
        ..gap.go(entry.gapGoal, _now, grain: 0.1)
        ..room.go(0, _now, grain: 0.1)
        ..shift.go(entry.away, _now, grain: 0.1)
        ..shows.go(
          entry.showsGoal,
          _now,
          spring: entry.leaving ? CloudyMotion.fingerDown : null,
        )
        ..turn.go(1, _now);
      _raise(entry);
    }
    if (runs && !running) {
      _ticker.start();
      _stirs();
    }
  }

  void _raise(_Entry entry) {
    final goal = entry.liftGoal;
    if (entry.lift.goal == goal) return;
    entry.lift.go(
      goal,
      _now,
      spring: goal == 1 ? CloudyMotion.fingerDown : null,
    );
  }

  void _halt() {
    if (_ticker.isActive) _ticker.stop();
    for (final entry in _order) {
      entry
        ..fold.stop()
        ..gap.stop()
        ..room.stop()
        ..shift.stop()
        ..lift.stop()
        ..shows.stop()
        ..turn.stop();
    }
  }

  void _tick(Duration elapsed) {
    _now = elapsed.inMicroseconds / 1e6;
    var runs = false;
    var spreads = false;
    var enters = false;
    for (final entry in _order) {
      if (entry.leaving && entry.push != null) {
        spreads = true;
        runs = entry.push!.tick(entry) || runs;
        continue;
      }
      if (entry.fold.moving || entry.gap.moving || entry.room.moving) {
        spreads = true;
        runs = entry.fold.tick(_now) || runs;
        runs = entry.gap.tick(_now) || runs;
        runs = entry.room.tick(_now) || runs;
      }
      if (entry.pose case final pose?) {
        pose(null, _cut(entry) ? entry.shown / entry.height : 1);
        if (!entry.spreads && !entry.over) entry.pose = null;
      }
      if (entry.shift.moving) {
        if (entry.shift.tick(_now)) {
          runs = true;
        } else {
          entry
            ..away = 0
            ..shift.stand(0);
        }
        enters =
            enters ||
            _seenAt(entry.offset + entry.shift.value, entry.height) !=
                (entry.box != null);
      }
      if (entry.over) {
        _raise(entry);
        if (entry.lift.tick(_now)) {
          runs = true;
        } else if (!entry.glides && !entry.folds) {
          entry.over = false;
        }
      }
      runs = entry.shows.tick(_now) || runs;
      runs = entry.turn.tick(_now) || runs;
    }
    if (!runs) {
      _ticker.stop();
      _stirs();
      markNeedsSemanticsUpdate();
    }
    if (spreads) _changed();
    if (enters) markNeedsLayout();
    markNeedsPaint();
  }

  // --- the finger

  int _fingers = 0;
  bool _held = false;
  Timer? _release;

  /// How long everything still stands once the finger has gone.
  static const Duration _rest = Duration(milliseconds: 333);

  @override
  bool hitTestSelf({
    required double mainAxisPosition,
    required double crossAxisPosition,
  }) => true;

  @override
  void handleEvent(PointerEvent event, SliverHitTestEntry entry) {
    if (event is PointerDownEvent) {
      _fingers++;
      if (_fingers == 1) _hold(_scroll + entry.mainAxisPosition);
      _release?.cancel();
      _release = null;
      if (_held) return;
      _held = true;
      _halt();
      _goOn();
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      if (_fingers > 0) _fingers--;
      if (_fingers > 0 || !_held) return;
      _release?.cancel();
      _release = Timer(_rest, _letGo);
    }
  }

  void _letGo() {
    if (_fingers > 0 || !_held) return;
    _release?.cancel();
    _release = null;
    _held = false;
    _goOn();
    _rows.again();
  }

  // A row that changes its height by itself, as one that folds does, moves the
  // others even now. The one at [offset] is to stay where it is.
  void _hold(double offset) {
    for (final row in _order) {
      if (row.offset > offset) break;
      _grip = row;
    }
    if (_grip case final grip?) {
      _anchor = grip;
      _anchorAt = grip.offset;
    }
  }

  // Whether [entry] is on its way across the screen: by itself, or because a
  // row between it and the anchor changes the room it takes.
  bool _sways(_Entry entry) =>
      entry.glides ||
      entry.folds ||
      entry.unrest != (_scroll > 0 ? _anchor?.unrest ?? 0 : 0);

  @override
  bool hitTestChildren(
    SliverHitTestResult result, {
    required double mainAxisPosition,
    required double crossAxisPosition,
  }) => _hit(
    BoxHitTestResult.wrap(result),
    Offset(crossAxisPosition, mainAxisPosition),
    swipeOnly: false,
  );

  bool _hit(BoxHitTestResult result, Offset point, {required bool swipeOnly}) {
    final seen = Offset.zero & Size(_width, geometry!.hitTestExtent);
    if (!seen.contains(point)) return false;
    for (final entry in _drawn.toList().reversed) {
      final at = point.dy - _at(entry);
      if (at < 0 || at >= entry.shown) continue;
      if (entry.leaving || _pending.contains(entry)) {
        final direction = entry.push?.direction;
        if (direction == null) continue;
        final hit = _arriving(point.dy, point.dx, direction);
        if (hit != null) result.add(hit);
        return true;
      }
      if (swipeOnly || _sways(entry)) {
        result.add(_MovingHit(entry.box!, Offset(point.dx, at)));
        return true;
      }
      return hitTestBoxChild(
        result,
        entry.box!,
        mainAxisPosition: point.dy,
        crossAxisPosition: point.dx,
      );
    }
    return false;
  }

  // A push into an exit belongs to the row coming to that spot. At the
  // bottom the viewport moves back as the list shortens: the row can arrive
  // from above instead. Never look through an unbuilt row or past a section.
  _MovingHit? _arriving(double y, double x, int direction) {
    final ends = _ends(arriving: true);
    final last = _order.last;
    final height =
        ends[last]! + (last.push != null || last.leaving ? 0 : last.height);
    final scroll = position;
    final room = scroll.maxScrollExtent - scroll.pixels;
    final correction = math
        .min(_by(ends), room + height - _total)
        .clamp(scroll.minScrollExtent - scroll.pixels, double.infinity);
    final target = y + _scroll + correction;
    for (final row in _order) {
      if (row.leaving || _pending.contains(row)) continue;
      final local = target - ends[row]!;
      if (local < 0) break;
      if (local >= row.height) continue;
      if (!_paints(row) || row.glides || row.folds) return null;
      final pending = _pending.toList();
      return _MovingHit(
        row.box!,
        Offset(x, local),
        direction: direction,
        valid: () => pending.every((prior) => prior.leaving),
      );
    }
    return null;
  }

  ScrollPosition get position => _position!;
  ScrollPosition? _position;
  set position(ScrollPosition value) {
    if (identical(value, _position)) return;
    if (attached) {
      _position?.isScrollingNotifier.removeListener(_stirs);
      _end.removeListener(markNeedsLayout);
    }
    _position = value;
    if (!attached) return;
    value.isScrollingNotifier.addListener(_stirs);
    _end.addListener(markNeedsLayout);
    _stirs();
  }

  CloudyEnd get _end => CloudyEnd.of(position.context);
  final CloudyGaps _gaps = CloudyGaps();

  // The rows part at an end that is pulled, and under a refresh from the top.
  // At the foot, and under a refresh, what stands under the list goes along
  // with its last row; over a list that is pulled down nothing can.
  void _part() {
    final CloudyEnd(:out, :pulled) = _end;
    final atTop = pulled > 0 || out < 0;
    _pushes = pulled > 0 || out > 0;
    final rows = _pushes || atTop ? _line(atTop: atTop) : const <Object>[];
    final gap = pulled > 0 ? pulled : cloudyFirstGap(out.abs());
    _gaps.open(gap, rows, rows.length, atTop: atTop);
    if (pulled > 0 && _gaps.most > 0) _end.lag = _gaps.most;
  }

  bool _pushes = false;
  bool _followed = false;

  // The rows from the pulled edge inward; what else scrolls between them and it
  // counts as one more. None where that is rows like these, or cannot go along:
  // they stay together then.
  List<Object> _line({required bool atTop}) {
    RenderObject mine = this;
    while (mine.parent is! RenderAbstractViewport) {
      mine = mine.parent!;
    }
    final all = <RenderObject>[];
    mine.parent!.visitChildren(all.add);
    final at = all.indexOf(mine);
    final over = all.take(at).map(_holds).fold(0, math.max);
    final under = all.skip(at + 1).map(_holds).fold(0, math.max);
    _followed = under > 0;
    final edge = atTop ? over : under;
    if (edge > (_pushes ? 1 : 0)) return const [];
    final rows = _order.where((entry) => entry.extent > 0).toList();
    return [if (edge > 0) #edge, ...atTop ? rows : rows.reversed];
  }

  // What a sliver beside the list holds: 2 for rows like these, 1 for anything
  // else, 0 for nothing.
  static int _holds(RenderObject sliver) => switch (sliver) {
    RenderSliverPadding(:final child?) => _holds(child),
    _RenderGlides(:final _order) => _order.isEmpty ? 0 : 2,
    RenderSliver(geometry: SliverGeometry(scrollExtent: > 0)) => 1,
    _ => 0,
  };

  DeviceGestureSettings? settings;

  /// Whether no row is on its way and the list does not scroll.
  bool get _rests => !_ticker.isActive && !position.isScrollingNotifier.value;

  void _stirs() {
    if (region?.last?.$1 == this) region?.stirs();
  }

  // --- layout

  // The height a row that was never built counts with: what the others of its
  // tone have on average.
  final Map<CloudyTone?, (double, int)> _heights = {};

  double _guess(CloudyTone? tone) {
    final (sum, count) =
        _heights[tone] ?? _heights.values.firstOrNull ?? (0, 0);
    return count == 0 ? CloudyControls.rowNamed : sum / count;
  }

  void _measure(_Entry entry, double height, {required bool resized}) {
    if (entry.measured && entry.height == height) {
      entry.rebuilt = false;
      return;
    }
    final (sum, count) = _heights[entry.tone] ?? (0, 0);
    // An average over the last few dozen, so it follows a new text size.
    _heights[entry.tone] = count >= 32
        ? (sum / count * 31 + height, 32)
        : (sum + height, count + 1);
    if (entry.measured && entry.rebuilt && !resized && !still) {
      entry.room.value += entry.height - height;
      _goOn();
    }
    entry
      ..rebuilt = false
      ..measured = true
      ..height = height;
    _placed = false;
  }

  void _place() {
    if (_placed) return;
    _placed = true;
    var at = 0.0;
    var pace = 0.0;
    var unrest = 0;
    for (final entry in _order) {
      if (!entry.measured) entry.height = _guess(entry.tone);
      at += entry.gap.value;
      pace += entry.gap.speed;
      if (entry.gap.value != entry.gapGoal) unrest++;
      entry
        ..offset = at
        ..pace = pace
        ..unrest = unrest;
      if (entry.spreads) unrest++;
      at += entry.extent + (entry.push?.after ?? 0) * entry.fold.value;
      pace +=
          entry.fold.speed * (entry.height + entry.room.value) +
          entry.fold.value * entry.room.speed;
    }
    _total = math.max(0, at);
    _spreading = unrest > 0;
    if (!_spreading) _opening = false;
  }

  // Takes the scroll along with the anchor; true when the viewport has to lay
  // the list out again from there.
  bool _follow() {
    final anchor = _anchor;
    if (anchor == null || (_scroll <= 0 && anchor != _grip)) return false;
    final by = anchor.offset - _anchorAt;
    if (by.abs() < 0.001) return false;
    final along = math.max(by, -_scroll);
    _anchorAt = anchor.offset;
    if (along.abs() < 0.001) return false;
    geometry = SliverGeometry(scrollOffsetCorrection: along);
    return true;
  }

  void _pickAnchor() {
    final held = _anchor;
    _anchor = null;
    // What a finger holds comes before all else, and what it has flung.
    if (_grip case final grip?
        when _fingers > 0 ||
            constraints.userScrollDirection != ScrollDirection.idle) {
      if (identical(_byId[grip.id], grip) &&
          _seenAt(grip.offset, grip.extent)) {
        _anchor = grip;
        _anchorAt = grip.offset;
        return;
      }
    }
    _grip = null;
    if (_scroll <= 0) return;
    // While something comes or goes the same row holds the scroll, or a row
    // that slides in over it would take over half way.
    if (held != null &&
        _spreading &&
        !held.spreads &&
        _seenAt(held.offset, held.extent)) {
      _anchor = held;
      _anchorAt = held.offset;
      return;
    }
    for (final entry in _order) {
      if (entry.offset + entry.extent <= _scroll) continue;
      if (entry.offset >= _scroll + _sight) break;
      if (entry.spreads) {
        // Better than none, when every row in sight changes.
        _anchor ??= entry;
        continue;
      }
      _anchor = entry;
      break;
    }
    if (_anchor case final anchor?) _anchorAt = anchor.offset;
  }

  @override
  void performLayout() {
    final constraints = this.constraints;
    assert(
      constraints.axisDirection == AxisDirection.down &&
          constraints.growthDirection == GrowthDirection.forward,
      'CloudyGlideList scrolls down: it takes no reversed or sideways view',
    );
    final resized = _width != constraints.crossAxisExtent;
    _scroll = constraints.scrollOffset;
    _sight = constraints.remainingPaintExtent;
    _width = constraints.crossAxisExtent;
    final from = _scroll + constraints.cacheOrigin;
    final to = from + constraints.remainingCacheExtent;
    final box = BoxConstraints.tightFor(width: _width);

    _place();
    // At the bottom an exit takes room from the scroll itself. Follow the
    // shrinking edge during layout, before another finger can stop a bounce
    // back from beyond it.
    final previous = geometry?.scrollExtent ?? 0;
    if (previous > _total &&
        position.hasContentDimensions &&
        _order.any((row) => row.leaving && row.push != null)) {
      final by = math.max(
        position.minScrollExtent - position.pixels,
        position.maxScrollExtent - position.pixels + _total - previous,
      );
      if (by < -0.001) {
        _anchor = null;
        geometry = SliverGeometry(scrollOffsetCorrection: by);
        return;
      }
    }
    if (_follow()) return;
    _sweep();
    _pickAnchor();
    // Rows that turn out shorter than they counted let more into the range.
    for (var changed = true; changed;) {
      for (final entry in _order) {
        final wanted = _wants(entry, from, to);
        entry.inRange = wanted;
        if (!wanted) continue;
        if (entry.box == null) {
          invokeLayoutCallback<SliverConstraints>((_) => _rows.make(entry));
        }
        final child = entry.box!..layout(box, parentUsesSize: true);
        _measure(entry, child.size.height, resized: resized);
      }
      changed = !_placed;
      _place();
    }
    if (_follow()) return;
    for (final entry in _order) {
      if (entry.box == null || entry.inRange || entry.keeps > 0) continue;
      invokeLayoutCallback<SliverConstraints>((_) => _rows.drop(entry));
    }

    _part();
    // The rows reach farther than the list by what the outermost stays behind.
    final behind = _gaps.most;
    final shown = calculatePaintOffset(constraints, from: 0, to: _total);
    final painted = _pushes && _followed
        ? math.min(shown + behind, constraints.remainingPaintExtent)
        : shown;
    geometry = SliverGeometry(
      scrollExtent: _total,
      paintOrigin: _pushes ? 0 : -behind,
      paintExtent: painted,
      hitTestExtent: shown + behind,
      cacheExtent: calculateCacheOffset(constraints, from: 0, to: _total),
      maxPaintExtent: math.max(_total, painted),
      hasVisualOverflow:
          _total > constraints.remainingPaintExtent ||
          _scroll > 0 ||
          _ticker.isActive,
    );
  }

  // A row is built where it stands and where it is drawn on its way.
  bool _wants(_Entry entry, double from, double to) {
    if (entry.leaving && entry.box == null) return false;
    // A pull builds nothing, nor does the way home.
    if (entry.box != null && _end.out != 0) return true;
    // In a list opening from empty the first rows still take almost no
    // height. Do not bring the next screenful through them as they unfold.
    if (_opening && _spreading && !entry.folds && entry.unrest > 0) {
      return false;
    }
    if (entry.offset <= to && entry.offset + entry.extent >= from) return true;
    return entry.glides &&
        _seenAt(entry.offset + entry.shift.value, entry.height);
  }

  // Rows that have folded away are gone for good.
  void _sweep() {
    bool away(_Entry entry) =>
        entry.leaving &&
        entry.fold.value == 0 &&
        entry.gap.value == 0 &&
        (!entry.over || entry.shows.value == 0);
    final gone = _order.where(away).toList();
    if (gone.isEmpty) return;
    _order.removeWhere(away);
    for (final entry in gone) {
      if (!entry.hollow) _byId.remove(entry.id);
      if (entry.element == null) continue;
      invokeLayoutCallback<SliverConstraints>((_) => _rows.drop(entry));
    }
  }

  // --- drawing

  // Bottom to top: what folds away, what stands, what passes over.
  Iterable<_Entry> get _drawn => [
    for (final entry in _order)
      if (entry.leaving && _paints(entry)) entry,
    for (final entry in _order)
      if (!entry.leaving && !entry.over && _paints(entry)) entry,
    for (final entry in _order)
      if (!entry.leaving && entry.over && _paints(entry)) entry,
  ];

  bool _paints(_Entry entry) =>
      entry.box != null && entry.inRange && _inSight(entry);

  double _at(_Entry entry) =>
      entry.offset + entry.shift.value + _gaps.of(entry) - _scroll;

  BorderRadius get _round =>
      nested ? CloudyRadii.allNested : CloudyRadii.allBlock;

  /// The ground [entry] ends on.
  _Ground _groundOf(_Entry entry) {
    final tone = entry.tone;
    if (tone == null) return (fill: const Color(0x00000000), corners: _round);
    return (
      fill: CloudyToneFills.of(tone, palette, nested: nested).rest,
      corners: BorderRadius.vertical(
        top: entry.first ? _round.topLeft : Radius.zero,
        bottom: entry.last ? _round.bottomLeft : Radius.zero,
      ),
    );
  }

  /// The ground [entry] lies on now. A clear one has no colour to come from.
  _Ground _groundNow(_Entry entry) {
    final to = _groundOf(entry);
    final from = entry.before;
    final t = entry.turn.value;
    if (from == null || t >= 1) return to;
    return (
      fill: cloudyOklabLerp(
        from.fill.a == 0 ? to.fill.withValues(alpha: 0) : from.fill,
        to.fill.a == 0 ? from.fill.withValues(alpha: 0) : to.fill,
        t,
        palette.declared,
      ),
      corners: BorderRadius.lerp(from.corners, to.corners, t)!,
    );
  }

  _Entry _entryOf(RenderObject child) => (child.parentData! as _RowData).entry!;

  @override
  double childMainAxisPosition(RenderBox child) => _at(_entryOf(child));

  @override
  double? childScrollOffset(RenderObject child) => _entryOf(child).offset;

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.translateByDouble(0, _at(_entryOf(child)), 0, 1);

  @override
  bool paintsChild(RenderBox child) => _paints(_entryOf(child));

  @override
  Rect? describeApproximatePaintClip(RenderBox child) {
    final entry = _entryOf(child);
    if (!_cut(entry)) return null;
    return Rect.fromLTWH(0, _at(entry), _width, entry.shown);
  }

  // Whether less of a row shows than there is.
  bool _cut(_Entry entry) => entry.shown < entry.height - 0.01;

  // How far a block has come apart beside [entry]: a row has gone from between
  // two of its rows, or is about to come in there. Both ends are round then,
  // and straight again as they meet; the room between them is bare, for an
  // empty bar in the block's tone would look like one more row. At a pulled end
  // each corner is as round as the cut has opened.
  double _apart(_Entry entry, int step) {
    if (!_spreading && _gaps.most == 0 ||
        entry.tone == null ||
        entry.over ||
        entry.leaving) {
      return 0;
    }
    var filled = 0.0;
    for (
      var i = _order.indexOf(entry) + step;
      i >= 0 && i < _order.length;
      i += step
    ) {
      final other = _order[i];
      final flies = other.hollow ? _byId[other.id] : other;
      if (other.hollow || other.over) {
        // It still lies in its place, or lies there already.
        if (flies != null && flies.over) {
          filled = math.max(filled, 1 - flies.lift.value.clamp(0.0, 1.0));
        }
        continue;
      }
      if (other.leaving) {
        filled = math.max(filled, other.shows.value);
        continue;
      }
      if (other.tone != entry.tone) return 0;
      final (above, below) = step < 0 ? (other, entry) : (entry, other);
      final gap = _at(below) - _at(above) - above.extent - CloudySpace.cut;
      final whole = (_spreading ? 2 : 1) * _round.topLeft.y;
      return (gap / whole).clamp(0.0, 1.0) * (1 - filled);
    }
    return 0;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (geometry!.paintExtent <= 0 && !_ticker.isActive) return;
    final drawn = _drawn.toList();
    for (final (i, entry) in drawn.indexed) {
      final at = offset + Offset(0, _at(entry));
      final cards = [
        for (final card in drawn.skip(i + 1))
          if (card.over && card.lift.value > 0) card,
      ];
      entry.fade.layer = _faded(
        context,
        at,
        entry.shows.value,
        entry.fade,
        (context, at) => _paintRow(context, at, entry, cards),
      );
    }
  }

  static OpacityLayer? _faded(
    PaintingContext context,
    Offset at,
    double shows,
    LayerHandle<OpacityLayer> old,
    PaintingContextCallback paint,
  ) {
    if (shows <= 0) return null;
    if (shows >= 1) {
      paint(context, at);
      return null;
    }
    return context.pushOpacity(
      at,
      (shows * 255).round(),
      paint,
      oldLayer: old.layer,
    );
  }

  // The cards that pass over [entry], with the cut round them.
  List<CloudyPassing> _passing(_Entry entry, List<_Entry> cards) => [
    for (final card in cards)
      (
        from: _at(card) - _at(entry) - CloudySpace.cut,
        to: _at(card) - _at(entry) + card.shown + CloudySpace.cut,
        there: card.lift.value.clamp(0.0, 1.0),
      ),
  ];

  void _paintRow(
    PaintingContext context,
    Offset at,
    _Entry entry,
    List<_Entry> cards,
  ) {
    if (entry.pose != null) {
      entry.clip.layer = null;
      return context.paintChild(entry.box!, at);
    }
    final room = Offset.zero & Size(_width, entry.shown);
    final under = _groundNow(entry);
    final lift = entry.lift.value.clamp(0.0, 1.0);
    final over = _apart(entry, -1);
    final below = _apart(entry, 1);
    final corners = BorderRadius.lerp(
      BorderRadius.vertical(
        top: Radius.lerp(under.corners.topLeft, _round.topLeft, over)!,
        bottom: Radius.lerp(
          under.corners.bottomLeft,
          _round.bottomLeft,
          below,
        )!,
      ),
      _round,
      lift,
    )!;
    final outline = corners.toRRect(room.shift(at));
    final passing = [
      for (final card in _passing(entry, cards))
        if (card.from < entry.shown + _beside && card.to > -_beside) card,
    ];
    // Words that have no room yet, or that a card would cover a piece of, are
    // not there; the ground is, once the first of them are.
    final cut = _cut(entry);
    final wholes = cut || passing.isNotEmpty
        ? CloudyWholes.of(entry.box!)
        : null;
    final grounded = cut && !entry.over ? wholes!.firstSeen(entry.shown) : 1.0;
    if (entry.over) {
      // It passes over the words of others: a card of its own, the cut of a
      // block round it.
      final card = cloudyOklabLerp(ground, raised, lift, palette.declared);
      context.canvas
        ..drawRRect(
          outline.inflate(CloudySpace.cut * lift),
          Paint()..color = ground,
        )
        ..drawRRect(outline, Paint()..color = card);
    }
    if (under.fill.a > 0 && (entry.room.value > 0 || wholes != null)) {
      // The ground of a row that has become shorter closes with the room it
      // had, and every ground stays whole under words that are not all there.
      context.canvas.drawRRect(
        outline,
        Paint()..color = under.fill.withValues(alpha: under.fill.a * grounded),
      );
    }
    void words(PaintingContext context, Offset at) => wholes == null
        ? context.paintChild(entry.box!, at)
        : wholes.paint(
            context,
            at,
            entry.box!,
            (context, at) => context.paintChild(entry.box!, at),
            from: 0,
            to: cut ? entry.shown : entry.height,
            passing: passing,
            slow: !entry.over,
          );
    if (!cut && lift <= 0 && over <= 0 && below <= 0) {
      entry.clip.layer = null;
      return words(context, at);
    }
    entry.clip.layer = context.pushClipRRect(
      needsCompositing,
      at,
      room,
      corners.toRRect(room),
      words,
      oldLayer: entry.clip.layer,
    );
  }

  // From this far off a card takes the words beside it away.
  static const double _beside = 12;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(IntProperty('rows', _order.length))
      ..add(IntProperty('built', _boxes.length));
  }
}
