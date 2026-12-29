// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The block: a group on one tone, its rows parted by a cut to the ground.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/keeper.dart' show CloudyRests;
import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/pressable.dart' show CloudyOwnRow;
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Things that belong together, on one tone with round corners, parted by a
/// 2px cut to what lies under the block. It wears no line and no shadow: the
/// tone holds it together, and the space round it keeps it apart.
///
/// Each child is a row: a `CloudyRow`, a `CloudyBlockRow`, a widget that builds
/// one. Anything else, a text, a picture, a slider, stands in it as in a
/// `CloudyBlockRow`, on the block's ground and with a row's room round it; a
/// [Padding] of your own takes that room's place.
///
/// ```dart
/// CloudyBlock(
///   children: [
///     const Text('What runs on the server now.'),
///     for (final s in running) SessionRow(s),
///   ],
/// )
/// ```
///
/// Straight in another block it is a nested one, its corners smaller and its
/// tone a step off the outer block's.
///
/// A list of things that need no attention stands on the page with no block:
/// the same rows, straight in the list.
class CloudyBlock extends StatelessWidget implements CloudyOwnBlock {
  /// A block of [children], top to bottom.
  const CloudyBlock({required this.children, super.key, this.tone});

  /// What the block says; null is the tone it lies on, plain on the page.
  final CloudyTone? tone;

  /// Its rows, and whatever stands between them.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final ground = CloudyGround.maybeOf(context);
    return CloudyOpaqueGround(
      kind: CloudyGroundKind.card,
      child: CloudyRows(
        children: [
          for (final (i, child) in children.indexed)
            CloudySlot(
              // The child's own key, so a row keeps its state when the rows
              // change places.
              key: child.key == null ? null : ValueKey<Key>(child.key!),
              tone: tone ?? ground?.tone ?? CloudyTone.plain,
              nested: ground != null,
              first: i == 0,
              last: i == children.length - 1,
              child: CloudyPlace(child: child),
            ),
        ],
      ),
    );
  }
}

/// Rows under each other, parted by a cut that is never taller than the rows it
/// parts: one that folds away takes its cut with it.
/// Internal: a block and a group stack their rows by it.
class CloudyRows extends MultiChildRenderObjectWidget {
  /// Stacks [children].
  const CloudyRows({required super.children, super.key});

  @override
  RenderBox createRenderObject(BuildContext context) => _RenderRows();
}

class _RowsData extends ContainerBoxParentData<RenderBox>;

class _RenderRows extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _RowsData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _RowsData>
    implements CloudyRests {
  @override
  double restsAt(double Function(RenderBox child) of) => _stack(of);

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _RowsData) child.parentData = _RowsData();
  }

  double _stack(
    double Function(RenderBox row) heightOf, [
    void Function(RenderBox row, double top)? put,
  ]) {
    var bottom = 0.0;
    for (var row = firstChild; row != null; row = childAfter(row)) {
      final height = heightOf(row);
      final top = bottom + math.min(CloudySpace.cut, math.min(bottom, height));
      put?.call(row, top);
      bottom = top + height;
    }
    return bottom;
  }

  static BoxConstraints _row(BoxConstraints constraints) =>
      constraints.hasBoundedWidth
      ? BoxConstraints.tightFor(width: constraints.maxWidth)
      : const BoxConstraints();

  @override
  void performLayout() {
    final inner = _row(constraints);
    var width = 0.0;
    final height = _stack((row) {
      row.layout(inner, parentUsesSize: true);
      width = math.max(width, row.size.width);
      return row.size.height;
    }, (row, top) => (row.parentData! as _RowsData).offset = Offset(0, top));
    size = constraints.constrain(Size(width, height));
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final inner = _row(constraints);
    var width = 0.0;
    final height = _stack((row) {
      final size = row.getDryLayout(inner);
      width = math.max(width, size.width);
      return size.height;
    });
    return constraints.constrain(Size(width, height));
  }

  double _widest(double Function(RenderBox row) of) =>
      getChildrenAsList().map(of).fold(0, math.max);

  @override
  double computeMinIntrinsicWidth(double height) =>
      _widest((row) => row.getMinIntrinsicWidth(double.infinity));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _widest((row) => row.getMaxIntrinsicWidth(double.infinity));

  @override
  double computeMinIntrinsicHeight(double width) =>
      _stack((row) => row.getMinIntrinsicHeight(width));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _stack((row) => row.getMaxIntrinsicHeight(width));

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToFirstActualBaseline(baseline);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}

