// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The list a typing box grows into. It lies in the overlay, linked to the box,
// so it covers the page and pushes nothing in it. The two are one shape: the
// list draws its ground down into the corners the box rounds off, whatever
// block the box stands in, and its rows ride up with its upper edge, out from
// behind the box. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;
import 'dart:ui' as ui show Gradient;

import 'package:cloudy_xui/src/block.dart' show CloudySlot;
import 'package:cloudy_xui/src/composer_box.dart';
import 'package:cloudy_xui/src/foot.dart' show CloudyFootBlock;
import 'package:cloudy_xui/src/foundations.dart';
import 'package:cloudy_xui/src/scroll_fade.dart';
import 'package:cloudy_xui/src/slide_pick.dart' show CloudyPulledPanel;
import 'package:cloudy_xui/src/tap_keeper.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/gestures.dart' show TapGestureRecognizer, kTouchSlop;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// The list over its box, and the page beside the two: dim under a list, pale
/// behind an open box that has the person's whole attention. A block the box is
/// a part of stays as it is, whole: it is one with the box.
class CloudyShelf extends StatelessWidget {
  /// Lays [child] out over [box].
  const CloudyShelf({
    required this.pose,
    required this.box,
    required this.block,
    required this.width,
    required this.room,
    required this.ground,
    required this.scrim,
    required this.veil,
    required this.still,
    required this.onClose,
    required this.onBeside,
    required this.onFling,
    required this.scope,
    required this.child,
    super.key,
  });

  /// The numbers of the box.
  final CloudyBoxPose pose;

  /// The box it grows out of.
  final RenderCloudyBox box;

  /// The block the box is a part of; null for a box that is a block itself.
  final CloudyFootBlock? block;

  /// The box's width.
  final double width;

  /// The most height there is over the box.
  final double room;

  /// The box's tone.
  final Color ground;

  /// What lies over the page under a list.
  final Color scrim;

  /// What lies over it while the box is in use; null for a page that stays as
  /// it is.
  final Color? veil;

  /// Whether nothing may travel: it fades where it stands instead.
  final bool still;

  /// Closes it: a tap beside it, a screen reader's dismissal.
  final VoidCallback onClose;

  /// Hears a finger that wants the page under the [veil].
  final VoidCallback onBeside;

  /// Hears a finger let go of it at a speed, in lists a second; out is up.
  final ValueChanged<double> onFling;

  /// The focus inside it.
  final FocusScopeNode scope;

  /// The rows; null while there is no list.
  final Widget? child;

  void _drag(DragUpdateDetails details) {
    final tall = box.shelfTall;
    if (tall == 0 || pose.shelfSeen.goal == 0) return;
    pose.shelf.hold(
      (pose.shelf.value - details.primaryDelta! / tall).clamp(0.0, 1.0),
    );
  }

  void _letGo(DragEndDetails details) {
    if (pose.shelfSeen.goal == 0) return;
    onFling(-(details.primaryVelocity ?? 0) / math.max(1, box.shelfTall));
  }

  @override
  Widget build(BuildContext context) =>
      _ShelfRoom(shelf: this, child: child == null ? null : _list());

