// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The rows an app lists by hand in a CloudyPanelRoute, as the rows of a menu:
// one light goes from row to row, one finger slides over all of them, and their
// words and drawings stand in a menu's columns.
//
// Nobody counts these rows. Each joins the panel's list as it enters the tree
// and leaves with it, and the light knows no places: it lies on a row, and what
// is left of the way from where it was before is a distance that runs out. So a
// row may come, go or move under it, and stand anywhere in the panel.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/block.dart' show CloudySlot;
import 'package:cloudy_xui/src/entry.dart' show CloudyEntry;
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/opening.dart'
    show CloudyOpener, CloudyOpenerScope;
import 'package:cloudy_xui/src/slide_pick.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/toggle.dart' show RenderCloudyToggleTrack;
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// What a row tells the panel it is listed in: what it stands for, so that a
/// finger never picks what has come into its place since; whether it has a
/// second line, null to go by its height; whether a drawing stands before its
/// words. Internal.
typedef CloudyListed = ({Object? what, bool? noted, bool leads});

/// The content of a panel, with whatever rows stand in it. Internal.
class CloudyPanelRows extends StatefulWidget {
  /// Lists the rows anywhere in [child].
  const CloudyPanelRows({required this.child, super.key});

  /// The panel's content.
  final Widget child;

  /// The list a row at [context] is one of; null outside a panel, in a part
  /// that has rows of its own, and beside something else on one line.
  static CloudyPanelRowsState? around(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_Scope>();
    if (scope == null) return null;
    var listed = true;
    context.visitAncestorElements((element) {
      final widget = element.widget;
      listed = switch (widget) {
        Flex(direction: Axis.horizontal, :final children) =>
          children.length < 2,
        CloudySlot(:final tone) => tone == null,
        CloudyGround() || CloudyOpenerScope() => false,
        Wrap() || Table() || SliverGrid() => false,
        _ => true,
      };
      return listed && !identical(widget, scope);
    });
    return listed ? scope.list : null;
  }

  /// Sets what is written in a row that is not pressed under the words of the
  /// rows that are, in a panel that has some; anywhere else it stays where it
  /// is. [leads] as in [CloudyListed].
  static Widget beside(
    BuildContext context, {
    required bool leads,
    required Widget child,
  }) => switch (around(context)) {
    null => child,
    final list => CloudyPanelRoom._beside(list, leads: leads, child: child),
  };

  /// Whether the press that runs now ends a slide that was felt to come to its
  /// row, which is not felt again.
  static bool get felt => _felt ?? false;

  /// Whether the press that runs now is that of a finger letting go of a row.
  static bool get picking => _felt != null;
  static bool? _felt;

  @override
  State<CloudyPanelRows> createState() => CloudyPanelRowsState();
}

class _Scope extends InheritedWidget {
  const _Scope({required this.list, required super.child});

  final CloudyPanelRowsState list;

  @override
  bool updateShouldNotify(_Scope oldWidget) => false;
}

