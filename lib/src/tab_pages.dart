// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyTabPages: the pages of an app's tabs, side by side the way their words
// stand in the bar. The open one is in sight; on the way from one to another
// the two at the screen are, and nothing else is painted, laid out, ticked or
// built.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/tap_keeper.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Reaches the pages of a [CloudyTabPages].
class CloudyTabPagesController {
  _CloudyTabPagesState? _pages;

  /// Scrolls the open page to its beginning: what a press on the tab that is
  /// already open asks for. Nothing happens on a page that does not scroll.
  void toStart() => _pages?._toStart();

  /// Lays the pages where a finger has them, [at] so many pages from the first.
  /// Internal: the bar the controller is given to.
  void follow(double at) => _pages?._follow(at);

  /// Lets go of them toward the page [to]. Internal, as [follow].
  void land(int to, double speed) => _pages?._land(to, speed);
}

/// The pages of an app's tabs, one of them open.
///
/// Give it the [selectedIndex] of the `CloudyTabBar` beside it: the pages slide
/// as the bar's tile does, past the ones between, and turn round half way when
/// another tab is pressed.
///
/// ```dart
/// CloudyTabPages(
///   selectedIndex: tab,
///   children: const [HomePage(), SessionsPage(), SettingsPage()],
/// )
/// ```
///
/// A page is built when it is first seen and keeps its state and its scroll
/// from then on. Out of sight it costs nothing: it keeps the widget it had, its
/// tickers stand, and it is not laid out until it comes back. Each page has a
/// primary scroll controller of its own.
class CloudyTabPages extends StatefulWidget {
  /// Shows one of [children].
  const CloudyTabPages({
    required this.selectedIndex,
    required this.children,
    super.key,
    this.controller,
  }) : assert(
         selectedIndex >= 0 && selectedIndex < children.length,
         'CloudyTabPages: selectedIndex is outside the children',
       );

  /// The index of the open page.
  final int selectedIndex;

  /// The pages, start to end, as the tabs stand.
  final List<Widget> children;

  /// The app's handle on the open page's scroll.
  final CloudyTabPagesController? controller;

  @override
  State<CloudyTabPages> createState() => _CloudyTabPagesState();
}

class _Page {
  final ScrollController scroll = ScrollController();

  /// What it shows; null until it is first seen.
  Widget? child;

  /// The surroundings it was last seen in.
  MediaQueryData? media;

  /// The page as last handed to the tree, for what it was made of: handed
  /// back while none of it changed, it is not built.
  (Widget, MediaQueryData, bool, bool)? of;
  Widget? made;
}

