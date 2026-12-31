// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// How the question card and the permission card move: parts that fold where
// they stand, pages that take each other's place, words that change in place.
// Each runs in a render object on a glide: a move builds nothing, and lays out
// only what changes its height. The tones are in ask_ground.dart. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;
import 'dart:ui' as ui show Gradient;

import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/keeper.dart';
import 'package:cloudy_xui/src/seen.dart';
import 'package:cloudy_xui/src/steps_now.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/way.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Draws a child faint, through a window, its edges softened where they cut
/// something: the layers that takes, kept from frame to frame.
class _Veil {
  final LayerHandle<ClipRectLayer> _clip = LayerHandle<ClipRectLayer>();
  final LayerHandle<OpacityLayer> _fade = LayerHandle<OpacityLayer>();
  final LayerHandle<ShaderMaskLayer> _mask = LayerHandle<ShaderMaskLayer>();

  /// Over how much a cut edge runs out.
  static const double soft = 16;

  void clear() {
    _clip.layer = null;
    _fade.layer = null;
    _mask.layer = null;
  }

  void _faint(
    PaintingContext context,
    Offset offset,
    double light,
    PaintingContextCallback draw,
  ) {
    if (light == 1) {
      _fade.layer = null;
      return draw(context, offset);
    }
    _fade.layer = context.pushOpacity(
      offset,
      (light * 255).round(),
      draw,
      oldLayer: _fade.layer,
    );
  }

  /// Draws by [draw] at [offset], as strong as [light]. A [window] cuts it;
  /// [above] and [below] are how much lies behind its two edges.
  void paint(
    PaintingContext context,
    Offset offset, {
    required double light,
    required PaintingContextCallback draw,
    Rect? window,
    double above = 0,
    double below = 0,
  }) {
    if (window == null) {
      _clip.layer = null;
      _mask.layer = null;
      return _faint(context, offset, light, draw);
    }
    _clip.layer = context.pushClipRect(true, offset, window, (context, offset) {
      final top = math.min(math.min(above, soft), window.height / 2);
      final bottom = math.min(math.min(below, soft), window.height / 2);
      if (top <= 0 && bottom <= 0) {
        _mask.layer = null;
        return _faint(context, offset, light, draw);
      }
      _fade.layer = null;
      final lit = Color.from(alpha: light, red: 0, green: 0, blue: 0);
      const none = Color(0x00000000);
      final mask = (_mask.layer ??= ShaderMaskLayer())
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, window.height),
          [if (top > 0) none else lit, lit, lit, if (bottom > 0) none else lit],
          [0, top / window.height, 1 - bottom / window.height, 1],
        )
        ..maskRect = window.shift(offset)
        ..blendMode = BlendMode.dstIn;
      context.pushLayer(mask, draw, offset);
    }, oldLayer: _clip.layer);
  }
}

/// How much is seen of something that is drawn as large as the room it has
/// left, [share] of its own: it is gone before it is too small to be read.
/// Internal.
// Counted from its whole size, so that this is seen whole to the last bit: a
// gate that waits for it takes nothing less.
double cloudyFoldSeen(double share) => (1 - (1 - share) / 0.45).clamp(0.0, 1.0);

/// Folds [child] away and back where it stands. It shuts as one thing: it gets
/// as small as its room, so no edge ever cuts through it and nothing lies over
/// it. It opens uncovered where it stands, so what is in it can be pressed
/// soon. What is folded takes no touch, no focus, and is not read out.
class CloudyAskFold extends StatefulWidget {
  /// Shows [child] while [open].
  const CloudyAskFold({
    required this.open,
    required this.child,
    super.key,
    this.faint = false,
    this.turns,
    this.words = false,
    this.beside = false,
  });

  /// Whether it is there.
  final bool open;

  /// Whether it stands beside something taller, so that its height is nobody's
  /// but its own.
  final bool beside;

  /// Whether nothing in it takes the focus.
  final bool words;

  /// Whether it steps back behind something else.
  final bool faint;

  /// The state of what it stands in: when that changes, the place of a part
  /// that stays does too.
  final Object? turns;

  /// What folds.
  final Widget child;

  @override
  State<CloudyAskFold> createState() => _CloudyAskFoldState();
}