/// Holds the light of a panel's rows. Internal.
class CloudyPanelRowsState extends State<CloudyPanelRows>
    with TickerProviderStateMixin {
  final Set<RenderCloudyPanelRow> _rows = {};
  final Set<_RenderRoom> _rooms = {};
  final GlobalKey _box = GlobalKey(debugLabel: 'CloudyPanelRows');

  // Another one whenever a row comes, goes or stands for something else.
  Object _round = Object();

  RenderCloudyPanelRow? _finger;
  RenderCloudyPanelRow? _mouse;

  // The row the light lies on, or lay on last.
  RenderCloudyPanelRow? _at;

  // How far each edge of the light still is from that row's, in rows: counted
  // in pixels it would rest later than the light of a menu.
  late final List<CloudyGlide> _left = [
    for (var i = 0; i < 4; i++) CloudyGlide(vsync: this),
  ];
  late final CloudyGlide _there = CloudyGlide(vsync: this);
  late final Listenable _light = Listenable.merge([..._left, _there]);

  _RenderRows? get _render =>
      _box.currentContext?.findRenderObject() as _RenderRows?;

  @override
  void dispose() {
    for (final edge in _left) {
      edge.dispose();
    }
    _there.dispose();
    super.dispose();
  }

  // The one row that is picked at rest: the light is its ground.
  RenderCloudyPanelRow? get _home {
    final picked = _rows.where((row) => row._row.picked);
    return picked.length == 1 ? picked.single : null;
  }

  void _join(RenderCloudyPanelRow row) {
    _rows.add(row);
    // Its ground is there from its first picture on.
    if (_at == null && identical(_home, row)) {
      _at = row;
      _there.hold(1);
    }
    _changed();
  }

  void _leave(RenderCloudyPanelRow row) {
    _rows.remove(row);
    if (identical(_mouse, row)) _mouse = null;
    if (identical(_at, row)) {
      _at = null;
      _there.hold(0);
    }
    _changed();
  }

  // What lies under a finger may be another row by now: it picks none.
  void _changed() {
    _round = Object();
    _finger = null;
    _goOn();
  }

  // Rows come and go while the tree is built or laid out, when none can be
  // measured.
  void _goOn() => cloudyOutOfBuild(() {
    if (mounted) _go();
  });

  void _over(
    RenderCloudyPanelRow row, {
    required bool over,
    required bool touch,
  }) {
    final was = touch ? _finger : _mouse;
    if (!mounted || identical(was, row) == over) return;
    final now = over ? row : null;
    setState(() => touch ? _finger = now : _mouse = now);
  }

  // Sends the light to the row it belongs to now. A light that is not there
  // travels nowhere: it comes up in its place.
  void _go() {
    final box = _render;
    if (box == null || !box.attached) return;
    final to = _finger ?? _mouse ?? _home;
    if (to == null) {
      if (_there.goal != 0) _there.go(context, 0, moves: false);
      return;
    }
    if (!identical(to, _at)) {
      final before = box.light;
      final now = box._placeOf(to);
      _at = to;
      final way = before == null || now == null
          ? const [0.0, 0.0, 0.0, 0.0]
          : [
              before.left - now.left,
              before.top - now.top,
              before.right - now.right,
              before.bottom - now.bottom,
            ];
      for (final (i, edge) in _left.indexed) {
        final speed = before == null ? 0.0 : edge.speed;
        edge
          ..hold(way[i] / CloudyControls.row)
          ..go(context, 0, speed: speed);
      }
    }
    if (_there.goal != 1) _there.go(context, 1, moves: false);
  }

  // The rows whose words leave the column of a neighbour's drawing free; null
  // until it is asked for.
  Set<_RenderRoom>? _shifted;

  // Whether some row has a menu row's room: what the others say stands under
  // its words.
  bool get _hasColumn =>
      _rooms.any((room) => room._room._pressed && room._room.padding == null);

  double _columnOf(_RenderRoom room) => (_shifted ??= _shifts()).contains(room)
      ? CloudyEntry.drawing + CloudySpace.inset
      : 0;

  // Rows are neighbours while nothing but room lies between them.
  Set<_RenderRoom> _shifts() {
    final shifted = <_RenderRoom>{};
    final run = <_RenderRoom>[];
    void cut() {
      if (run.any((room) => room._listed.leads)) {
        shifted.addAll(run.where((room) => room._shifts));
      }
      run.clear();
    }

    void look(RenderObject object) {
      if (object is _RenderRoom) return run.add(object);
      var holds = false;
      object.visitChildren((child) {
        holds = true;
        look(child);
      });
      if (!holds && object is! RenderConstrainedBox) cut();
    }

    _render?.visitChildren(look);
    cut();
    return shifted;
  }

  // [late] for a room that comes or goes while something is laid out, when no
  // other box may be asked to be.
  void _roomsChanged({required bool late}) {
    _shifted = null;
    if (late) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _layRooms());
    } else {
      _layRooms();
    }
  }

  void _layRooms() {
    for (final room in _rooms) {
      room.markNeedsLayout();
    }
  }

  // Something else may have come or gone between two rows.
  void _lookAgain() {
    final before = _shifted;
    if (before == null || setEquals(before, _shifts())) return;
    _roomsChanged(late: true);
  }

  @override
  Widget build(BuildContext context) {
    _go();
    return _Scope(
      list: this,
      child: CloudySlideList(
        rows: () => _round,
        list: this,
        child: _Rows(
          key: _box,
          list: this,
          fill: CloudyToneFills.of(
            CloudyTone.chosen,
            CloudyTokens.of(context).palette,
            nested: false,
          ).rest,
          child: widget.child,
        ),
      ),
    );
  }
}

