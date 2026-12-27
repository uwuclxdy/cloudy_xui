// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyFoot: the one block at the bottom of a page. Its lower edge stands; a
// part that comes or goes moves its upper edge, and the parts keep their own
// boxes the whole way: only the foot itself changes its height.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/block.dart';
import 'package:cloudy_xui/src/composer_way.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/keyboards.dart';
import 'package:cloudy_xui/src/moving.dart' show cloudyPaintFaded;
import 'package:cloudy_xui/src/native_bar.dart' show cloudyNativeApple;
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/tab_bar.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show timeDilation;
import 'package:flutter/widgets.dart';

/// How far a keyboard reaches over what stands at the bottom of a page: the
/// safe area it covers is not in it. A page that takes the keyboard out of its
/// `MediaQuery` hands it to its foot by this. Internal.
class CloudyKeyboardOver extends InheritedWidget {
  /// Tells [child] of [height].
  const CloudyKeyboardOver({
    required this.height,
    required super.child,
    super.key,
  });

  /// The keyboard's height over the safe area; null with none on the screen.
  final double? height;

  /// The height at [context].
  static double? of(BuildContext context) {
    final page = context
        .dependOnInheritedWidgetOfExactType<CloudyKeyboardOver>();
    if (page != null) return page.height;
    return over(
      MediaQuery.viewInsetsOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
  }

  /// How far a [keyboard] reaches over a safe area [under] high.
  static double? over(double keyboard, double under) =>
      keyboard == 0 ? null : math.max(0, keyboard - under);

  @override
  bool updateShouldNotify(CloudyKeyboardOver oldWidget) =>
      height != oldWidget.height;
}

/// One block at the bottom of a page that carries what a thumb needs: a typing
/// box, a row, the tabs, in any order.
///
/// ```dart
/// CloudyScreen(
///   body: page,
///   foot: CloudyFoot(
///     children: [
///       if (tab == 1) const StartBox(key: ValueKey('start')),
///       CloudyTabBar(items: tabs, selectedIndex: tab, onSelected: open),
///     ],
///   ),
/// )
/// ```
///
/// Give it other [children] and the difference moves: what joins unfolds, what
/// leaves folds away, and the page above follows the foot's upper edge. A
/// child is known by its key, else by its type and its turn among that type.
/// A cut parts two of them, and none lies over the tabs.
///
/// A [CloudyTabBar] in it stays where it is while the keyboard comes over it
/// and leaves it: the rest of the foot rides on the keyboard. Each child pads
/// itself and lies on the foot's tone.
class CloudyFoot extends StatefulWidget {
  /// A foot of [children], top to bottom.
  const CloudyFoot({required this.children, super.key});

  /// Its parts.
  final List<Widget> children;

  @override
  State<CloudyFoot> createState() => _CloudyFootState();
}

class _Cell {
  _Cell(this.id, this.child, TickerProvider vsync, {required bool there})
    : room = CloudyGlide(vsync: vsync, value: there ? 1 : 0),
      shown = CloudyGlide(vsync: vsync, value: there ? 1 : 0);

  final Object id;
  final GlobalKey key = GlobalKey();
  Widget child;

  /// How much of its height it takes.
  final CloudyGlide room;

  /// How strongly it shows.
  final CloudyGlide shown;
  bool leaving = false;

  /// Whether it holds the tabs. Inside another widget they say so themselves,
  /// before the foot is laid out.
  late bool tabs = child is CloudyTabBar;

  /// How much higher than at rest it is, for a typing box that opens.
  double grown = 0;

  void dispose() {
    room.dispose();
    shown.dispose();
  }
}

/// The block the parts of a foot stand on. What is laid round a part, a veil or
/// a list, goes round the whole block. Internal.
abstract interface class CloudyFootBlock {
  /// Whether it draws the one ground of all its parts, so that a part draws
  /// none.
  bool get drawsGround;

  /// Its outline, seen from the upper left corner of [part], which lies in it.
  RRect outlineFrom(RenderBox part);

  /// Runs [look] after every layout of the block.
  void follow(VoidCallback look);

  /// Runs [look] no more.
  void unfollow(VoidCallback look);
}

/// Where a part of a foot stands. Internal: the tabs say through it that they
/// are there, whatever an app put round them.
class CloudyFootPlace extends InheritedWidget {
  const CloudyFootPlace._(this._cell, {required super.child});

  final _Cell _cell;