class _CloudyAskFoldState extends State<CloudyAskFold>
    with TickerProviderStateMixin {
  late final CloudyWay _open = CloudyWay(vsync: this, at: widget.open ? 1 : 0);
  late final CloudyGlide _faint = CloudyGlide(
    vsync: this,
    value: widget.faint ? 1 : 0,
  );
  // How much of it shuts as one thing. Called back half way it opens in the
  // shape it has by then.
  late final CloudyGlide _shuts = CloudyGlide(vsync: this);
  // Less than all of it only while something tall leaves, or is called back.
  late final CloudyGlide _tall = CloudyGlide(vsync: this, value: 1);
  late final CloudyKeeper? _keeper = widget.beside
      ? null
      : CloudyKeeper(() => context);

  // From this height on its lines race past the reader as it folds: they are
  // gone before that.
  static const double _races = 480;

  @override
  void initState() {
    super.initState();
    _keeper?.watch();
  }

  @override
  void didUpdateWidget(CloudyAskFold oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.open != widget.open) {
      if (widget.open) {
        if (_open.at <= 0) _shuts.hold(0);
      } else if (_open.at >= 1) {
        _shuts.hold(1);
      } else {
        _shuts.go(context, 1, moves: false);
      }
      _open.go(context, widget.open ? 1 : 0);
      final fold = context.findRenderObject();
      if (widget.open) {
        _tall.go(context, 1, moves: false);
      } else if (fold is _RenderFold && fold._whole > _races) {
        _tall.go(context, 0, spring: CloudyMotion.fingerDown, moves: false);
      }
    } else if (oldWidget.turns != widget.turns) {
      _open.blink(context);
    }
    if (oldWidget.faint != widget.faint) {
      _faint.go(context, widget.faint ? 1 : 0, moves: false);
    }
  }

  @override
  void dispose() {
    _keeper?.rest();
    _open.dispose();
    _faint.dispose();
    _shuts.dispose();
    _tall.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Fold(
    open: _open,
    faint: _faint,
    shuts: _shuts,
    tall: _tall,
    keeper: _keeper,
    child: _visiblePart(
      context,
      widget.child,
      shown: widget.open,
      words: widget.words,
    ),
  );
}

// Select All walks registered paragraphs, including those kept for later.
// Keep the same parent on either side of a turn or the fields lose state.
Widget _visiblePart(
  BuildContext context,
  Widget child, {
  required bool shown,
  required bool words,
}) {
  final part = words ? child : ExcludeFocus(excluding: !shown, child: child);
  final registrar = SelectionContainer.maybeOf(context);
  if (registrar == null) return part;
  return SelectionRegistrarScope(
    registrar: shown ? registrar : const _Hidden(),
    child: part,
  );
}

class _Hidden implements SelectionRegistrar {
  const _Hidden();

  @override
  void add(Selectable selectable) {}

  @override
  void remove(Selectable selectable) {}
}

class _Fold extends SingleChildRenderObjectWidget {
  const _Fold({
    required this.open,
    required this.faint,
    required this.shuts,
    required this.tall,
    required this.keeper,
    required super.child,
  });

  final CloudyWay open;
  final CloudyGlide faint;
  final CloudyGlide shuts;
  final CloudyGlide tall;
  final CloudyKeeper? keeper;

  @override
  _RenderFold createRenderObject(BuildContext context) =>
      _RenderFold(open, faint, shuts, tall, keeper);
}

class _RenderFold extends RenderProxyBox
    implements CloudySeenVeil, CloudyShares {
  _RenderFold(this._open, this._faint, this._shuts, this._racing, this._keeper);

  final CloudyWay _open;
  final CloudyGlide _faint;
  final CloudyGlide _shuts;
  final CloudyGlide _racing;
  final CloudyKeeper? _keeper;

  // A part that steps back keeps its words readable.
  static const double _faintest = 0.8;

  double get _share => _open.at.clamp(0.0, 1.0);

  // It is gone before its room is, and comes once there is some.
  double get _shown {
    final there = math.min(_share, _racing.value);
    final opens = ((there - 0.25) / 0.75).clamp(0.0, 1.0);
    final way = _shuts.value.clamp(0.0, 1.0);
    return (opens + (cloudyFoldSeen(there) - opens) * way) * _open.light;
  }

  // Its size now, of its own, and how much of it the room is too low for.
  double get _scale => 1 - (1 - _share) * _shuts.value.clamp(0.0, 1.0);
  double get _hidden => math.max(0, child!.size.height * _scale - size.height);

  double get _whole => hasSize ? child!.size.height : 0;

  double get _light =>
      _shown * (1 - (1 - _faintest) * _faint.value.clamp(0.0, 1.0));

  @override
  bool veils(RenderObject child) => _there ? _shown < 1 : _share > 0;

  @override
  double shareOf(RenderObject child) => _share;

  @override
  double restsAt(double Function(RenderBox child) of) =>
      _open.goal == 0 ? 0 : of(child!);

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _told = _there;
    _open.addListener(_moved);
    _faint.addListener(_relight);
    _shuts.addListener(_relight);
    _racing.addListener(_relight);
  }

  @override
  void detach() {
    _open.removeListener(_moved);
    _faint.removeListener(_relight);
    _shuts.removeListener(_relight);
    _racing.removeListener(_relight);
    super.detach();
  }

  void _relight() {
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  // Whether a finger and a screen reader find it: from the first moment it is
  // on its way in, and no longer than that on its way out.
  bool get _there => _open.goal == 1;
  bool _told = false;

  void _moved() {
    _relight();
    if (_told != _there) {
      _told = _there;
      markNeedsSemanticsUpdate();
    }
    if (child case final child? when hasSize && child.hasSize) {
      final by = child.size.height * _share - size.height;
      _keeper?.grow(this, by);
      if (by == 0) return;
    }
    markNeedsLayout();
  }

  // Half folded or half faded it draws through a layer of its own.
  @override
  bool get alwaysNeedsCompositing =>
      _share > 0 && _light > 0 && (_share < 1 || _light < 1);

  double _tall(double height) => height * _share;

  @override
  double computeMinIntrinsicHeight(double width) =>
      _tall(super.computeMinIntrinsicHeight(width));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _tall(super.computeMaxIntrinsicHeight(width));

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final whole = child!.getDryLayout(constraints.copyWith(minHeight: 0));
    return constraints.constrain(Size(whole.width, _tall(whole.height)));
  }

  @override
  void performLayout() {
    child!.layout(constraints.copyWith(minHeight: 0), parentUsesSize: true);
    size = constraints.constrain(
      Size(child!.size.width, _tall(child!.size.height)),
    );
  }

  @override
  bool paintsChild(RenderBox child) => _share > 0 && _light > 0;

  @override
  Rect? describeApproximatePaintClip(RenderObject child) =>
      _hidden > 0.01 ? Offset.zero & size : null;

  // About the middle of its upper edge.
  Matrix4 get _sized => Matrix4.translationValues(size.width / 2, 0, 0)
    ..scaleByDouble(_scale, _scale, 1, 1)
    ..translateByDouble(-size.width / 2, 0, 0, 1);

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (_scale != 1) transform.multiply(_sized);
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (_there && _share > 0) super.visitChildrenForSemantics(visitor);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      _there &&
      _share > 0 &&
      result.addWithPaintTransform(
        transform: _scale == 1 ? null : _sized,
        position: position,
        hitTest: (result, at) => super.hitTestChildren(result, position: at),
      );

  final _Veil _veil = _Veil();
  final LayerHandle<TransformLayer> _sizing = LayerHandle<TransformLayer>();

  @override
  void dispose() {
    _veil.clear();
    _sizing.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_share == 0 || _light == 0) {
      _sizing.layer = null;
      return _veil.clear();
    }
    final hidden = _hidden;
    _veil.paint(
      context,
      offset,
      light: _light,
      window: hidden > 0.01 ? Offset.zero & size : null,
      below: hidden,
      draw: _paintSized,
    );
  }

  void _paintSized(PaintingContext context, Offset offset) {
    if (_scale == 1) {
      _sizing.layer = null;
      return super.paint(context, offset);
    }
    _sizing.layer = context.pushTransform(
      needsCompositing,
      offset,
      _sized,
      super.paint,
      oldLayer: _sizing.layer,
    );
  }
}