class _Rows extends SingleChildRenderObjectWidget {
  const _Rows({
    required this.list,
    required this.fill,
    required super.child,
    super.key,
  });

  final CloudyPanelRowsState list;
  final Color fill;

  @override
  _RenderRows createRenderObject(BuildContext context) =>
      _RenderRows(list, fill);

  @override
  void updateRenderObject(BuildContext context, _RenderRows renderObject) =>
      renderObject.fill = fill;
}

class _RenderRows extends RenderProxyBox {
  _RenderRows(this._list, this._fill);

  final CloudyPanelRowsState _list;

  Color _fill;

  /// The light's colour.
  Color get fill => _fill;
  set fill(Color value) {
    if (value == _fill) return;
    _fill = value;
    markNeedsPaint();
  }

  /// That colour as far as the light is there now.
  Color get fillNow =>
      _fill.withValues(alpha: _fill.a * _list._there.value.clamp(0.0, 1.0));

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _list._light.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _list._light.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void performLayout() {
    _list._lookAgain();
    super.performLayout();
  }

  Rect? _placeOf(RenderCloudyPanelRow row) => row.attached && row.hasSize
      ? MatrixUtils.transformRect(row.getTransformTo(this), row.light)
      : null;

  /// The light's box as it stands now; null while there is none.
  Rect? get light {
    final row = _list._at;
    if (row == null || _list._there.value <= 0) return null;
    final place = _placeOf(row);
    if (place == null) return null;
    final [left, top, right, bottom] = [
      for (final edge in _list._left) edge.value * CloudyControls.row,
    ];
    return Rect.fromLTRB(
      place.left + left,
      place.top + top,
      place.right + right,
      place.bottom + bottom,
    );
  }

  // What a list inside the panel shows of the row; null for all of it.
  Rect? get _seen {
    Rect? seen;
    RenderObject? part = _list._at;
    while (part != null && !identical(part, this)) {
      final above = part.parent;
      if (above?.describeApproximatePaintClip(part) case final cut?) {
        final here = MatrixUtils.transformRect(
          above!.getTransformTo(this),
          cut,
        );
        seen = seen?.intersect(here) ?? here;
      }
      part = above;
    }
    return seen;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (light case final light?) {
      final canvas = context.canvas;
      final seen = _seen;
      if (seen != null) {
        canvas
          ..save()
          ..clipRect(seen.shift(offset));
      }
      canvas.drawRRect(
        CloudyRadii.allNested.toRRect(light.shift(offset)),
        Paint()..color = fillNow,
      );
      if (seen != null) canvas.restore();
    }
    super.paint(context, offset);
  }
}

/// One of the rows: it takes the light of [list] and a finger that slides over
/// them. Internal.
class CloudyPanelRow extends SingleChildRenderObjectWidget {
  /// Lists what [opener] presses.
  const CloudyPanelRow({
    required this.list,
    required this.opener,
    required this.listed,
    required this.live,
    required this.wide,
    required this.picked,
    required super.child,
    super.key,
  });

