// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyLoadingSwap: content that is still read, and the placeholders that hold
// its place. The content comes up over them, the room follows, and a list that
// is scrolled meanwhile keeps its place under the finger.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:ui' show lerpDouble;

import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/keeper.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/skeleton.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Shows [waiting] until [child] is there, and crosses over by itself, in both
/// directions.
///
/// ```dart
/// CloudyLoadingSwap(
///   waiting: const AccountsWaiting(), // the same blocks, of CloudySkeletons
///   semanticLabel: 'Loading the accounts',
///   child: accounts == null ? null : AccountsList(accounts),
/// )
/// ```
///
/// A wait under [patience] shows no placeholder at all. The blocks of
/// [waiting] stand from the first frame and stay solid while the content comes
/// up over them: only the [CloudySkeleton]s in them fade. The room glides to
/// the content's height when it comes and keeps it when it goes, and what
/// stands under a finger that drags the list round it stays there. Under
/// reduced motion the room is there at once and the content still fades in.
class CloudyLoadingSwap extends StatefulWidget {
  /// Shows [waiting] while [child] is null.
  const CloudyLoadingSwap({
    required this.waiting,
    required this.child,
    super.key,
    this.semanticLabel,
  });

  /// What stands there meanwhile: the content's own blocks and parts, with a
  /// [CloudySkeleton] for each text and mark.
  final Widget waiting;

  /// The content; null while it is still read. Null again brings [waiting]
  /// back.
  final Widget? child;

  /// What a screen reader says for the wait. The placeholders themselves say
  /// nothing.
  final String? semanticLabel;

  /// How long a wait may last before it shows.
  static const Duration patience = Duration(milliseconds: 180);

  @override
  State<CloudyLoadingSwap> createState() => _CloudyLoadingSwapState();
}

class _CloudyLoadingSwapState extends State<CloudyLoadingSwap>
    with TickerProviderStateMixin {
  // 0 is the wait, 1 the content: the content's opacity and the share of the
  // way the room has gone.
  late final CloudyGlide _here;
  late final CloudyGlide _bars;
  AnimationController? _patience;

  // The content on its way out, once the app has none.
  Widget? _last;

  late final CloudyKeeper _keeper = CloudyKeeper(() => context);

  @override
  void initState() {
    super.initState();
    _here = CloudyGlide(vsync: this, value: widget.child == null ? 0 : 1)
      ..addListener(_arrived);
    _bars = CloudyGlide(vsync: this);
    _last = widget.child;
    if (widget.child == null) _wait();
  }

  void _wait() {
    _keeper.watch();
    (_patience ??= AnimationController(
      vsync: this,
      duration: CloudyLoadingSwap.patience,
      animationBehavior: AnimationBehavior.preserve,
    )..addStatusListener(_waited)).forward(from: 0);
  }

  void _waited(AnimationStatus status) {
    if (!status.isCompleted || widget.child != null) return;
    _bars.go(context, 1, moves: false);
  }

  // The wait leaves the tree once the content covers it, and the content once
  // the wait stands alone.
  void _arrived() {
    if (_here.moving || _here.value != _here.goal) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _here.moving) return;
      setState(() {
        if (widget.child == null) _last = null;
      });
      if (widget.child != null) _keeper.rest();
    });
  }

  @override
  void didUpdateWidget(CloudyLoadingSwap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final child = widget.child;
    if (child != null) _last = child;
    if ((oldWidget.child == null) == (child == null)) return;
    if (child == null) {
      _wait();
      _here.go(context, 0, moves: false);
    } else {
      _patience?.stop();
      _bars.go(context, 0, moves: false);
      _here.go(context, 1, moves: false);
    }
  }

  @override
  void dispose() {
    _keeper.rest();
    _here.dispose();
    _bars.dispose();
    _patience?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final waits = widget.child == null;
    final crossing = _here.moving || waits;
    return _Crossing(
      here: _here,
      keeper: _keeper,
      still: cloudyReduceMotion(context),
      waiting: !crossing
          ? null
          : IgnorePointer(
              child: Semantics(
                container: waits && widget.semanticLabel != null,
                liveRegion: waits && widget.semanticLabel != null,
                label: waits ? widget.semanticLabel : null,
                child: ExcludeSemantics(
                  child: ExcludeFocus(
                    child: CloudySkeletonFade(
                      shown: _bars,
                      child: widget.waiting,
                    ),
                  ),
                ),
              ),
            ),
      content: _last == null
          ? null
          : ExcludeFocus(
              excluding: waits,
              child: ExcludeSemantics(
                excluding: waits,
                child: IgnorePointer(ignoring: waits, child: _last),
              ),
            ),
    );
  }
}

enum _Place { waiting, content }

class _Crossing extends SlottedMultiChildRenderObjectWidget<_Place, RenderBox> {
  const _Crossing({
    required this.here,
    required this.keeper,
    required this.still,
    required this.waiting,
    required this.content,
  });

  final CloudyGlide here;
  final CloudyKeeper keeper;
  final bool still;
  final Widget? waiting;
  final Widget? content;

  @override
  Iterable<_Place> get slots => _Place.values;

  @override
  Widget? childForSlot(_Place slot) => switch (slot) {
    _Place.waiting => waiting,
    _Place.content => content,
  };