/// Marks the words a part is about, for the moves that carry them: a
/// [CloudyAskPages] that lifts one line into another's place, and a
/// [CloudyAskTrim] that takes the room round them away.
class CloudyAskCore extends SingleChildRenderObjectWidget {
  /// Marks [child], set in [style].
  const CloudyAskCore({required this.style, required super.child, super.key});

  /// How the words are set.
  final TextStyle style;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderCore(style.fontSize!);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderCore).letters = style.fontSize!;
}

class _RenderCore extends RenderProxyBox {
  _RenderCore(this.letters);

  /// The size of its letters.
  double letters;

  /// Its size, for a box above that needs it in its own layout.
  Size room = Size.zero;

  double _grown = 1;
  bool _right = false;

  /// Draws it [by] times its size, about the middle of the side its lines start
  /// at, which is the [right] one in some alphabets.
  void grow(double by, {required bool right}) {
    if (by == _grown && right == _right) return;
    _grown = by;
    _right = right;
    markNeedsPaint();
  }

  Offset get _corner =>
      Offset(_right ? size.width : 0, size.height / 2) * (1 - _grown);

  /// The first one in [box].
  static _RenderCore? within(RenderObject box) {
    _RenderCore? found;
    void visit(RenderObject at) {
      if (found != null) return;
      if (at is _RenderCore) {
        found = at;
      } else {
        at.visitChildren(visit);
      }
    }

    visit(box);
    return found;
  }

  /// Where it lies in [box], read off the offsets: a layout may ask.
  Offset placeIn(RenderObject box) {
    var place = Offset.zero;
    for (RenderObject at = this; !identical(at, box); at = at.parent!) {
      if (at.parentData case final BoxParentData data) place += data.offset;
    }
    return place;
  }

  @override
  void performLayout() {
    super.performLayout();
    room = Size.copy(size);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (_grown == 1) return;
    transform
      ..translateByDouble(_corner.dx, _corner.dy, 0, 1)
      ..scaleByDouble(_grown, _grown, 1, 1);
  }

  final LayerHandle<TransformLayer> _layer = LayerHandle<TransformLayer>();

  @override
  void dispose() {
    _layer.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_grown == 1) {
      _layer.layer = null;
      return super.paint(context, offset);
    }
    _layer.layer = context.pushTransform(
      needsCompositing,
      offset + _corner,
      Matrix4.diagonal3Values(_grown, _grown, 1),
      super.paint,
      oldLayer: _layer.layer,
    );
  }
}

/// How two things of a [CloudyAskPages] take each other's place.
enum CloudyAskCross {
  /// One after the other, with a little slide to the side.
  slide,

  /// One after the other, where they stand.
  place,

  /// Where they stand, neither ever gone: they show the same thing, or almost.
  same,

  /// Upwards: the first one leaves, and its [CloudyAskCore] becomes the
  /// second's when both hold the same words.
  lift,
}

