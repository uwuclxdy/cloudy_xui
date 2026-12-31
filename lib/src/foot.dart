// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyFoot: the one block at the bottom of a page, and the tabs under it, a
// piece of their own. Its lower edge stands; a part that comes or goes moves
// its upper edge, and the parts keep their own boxes the whole way: only the
// foot itself changes its height, and the one row a typing box folds into.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:cloudy_xui/src/block.dart';
import 'package:cloudy_xui/src/composer_way.dart';
import 'package:cloudy_xui/src/foot_fold.dart';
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

/// What a thumb needs at the bottom of a page: a typing box, a row, the tabs.
/// All but the tabs are one block, in the order given.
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
/// A cut parts two of them.
///
/// A [CloudyTabBar] in it is a piece of its own, always below its other parts
/// wherever it stands in [children], and both float over the page. As a person
/// reads on, the tabs fold into one round button with the open tab's drawing,
/// and a typing box comes down beside it; as they go back, both unfold. That
/// takes a typing box or nothing over the tabs: with any other part, with the
/// tabs in anything of the app's own, and while the box is in use, the foot
/// stays open. The tabs stay where they are while the keyboard comes over them;
/// the rest of the foot rides on it. On iOS 26+, the tabs are Apple's and stay
/// open.
///
/// Each child pads itself and lies on the foot's tone.
class CloudyFoot extends StatefulWidget {
  /// A foot of [children], top to bottom.
  const CloudyFoot({required this.children, super.key});

  /// Its parts.
  final List<Widget> children;

  @override
  State<CloudyFoot> createState() => _CloudyFootState();
}

/// How large a typing box is: higher by `grown` than closed and by `more` than
/// its one row. Internal.
typedef CloudyBoxSize = ({Size size, double grown, double more});

/// What a typing box and the foot it is a part of tell each other in a layout.
/// Internal.
class CloudyFootPart {
  /// How far the box has gone aside for the round button; 0 for a foot that
  /// does not fold.
  double folded = 0;

  /// How round the block it stands on is now.
  double corner = CloudyRadii.block;

  /// How much narrower the part is now than in the open foot.
  double given = 0;

  (RenderBox, CloudyBoxSize)? _said;

  /// What the box has said of itself; null for a part with none.
  CloudyBoxSize? get box => switch (_said) {
    (final box, final size) when box.attached => size,
    _ => null,
  };

  /// The typing box is [box], this large.
  void isBox(RenderBox box, CloudyBoxSize size) => _said = (box, size);

  /// The tabs' own piece, which says so itself; the foot paints its shadow.
  CloudyFootBlock? bar;
}

class _Cell extends CloudyFootPart {
  _Cell(this.id, this.child, TickerProvider vsync, {required bool there})
    : room = CloudyGlide(vsync: vsync, value: there ? 1 : 0),
      shown = CloudyGlide(vsync: vsync, value: there ? 1 : 0);

  final Object id;
  final GlobalKey key = GlobalKey();
  Widget child;

  /// How much of its height it takes.
  final CloudyGlide room;

  /// See [room].
  double get there => room.value.clamp(0.0, 1.0);

  /// How strongly it shows.
  final CloudyGlide shown;
  bool leaving = false;

  /// Whether it holds the tabs. Inside another widget they say so themselves,
  /// before the foot is laid out.
  late bool tabs = child is CloudyTabBar;

  /// Whether [child] is a typing box in one row and nothing else.
  bool isSlim(RenderBox child) => switch (box) {
    (:final size, :final more, grown: _) =>
      more < precisionErrorTolerance && size == child.size,
    null => false,
  };

  void dispose() {
    room.dispose();
    shown.dispose();
  }
}