  @override
  _RenderCrossing createRenderObject(BuildContext context) =>
      _RenderCrossing(here, keeper)..still = still;

  @override
  void updateRenderObject(BuildContext context, _RenderCrossing renderObject) =>
      renderObject.still = still;
}

class _RenderCrossing extends RenderBox
    with SlottedContainerRenderObjectMixin<_Place, RenderBox>
    implements CloudyRests {
  _RenderCrossing(this._here, this._keeper);

  final CloudyGlide _here;
  final CloudyKeeper _keeper;

  // Read at the next tick.
  bool still = false;

  RenderBox? get _waiting => childForSlot(_Place.waiting);
  RenderBox? get _content => childForSlot(_Place.content);

  double get _share => _here.value.clamp(0.0, 1.0);

  // How far the room has gone. It goes with the content; under reduced motion
  // it stands where the content is heading. It changes in a frame's ticks
  // alone, where the list's place can still answer it.
  late double _roomShare = _share;

  double? _kept;

  double _room(double Function(RenderBox child) height) {
    final (waiting, content, kept) = (_waiting, _content, _kept);
    if (content == null) {
      return kept ?? (waiting == null ? 0 : height(waiting));
    }
    if (waiting == null) return height(content);
    if (_here.goal <= 0.5 && kept != null) return kept;
    return lerpDouble(kept ?? height(waiting), height(content), _roomShare)!;
  }

  @override
  double restsAt(double Function(RenderBox child) of) {
    final stays = _here.goal > 0.5
        ? _content ?? _waiting
        : _waiting ?? _content;
    return stays == null || _here.goal <= 0.5 && _kept != null
        ? _kept ?? 0
        : of(stays);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _here.addListener(_moved);
  }

  @override
  void detach() {
    _here.removeListener(_moved);
    super.detach();
  }

  void _moved() {
    final needs = alwaysNeedsCompositing;
    if (needs != _composites) {
      _composites = needs;
      markNeedsCompositingBitsUpdate();
    }
    markNeedsPaint();
    _roomShare = still ? _here.goal.clamp(0.0, 1.0) : _share;
    final (waiting, content) = (_waiting, _content);
    if (!hasSize || waiting == null || content == null) return;
    if (!waiting.hasSize || !content.hasSize) return;
    final height = constraints.constrainHeight(_room((c) => c.size.height));
    if (height == size.height) return;
    markNeedsLayout();
    // After the frame's other ticks and before its layout: a fling's own tick
    // sets the list's place outright, and would take the answer back.
    final by = height - size.height;
    _keeper.grow(this, by);
  }

  bool _composites = false;

  @override
  bool get alwaysNeedsCompositing =>
      _content != null && _share > 0 && _share < 1;

  @override
  void performLayout() {
    final inner = constraints.copyWith(minHeight: 0);
    for (final child in [_waiting, _content]) {
      child?.layout(inner, parentUsesSize: true);
    }
    final wide = (_content ?? _waiting)?.size.width ?? 0;
    size = constraints.constrain(Size(wide, _room((c) => c.size.height)));
    final content = _content;
    if (content != null && _here.goal > 0.5 && _roomShare >= 1) {
      // Content of no height leaves the wait no room to be seen in.
      final high = content.size.height;
      _kept = high > 0 ? high : null;
    }
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final inner = constraints.copyWith(minHeight: 0);
    final first = _content ?? _waiting;
    return constraints.constrain(
      Size(
        first?.getDryLayout(inner).width ?? 0,
        _room((c) => c.getDryLayout(inner).height),
      ),
    );
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      (_content ?? _waiting)?.getMinIntrinsicWidth(height) ?? 0;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      (_content ?? _waiting)?.getMaxIntrinsicWidth(height) ?? 0;

  @override
  double computeMinIntrinsicHeight(double width) =>
      _room((c) => c.getMinIntrinsicHeight(width));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _room((c) => c.getMaxIntrinsicHeight(width));

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      (_content ?? _waiting)?.getDistanceToActualBaseline(baseline);

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) => (_content ?? _waiting)?.getDryBaseline(
    constraints.copyWith(minHeight: 0),
    baseline,
  );

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in [_content, _waiting]) {
      if (child?.hitTest(result, position: position) ?? false) return true;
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
    final waiting = _waiting;
    final content = _content;
    final cut =
        (waiting?.size.height ?? 0) > size.height ||
        (content?.size.height ?? 0) > size.height;
    if (!cut) {
      _clip.layer = null;
      _paintBoth(context, offset);
      return;
    }
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      _paintBoth,
      oldLayer: _clip.layer,
    );
  }

  void _paintBoth(PaintingContext context, Offset offset) {
    final share = _share;
    // The wait stays whole under the content: two half-covered blocks would
    // let the page through.
    if (_waiting case final waiting? when share < 1 || _content == null) {
      context.paintChild(waiting, offset);
    }
    final content = _content;
    if (content == null || share == 0) {
      _fade.layer = null;
    } else if (share == 1) {
      _fade.layer = null;
      context.paintChild(content, offset);
    } else {
      _fade.layer = context.pushOpacity(
        offset,
        (share * 255).round(),
        (context, offset) => context.paintChild(content, offset),
        oldLayer: _fade.layer,
      );
    }
  }
}