/// Things that take each other's place where they stand, and, once [all] of
/// them are shown, stand under each other: the questions of one card, or a
/// title and what it turns into.
class CloudyAskPages extends StatefulWidget {
  /// Shows the one at [page], or [all].
  const CloudyAskPages({
    required this.page,
    required this.children,
    super.key,
    this.all = false,
    this.gap = 0,
    this.cross = CloudyAskCross.slide,
    this.carries = false,
    this.words = false,
  });

  /// Which one shows.
  final int page;

  /// Whether nothing in them takes the focus.
  final bool words;

  /// How one takes the place of another.
  final CloudyAskCross cross;

  /// Whether the cores of the two hold the same words, so that one becomes the
  /// other.
  final bool carries;

  /// Whether every one shows.
  final bool all;

  /// The space between two of them once all show.
  final double gap;

  /// The things.
  final List<Widget> children;

  @override
  State<CloudyAskPages> createState() => _CloudyAskPagesState();
}

class _CloudyAskPagesState extends State<CloudyAskPages>
    with TickerProviderStateMixin {
  late final CloudyWay _page = CloudyWay(
    vsync: this,
    at: widget.page.toDouble(),
  );
  late final CloudyWay _all = CloudyWay(vsync: this, at: widget.all ? 1 : 0);
  late final CloudyKeeper _keeper = CloudyKeeper(() => context);

  @override
  void initState() {
    super.initState();
    _keeper.watch();
  }

  // A question is built on these: the line under the chat may have to say
  // something else once it changes.
  void _tell() => CloudyStepsNowScope.maybeOf(context)?.onChanged?.call();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tell();
  }

  @override
  void didUpdateWidget(CloudyAskPages oldWidget) {
    super.didUpdateWidget(oldWidget);
    _tell();
    if (oldWidget.page != widget.page) {
      _page.go(context, widget.page.toDouble());
    }
    // One thing alone stands where it stood.
    if (oldWidget.all != widget.all && widget.children.length > 1) {
      _all.go(context, widget.all ? 1 : 0);
    }
  }

  @override
  void dispose() {
    _keeper.rest();
    _page.dispose();
    _all.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Pages(
    page: _page,
    all: _all,
    gap: widget.gap,
    cross: widget.cross,
    carries: widget.carries,
    right: Directionality.of(context) == TextDirection.rtl,
    keeper: _keeper,
    children: [
      for (final (i, child) in widget.children.indexed)
        _visiblePart(
          context,
          child,
          shown: widget.all || i == widget.page,
          words: widget.words,
        ),
    ],
  );
}

class _Pages extends MultiChildRenderObjectWidget {
  const _Pages({
    required this.page,
    required this.all,
    required this.gap,
    required this.cross,
    required this.carries,
    required this.right,
    required this.keeper,
    required super.children,
  });

  final CloudyWay page;
  final CloudyWay all;
  final double gap;
  final CloudyAskCross cross;
  final bool carries;
  final bool right;
  final CloudyKeeper keeper;

  @override
  _RenderPages createRenderObject(BuildContext context) =>
      _RenderPages(page, all, keeper)..take(this);

  @override
  void updateRenderObject(BuildContext context, _RenderPages renderObject) =>
      renderObject.take(this);
}

class _PageData extends ContainerBoxParentData<RenderBox> {
  double light = 0;
  double shown = 0;
  double scale = 1;
  final _Veil veil = _Veil();
  final LayerHandle<TransformLayer> sized = LayerHandle<TransformLayer>();

  void clear() {
    veil.clear();
    sized.layer = null;
  }

  @override
  void detach() {
    clear();
    super.detach();
  }
}