  /// The list it is one of.
  final CloudyPanelRowsState list;

  /// The part that is pressed.
  final CloudyOpener opener;

  /// What it tells the list.
  final CloudyListed listed;

  /// Whether it can be pressed now.
  final bool live;

  /// Whether it is one only while the panel gives it its whole width.
  final bool wide;

  /// Whether it is the picked one of them.
  final bool picked;

  /// How far inside a row the light lies: as high as a button round one line,
  /// and with less air round two.
  static EdgeInsets insetOf({required bool noted}) => EdgeInsets.symmetric(
    horizontal: CloudySpace.loose / 2,
    vertical: noted ? CloudySpace.loose / 2 : CloudySpace.loose,
  );

  // Half way from one line to two, in what is written in a row.
  static double _twoLines(BuildContext context) {
    const row = CloudyType.row;
    return MediaQuery.textScalerOf(context).scale(row.fontSize!) *
        row.height! *
        1.5;
  }

  @override
  RenderCloudyPanelRow createRenderObject(BuildContext context) =>
      RenderCloudyPanelRow._(this, _twoLines(context), context);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyPanelRow renderObject,
  ) => renderObject._take(this, _twoLines(context));
}

/// The box behind a [CloudyPanelRow]. Internal.
class RenderCloudyPanelRow extends RenderCloudySlideRow
    implements MouseTrackerAnnotation {
  RenderCloudyPanelRow._(this._row, this._twoLines, this._context)
    : list = _row.list;

  // Inside whatever opens the row's menu; the part's own may stand round that.
  final BuildContext _context;

  @override
  final CloudyPanelRowsState list;

  CloudyPanelRow _row;
  double _twoLines;

  void _take(CloudyPanelRow row, double twoLines) {
    final before = _row;
    _row = row;
    _twoLines = twoLines;
    final off = before.live && !row.live;
    if (off && identical(list._mouse, this)) list._mouse = null;
    if (off || before.listed.what != row.listed.what) {
      if (identical(list._finger, this)) list._changed();
    }
    if (off || before.picked != row.picked) list._goOn();
    if (before.listed.noted != row.listed.noted) markNeedsPaint();
  }

  /// Whether it is one of the panel's rows as it is laid out now.
  bool get isRow =>
      !_row.wide || hasSize && spans && size.width == list._render?.size.width;

  /// Whether it may be one, as far as that is known before the panel has its
  /// size: given all the width there is, or asking for it. What is merely the
  /// widest does neither.
  bool get spans => !_row.wide || constraints.hasTightWidth || _asksForAll;

  bool get _asksForAll {
    RenderObject? at = child;
    while (at is RenderObjectWithChildMixin<RenderObject>) {
      if (at is RenderConstrainedBox) {
        final asked = at.additionalConstraints;
        if (asked.minWidth == double.infinity) return true;
        if (asked.hasBoundedWidth) return false;
      }
      at = at.child;
    }
    return false;
  }

  /// Whether the light of the list is all it has for a ground, being [bare] of
  /// one of its own or the picked one.
  bool lent({required bool bare}) =>
      isRow && (bare || identical(list._home, this));

  /// The light as it lies on it now; clear while it is elsewhere.
  Color get fillNow => identical(list._at, this)
      ? list._render!.fillNow
      : const Color(0x00000000);

  /// How far inside it the light lies.
  EdgeInsets get inset => CloudyPanelRow.insetOf(
    noted: _row.listed.noted ?? size.height > _twoLines + 2 * _RenderRoom._over,
  );

  /// Where the light lies in it.
  Rect get light => inset.deflateRect(Offset.zero & size);

  @override
  bool get swiped => CloudySlideList.swiped(_context);

  @override
  bool holds(RenderObject part) {
    final written = _row.opener.box;
    RenderObject? at = part;
    while (at != null && at != this && at != written) {
      // The bare switch of a CloudySettingRow is pressed by its row.
      if (at is RenderCloudyToggleTrack) return false;
      at = at.parent;
    }
    return at != null && at == written;
  }

  @override
  bool lit() => identical(list._finger, this);

  @override
  void onOver({required bool over, required bool felt}) {
    if (felt && list.mounted) cloudySelectionTick(list.context);
    list._over(this, over: over, touch: true);
  }

  @override
  void Function({required bool felt})? get onPick =>
      _row.live && isRow ? _pick : null;

  // Pressed as the part it is, so that a page can grow out of it.
  void _pick({required bool felt}) {
    final opener = _row.opener;
    CloudyPanelRows._felt = felt;
    try {
      CloudyOpener.pressing(opener, opener.press);
    } finally {
      CloudyPanelRows._felt = null;
    }
  }

  @override
  ValueGetter<CloudySlide>? get onRest =>
      onPick == null ? null : CloudySlideOpener.of(_context);

  @override
  PointerEnterEventListener? get onEnter =>
      onPick == null ? null : (_) => list._over(this, over: true, touch: false);

  @override
  PointerExitEventListener? get onExit =>
      (_) => list._over(this, over: false, touch: false);

  @override
  MouseCursor get cursor => MouseCursor.defer;

  @override
  bool get validForMouseTracker => attached;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    list._join(this);
  }

  @override
  void detach() {
    super.detach();
    list._leave(this);
  }
}