/// The block the parts of a foot stand on. What is laid round a part, a veil or
/// a list, goes round the whole block. Internal.
mixin CloudyFootBlock on RenderBox {
  /// Whether it draws the one ground of all its parts, so that a part draws
  /// none.
  bool get drawsGround => true;

  /// Whether its edge moves by itself, picture by picture.
  bool get moves => true;

  /// Its outline.
  @protected
  RRect get outline;

  /// That of the tabs that float beside it; null where none do.
  @protected
  RRect? get tabs => null;

  /// Whether it floats over the page, with a line and a shadow round it.
  bool get floats => false;

  /// How much of these two a list out of one of its parts paints now, round
  /// itself and the block.
  double get lent => _lent;
  double _lent = 0;
  set lent(double share) {
    if (share != _lent) markNeedsPaint();
    _lent = share;
  }

  Offset _to(RenderBox part) =>
      -MatrixUtils.transformPoint(part.getTransformTo(this), Offset.zero);

  /// Its outline, seen from the upper left corner of [part], which lies in it.
  RRect outlineFrom(RenderBox part) => outline.shift(_to(part));

  /// The outline of the tabs, seen from there.
  RRect? tabsFrom(RenderBox part) => tabs?.shift(_to(part));

  /// The outline round both. Beside each other the two are equally round.
  RRect wholeFrom(RenderBox part) {
    final (block, tabs) = (outlineFrom(part), tabsFrom(part));
    if (tabs == null || block.isEmpty) return tabs ?? block;
    return RRect.fromRectAndCorners(
      block.outerRect.expandToInclude(tabs.outerRect),
      topLeft: block.tlRadius,
      topRight: block.trRadius,
    );
  }

  final Set<VoidCallback> _looks = {};

  /// Runs [look] after every layout of the block.
  void follow(VoidCallback look) => _looks.add(look);

  /// Runs [look] no more.
  void unfollow(VoidCallback look) => _looks.remove(look);

  /// The block has been laid out.
  @protected
  void laidOut() {
    for (final look in _looks) {
      look();
    }
  }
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

  /// Whether the [CloudyFoot] at [foot] holds the tabs.
  static bool holdsTabs(Element foot) =>
      ((foot as StatefulElement).state as _CloudyFootState)._cells.any(
        (cell) => cell.tabs,
      );

  /// What a typing box at [context] talks to; null outside a foot.
  static CloudyFootPart? partOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<CloudyFootPlace>()?._cell;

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
    final native = cloudyNativeApple();
    final block = _cells.where((cell) => !cell.tabs);
    final first = block.firstOrNull;
    final last = block.lastOrNull;
    return _FootRoom(
      cells: [..._cells],
      bareTabs: native,
      palette: p,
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
    required this.palette,
    required this.children,
  });

  final List<_Cell> cells;
  final bool bareTabs;
  final CloudyPalette palette;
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
    fold: CloudyFootScope.of(context)?.fold,
    mirrored: Directionality.of(context) == TextDirection.rtl,
    keyboard: _keyboard,
    reach: _reach,
    stands: _tall == 0 ? 0 : ((_keyboard ?? 0) / _tall - _share) / (1 - _share),
    away: _away,
    palette: widget.palette,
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
    required this.fold,
    required this.mirrored,
    required this.keyboard,
    required this.reach,
    required this.stands,
    required this.away,
    required this.palette,
    required super.children,
  });

  final List<_Cell> cells;

  /// Whether the tabs are Apple's, which bring their own glass and stand on the
  /// page under the block.
  final bool bareTabs;

  /// How it folds; null for one an app has placed itself.
  final CloudyFootFold? fold;
  final bool mirrored;
  final double? keyboard;

  /// How high the keyboard is once the tabs have given it all their room but
  /// the last of it, which goes softly.
  final double reach;

  /// How near it is to where it stands: from 0 on what is left of their room
  /// goes, and at 1 there is none.
  final double stands;
  final CloudyBoxWay away;
  final CloudyPalette palette;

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
        RenderBoxContainerDefaultsMixin<RenderBox, _FootData>,
        CloudyFootBlock {
  _RenderFoot(this._away);

  /// How far the tabs have left for a row of keys.
  final CloudyBoxWay _away;

  List<_Cell> _cells = const [];
  bool _bareTabs = false;
  CloudyFootFold? _fold;
  bool _mirrored = false;
  double? _keyboard;
  double _reach = 1;
  double _stands = 0;
  late CloudyPalette _palette;

  /// Whether the tabs are a piece of their own under the block, both floating
  /// over the page: Apple's stand on the page.
  @override
  bool get floats => !_bareTabs && _cells.any((cell) => cell.tabs);

  void take(_FootBox box) {
    if (attached) _hear(on: false);
    _cells = box.cells;
    _fold = box.fold;
    if (attached) _hear(on: true);
    _bareTabs = box.bareTabs;
    _mirrored = box.mirrored;
    _keyboard = box.keyboard;
    _reach = box.reach;
    _stands = box.stands.clamp(0.0, 1.0);
    _palette = box.palette;
    markNeedsLayout();
  }

  void _hear({required bool on}) {
    for (final glide in <Listenable?>[
      _fold,
      for (final cell in _cells) ...[cell.room, cell.shown],
    ]) {
      on
          ? glide?.addListener(markNeedsLayout)
          : glide?.removeListener(markNeedsLayout);
    }
    if (!on) _fold?.hold(this, on: false);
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
      grown += cell.box?.grown ?? 0;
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

  double _shifted(_Cell cell) => cell.tabs && _bareTabs ? _under : 0;

  // The block and the tabs under it, seen from the upper left corner of the
  // foot.
  Rect _piece = Rect.zero;
  double _corner = CloudyRadii.block;

  // How much of the block is there: one that comes or goes slides out from
  // behind the tabs, or back.
  double _there = 0;

  // How strongly the tabs show. They stand still, and go where a row of keys
  // that is lower than they are brings the block down on them.
  double _tabsShow = 1;

  // Whether that or a keyboard over them takes them from a screen reader.
  bool _tabsHide = false;

  // The typing box of a part may be as wide as it was, by what an app has put
  // round it: it is laid out for the fold all the same.
  void _tell(_Cell cell, double folded) {
    if (folded == cell.folded) return;
    cell.folded = folded;
    if (cell._said case (final box, _) when box.attached) {
      invokeLayoutCallback((_) => box.markNeedsLayout());
    }
  }

  // How wide it was when its pieces were last laid out.
  double _laid = 0;

  /// Lays the two pieces out, the lower edge of both the tabs' own, and answers
  /// how high the open foot is, however far it is folded.
  double _float(double width, double Function(RenderBox, double) heightOf) {
    final parts = [..._parts];
    var tabs = 0.0;
    var stay = 0.0;
    for (final (child, cell, _) in parts.where((part) => part.$2.tabs)) {
      tabs = math.max(tabs, heightOf(child, width));
      stay = math.max(stay, cell.there);
    }
    final fold = _fold;
    final room = fold?.capsule != Size(width, tabs);
    final spare = fold?.spare ?? 0;
    tabs = math.max(0, tabs - spare);
    final step = tabs + cloudyFootGap;
    final folded = fold?.value ?? 0;
    final (from, to) = fold?.boxIn(width) ?? (0.0, width);
    final wide = to - from;
    _corner = fold == null
        ? CloudyRadii.block
        : lerpDouble(CloudyRadii.block, fold.slim / 2, folded)!;

    // The block as it is, and as it is with nothing in its typing box.
    final block = [...parts.where((part) => !part.$2.tabs)];
    final there = [
      0.0,
      for (final part in block) part.$2.there,
    ].reduce(math.max);
    var (high, rest, above) = (0.0, 0.0, 0.0);
    for (final (child, cell, data) in block) {
      _tell(cell..corner = _corner, math.max(0, fold?.aside ?? 0));
      // One that comes while the foot is folded, or whose foot has got another
      // width, learns its open width first.
      if (wide != width && (!child.hasSize || width != _laid)) {
        cell.given = 0;
        heightOf(child, width);
      }
      cell.given = width - wide;
      final full = heightOf(child, wide);
      final share = there == 0 ? 0.0 : cell.there / there;
      final cut = CloudySpace.cut * math.min(above, share);
      data
        ..offset = Offset(0, high + cut)
        ..height = full * share;
      high += cut + full * share;
      rest += CloudySpace.cut + full - (cell.box?.more ?? 0);
      above = math.max(above, share);
    }

    _laid = width;

    // The block over the tabs, or over the keyboard; the tabs' room goes as
    // that comes. A foot no page has is lifted by its app.
    final over = _keyboard ?? 0;
    final lifted = fold == null ? 0 : over;
    final edge = fold == null ? 0 : CloudySpace.edge + fold.under - fold.low;
    final lift = edge + lifted + _roomOf(stay * math.max(0, step - edge));
    final height = math.max(
      stay * (tabs + spare),
      block.isEmpty ? 0.0 : lift + high - (high + cloudyFootGap) * (1 - there),
    );
    final lower =
        lift -
        step * stay * (fold?.down ?? 0) * (1 - math.min(1, over / _reach)) -
        (high + cloudyFootGap) * (1 - there) * (1 - folded);
    final top = height - lower - high;
    _piece = Rect.fromLTWH(_mirrored ? width - to : from, top, wide, high);
    _there = there;
    _tabsShow = block.isEmpty || over == 0
        ? 1
        : lerpDouble(1, ((lift - tabs - 2) / 6).clamp(0.0, 1.0), there)!;
    _tabsHide =
        over > 0 &&
        (_tabsShow < 0.5 || over > CloudySpace.edge - edge + tabs / 2);
    for (final (_, cell, data) in parts) {
      if (!cell.tabs) {
        data.offset += _piece.topLeft;
      } else {
        data
          ..offset = Offset(0, height - tabs - spare + over - lifted)
          ..height = tabs + spare;
      }
    }
    final stays = [...block.where((part) => !part.$2.leaving)];
    fold
      ?..circle = tabs
      ..above = block.isEmpty ? 0 : cloudyFootGap + rest - CloudySpace.cut
      ..box = (share: there, lift: lift)
      ..hold(
        this,
        on:
            stays.length > 1 ||
            stays.any((part) => !part.$2.isSlim(part.$1)) ||
            room,
      );
    return height;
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
    for (final cell in place ? _cells : const <_Cell>[]) {
      _tell(cell..given = 0, 0);
    }
    // All of them first: what one has grown by another gives.
    final heights = [
      for (final (child, _, _) in _parts) heightOf(child, inner),
    ];
    for (final (i, (_, cell, data)) in _parts.indexed) {
      final room = cell.there;
      final full = heights[i];
      y +=
          (cell.tabs ? CloudySpace.edge : CloudySpace.cut) *
          math.min(above, room);
      if (place && cell.tabs) _under = _roomOf(full) + (_keyboard ?? 0) - full;
      final takes = (cell.tabs ? _roomOf(full) : full) * room;
      if (place) {
        data
          ..offset = Offset(0, y)
          ..height = takes;
      }
      y += takes;
      if (!cell.tabs) block = y;
      above = math.max(above, room);
    }
    if (place) _block = block;
    return y;
  }

  // As high as it was: two pieces are placed only as they are laid out.
  double _high = 0;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(
    Size(
      constraints.maxWidth,
      floats
          ? _high
          : _measure(
              constraints,
              (child, inner) => child.getDryLayout(inner).height,
            ),
    ),
  );

  @override
  void performLayout() {
    double heightOf(RenderBox child, BoxConstraints inner) {
      child.layout(inner, parentUsesSize: true);
      return child.size.height;
    }

    final width = constraints.maxWidth;
    _high = floats
        ? _float(
            width,
            (child, wide) =>
                heightOf(child, BoxConstraints(minWidth: wide, maxWidth: wide)),
          )
        : _measure(constraints, heightOf, place: true);
    _fold?.settling = _cells.any(
      (cell) => !cell.tabs && (cell.leaving || cell.room.moving),
    );
    size = constraints.constrain(Size(width, _high));
    laidOut();
  }

  @override
  RRect get outline => floats
      ? RRect.fromRectAndRadius(_piece, Radius.circular(_corner))
      : CloudyRadii.allBlock.toRRect(Offset.zero & Size(size.width, _block));

  @override
  RRect? get tabs => _tabsShow == 0 ? null : _bars.firstOrNull?.$1;

  // The outline of each piece of tabs that floats, how strongly it shows, and
  // how much of its shadow is painted here: all of it.
  Iterable<(RRect, double, double)> get _bars sync* {
    if (!floats) return;
    for (final _Cell(:bar, :shown) in _cells) {
      if (bar == null || !bar.attached) continue;
      final at = bar.localToGlobal(Offset.zero, ancestor: this);
      yield (bar.outline.shift(at), _tabsShow * _Strength(shown).value, 1);
    }
  }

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

  void _paintPieces(PaintingContext context, Offset offset) {
    var shown = 0.0;
    for (final cell in _cells) {
      if (!cell.tabs) shown = math.max(shown, cell.shown.value);
    }
    final strength = math.min<double>(1, 2 * shown);
    // Both shade the page before one of them is there to be shaded. One on its
    // way in or out would let the shade behind it through.
    final pieces = [(outline, strength, 1 - lent), ..._bars];
    final canvas = context.canvas..save();
    for (final (shape, there, _) in pieces) {
      if (there < 1) canvas.clipPath(cloudyBeside(shape.shift(offset)));
    }
    for (final (shape, there, shade) in pieces) {
      cloudyPaintLift(canvas, shape.shift(offset), _palette, there * shade);
    }
    canvas.restore();
    void block() {
      if (_piece.isEmpty) return;
      cloudyPaintFaded(
        context,
        offset,
        this,
        strength,
        (context, offset) => cloudyPaintPiece(
          context,
          offset,
          outline,
          palette: _palette,
          // What parts the parts is the page's ground, not the rows under it.
          fill: _grounds.length == 1 ? _palette.surface1 : _palette.bg,
          content: _paintBlock,
          lined: lent < 1,
        ),
      );
    }

    if (_there < 1) block();
    cloudyPaintFaded(context, offset, this, _tabsShow, (context, offset) {
      for (final (child, cell, data) in _parts) {
        if (cell.tabs) context.paintChild(child, offset + data.offset);
      }
    });
    if (_there == 1) block();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (floats) {
      final strength = _fold?.strength ?? 1;
      return cloudyPaintFaded(context, offset, this, strength, _paintPieces);
    }
    final shape = outline;
    _clip.layer = context.pushClipRRect(
      needsCompositing,
      offset,
      shape.outerRect,
      shape,
      _paintBlock,
      oldLayer: _clip.layer,
    );
    for (final (child, cell, data) in _parts) {
      if (cell.tabs && data.height > 0) {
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
  List<Rect> get _grounds {
    final grounds = <Rect>[];
    for (final (child, cell, data) in _parts) {
      if (cell.tabs || data.height <= 0) continue;
      final slot = data.offset & Size(child.size.width, data.height);
      if (grounds.isNotEmpty &&
          slot.top - grounds.last.bottom < precisionErrorTolerance) {
        grounds.last = grounds.last.expandToInclude(slot);
      } else {
        grounds.add(slot);
      }
    }
    return grounds;
  }

  void _paintBlock(PaintingContext context, Offset offset) {
    for (final ground in _grounds) {
      context.canvas.drawRect(
        ground.shift(offset),
        Paint()..color = _palette.surface1,
      );
    }
    for (final (child, cell, data) in _parts) {
      if (cell.tabs || data.height <= 0) continue;
      if (data.height >= child.size.height) {
        context.paintChild(child, offset + data.offset);
        continue;
      }
      context.pushClipRect(
        needsCompositing,
        offset,
        data.offset & Size(child.size.width, data.height),
        (context, offset) => context.paintChild(child, offset + data.offset),
      );
    }
  }

  @override
  bool hitTestSelf(Offset position) => !floats && position.dy < _block;

  // Tabs under a keyboard are not there for a screen reader either.
  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    for (final (child, cell, data) in _parts) {
      if (data.height > 0 && !(floats && cell.tabs && _tabsHide)) {
        visitor(child);
      }
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    // Each of two pieces takes a finger inside its shape alone, the upper one
    // first: beside them lies the page.
    final inBlock = floats && outline.contains(position);
    bool hit({required bool tabs}) {
      for (final (child, cell, data) in _parts) {
        final slot = data.offset & Size(child.size.width, data.height);
        if (cell.leaving || !slot.contains(position)) continue;
        if (floats && (cell.tabs != tabs || !tabs && !inBlock)) continue;
        return result.addWithPaintOffset(
          offset: data.offset + Offset(0, _shifted(cell)),
          position: position,
          hitTest: (result, at) => child.hitTest(result, position: at),
        );
      }
      return false;
    }

    if (!floats) return hit(tabs: false);
    final tabs = _tabsShow > 0.5 && !(_there == 1 && inBlock);
    if (tabs && hit(tabs: true)) return true;
    if (inBlock) hit(tabs: false);
    return inBlock;
  }
}