class _RenderPages extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _PageData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _PageData>
    implements CloudySeenVeil, CloudyShares {
  _RenderPages(this._page, this._all, this._keeper)
    : _pageWas = (goal: _page.goal, from: _page.at, at: _page.at),
      _allWas = (goal: _all.goal, from: _all.at, at: _all.at);

  final CloudyWay _page;
  final CloudyWay _all;
  final CloudyKeeper _keeper;
  CloudyAskCross _cross = CloudyAskCross.slide;
  bool _carries = false;
  bool _right = false;
  double _gap = 0;

  // Each spring at its last look: where it was headed, where its move set out
  // from, and where it stood.
  ({double goal, double from, double at}) _pageWas;
  ({double goal, double from, double at}) _allWas;
  double _from = 0;
  double _rest = 0;
  List<double> _rests = const [];
  List<double> _offsets = const [];

  bool get _flying =>
      _pageWas.from != _pageWas.goal || _allWas.from != _allWas.goal;
  bool get _allFlying => _allWas.from != _allWas.goal;

  void take(_Pages widget) {
    if (_gap == widget.gap &&
        _cross == widget.cross &&
        _carries == widget.carries &&
        _right == widget.right) {
      return;
    }
    _gap = widget.gap;
    _cross = widget.cross;
    _carries = widget.carries;
    _right = widget.right;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _PageData) child.parentData = _PageData();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _page.addListener(_moved);
    _all.addListener(_moved);
  }

  @override
  void detach() {
    _page.removeListener(_moved);
    _all.removeListener(_moved);
    super.detach();
  }

  void _moved() {
    markNeedsCompositingBitsUpdate();
    _follow();
    if (hasSize && firstChild != null && firstChild!.hasSize) {
      if (_flying) {
        _rests = [for (final child in _pages) cloudyRestsAt(child)];
        _rest = restsAt((child) => _rests[_pages.indexOf(child)]);
      }
      final by = _height([for (final c in _pages) c.size]) - size.height;
      _keeper.grow(this, by);
      // Pages of one height only change places, which needs no layout.
      if (by == 0) {
        _arrange();
        if (_flying) _settle();
        // Which of them is read out follows which is drawn.
        return markNeedsSemanticsUpdate();
      }
    }
    markNeedsLayout();
  }

  // A move sets out from the height it has then and heads for the height its
  // pages will have at rest, whatever changes inside them meanwhile.
  void _follow() {
    final page = _page.goal;
    if (page != _pageWas.goal) {
      if (hasSize) _from = size.height;
      _pageWas = (goal: page, from: _pageWas.at, at: _pageWas.at);
    }
    _pageWas = (goal: page, from: _pageWas.from, at: _page.at);
    final all = _all.goal;
    if (all != _allWas.goal) {
      if (hasSize) {
        _from = size.height;
        _offsets = [
          for (final child in _pages)
            (child.parentData! as _PageData).offset.dy,
        ];
      }
      _allWas = (goal: all, from: _allWas.at, at: _allWas.at);
    }
    _allWas = (goal: all, from: _allWas.from, at: _all.at);
  }

  double _wayOf(double at, double goal, double from) =>
      goal == from ? 1 : ((at - from) / (goal - from)).clamp(0.0, 1.0);

  void _settle() {
    if (_page.at != _page.goal || _all.at != _all.goal) return;
    _pageWas = (goal: _page.goal, from: _page.goal, at: _page.at);
    _allWas = (goal: _all.goal, from: _all.goal, at: _all.at);
  }

  double _height(List<Size> sizes) {
    if (sizes.isEmpty) return 0;
    if (!_flying) return _tall(sizes);
    var way = math.min(
      _wayOf(_page.at, _page.goal, _pageWas.from),
      _wayOf(_all.at, _all.goal, _allWas.from),
    );
    if (_cross == CloudyAskCross.lift) {
      way = (_rest < _from ? 2 * way - 1 : 2 * way).clamp(0.0, 1.0);
    }
    return _from + (_rest - _from) * way;
  }

  @override
  bool get alwaysNeedsCompositing =>
      _page.at != _page.goal ||
      _page.light < 1 ||
      _all.light < 1 ||
      (_all.at > 0 && _all.at < 1);

  List<RenderBox> get _pages => getChildrenAsList();

  // How much each takes of its height; the one that is on has all of it.
  double _share(int i) => i == _page.goal.round() ? 1 : _all.at.clamp(0.0, 1.0);

  double _tall(List<Size> sizes) {
    if (sizes.isEmpty) return 0;
    final last = sizes.length - 1;
    final at = _page.at.clamp(0.0, last.toDouble());
    final low = at.floor();
    final high = math.min(low + 1, last);
    final more = sizes[high].height - sizes[low].height;
    var way = at - low;
    // One goes before the other comes: the room is there before what needs it,
    // and goes once what needed it has gone.
    if (_cross == CloudyAskCross.lift) {
      way = (more < 0 ? 2 * way - 1 : 2 * way).clamp(0.0, 1.0);
    }
    final alone = sizes[low].height + more * way;
    final all = _all.at.clamp(0.0, 1.0);
    if (all == 0) return alone;
    var together = -_gap;
    for (final size in sizes) {
      together += size.height + _gap;
    }
    return alone + (together - alone) * all;
  }

  // As [_tall] counts it.
  @override
  double shareOf(RenderObject child) {
    if (_flying) return 0;
    final away = _pages.indexOf(child as RenderBox) - _page.at;
    final alone = (1 - away.abs()).clamp(0.0, 1.0);
    return alone + (1 - alone) * _all.at.clamp(0.0, 1.0);
  }

  @override
  double restsAt(double Function(RenderBox child) of) {
    final pages = _pages;
    if (pages.isEmpty) return 0;
    return _all.goal == 0
        ? of(pages[_page.goal.round()])
        : pages.fold(-_gap, (high, page) => high + _gap + of(page));
  }

  @override
  double computeMinIntrinsicWidth(double height) => _pages.fold(
    0,
    (w, child) => math.max(w, child.getMinIntrinsicWidth(double.infinity)),
  );

  @override
  double computeMaxIntrinsicWidth(double height) => _pages.fold(
    0,
    (w, child) => math.max(w, child.getMaxIntrinsicWidth(double.infinity)),
  );

  @override
  double computeMinIntrinsicHeight(double width) => _tall([
    for (final child in _pages) Size(width, child.getMinIntrinsicHeight(width)),
  ]);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final loose = constraints.copyWith(minHeight: 0);
    final sizes = [for (final child in _pages) child.getDryLayout(loose)];
    return constraints.constrain(
      Size(sizes.fold(0, (w, size) => math.max(w, size.width)), _tall(sizes)),
    );
  }

  @override
  void performLayout() {
    _follow();
    final loose = constraints.copyWith(minHeight: 0);
    final pages = _pages;
    var width = 0.0;
    for (final child in pages) {
      child.layout(loose, parentUsesSize: true);
      width = math.max(width, child.size.width);
    }
    size = constraints.constrain(
      Size(width, _height([for (final child in pages) child.size])),
    );
    _arrange();
    if (_flying) _settle();
  }

  // How far a page slides on its way in and out, and what lies between these
  // pages and the edge of their card, where they go under it.
  static const double _slide = 24;
  static const double _rim = CloudySpace.nested;

  // How far a thing comes up that carries no words over.
  static const double _rise = 8;

  // How strong one is that is [near] its place, from 0 to 1.
  double _lit(double near) => switch (_cross) {
    CloudyAskCross.same => near / 0.75,
    // Two texts in one place are never read through each other.
    CloudyAskCross.lift when !_carries => near * 2 - 1,
    // Both a little there half way, or the card would stand empty.
    CloudyAskCross.slide ||
    CloudyAskCross.place ||
    CloudyAskCross.lift => (near * 5 - 2) / 3,
  }.clamp(0.0, 1.0);

  void _arrange() {
    final all = _all.at.clamp(0.0, 1.0);
    final together = ((all - 0.25) / 0.75).clamp(0.0, 1.0);
    final dim = _page.light * _all.light;
    final pages = _pages;
    final rests = _flying && _rests.length == pages.length;
    final share = _wayOf(_all.at, _all.goal, _allWas.from);
    var top = 0.0;
    // How far down the one before shows: no words lie over those of another.
    var shows = 0.0;
    for (final (i, child) in pages.indexed) {
      final data = child.parentData! as _PageData;
      final away = i - _page.at;
      final slide = _cross == CloudyAskCross.slide && away.abs() < 1
          ? away * _slide * (1 - all)
          : 0.0;
      final whole = rests ? _rests[i] : child.size.height;
      // One that only comes shows no more than what will stay of it.
      final tall = rests && _allFlying && i != _page.goal.round()
          ? math.min(whole, child.size.height)
          : child.size.height;
      final to = _all.goal == 0 ? 0.0 : top;
      final up = _allFlying && _offsets.length == pages.length
          ? math.max(shows, _offsets[i] + (to - _offsets[i]) * share)
          : to;
      data
        ..light = math.max(_lit(1 - away.abs()), together) * dim
        ..scale = 1
        ..offset = Offset(_right ? -slide : slide, up)
        ..shown = all == 0 ? child.size.height : tall * _share(i);
      shows = up + tall * _share(i);
      top += whole + _gap;
    }
    if (_cross == CloudyAskCross.lift) _raise();
    markNeedsPaint();
  }

  // The first page goes up and the second one comes up after it. Where both
  // hold the same words, the two lie on each other all the way, growing from
  // the one's size and place into the other's.
  void _raise() {
    final from = firstChild!;
    final to = lastChild!;
    final way = _page.at.clamp(0.0, 1.0);
    final first = from.parentData! as _PageData;
    final second = to.parentData! as _PageData;
    final old = _carries ? _RenderCore.within(from) : null;
    final now = _carries ? _RenderCore.within(to) : null;
    if (old == null || now == null) {
      first.offset = Offset(0, -_rise * way);
      second.offset = Offset(0, _rise * (1 - way));
      return;
    }
    final ratio = old.letters / now.letters;
    Offset corner(_RenderCore core, RenderBox page) =>
        core.placeIn(page) +
        Offset(_right ? core.room.width : 0, core.room.height / 2);
    final start = corner(old, from);
    final end = corner(now, to);
    // In as many lines as before, or the words would break anew on the way.
    final fits =
        (now.room.height * ratio - old.room.height).abs() < old.letters;
    final scale = fits ? ratio + (1 - ratio) * way : 1.0;
    old.grow(scale / (fits ? ratio : 1), right: _right);
    first.offset = Offset(0, (end.dy - start.dy) * way);
    second
      ..scale = scale
      ..offset = Offset.lerp(start, end, way)! - end * scale;
    // Come before the first is gone, so the words are never faint.
    if (fits) second.light = (way * 2).clamp(0.0, 1.0) * _page.light;
  }

  @override
  bool paintsChild(RenderBox child) =>
      (child.parentData! as _PageData).light > 0;

  @override
  bool veils(RenderObject child) =>
      (child.parentData! as _PageData).light < 1 &&
      _there(_pages.indexOf(child as RenderBox));

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final data = child.parentData! as _PageData;
    transform.translateByDouble(data.offset.dx, data.offset.dy, 0, 1);
    if (data.scale != 1) transform.scaleByDouble(data.scale, data.scale, 1, 1);
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    for (final (i, child) in _pages.indexed) {
      if (_there(i) && paintsChild(child)) visitor(child);
    }
  }

  // Whether a finger and a screen reader find it.
  bool _there(int i) => _all.goal == 1 || i == _page.goal.round();

  @override
  Rect? describeApproximatePaintClip(RenderObject child) {
    final data = child.parentData! as _PageData;
    final top = math.max(0, data.offset.dy).toDouble();
    return Rect.fromLTRB(
      -_rim,
      top,
      size.width + _rim,
      math.max(top, math.min(size.height, data.offset.dy + data.shown)),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in _pages) {
      final data = child.parentData! as _PageData;
      if (data.light == 0) {
        data.clear();
        continue;
      }
      final window = describeApproximatePaintClip(child)!;
      final tall = child.size.height * data.scale;
      final above = window.top - data.offset.dy;
      final below = data.offset.dy + tall - window.bottom;
      data.veil.paint(
        context,
        offset,
        light: data.light,
        window: above > 0.01 || below > 0.01 ? window : null,
        above: above,
        below: below,
        draw: (context, offset) {
          final at = offset + data.offset;
          if (data.scale == 1) {
            data.sized.layer = null;
            return context.paintChild(child, at);
          }
          data.sized.layer = context.pushTransform(
            true,
            at,
            Matrix4.diagonal3Values(data.scale, data.scale, 1),
            (context, offset) => context.paintChild(child, offset),
            oldLayer: data.sized.layer,
          );
        },
      );
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final (i, child) in _pages.indexed) {
      final data = child.parentData! as _PageData;
      if (data.light == 0 || !_there(i)) continue;
      if (!describeApproximatePaintClip(child)!.contains(position)) continue;
      final hit = result.addWithPaintOffset(
        offset: data.offset,
        position: position,
        hitTest: (result, at) => child.hitTest(result, position: at),
      );
      if (hit) return true;
    }
    return false;
  }
}