/// The room of a row round what is written in it: a menu row's, or its own
/// padding and height where it has them. Internal.
class CloudyPanelRoom extends SingleChildRenderObjectWidget {
  /// Gives [child] its room in [list].
  const CloudyPanelRoom({
    required this.list,
    required this.listed,
    required this.minHeight,
    required this.padding,
    required super.child,
    super.key,
  }) : _pressed = true;

  // Only sets the words aside: the row keeps its own room round this.
  const CloudyPanelRoom._beside(
    this.list, {
    required bool leads,
    required super.child,
  }) : listed = (what: null, noted: false, leads: leads),
       minHeight = 0,
       padding = null,
       _pressed = false;

  final bool _pressed;

  /// The list the row is one of.
  final CloudyPanelRowsState list;

  /// What the row tells it.
  final CloudyListed listed;

  /// The row's least height.
  final double minHeight;

  /// The row's own padding; null for a menu row's.
  final EdgeInsetsGeometry? padding;

  /// The least height of what is written in a menu row, [noted] or not.
  static double least({required bool noted}) =>
      noted ? _RenderRoom._two : _RenderRoom._one;

  @override
  RenderBox createRenderObject(BuildContext context) => _RenderRoom(
    this,
    CloudyPanelRow._twoLines(context),
    Directionality.of(context),
  );

  @override
  void updateRenderObject(BuildContext context, RenderBox renderObject) =>
      (renderObject as _RenderRoom)._take(
        this,
        CloudyPanelRow._twoLines(context),
        Directionality.of(context),
      );
}

class _RenderRoom extends RenderShiftedBox {
  _RenderRoom(this._room, this._twoLines, this._direction) : super(null);

  CloudyPanelRoom _room;
  double _twoLines;
  TextDirection _direction;

  // Whether a second line is still on its way out.
  bool _still = false;

  CloudyListed get _listed => _room.listed;

  void _take(CloudyPanelRoom room, double twoLines, TextDirection direction) {
    final CloudyPanelRoom(:listed, :minHeight, :padding) = _room;
    final columns =
        room.listed.leads != listed.leads || room.padding != padding;
    final same =
        !columns &&
        room.listed.noted == listed.noted &&
        room.minHeight == minHeight &&
        twoLines == _twoLines &&
        direction == _direction;
    _room = room;
    _twoLines = twoLines;
    _direction = direction;
    if (same) return;
    if (room.listed.noted != listed.noted) _still = listed.noted ?? false;
    markNeedsLayout();
    if (columns) room.list._roomsChanged(late: false);
  }