  Widget _list() => FocusScope(
    node: scope,
    child: Semantics(
      container: true,
      explicitChildNodes: true,
      onDismiss: onClose,
      child: Material(
        type: MaterialType.transparency,
        // The box may be a part of a block: the list is none.
        child: CloudySlot.none(
          child: CloudyGround(
            tone: CloudyTone.plain,
            // A list that fits is pulled down by a quick finger; a longer one
            // scrolls under it. One that rests on a row slides to another.
            child: GestureDetector(
              excludeFromSemantics: true,
              onVerticalDragUpdate: _drag,
              onVerticalDragEnd: _letGo,
              child: CloudyScrollFade(
                axis: Axis.vertical,
                child: SingleChildScrollView(
                  primary: false,
                  // The box brings the space under the last row.
                  padding: const EdgeInsets.fromLTRB(
                    CloudySpace.nested,
                    CloudySpace.nested,
                    CloudySpace.nested,
                    0,
                  ),
                  child: CloudyPulledPanel(child: child!),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _ShelfRoom extends SingleChildRenderObjectWidget {
  const _ShelfRoom({required this.shelf, required super.child});

  final CloudyShelf shelf;

  @override
  _RenderShelfRoom createRenderObject(BuildContext context) =>
      _RenderShelfRoom(shelf);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderShelfRoom renderObject,
  ) => renderObject.take(shelf);
}

/// Its corner is the upper left corner of the box.
class _RenderShelfRoom extends RenderProxyBox {
  _RenderShelfRoom(this._shelf);

  CloudyShelf _shelf;

  late final TapGestureRecognizer _beside = TapGestureRecognizer(
    debugOwner: this,
  )..onTap = () => _shelf.onClose();

  // A tap on the pale page only closes the box: what lies there gets none. A
  // finger that goes on to scroll has the page, and closes the box too.
  late final CloudyTapKeeper _keeper = CloudyTapKeeper(
    watch: (_) => () {
      _shelf.onBeside();
      return true;
    },
    debugOwner: this,
  );
  final Map<int, Offset> _landed = {};

  void take(CloudyShelf shelf) {
    final old = _shelf;
    _shelf = shelf;
    if (attached && !identical(old.block, shelf.block)) {
      old.block?.unfollow(markNeedsPaint);
      shelf.block?.follow(markNeedsPaint);
      markNeedsPaint();
    }
    if (old.width != shelf.width || old.room != shelf.room) markNeedsLayout();
    if (old.ground != shelf.ground ||
        old.scrim != shelf.scrim ||
        old.veil != shelf.veil ||
        old.still != shelf.still) {
      markNeedsPaint();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _shelf.pose.shelf.addListener(markNeedsPaint);
    _shelf.pose.shelfSeen.addListener(_look);
    _shelf.pose.used.addListener(_veiled);
    _shelf.box.shelfFollows = markNeedsPaint;
    _shelf.block?.follow(markNeedsPaint);
  }

  @override
  void detach() {
    _shelf.pose.shelf.removeListener(markNeedsPaint);
    _shelf.pose.shelfSeen.removeListener(_look);
    _shelf.pose.used.removeListener(_veiled);
    _shelf.box.shelfFollows = null;
    _shelf.block?.unfollow(markNeedsPaint);
    super.detach();
  }

  void _veiled() {
    if (_shelf.veil != null) markNeedsPaint();
  }

  bool get _pale => _shelf.veil != null && _shelf.pose.uses;

  bool get _leaves => _shelf.pose.shelfSeen.goal == 0;

  // Whether a screen reader finds the rows. It turns only together with the
  // mark that has the tree read again.
  late bool _spoken = !_leaves;

  void _look() {
    markNeedsPaint();
    if (_spoken != _leaves) return;
    _spoken = !_leaves;
    markNeedsSemanticsUpdate();
  }

  final LayerHandle<ClipRectLayer> _edge = LayerHandle<ClipRectLayer>();
  final LayerHandle<ClipRRectLayer> _clip = LayerHandle<ClipRRectLayer>();
  final LayerHandle<OpacityLayer> _fade = LayerHandle<OpacityLayer>();

  @override
  void dispose() {
    _beside.dispose();
    _keeper.dispose();
    _edge.layer = null;
    _clip.layer = null;
    _fade.layer = null;
    super.dispose();
  }

  @override
  void performLayout() {
    size = constraints.biggest;
    child?.layout(
      BoxConstraints(
        minWidth: _shelf.width,
        maxWidth: _shelf.width,
        maxHeight: math.max(0, _shelf.room),
      ),
      parentUsesSize: true,
    );
    _shelf.box.shelfTall = child?.size.height ?? 0;
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  double get _out => _shelf.box.shelfTall * _shelf.pose.shelf.value;

  Rect get _panel => Rect.fromLTRB(0, -_out, _shelf.width, 0);

  // What nothing is laid over: the box, with all of the block it is a part of.
  RRect get _free =>
      _shelf.block?.outlineFrom(_shelf.box) ??
      CloudyRadii.allBlock.toRRect(Offset.zero & _shelf.box.size);

  // The rows hang on the upper edge.
  Offset get _at => _panel.topLeft;

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.translateByDouble(_at.dx, _at.dy, 0, 1);

  // Farther than any screen reaches from the box.
  static const double _far = 10000;

  // Over how many pixels a row comes out from behind the box.
  static const double _behind = 16;

  @override
  void paint(PaintingContext context, Offset offset) {
    final free = _free;
    void lay(Color colour, double share) {
      if (share <= 0) return;
      context.canvas.drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(Rect.fromCircle(center: offset, radius: _far))
          ..addRRect(free.shift(offset)),
        Paint()..color = colour.withValues(alpha: colour.a * share),
      );
    }

    if (_shelf.veil case final veil?) {
      lay(veil, _shelf.pose.used.value.clamp(0.0, 1.0));
    }
    final seen = _shelf.pose.shelfSeen.value.clamp(0.0, 1.0);
    lay(_shelf.scrim, seen);
    if (_out <= 0 || (_shelf.still && seen == 0)) {
      _edge.layer = null;
      _clip.layer = null;
      _fade.layer = null;
      return;
    }
    if (!_shelf.still || seen == 1) {
      _fade.layer = null;
      return _paintPanel(context, offset);
    }
    _fade.layer = context.pushOpacity(
      offset,
      (seen * 255).round(),
      _paintPanel,
      oldLayer: _fade.layer,
    );
  }

  void _paintPanel(PaintingContext context, Offset offset) {
    final panel = _panel;
    final box = _shelf.box.size;
    final paint = Paint()..color = _shelf.ground;
    // The one shape of both, less what the box draws itself. It laps over the
    // box's edge by a pixel, so no line shows where they meet. Over parts that
    // stand on the box it has the block's corners, until it is taller.
    final whole = CloudyRadii.allBlock.toRRect(
      Rect.fromLTRB(0, math.min(panel.top, _free.top), box.width, box.height),
    );
    final own = CloudyRadii.allBlock.toRRect(Offset.zero & box).deflate(1);
    context.canvas
      ..save()
      ..clipRect(
        Rect.fromLTRB(0, panel.top, box.width, box.height / 2).shift(offset),
      )
      ..drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRRect(whole.shift(offset))
          ..addRRect(own.shift(offset)),
        paint,
      )
      ..restore();
    // The rows lie inside that shape and end where the box begins, which may be
    // half way down its corners.
    _edge.layer = context.pushClipRect(
      needsCompositing,
      offset,
      panel,
      (context, offset) => _clip.layer = context.pushClipRRect(
        needsCompositing,
        offset,
        whole.outerRect,
        whole,
        _paintRows,
        oldLayer: _clip.layer,
      ),
      oldLayer: _edge.layer,
    );
  }

  void _paintRows(PaintingContext context, Offset offset) {
    context.paintChild(child!, offset + _at);
    final hidden = ((_shelf.box.shelfTall - _out) / _behind).clamp(0.0, 1.0);
    if (hidden == 0) return;
    final edge = Rect.fromLTRB(0, -_behind, _panel.right, 0).shift(offset);
    context.canvas.drawRect(
      edge,
      Paint()
        ..shader = ui.Gradient.linear(edge.topLeft, edge.bottomLeft, [
          _shelf.ground.withValues(alpha: 0),
          _shelf.ground.withValues(alpha: _shelf.ground.a * hidden),
        ]),
    );
  }

  @override
  Rect describeApproximatePaintClip(RenderObject child) => _panel;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (_panel.contains(position)) {
      // On its way out nothing in it is picked any more.
      if (!_leaves &&
          result.addWithPaintOffset(
            offset: _at,
            position: position,
            hitTest: (result, at) => child!.hitTest(result, position: at),
          )) {
        return true;
      }
      result.add(BoxHitTestEntry(this, position));
      return true;
    }
    // The box itself goes on working under an open list.
    if ((Offset.zero & _shelf.box.size).contains(position)) return false;
    // On its way out it holds no finger back.
    if (_leaves && !_pale) return false;
    result.add(BoxHitTestEntry(this, position));
    return !_leaves;
  }

  @override
  void handleEvent(PointerEvent event, BoxHitTestEntry entry) {
    switch (event) {
      case PointerDownEvent() when _panel.contains(entry.localPosition):
        break;
      case PointerDownEvent() when !_leaves:
        _beside.addPointer(event);
      // The tabs under the box are as bright as it is, so they work: the box
      // shuts, and the tap is theirs.
      case PointerDownEvent() when _free.contains(entry.localPosition):
        _shelf.onBeside();
      case PointerDownEvent():
        _landed[event.pointer] = event.position;
        _keeper.addPointer(event);
      case PointerMoveEvent()
          when switch (_landed[event.pointer]) {
            final from? => (event.position - from).distance > kTouchSlop,
            null => false,
          }:
        _landed.remove(event.pointer);
        _shelf.onBeside();
      case PointerUpEvent() || PointerCancelEvent():
        _landed.remove(event.pointer);
      default:
        break;
    }
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (child case final child? when _spoken) visitor(child);
  }
}