/// Shows [value], and lets another one take its place where it stands. For
/// words and drawings: nothing in it takes the focus.
class CloudyAskSwap<T> extends StatefulWidget {
  /// Builds [builder] on [value].
  const CloudyAskSwap({
    required this.value,
    required this.builder,
    super.key,
    this.cross = CloudyAskCross.place,
  });

  /// What there is now.
  final T value;

  /// How one takes the place of another.
  final CloudyAskCross cross;

  /// Builds a value; `now` is false for the one that leaves.
  // Read by position at its call sites.
  // ignore: avoid_positional_boolean_parameters
  final Widget Function(BuildContext context, T value, bool now) builder;

  @override
  State<CloudyAskSwap<T>> createState() => _CloudyAskSwapState<T>();
}

class _CloudyAskSwapState<T> extends State<CloudyAskSwap<T>> {
  // Two places that take turns, so that one turned round half way comes back.
  late final List<T?> _values = [widget.value, null];
  int _now = 0;

  @override
  void didUpdateWidget(CloudyAskSwap<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value == widget.value) return;
    _now = 1 - _now;
    _values[_now] = widget.value;
  }

  @override
  Widget build(BuildContext context) => CloudyAskPages(
    page: _now,
    words: true,
    cross: widget.cross,
    children: [
      for (final (i, value) in _values.indexed)
        if (value == null)
          const SizedBox.shrink()
        else
          widget.builder(context, value, i == _now),
    ],
  );
}