  // Over and under one line, and over and under two.
  static const double _over = CloudySpace.loose + CloudySpace.nested;
  static const double _overTwo = CloudySpace.loose / 2 + CloudySpace.nested;

  // The least height of what is written in one line, and of two.
  static const double _one = CloudyControls.row - 2 * _over;
  static const double _two = CloudyControls.rowMenuNoted - 2 * _overTwo;

  // Only what begins with words can leave a column free before them.
  bool get _shifts {
    if (_listed.leads || _room.padding != null) return false;
    RenderObject? first = child;
    while (first != null) {
      RenderObject? next;
      first.visitChildren((child) => next ??= child);
      if (next == null) return first is RenderParagraph;
      first = next;
    }
    return false;
  }

  // What lies round a child [height] high. A second line on its way in or out
  // takes the air from round the first as it comes, and gives it back.
  EdgeInsets _around(double height) {
    if (_room.padding case final padding?) return padding.resolve(_direction);
    if (!_room._pressed) {
      if (!_room.list._hasColumn) return EdgeInsets.zero;
      const aside = CloudySpace.handle - CloudySpace.inset;
      return EdgeInsetsDirectional.only(
        start: aside + _room.list._columnOf(this),
        end: aside,
      ).resolve(_direction);
    }
    final two = _still || (_listed.noted ?? height > _twoLines);
    final share = two ? ((height - _one) / (_two - _one)).clamp(0.0, 1.0) : 0.0;
    final over = _over - share * (_over - _overTwo);
    return EdgeInsetsDirectional.fromSTEB(
      CloudySpace.handle + _room.list._columnOf(this),
      over,
      CloudySpace.handle,
      over,
    ).resolve(_direction);
  }

  // Its sides are the same for every height.
  double get _sides => _around(0).horizontal;

  double _tall(double height) =>
      math.max(_room.minHeight, height + _around(height).vertical);

  // Whether a list builds it while that is laid out.
  bool _late = false;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _late = false;
    for (var above = parent; above is! _RenderRows?; above = above.parent) {
      _late |=
          above is RenderSliver || above is RenderAbstractLayoutBuilderMixin;
    }
    _room.list
      .._rooms.add(this)
      .._roomsChanged(late: _late);
  }

  @override
  void detach() {
    super.detach();
    final list = _room.list.._rooms.remove(this);
    if (list._render?.attached ?? false) list._roomsChanged(late: _late);
  }

  double _wide(double? child) => (child ?? 0) + _sides;

  @override
  double computeMinIntrinsicWidth(double height) =>
      _wide(child?.getMinIntrinsicWidth(double.infinity));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _wide(child?.getMaxIntrinsicWidth(double.infinity));

  @override
  double computeMinIntrinsicHeight(double width) =>
      _tall(child?.getMinIntrinsicHeight(math.max(0, width - _sides)) ?? 0);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _tall(child?.getMaxIntrinsicHeight(math.max(0, width - _sides)) ?? 0);

  Size _lay(BoxConstraints constraints, ChildLayouter layout) {
    final inner = layout(
      child!,
      constraints.loosen().deflate(EdgeInsets.only(left: _sides)),
    );
    return constraints.constrain(
      Size(
        constraints.hasBoundedWidth ? constraints.maxWidth : _wide(inner.width),
        _tall(inner.height),
      ),
    );
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _lay(constraints, ChildLayoutHelper.dryLayoutChild);

  @override
  void performLayout() {
    size = _lay(constraints, ChildLayoutHelper.layoutChild);
    final child = this.child!;
    final Size(:width, :height) = child.size;
    final around = _around(height);
    (child.parentData! as BoxParentData).offset = Offset(
      _direction == TextDirection.rtl
          ? size.width - around.right - width
          : around.left,
      around.top + (size.height - height - around.vertical) / 2,
    );
    if (height <= math.max(_one, _twoLines / 1.5)) _still = false;
  }
}