  /// The part at [context] is the tabs.
  static void takeTabs(BuildContext context) =>
      context.getInheritedWidgetOfExactType<CloudyFootPlace>()?._cell.tabs =
          true;

  /// Where the part at [context] says in its layout how much higher than at
  /// rest it is; null outside a foot. What it grows by as the keyboard comes,
  /// it takes from the tabs first.
  static ValueSetter<double>? grown(BuildContext context) {
    final cell = context
        .getInheritedWidgetOfExactType<CloudyFootPlace>()
        ?._cell;
    return cell == null ? null : (by) => cell.grown = by;
  }

  /// The block [context] stands on: a foot's, or that of a row grown over the
  /// typing box alone; null outside both.
  static CloudyFootBlock? blockAt(BuildContext context) {
    if (context.dependOnInheritedWidgetOfExactType<CloudyFootPlace>() != null) {
      return context.findAncestorRenderObjectOfType<_RenderFoot>();
    }
    CloudyFootBlock? found;
    context.visitAncestorElements((element) {
      if (element is RenderObjectElement) {
        if (element.renderObject case final CloudyFootBlock block) {
          found = block;
        }
      }
      return found == null;
    });
    return found;
  }

  @override
  bool updateShouldNotify(CloudyFootPlace oldWidget) => false;
}

class _CloudyFootState extends State<CloudyFoot> with TickerProviderStateMixin {
  late final List<_Cell> _cells = [
    for (final (id, child) in _named(widget.children))
      _Cell(id, child, this, there: true),
  ];

  static Iterable<(Object, Widget)> _named(List<Widget> children) sync* {
    final seen = <Type, int>{};
    for (final child in children) {
      final turn = seen.update(
        child.runtimeType,
        (n) => n + 1,
        ifAbsent: () => 0,
      );
      yield (child.key ?? (child.runtimeType, turn), child);
    }
  }

  @override
  void didUpdateWidget(CloudyFoot oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = {for (final cell in _cells) cell.id: cell};
    final next = <_Cell>[];
    for (final (id, child) in _named(widget.children)) {
      final cell = old.remove(id);
      if (cell == null) {
        final come = _Cell(id, child, this, there: false);
        next.add(come);
        _move(come, there: true);
      } else {
        cell.child = child;
        next.add(cell);
        if (cell.leaving) _move(cell, there: true);
      }
    }
    for (final cell in old.values) {
      // It keeps its place under what it stood under.
      final at = _cells.indexOf(cell);
      final above = _cells
          .take(at)
          .toList()
          .reversed
          .where(next.contains)
          .firstOrNull;
      next.insert(above == null ? 0 : next.indexOf(above) + 1, cell);
      if (!cell.leaving) _move(cell, there: false);
    }
    _cells
      ..clear()
      ..addAll(next);
  }

  void _move(_Cell cell, {required bool there}) {
    final to = there ? 1.0 : 0.0;
    cell.leaving = !there;
    cell.shown
      ..removeListener(_sweep)
      ..go(context, to, moves: false)
      ..addListener(_sweep);
    // Under reduced motion the room changes at once: before a part fades in,
    // and after one has faded out.
    if (there || !cloudyReduceMotion(context)) cell.room.go(context, to);
  }