/// What stands on a ground of its own, corners included: straight in a block it
/// is no row, and keeps [CloudySpace.nested] to the block's edge. Internal.
abstract interface class CloudyOwnBlock implements Widget;

/// What a place shows of its block. Internal.
typedef CloudyShare = ({Color fill, BorderRadius corners});

/// All that is in a [CloudySlot] with a child of the app's: where nothing in
/// the child draws the slot's share of the block, as a row does, this draws it
/// and gives the child a row's room. Internal.
class CloudyPlace extends StatefulWidget {
  /// Puts [child] in the slot straight round it.
  const CloudyPlace({required this.child, super.key});

  /// What the app put there.
  final Widget child;

  /// Whether the part at [context] is all there is in a place, which it then
  /// has to draw.
  static bool filledBy(BuildContext context) {
    var fills = false;
    context.visitAncestorElements((element) {
      fills = element.widget is _Share;
      return !fills && element is ComponentElement;
    });
    if (fills) CloudySlot.maybeOf(context, draws: true);
    return fills;
  }

  @override
  State<CloudyPlace> createState() => _CloudyPlaceState();
}

class _CloudyPlaceState extends State<CloudyPlace>
    with SingleTickerProviderStateMixin {
  @override
  Widget build(BuildContext context) {
    final slot = CloudySlot.maybeOf(context)!;
    return CloudyGround(
      tone: slot.tone,
      nested: slot.nested,
      child: _Share(vsync: this, child: widget.child),
    );
  }
}

class _Share extends SingleChildRenderObjectWidget {
  const _Share({required this.vsync, required super.child});

  final TickerProvider vsync;

  @override
  _RenderShare createRenderObject(BuildContext context) {
    final slot =
        context.getElementForInheritedWidgetOfExactType<CloudySlot>()!
            as _SlotElement;
    return slot.share = _RenderShare(slot, context as Element, vsync)
      ..take(context);
  }

  @override
  void updateRenderObject(BuildContext context, _RenderShare renderObject) =>
      renderObject.take(context);
}

/// What lies in a row has the width it asks for. One that asks for none, as a
/// drawing that was given a height alone, would not be seen. Internal.
mixin CloudyLaysDrawings on RenderObject {
  /// Gives [child], laid out in [inner], the whole width of that where it asks
  /// for none itself, and says whether it did.
  @protected
  bool fillRow(RenderBox child, BoxConstraints inner) {
    if (inner.hasTightWidth || !inner.hasBoundedWidth) return false;
    var asks = true;
    // It is read deep in the child, which is laid out by now.
    invokeLayoutCallback<BoxConstraints>((_) => asks = _asks(child));
    if (asks) return false;
    child.layout(inner.tighten(width: inner.maxWidth), parentUsesSize: true);
    return true;
  }

  static bool _asks(RenderBox box) {
    if (box is RenderConstrainedBox &&
        box.additionalConstraints.hasBoundedWidth) {
      return true;
    }
    final inside = <RenderObject>[];
    box.visitChildren(inside.add);
    if (inside.isEmpty) return box.size.width > 0 || box.size.height == 0;
    final only = inside.length == 1 ? inside.single : null;
    if (only is! RenderBox || !only.hasSize) return true;
    final room = box is RenderPadding
        ? box.padding.resolve(TextDirection.ltr).horizontal
        : 0;
    return (box.size.width - room - only.size.width).abs() > 0.01 ||
        _asks(only);
  }
}