class _CloudyTabPagesState extends State<CloudyTabPages>
    with TickerProviderStateMixin {
  late final CloudyGlide _at = CloudyGlide(
    vsync: this,
    value: widget.selectedIndex.toDouble(),
  )..addListener(_onMove);

  // Under reduced motion the open page fades in over the last one.
  late final CloudyGlide _there = CloudyGlide(vsync: this, value: 1)
    ..addListener(_onMove);
  int? _under;

  late List<_Page> _pages = [for (final _ in widget.children) _Page()];
  late Set<int> _inSight = {widget.selectedIndex};

  @override
  void initState() {
    super.initState();
    widget.controller?._pages = this;
  }

  @override
  void didUpdateWidget(CloudyTabPages oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      if (oldWidget.controller?._pages == this) {
        oldWidget.controller!._pages = null;
      }
      widget.controller?._pages = this;
    }
    if (oldWidget.children.length != widget.children.length) {
      _pages.skip(widget.children.length).forEach(_drop);
      _pages = [
        for (var i = 0; i < widget.children.length; i++)
          if (i < _pages.length) _pages[i] else _Page(),
      ];
      _under = null;
      _at.hold(widget.selectedIndex.toDouble());
      _there.hold(1);
      _inSight = _seen;
    }
    final to = widget.selectedIndex.toDouble();
    if (_at.goal == to) return;
    if (cloudyReduceMotion(context)) {
      _under = _at.goal.round();
      _there
        ..hold(0)
        ..go(context, 1, moves: false);
    }
    _at.go(context, to);
    _inSight = _seen;
  }

  void _drop(_Page page) => WidgetsBinding.instance.addPostFrameCallback(
    (_) => page.scroll.dispose(),
  );

  @override
  void dispose() {
    if (widget.controller?._pages == this) widget.controller!._pages = null;
    _at.dispose();
    _there.dispose();
    for (final page in _pages) {
      page.scroll.dispose();
    }
    super.dispose();
  }

  // The pages at the screen now. One that has only its edge there, on the
  // frame a slide begins, is on its way in.
  Set<int> get _seen {
    if (_under case final under? when _there.moving) {
      return {under, widget.selectedIndex};
    }
    final last = widget.children.length - 1;
    final at = _at.value;
    final on = at.clamp(0.0, last.toDouble());
    return {
      on.floor(),
      on.ceil(),
      if (_at.moving && on == on.roundToDouble())
        (on + (_at.goal - at).sign).round().clamp(0, last),
    };
  }

  void _onMove() {
    if (!_there.moving) _under = null;
    final seen = _seen;
    if (seen.length == _inSight.length && seen.containsAll(_inSight)) return;
    setState(() => _inSight = seen);
  }

  void _follow(double at) {
    _under = null;
    _there.hold(1);
    _at.hold(at);
  }

  void _land(int to, double speed) =>
      _at.go(context, to.toDouble(), speed: speed);

  void _toStart() {
    final scroll = _pages[widget.selectedIndex].scroll;
    if (!scroll.hasClients) return;
    for (final position in scroll.positions) {
      final start = position.minScrollExtent;
      if (cloudyReduceMotion(context)) {
        position.jumpTo(start);
      } else {
        unawaited(
          position.animateTo(
            start,
            duration: CloudyMotion.toEnd,
            curve: Curves.easeOutCubic,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return RawGestureDetector(
      behavior: HitTestBehavior.translucent,
      excludeFromSemantics: true,
      gestures: {
        CloudyTapKeeper: GestureRecognizerFactoryWithHandlers<CloudyTapKeeper>(
          () => CloudyTapKeeper(watch: _watch, debugOwner: this),
          (keeper) => keeper.watch = _watch,
        ),
      },
      child: _box(context, media),
    );
  }

  // A finger that lands where the page has not come yet scrolls it, and its
  // tap is for nothing that shows.
  bool Function()? _watch(PointerDownEvent event) =>
      _isBeside(event) ? () => true : null;

  bool _isBeside(PointerDownEvent event) {
    if (!_at.moving) return false;
    final box = context.findRenderObject()! as RenderBox;
    final x = box.globalToLocal(event.position).dx;
    final along = (widget.selectedIndex - _at.value) * box.size.width;
    final left = Directionality.of(context) == TextDirection.rtl
        ? -along
        : along;
    return x < left || x > left + box.size.width;
  }

  Widget _box(BuildContext context, MediaQueryData media) {
    return _PagesBox(
      at: _at,
      there: _there,
      under: _under,
      open: widget.selectedIndex,
      inSight: {..._inSight},
      mirrored: Directionality.of(context) == TextDirection.rtl,
      children: [
        for (final (i, page) in _pages.indexed)
          _page(i, page, media, seen: _inSight.contains(i)),
      ],
    );
  }

  Widget _page(int i, _Page page, MediaQueryData media, {required bool seen}) {
    if (seen) {
      page
        ..child = widget.children[i]
        ..media = media;
    }
    final child = page.child;
    if (child == null) return SizedBox.shrink(key: ValueKey(i));
    final open = i == widget.selectedIndex;
    final of = (child, page.media!, seen, open);
    if (page.of == of) return page.made!;
    page.of = of;
    return page.made = Visibility.maintain(
      key: ValueKey(i),
      visible: seen,
      child: TickerMode(
        enabled: seen,
        child: ExcludeFocus(
          excluding: !open,
          child: RepaintBoundary(
            child: MediaQuery(
              data: page.media!,
              child: PrimaryScrollController(
                controller: page.scroll,
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PageData extends ContainerBoxParentData<RenderBox>;

class _PagesBox extends MultiChildRenderObjectWidget {
  const _PagesBox({
    required this.at,
    required this.there,
    required this.under,
    required this.open,
    required this.inSight,
    required this.mirrored,
    required super.children,
  });

  final CloudyGlide at;
  final CloudyGlide there;
  final int? under;
  final int open;
  final Set<int> inSight;
  final bool mirrored;

  @override
  MultiChildRenderObjectElement createElement() => _PagesElement(this);

  @override
  _RenderPages createRenderObject(BuildContext context) =>
      _RenderPages(at, there)..take(this);

  @override
  void updateRenderObject(BuildContext context, _RenderPages renderObject) =>
      renderObject.take(this);
}

/// A page out of sight is off the stage, as a widget in an `Offstage` is.
class _PagesElement extends MultiChildRenderObjectElement {
  _PagesElement(_PagesBox super.widget);

  @override
  void debugVisitOnstageChildren(ElementVisitor visitor) {
    final box = widget as _PagesBox;
    for (final (i, child) in children.indexed) {
      if (box.inSight.contains(i)) visitor(child);
    }
  }
}

class _RenderPages extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _PageData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _PageData> {
  _RenderPages(this._at, this._there);

  final CloudyGlide _at;
  final CloudyGlide _there;
  int? _under;
  int _open = 0;
  Set<int> _inSight = const {};
  bool _mirrored = false;

  void take(_PagesBox box) {
    _under = box.under;
    if (_open != box.open) markNeedsSemanticsUpdate();
    _open = box.open;
    _mirrored = box.mirrored;
    if (!_inSight.containsAll(box.inSight)) markNeedsLayout();
    _inSight = box.inSight;
    markNeedsPaint();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _PageData) child.parentData = _PageData();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _at.addListener(markNeedsPaint);
    _there.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _at.removeListener(markNeedsPaint);
    _there.removeListener(markNeedsPaint);
    super.detach();
  }

  Iterable<(int, RenderBox)> get _pages sync* {
    var child = firstChild;
    for (var i = 0; child != null; i++) {
      yield (i, child);
      child = childAfter(child);
    }
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    size = constraints.biggest;
    for (final (i, child) in _pages) {
      if (_inSight.contains(i)) child.layout(BoxConstraints.tight(size));
    }
  }

  Offset _placeOf(int i) {
    if (_under != null) return Offset.zero;
    final along = (i - _at.value) * size.width;
    return Offset(_mirrored ? -along : along, 0);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    for (final (i, page) in _pages) {
      if (!identical(page, child)) continue;
      transform.translateByDouble(_placeOf(i).dx, 0, 0, 1);
      return;
    }
  }

  @override
  bool paintsChild(RenderBox child) {
    for (final (i, page) in _pages) {
      if (identical(page, child)) return _inSight.contains(i);
    }
    return false;
  }

  final LayerHandle<ClipRectLayer> _clip = LayerHandle<ClipRectLayer>();
  final LayerHandle<OpacityLayer> _fade = LayerHandle<OpacityLayer>();

  @override
  void dispose() {
    _clip.layer = null;
    _fade.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_under != null) {
      _clip.layer = null;
      for (final (i, child) in _pages) {
        if (i == _under) context.paintChild(child, offset);
      }
      for (final (i, child) in _pages) {
        if (i != _open) continue;
        _fade.layer = context.pushOpacity(
          offset,
          (_there.value.clamp(0.0, 1.0) * 255).round(),
          (context, offset) => context.paintChild(child, offset),
          oldLayer: _fade.layer,
        );
      }
      return;
    }
    _fade.layer = null;
    if (_at.value == _at.value.roundToDouble()) {
      _clip.layer = null;
      _paintPages(context, offset);
      return;
    }
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      _paintPages,
      oldLayer: _clip.layer,
    );
  }

  void _paintPages(PaintingContext context, Offset offset) {
    for (final (i, child) in _pages) {
      if (!_inSight.contains(i)) continue;
      final at = _placeOf(i);
      if (at.dx.abs() < math.max(1, size.width)) {
        context.paintChild(child, offset + at);
      }
    }
  }

  // Every finger is for the page that opens: on it where it already is, and
  // beside it for the place it is on its way to.
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final (i, child) in _pages) {
      if (i != _open || !_inSight.contains(i)) continue;
      final at = _placeOf(i);
      return result.addWithPaintOffset(
        offset: (at & size).contains(position) ? at : Offset.zero,
        position: position,
        hitTest: (result, at) => child.hitTest(result, position: at),
      );
    }
    return false;
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    for (final (i, child) in _pages) {
      if (i == _open && _inSight.contains(i)) visitor(child);
    }
  }
}