  void _sweep() {
    final gone = [
      for (final cell in _cells)
        if (cell.leaving && !cell.shown.moving && cell.shown.value < 0.01) cell,
    ];
    if (gone.isEmpty || !mounted) return;
    setState(() => _cells.removeWhere(gone.contains));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final cell in gone) {
        cell.dispose();
      }
    });
  }

  @override
  void dispose() {
    for (final cell in _cells) {
      cell.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    // Apple's tabs bring their own glass: they stand under the block, not on
    // it.
    final native = cloudyNativeApple();
    final block = _cells.where((cell) => !native || !cell.tabs);
    final first = block.firstOrNull;
    final last = block.lastOrNull;
    return _FootRoom(
      cells: [..._cells],
      bareTabs: native,
      fill: p.surface1,
      children: [
        for (final cell in _cells)
          IgnorePointer(
            key: cell.key,
            ignoring: cell.leaving,
            child: ExcludeSemantics(
              excluding: cell.leaving,
              child: ExcludeFocus(
                excluding: cell.leaving,
                child: FadeTransition(
                  opacity: _Strength(cell.shown),
                  child: RepaintBoundary(
                    child: CloudyGround(
                      tone: cell.tabs && native ? null : CloudyTone.plain,
                      child: CloudySlot.none(
                        first: cell == first,
                        last: cell == last,
                        child: CloudyFootPlace._(cell, child: cell.child),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Reads the keyboard for the foot, so a keyboard on its way builds this and
/// none of the parts.
class _FootRoom extends StatefulWidget {
  const _FootRoom({
    required this.cells,
    required this.bareTabs,
    required this.fill,
    required this.children,
  });

  final List<_Cell> cells;
  final bool bareTabs;
  final Color fill;
  final List<Widget> children;

  @override
  State<_FootRoom> createState() => _FootRoomState();
}

class _FootRoomState extends State<_FootRoom>
    with SingleTickerProviderStateMixin {
  double? _keyboard;

  // The tabs give their room over this much of a keyboard's way, and over this
  // share of a low one's. Given up as the keyboard covers them, it would hold
  // the block's upper edge still until they are gone, and let it go at full
  // speed.
  static const double _most = 210;
  static const double _share = 0.7;
  double get _reach =>
      _tall == 0 ? _most : math.min(_most, math.max(1, _tall * _share));

  // How high the keyboard stands in the end: as the system tells, else, once it
  // goes down, as it [_stood]. 0 while nobody knows.
  double _tall = 0;
  double _stood = 0;

  // One nobody told of that turns out to be low, as a row of keys over a
  // hardware keyboard, has left some of the tabs' room open under the block:
  // they give it up by themselves.
  static const Duration _still = Duration(milliseconds: 100);
  late final CloudyBoxWay _away = CloudyBoxWay(vsync: this, open: false);
  Timer? _rest;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final now = CloudyKeyboardOver.of(context);
    final before = _keyboard;
    if (now == before) return;
    _keyboard = now;
    _rest?.cancel();
    final falls = now == null || before != null && now < before;
    if (falls) _away.go(context, open: false);
    if (now == null) {
      _tall = _stood = 0;
      return;
    }
    final told = CloudyKeyboards.instance.height;
    if (told > 0) {
      // From the view: a page keeps the safe area from its foot.
      final view = View.of(context);
      _tall =
          math.max(0, told - view.viewPadding.bottom) / view.devicePixelRatio;
    } else if (falls && _stood > 0) {
      _tall = _stood;
    }
    _rest = Timer(_still * timeDilation, () {
      _stood = now;
      final expected = _tall > 0 && now > _tall - 1;
      if (!expected && now < _most / _share) _away.go(context, open: true);
    });
  }

  @override
  void dispose() {
    _rest?.cancel();
    _away.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _FootBox(
    cells: widget.cells,
    bareTabs: widget.bareTabs,
    keyboard: _keyboard,
    reach: _reach,
    stands: _tall == 0 ? 0 : ((_keyboard ?? 0) / _tall - _share) / (1 - _share),
    away: _away,
    fill: widget.fill,
    children: widget.children,
  );
}

/// A part shows once its room is there for more than half: its words are not
/// seen cut.
class _Strength extends Animation<double> {
  _Strength(this.glide);

  final CloudyGlide glide;

  @override
  double get value => ((glide.value - 0.55) / 0.45).clamp(0.0, 1.0);

  @override
  AnimationStatus get status =>
      glide.moving ? AnimationStatus.forward : AnimationStatus.completed;

  @override
  void addListener(VoidCallback listener) => glide.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => glide.removeListener(listener);

  @override
  void addStatusListener(AnimationStatusListener listener) {}

  @override
  void removeStatusListener(AnimationStatusListener listener) {}
}

class _FootData extends ContainerBoxParentData<RenderBox> {
  /// How much of its height it takes, and the cut over it.
  double height = 0;
}

class _FootBox extends MultiChildRenderObjectWidget {
  const _FootBox({
    required this.cells,
    required this.bareTabs,
    required this.keyboard,
    required this.reach,
    required this.stands,
    required this.away,
    required this.fill,
    required super.children,
  });

  final List<_Cell> cells;
  final bool bareTabs;
  final double? keyboard;

  /// How high the keyboard is once the tabs have given it all their room but
  /// the last of it, which goes softly.
  final double reach;

  /// How near it is to where it stands: from 0 on what is left of their room
  /// goes, and at 1 there is none.
  final double stands;
  final CloudyBoxWay away;
  final Color fill;

  @override
  _RenderFoot createRenderObject(BuildContext context) =>
      _RenderFoot(away)..take(this);

  @override
  void updateRenderObject(BuildContext context, _RenderFoot renderObject) =>
      renderObject.take(this);
}

class _RenderFoot extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _FootData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _FootData>
    implements CloudyFootBlock {
  _RenderFoot(this._away);

  /// How far the tabs have left for a row of keys.
  final CloudyBoxWay _away;

  List<_Cell> _cells = const [];
  bool _bareTabs = false;
  double? _keyboard;
  double _reach = 1;
  double _stands = 0;
  Color _fill = const Color(0x00000000);

  void take(_FootBox box) {
    if (attached) _hear(on: false);
    _cells = box.cells;
    if (attached) _hear(on: true);
    _bareTabs = box.bareTabs;
    _keyboard = box.keyboard;
    _reach = box.reach;
    _stands = box.stands.clamp(0.0, 1.0);
    _fill = box.fill;
    markNeedsLayout();
  }

  void _hear({required bool on}) {
    for (final cell in _cells) {
      on
          ? cell.room.addListener(markNeedsLayout)
          : cell.room.removeListener(markNeedsLayout);
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _away.addListener(markNeedsLayout);
    _hear(on: true);
  }

  @override
  void detach() {
    _hear(on: false);
    _away.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _FootData) child.parentData = _FootData();
  }

  Iterable<(RenderBox, _Cell, _FootData)> get _parts sync* {
    var child = firstChild;
    var i = 0;
    while (child != null) {
      yield (child, _cells[i++], child.parentData! as _FootData);
      child = childAfter(child);
    }
  }

  /// How high the block is; Apple's tabs, when they are there, lie under it.
  double _block = 0;

  /// How much of their [full] height a box that opens takes from the tabs, so
  /// that the block's upper edge does not go up by it. No more than the
  /// keyboard's share of its way: with none there the box stands on the tabs,
  /// open or not.
  double _takenOf(double full) {
    var grown = 0.0;
    for (final cell in _cells) {
      grown += cell.grown;
    }
    return math.min(grown, full * (_keyboard ?? 0) / _reach);
  }

  // The last of the tabs' room goes softly, over this much.
  static const double _soft = 24;

  double _roomOf(double full) {
    // Little by little at first. Apple's tabs stand on the page: a block that
    // went ahead of the keyboard would open a hole over it.
    final over = _keyboard ?? 0;
    final given = _bareTabs
        ? over
        : math.min(over, full * math.pow(over / _reach, 1.3));
    final left = full - given - _takenOf(full);
    final near = math.max(0, _soft - left.abs());
    return (math.max(0, left) + near * near / (4 * _soft)) *
        (1 - _stands) *
        (1 - _away.value);
  }

  /// How far below the upper edge of their room the tabs lie: they stand still
  /// on the screen, whatever the block does.
  double _under = 0;

  double _shifted(_Cell cell) => cell.tabs ? _under : 0;

  // The row that sinks into their place is this far over them at rest: one that
  // comes nearer than half of it takes them away.
  static const double _clear = 8;

  // So much of them may be covered with their words still whole.
  static const double _bare = 14;

  /// How strongly the tabs show. No word of theirs is seen cut: they are there
  /// or not, and between the two for a few pixels of a keyboard's way.
  double get _tabsShow {
    final whole = 1 - ((_keyboard ?? 0) - _bare) / 6;
    return math.min(whole, 2 + 2 * _under / _clear).clamp(0.0, 1.0);
  }

  double _measure(
    BoxConstraints constraints,
    double Function(RenderBox child, BoxConstraints inner) heightOf, {
    bool place = false,
  }) {
    final inner = BoxConstraints(
      minWidth: constraints.maxWidth,
      maxWidth: constraints.maxWidth,
    );
    var y = 0.0;
    var block = 0.0;
    var above = 0.0;
    // All of them first: what one has grown by another gives.
    final heights = [
      for (final (child, _, _) in _parts) heightOf(child, inner),
    ];
    for (final (i, (_, cell, data)) in _parts.indexed) {
      final room = cell.room.value.clamp(0.0, 1.0);
      final full = heights[i];
      final bare = cell.tabs && _bareTabs;
      final gap = bare
          ? CloudySpace.edge
          : cell.tabs
          ? 0.0
          : CloudySpace.cut;
      y += gap * math.min(above, room);
      if (place && cell.tabs) _under = _roomOf(full) + (_keyboard ?? 0) - full;
      final takes = (cell.tabs ? _roomOf(full) : full) * room;
      if (place) {
        data
          ..offset = Offset(0, y)
          ..height = takes;
      }
      y += takes;
      if (!bare) block = y;
      above = math.max(above, room);
    }
    if (place) _block = block;
    return y;
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(
    Size(
      constraints.maxWidth,
      _measure(constraints, (child, inner) => child.getDryLayout(inner).height),
    ),
  );

  @override
  void performLayout() {
    final height = _measure(constraints, (child, inner) {
      child.layout(inner, parentUsesSize: true);
      return child.size.height;
    }, place: true);
    size = constraints.constrain(Size(constraints.maxWidth, height));
    for (final look in _looks) {
      look();
    }
  }

  @override
  bool get drawsGround => true;

  final Set<VoidCallback> _looks = {};

  @override
  void follow(VoidCallback look) => _looks.add(look);

  @override
  void unfollow(VoidCallback look) => _looks.remove(look);

  RRect get _outline =>
      CloudyRadii.allBlock.toRRect(Offset.zero & Size(size.width, _block));

  @override
  RRect outlineFrom(RenderBox part) => _outline.shift(
    -MatrixUtils.transformPoint(part.getTransformTo(this), Offset.zero),
  );

  final LayerHandle<ClipRRectLayer> _clip = LayerHandle<ClipRRectLayer>();

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    super.applyPaintTransform(child, transform);
    for (final (part, cell, _) in _parts) {
      if (identical(part, child)) {
        transform.translateByDouble(0, _shifted(cell), 0, 1);
      }
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final shape = _outline;
    _clip.layer = context.pushClipRRect(
      needsCompositing,
      offset,
      shape.outerRect,
      shape,
      _paintBlock,
      oldLayer: _clip.layer,
    );
    for (final (child, cell, data) in _parts) {
      if (cell.tabs && _bareTabs && data.height > 0) {
        context.pushClipRect(
          needsCompositing,
          offset + data.offset,
          Offset.zero & Size(size.width, data.height),
          (context, offset) =>
              context.paintChild(child, offset + Offset(0, _shifted(cell))),
        );
      }
    }
  }

  // Parts with no cut between them stand on one rectangle: two that met between
  // two pixels would let a line of the page through.
  void _paintGround(Canvas canvas, Offset offset) {
    final paint = Paint()..color = _fill;
    Rect? ground;
    for (final (_, cell, data) in _parts) {
      if (cell.tabs && _bareTabs || data.height <= 0) continue;
      final slot = data.offset & Size(size.width, data.height);
      if (ground == null) {
        ground = slot;
      } else if (slot.top - ground.bottom < precisionErrorTolerance) {
        ground = ground.expandToInclude(slot);
      } else {
        canvas.drawRect(ground.shift(offset), paint);
        ground = slot;
      }
    }
    if (ground != null) canvas.drawRect(ground.shift(offset), paint);
  }

  void _paintBlock(PaintingContext context, Offset offset) {
    _paintGround(context.canvas, offset);
    for (final (child, cell, data) in _parts) {
      if (cell.tabs && _bareTabs || data.height <= 0) continue;
      final slot = data.offset & Size(size.width, data.height);
      if (data.height >= child.size.height) {
        context.paintChild(child, offset + data.offset);
        continue;
      }
      final at = data.offset + Offset(0, _shifted(cell));
      void draw(PaintingContext context, Offset offset) =>
          context.paintChild(child, offset);
      context.pushClipRect(
        needsCompositing,
        offset,
        slot,
        !cell.tabs
            ? (context, offset) => draw(context, offset + at)
            : (context, offset) => cloudyPaintFaded(
                context,
                offset + at,
                child,
                _tabsShow,
                draw,
              ),
      );
    }
  }

  @override
  bool hitTestSelf(Offset position) => position.dy < _block;

  // Tabs under a keyboard are not there for a screen reader either.
  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    for (final (child, _, data) in _parts) {
      if (data.height > 0) visitor(child);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final (child, cell, data) in _parts) {
      final slot = data.offset & Size(size.width, data.height);
      if (cell.leaving || !slot.contains(position)) continue;
      return result.addWithPaintOffset(
        offset: data.offset + Offset(0, _shifted(cell)),
        position: position,
        hitTest: (result, at) => child.hitTest(result, position: at),
      );
    }
    return false;
  }
}