class _RenderShare extends RenderShiftedBox
    with CloudyLaysDrawings
    implements CloudyRests {
  _RenderShare(this._slot, this._place, this._vsync) : super(null);

  final _SlotElement _slot;
  final Element _place;
  final TickerProvider _vsync;

  CloudyPalette? _palette;
  late CloudyShare _ground;
  late CloudyShare _before;
  TextDirection _direction = TextDirection.ltr;

  // Made when the ground first changes: a place at rest holds no clock.
  CloudyGlide? _over;

  void take(BuildContext context) {
    final palette = CloudyTokens.of(context).palette;
    final ground = CloudySlot.maybeOf(context)!.share(palette);
    final direction = Directionality.of(context);
    if (direction != _direction) markNeedsLayout();
    _direction = direction;
    if (identical(palette, _palette)) {
      if (ground == _ground) return;
      _before = _now;
      (_over ??= CloudyGlide(vsync: _vsync)..addListener(markNeedsPaint))
        ..hold(0)
        ..go(context, 1, moves: false);
    }
    // Another theme crosses over by itself.
    _palette = palette;
    _ground = ground;
    markNeedsPaint();
  }

  CloudyShare get _now {
    final way = _over?.value.clamp(0.0, 1.0) ?? 1.0;
    if (way == 1) return _ground;
    return (
      fill: cloudyOklabLerp(
        _before.fill,
        _ground.fill,
        way,
        _palette!.declared,
      ),
      corners: BorderRadius.lerp(_before.corners, _ground.corners, way)!,
    );
  }

  @override
  void dispose() {
    _over?.dispose();
    super.dispose();
  }

  bool _laying = false;

  // Whether the last layout left the room to the child.
  bool _roomless = false;

  /// Something in the child has begun to draw the share, or nothing does any
  /// more; [late] in the middle of a layout, where a builder builds.
  void turned({required bool late}) {
    markNeedsPaint();
    if (_laying) return;
    if (!late) return markNeedsLayout();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (attached) markNeedsLayout();
    });
  }

  /// The room round the child: none where it draws the share, a row's round
  /// anything else but a [Padding], which is a room of the child's own.
  ({EdgeInsets room, double least}) _roomOf(Element place) {
    var room = (room: CloudyOwnRow.padding, least: CloudyControls.row);
    place.visitChildren((child) {
      room = switch (child.widget) {
        CloudyOwnBlock() => (
          room: const EdgeInsets.all(CloudySpace.nested),
          least: 0,
        ),
        Padding() => (room: EdgeInsets.zero, least: CloudyControls.row),
        _ when child is ComponentElement => _roomOf(child),
        _ => room,
      };
    });
    return room;
  }

  /// How high the place is round a child of [height]. One that shuts to
  /// nothing takes the room along.
  double _high(({EdgeInsets room, double least}) of, double height) =>
      height == 0
      ? 0
      : math.max(of.least, height + 2 * math.min(of.room.top, height));

  (Size, Offset) _lay(
    BoxConstraints constraints,
    Size Function(BoxConstraints inner) child,
  ) {
    if (_slot.drawn) return (child(constraints), Offset.zero);
    final of = _roomOf(_place);
    final EdgeInsets(:left, :horizontal) = of.room;
    final inner = constraints.deflate(EdgeInsets.only(left: horizontal));
    final its = child(of.least == 0 ? inner : inner.loosen());
    final size = constraints.constrain(
      Size(
        constraints.hasBoundedWidth
            ? constraints.maxWidth
            : its.width + horizontal,
        _high(of, its.height),
      ),
    );
    final spare = size.width - horizontal - its.width;
    return (
      size,
      Offset(
        left + (_direction == TextDirection.rtl ? spare : 0),
        (size.height - its.height) / 2,
      ),
    );
  }

  @override
  void performLayout() {
    final child = this.child!;
    Size lay(BoxConstraints inner) {
      child.layout(inner, parentUsesSize: true);
      fillRow(child, inner);
      return child.size;
    }

    _laying = true;
    final drawn = _slot.drawn;
    var (size, at) = _lay(constraints, lay);
    // A builder in the child builds only now.
    if (_slot.drawn != drawn) (size, at) = _lay(constraints, lay);
    _laying = false;
    _roomless = _slot.drawn;
    this.size = size;
    (child.parentData! as BoxParentData).offset = at;
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _lay(constraints, child!.getDryLayout).$1;

  @override
  double restsAt(double Function(RenderBox child) of) {
    final height = of(child!);
    return _slot.drawn ? height : _high(_roomOf(_place), height);
  }

  double get _beside => _slot.drawn ? 0 : _roomOf(_place).room.horizontal;

  @override
  double computeMinIntrinsicWidth(double height) =>
      super.computeMinIntrinsicWidth(height) + _beside;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      super.computeMaxIntrinsicWidth(height) + _beside;

  @override
  double computeMinIntrinsicHeight(double width) =>
      restsAt((child) => child.getMinIntrinsicHeight(width - _beside));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      restsAt((child) => child.getMaxIntrinsicHeight(width - _beside));

  @override
  bool hitTestSelf(Offset position) =>
      _paints && _ground.corners.toRRect(Offset.zero & size).contains(position);

  // One that is about to lose its room keeps its ground as long.
  bool get _paints => size.height > 0 && !(_roomless && _slot.drawn);

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_paints) {
      final (:fill, :corners) = _now;
      context.canvas.drawRRect(
        corners.toRRect(offset & size),
        Paint()..color = fill,
      );
    }
    super.paint(context, offset);
  }
}