/// Takes the room round the [CloudyAskCore] in [child] away while [on], and
/// draws it further to the start: a row that is no longer something to press
/// stands like the text round it.
class CloudyAskTrim extends StatefulWidget {
  /// Trims [child].
  const CloudyAskTrim({required this.on, required this.child, super.key});

  /// Whether it stands as text.
  final bool on;

  /// What it trims.
  final Widget child;

  @override
  State<CloudyAskTrim> createState() => _CloudyAskTrimState();
}

class _CloudyAskTrimState extends State<CloudyAskTrim>
    with TickerProviderStateMixin {
  late final CloudyWay _way = CloudyWay(vsync: this, at: widget.on ? 1 : 0);
  late final CloudyKeeper _keeper = CloudyKeeper(() => context);

  @override
  void initState() {
    super.initState();
    _keeper.watch();
  }

  @override
  void didUpdateWidget(CloudyAskTrim oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.on != widget.on) _way.go(context, widget.on ? 1 : 0);
  }

  @override
  void dispose() {
    _keeper.rest();
    _way.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Trim(
    way: _way,
    keeper: _keeper,
    right: Directionality.of(context) == TextDirection.rtl,
    child: widget.child,
  );
}

class _Trim extends SingleChildRenderObjectWidget {
  const _Trim({
    required this.way,
    required this.keeper,
    required this.right,
    required super.child,
  });

  final CloudyWay way;
  final CloudyKeeper keeper;
  final bool right;

  @override
  _RenderTrim createRenderObject(BuildContext context) =>
      _RenderTrim(way, keeper)..right = right;

  @override
  void updateRenderObject(BuildContext context, _RenderTrim renderObject) =>
      renderObject.right = right;
}

class _RenderTrim extends RenderProxyBox implements CloudyRests {
  _RenderTrim(this._way, this._keeper);

  final CloudyWay _way;
  final CloudyKeeper _keeper;

  bool _right = false;
  bool get right => _right;
  set right(bool value) {
    if (value == _right) return;
    _right = value;
    markNeedsPaint();
  }

  // What stays over and under the words, and how far a card's own words stand
  // before those of its rows.
  static const double _pad = 4;
  static const double _by = CloudySpace.inset - CloudySpace.nested;