/// One place in a block: the tone, and which corners are the block's own.
/// Internal: `CloudyBlockRow` reads it, but nothing that opens out of a row.
class CloudySlot extends InheritedWidget {
  /// Puts [child] in a place of a block.
  const CloudySlot({
    required CloudyTone this.tone,
    required this.nested,
    required this.first,
    required this.last,
    required super.child,
    super.key,
    this.inTray = false,
  });

  /// No tone of its own. A run on the page still has a first and last row.
  const CloudySlot.none({
    required super.child,
    super.key,
    this.first = true,
    this.last = true,
  }) : tone = null,
       nested = false,
       inTray = false;

  /// The block's tone; null for no place.
  final CloudyTone? tone;

  /// Whether the block lies inside another.
  final bool nested;

  /// Whether no row stands above it.
  final bool first;

  /// Whether no row stands under it.
  final bool last;

  /// Whether the block lies in a tray sunk into the page: it has the corners
  /// of a nested block and the tones of one on the page.
  final bool inTray;

  /// The aspect of a part that draws the ground of its place itself.
  static const Object draws = Object();

  /// The place at [context]; null outside a block, and inside a row. A part
  /// that [draws] its ground says so.
  static CloudySlot? maybeOf(BuildContext context, {bool draws = false}) {
    final slot = context.dependOnInheritedWidgetOfExactType<CloudySlot>(
      aspect: draws ? CloudySlot.draws : null,
    );
    return slot?.tone == null ? null : slot;
  }

  /// The same place of a block, with [child] in it.
  CloudySlot holding(Widget child) => CloudySlot(
    tone: tone!,
    nested: nested,
    first: first,
    last: last,
    inTray: inTray,
    child: child,
  );

  /// What the place shows of its block, which there has to be one of.
  CloudyShare share(CloudyPalette p) {
    final round = nested || inTray
        ? CloudyRadii.allNested
        : CloudyRadii.allBlock;
    return (
      fill: CloudyToneFills.of(tone!, p, nested: nested).rest,
      corners: BorderRadius.vertical(
        top: first ? round.topLeft : Radius.zero,
        bottom: last ? round.bottomLeft : Radius.zero,
      ),
    );
  }

  @override
  InheritedElement createElement() => _SlotElement(this);

  @override
  bool updateShouldNotify(CloudySlot oldWidget) =>
      tone != oldWidget.tone ||
      nested != oldWidget.nested ||
      first != oldWidget.first ||
      last != oldWidget.last ||
      inTray != oldWidget.inTray;
}

class _SlotElement extends InheritedElement {
  _SlotElement(CloudySlot super.widget);

  _RenderShare? share;

  final Set<Element> _drawing = {};

  /// Whether something draws the ground of the place.
  bool get drawn => _drawing.isNotEmpty;

  @override
  void updateDependencies(Element dependent, Object? aspect) {
    super.updateDependencies(dependent, aspect);
    if (aspect != CloudySlot.draws) return;
    if (_drawing.add(dependent) && _drawing.length == 1) _turned(dependent);
  }

  @override
  void removeDependent(Element dependent) {
    super.removeDependent(dependent);
    if (_drawing.remove(dependent) && !drawn) _turned(dependent);
  }

  void _turned(Element by) => share?.turned(late: by.buildScope != buildScope);
}