  // How much goes over the words, and under them.
  double _above = 0;
  double _below = 0;

  Offset get _drawn {
    final way = _way.at.clamp(0.0, 1.0);
    return Offset((_right ? _by : -_by) * way, -_above * way);
  }

  double get _less => (_above + _below) * _way.at.clamp(0.0, 1.0);

  @override
  double restsAt(double Function(RenderBox child) of) =>
      math.max(0, of(child!) - (_above + _below) * _way.goal);

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _way.addListener(_moved);
  }

  @override
  void detach() {
    _way.removeListener(_moved);
    super.detach();
  }

  void _moved() {
    if (child case final child? when hasSize && child.hasSize) {
      _keeper.grow(this, child.size.height - _less - size.height);
    }
    markNeedsLayout();
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      math.max(0, super.computeMinIntrinsicHeight(width) - _less);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      math.max(0, super.computeMaxIntrinsicHeight(width) - _less);

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final whole = child!.getDryLayout(constraints.copyWith(minHeight: 0));
    return constraints.constrain(
      Size(whole.width, math.max(0, whole.height - _less)),
    );
  }

  @override
  void performLayout() {
    final child = this.child!
      ..layout(constraints.copyWith(minHeight: 0), parentUsesSize: true);
    final core = _RenderCore.within(child);
    if (core == null) {
      _above = _below = 0;
    } else {
      final top = core.placeIn(child).dy;
      final under = child.size.height - top - core.room.height;
      _above = math.max(0, top - _pad);
      _below = math.max(0, under - _pad);
    }
    size = constraints.constrain(
      Size(child.size.width, math.max(0, child.size.height - _less)),
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final at = _drawn;
    transform.translateByDouble(at.dx, at.dy, 0, 1);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintOffset(
        offset: _drawn,
        position: position,
        hitTest: (result, at) => super.hitTestChildren(result, position: at),
      );

  @override
  void paint(PaintingContext context, Offset offset) =>
      super.paint(context, offset + _drawn);
}

/// Draws [child] moved sideways by [by] while [on], without a layout.
class CloudyAskShift extends StatefulWidget {
  /// Shifts [child].
  const CloudyAskShift({
    required this.on,
    required this.by,
    required this.mark,
    required this.child,
    super.key,
  });

  /// Whether it stands [by] to the end.
  final bool on;

  /// How far, in the reading direction.
  final double by;

  /// What shows in the room it leaves at its start.
  final Widget mark;

  /// What moves.
  final Widget child;

  @override
  State<CloudyAskShift> createState() => _CloudyAskShiftState();
}

class _CloudyAskShiftState extends State<CloudyAskShift>
    with TickerProviderStateMixin {
  late final CloudyWay _way = CloudyWay(vsync: this, at: widget.on ? 1 : 0);

  @override
  void didUpdateWidget(CloudyAskShift oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.on != widget.on) _way.go(context, widget.on ? 1 : 0);
  }

  @override
  void dispose() {
    _way.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sign = Directionality.of(context) == TextDirection.rtl ? -1.0 : 1.0;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        PositionedDirectional(
          start: 0,
          top: 0,
          child: _Drawn(way: _way, child: widget.mark),
        ),
        _Drawn(way: _way, by: widget.by * sign, child: widget.child),
      ],
    );
  }
}

/// Draws a child by a way: moved by [by], or, when that is nothing, growing
/// stronger along it.
class _Drawn extends SingleChildRenderObjectWidget {
  const _Drawn({required this.way, required super.child, this.by = 0});

  final CloudyWay way;
  final double by;

  @override
  _RenderDrawn createRenderObject(BuildContext context) =>
      _RenderDrawn(way)..by = by;

  @override
  void updateRenderObject(BuildContext context, _RenderDrawn renderObject) =>
      renderObject.by = by;
}

class _RenderDrawn extends RenderProxyBox {
  _RenderDrawn(this._way);

  final CloudyWay _way;

  double _by = 0;
  double get by => _by;
  set by(double value) {
    if (value == _by) return;
    _by = value;
    markNeedsPaint();
  }

  // A mark comes once what stood in its room has left it.
  double get _shown =>
      (_by != 0 ? 1 : ((_way.at - 0.35) / 0.65).clamp(0.0, 1.0)) * _way.light;

  Offset get _off => Offset(_by * _way.at, 0);

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _way.addListener(_moved);
  }

  @override
  void detach() {
    _way.removeListener(_moved);
    super.detach();
  }

  void _moved() {
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => _shown > 0 && _shown < 1;

  @override
  bool paintsChild(RenderBox child) => _shown > 0;

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.translateByDouble(_off.dx, 0, 0, 1);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintOffset(
        offset: _off,
        position: position,
        hitTest: (result, at) => super.hitTestChildren(result, position: at),
      );

  final _Veil _veil = _Veil();

  @override
  void dispose() {
    _veil.clear();
    super.dispose();
  }

  void _draw(PaintingContext context, Offset offset) =>
      super.paint(context, offset + _off);

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_shown == 0) return _veil.clear();
    _veil.paint(context, offset, light: _shown, draw: _draw);
  }
}
