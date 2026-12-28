// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A panel that grows out of its control and closes back into it, for the
// families whose panel is a part of their own widget (the menu, the select)
// and so floats in an OverlayPortal: the movement CloudyPanelRoute gives a
// route's panel. One number says how far open it is and everything drawn is
// read off it while painting, so a frame of the move builds and lays out
// nothing; the control is looked up in every frame, so one that was scrolled
// is found where it is.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/opening.dart' show CloudyOpener;
import 'package:cloudy_xui/src/panel_rows.dart' show RenderCloudyPanelRow;
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/slide_pick.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:cloudy_xui/src/whole.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show TapGestureRecognizer;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// How far a panel has grown out of its control. The family's state owns one,
/// wraps its control in a [CloudyPanelAnchor] and its panel in a
/// [CloudyGrownPanel], and calls [deactivate], [activate] and [dispose] from
/// its own. Internal.
class CloudyPanelGrowth {
  /// A panel not there yet; its `onGone` runs when it has closed for good.
  CloudyPanelGrowth({required this._vsync, required this._onGone})
    : _open = CloudyGlide(vsync: _vsync) {
    _open.addListener(_tick);
  }

  final TickerProvider _vsync;
  final CloudyGlide _open;
  final VoidCallback _onGone;
  _RenderAnchor? _anchor;
  _RenderGrown? _panel;
  // Stays when the panel is taken down, for its last picture.
  _RenderGrown? _lastPanel;
  bool _leaving = true;
  bool _fades = false;
  bool _hiding = false;

  /// The finger that opened it and has not let go: see `CloudySlideOpener`.
  late final CloudySlide slide = CloudySlide((at) => _panel?._rowAt(at));

  /// How far open it is, 0 to 1.
  double get share => _open.value;

  /// Where its card stands now in its [Overlay]; null while there is none. What
  /// lies on it stands in its last place all the while.
  Rect? get card => _panel?._pose.card;

  /// Whether it is closing, or closed.
  bool get leaving => _leaving;

  /// How wide the row is that opens into it ([CloudyPanelHost]); null where its
  /// control opens by itself.
  double? get hostWidth => _anchor?.host?.width;

  /// Whether a finger can use it. The second tap of a double tap on the
  /// control lands before that, on the panel that has only begun to come.
  bool get arrived => !_leaving && _open.value >= _there;

  // About 0.3 s into the spring, Flutter's double tap time.
  static const double _there = 0.98;

  /// Opens it, from where it stands when it was closing.
  void open(BuildContext context) {
    _leaving = false;
    _go(context, 1);
    _standBy(context);
  }

  /// Closes it from where it stands.
  void close(BuildContext context) {
    if (_leaving) return;
    _leaving = true;
    _go(context, 0);
    if (_open.moving) return;
    // Opened and closed before a frame.
    scheduleMicrotask(() {
      if (_leaving && !_disposed) _gone();
    });
  }

  /// Takes it off the screen at once.
  void cut() {
    _leaving = true;
    _open.hold(0);
  }

  void _go(BuildContext context, double to) {
    _fades = cloudyReduceMotion(context);
    _open.go(context, to, moves: false);
  }

  bool get _flying => _open.moving;

  void _tick() {
    _showAnchor();
    _panel?.markNeedsPaint();
    slide.look();
    // A screen reader finds its rows where they come to rest.
    if (!_open.moving) _panel?.markNeedsSemanticsUpdate();
    if (_leaving && !_open.moving && _open.value == 0) _gone();
  }

  // The control makes room while the card stands for it, and stays away under a
  // panel that covers it, or its focus ring would look out.
  void _showAnchor() {
    final panel = _panel;
    final hiding =
        panel != null &&
        (!_fades || panel._hosted) &&
        panel.stands &&
        (_flying || !_leaving && panel.covers);
    if (hiding == _hiding) return;
    _hiding = hiding;
    _anchor?.show();
  }

  void _gone() {
    _ghost?.remove();
    _ghost = null;
    _lastPanel = null;
    _onGone();
  }

  // What stays when the control leaves the tree with its panel still in sight,
  // as a row does that its own menu deletes.
  _Ghost? _ghost;
  bool _disposed = false;

  void _standBy(BuildContext context) {
    if (_ghost != null) return;
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    final ghost = _ghost = _Ghost();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (identical(_ghost, ghost) && overlay.mounted) ghost.insert(overlay);
    });
  }

  /// The state leaves the tree: its panel goes out where it stands.
  void deactivate() => _ghost?.haunt(_lastPanel);

  /// The state is back in the tree.
  void activate() => _ghost?.rest();

  /// Frees its ticker.
  void dispose() {
    _disposed = true;
    _ghost?.leave();
    _open.dispose();
  }
}

/// The control a panel grows out of, exactly one. Internal.
class CloudyPanelAnchor extends SingleChildRenderObjectWidget {
  /// Marks [child] as the control of [growth].
  const CloudyPanelAnchor({
    required this.growth,
    required Widget super.child,
    super.key,
    this.hosted = false,
    this.opener,
  });

  /// The panel's growth.
  final CloudyPanelGrowth growth;

  /// The control itself, where it stands round this; null looks for it in
  /// [child].
  final CloudyOpener? opener;

  /// Whether the row the control stands in opens into the panel, where there is
  /// a [CloudyPanelHost]: it stays as it is, and the panel comes out of its
  /// edge, as wide as the row.
  final bool hosted;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderAnchor(growth, context, hosted: hosted, opener: opener);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderAnchor).growth = growth;
}

/// A row that opens into the panel of a control in it. Internal.
class CloudyPanelHost extends SingleChildRenderObjectWidget {
  /// Marks [child] as the row, drawn with [corners].
  const CloudyPanelHost({
    required this.corners,
    required Widget super.child,
    super.key,
  });

  /// The row's corners at rest.
  final BorderRadius corners;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderHost(corners);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderHost).corners = corners;
}

class _RenderHost extends RenderProxyBox {
  _RenderHost(this.corners);

  BorderRadius corners;

  // The control whose panel it opens into.
  _RenderAnchor? _anchor;
  bool _telling = false;

  /// How wide it is, for the panel's layout, which comes after its own.
  double width = 0;

  @override
  void performLayout() {
    super.performLayout();
    width = size.width;
  }

  /// The room over and under it in [overlay], as it was last laid out.
  _Beside? beside(OverlayState overlay, EdgeInsets safe) {
    final space = overlay.context.findRenderObject();
    if (space is! RenderBox || !space.hasSize || !attached || !hasSize) {
      return null;
    }
    final at = MatrixUtils.transformRect(
      getTransformTo(space),
      Offset.zero & size,
    );
    return (
      above: at.top - safe.top - CloudySpace.edge,
      below: space.size.height - safe.bottom - CloudySpace.edge - at.bottom,
    );
  }

  /// Draws the row, in place or on the card that stands for it.
  void paintRow(PaintingContext context, Offset offset) =>
      super.paint(context, offset);

  @override
  void paint(PaintingContext context, Offset offset) {
    final growth = _anchor?._growth;
    if (growth == null || !growth._hiding) return super.paint(context, offset);
    // Something in it is drawn anew, and the card draws it.
    if (_telling) return;
    _telling = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _telling = false;
      if (growth._panel case final panel? when panel.attached) {
        panel.markNeedsPaint();
      }
    });
  }
}

/// Where the control stands now, sunk under a finger, what the open panel hangs
/// from, and what of the screen the list it lies in shows: past that edge it is
/// out of sight.
typedef _Stand = ({
  Rect box,
  Rect hook,
  Offset corner,
  Rect shown,
  BorderRadius corners,
  Color fill,
});

class _RenderAnchor extends RenderProxyBox {
  _RenderAnchor(
    this._growth,
    this._context, {
    required this.hosted,
    required this.opener,
  });

  final BuildContext _context;
  final bool hosted;
  final CloudyOpener? opener;

  /// The row that opens in its stead; null when the control itself does.
  _RenderHost? host;

  CloudyPanelGrowth _growth;
  // Only the widget sets it.
  // ignore: avoid_setters_without_getters
  set growth(CloudyPanelGrowth value) {
    if (identical(value, _growth)) return;
    if (attached) _leave();
    _growth = value;
    if (attached) _growth._anchor = this;
  }

  void _leave() {
    if (identical(_growth._anchor, this)) _growth._anchor = null;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _growth._anchor = this;
    if (!hosted) return;
    for (var up = parent; up != null; up = up.parent) {
      if (up is _RenderHost) {
        host = up.._anchor = this;
        return;
      }
    }
  }

  @override
  void detach() {
    _leave();
    if (identical(host?._anchor, this)) host!._anchor = null;
    host = null;
    super.detach();
  }

  /// Draws it anew where it stands, or the row that opens in its stead.
  void show() => (host ?? this).markNeedsPaint();

  /// How wide it is, for the panel's layout, which comes after its own.
  double width = 0;

  @override
  void performLayout() {
    super.performLayout();
    width = size.width + (_row == null ? 0 : 2 * _past);
  }

  // The row of a panel it is. The menu of one lies on that panel as its rows
  // do: edge on edge, the first or last of its rows on this one.
  RenderCloudyPanelRow? get _row {
    RenderObject? at = child;
    while (at is RenderObjectWithChildMixin<RenderObject>) {
      if (at is RenderCloudyPanelRow) return at.spans ? at : null;
      at = at.child;
    }
    return null;
  }

  static const double _past = CloudySpace.nested - CloudySpace.lap;

  // The package's own press in it, whose fill and corners the card starts
  // from. A control of several (tabs) starts as a whole, on what it lies on.
  CloudyOpener? get _press {
    if (opener case final opener?) return opener.box == null ? null : opener;
    final found = <CloudyOpener>[];
    void look(Element element) {
      if (element case StatefulElement(:final CloudyOpener state)) {
        found.add(state);
      } else {
        element.visitChildren(look);
      }
    }

    _context.visitChildElements(look);
    return found.length == 1 && found.single.box != null ? found.single : null;
  }

  /// Where it stands in [space]; null when it is not drawn at all.
  _Stand? stand(RenderObject space) {
    if (!attached || !hasSize) return null;
    final host = this.host;
    final press = host == null ? _press : null;
    final box = host ?? press?.box ?? this;
    if (!box.hasSize) return null;
    final toSpace = box.getTransformTo(space);
    final whole = MatrixUtils.transformRect(
      toSpace,
      press?.look ?? Offset.zero & box.size,
    );
    var shown = Rect.largest;
    RenderObject child = this;
    for (var up = child.parent; up != null; child = up, up = up.parent) {
      if (!up.paintsChild(child)) return null;
      final clip = up.describeApproximatePaintClip(child);
      if (clip == null) continue;
      shown = shown.intersect(
        MatrixUtils.transformRect(up.getTransformTo(space), clip),
      );
    }
    final row = _row;
    return (
      box: whole,
      hook: row == null
          ? whole
          : MatrixUtils.transformRect(
              row.getTransformTo(space),
              (Offset.zero & row.size).inflate(_past),
            ),
      corner: MatrixUtils.transformPoint(toSpace, Offset.zero),
      shown: shown,
      corners: host?.corners ?? press?.corners ?? CloudyRadii.allNested,
      fill:
          press?.fill ??
          CloudyGround.under(_context, CloudyTokens.of(_context).palette),
    );
  }

  /// Draws what lies on its fill.
  void paintContent(PaintingContext context, Offset offset) {
    if (host case final host?) return host.paintRow(context, offset);
    final press = _press;
    if (press != null) return press.paintContent(context, offset);
    super.paint(context, offset);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_growth._hiding || host != null) super.paint(context, offset);
  }
}

/// The panel in its [Overlay], the scrim round it included: it covers its
/// control by [CloudySpace.lap], reaches to where there is room, keeps off the
/// screen's edges and the keyboard, and is as wide as [child], at least as its
/// control. One too long for the screen is lower than one that fits, so the
/// page it belongs to stays in sight. A tap beside it reaches nothing below.
/// Internal.
class CloudyGrownPanel extends StatelessWidget {
  /// Shows [child] as [growth]'s panel.
  const CloudyGrownPanel({
    required this.growth,
    required this.child,
    super.key,
    this.onReopen,
    this.least = 0,
    this.lies,
  });

  /// How far it is open.
  final CloudyPanelGrowth growth;

  /// A tap on the closing card.
  final VoidCallback? onReopen;

  /// The least width.
  final double least;

  /// How far down in the panel something stands that belongs right on the
  /// control: the picked one of a list. Asked once per layout, before the panel
  /// is painted; null hangs the panel from the control's edge.
  final ValueGetter<double?>? lies;

  /// The panel's content; it scrolls when there is little room.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final safe = cloudyOverlayInsets(context);
    return TextFieldTapRegion(
      child: _Grown(
        growth: growth,
        onReopen: onReopen,
        least: MediaQuery.textScalerOf(context).scale(least),
        lies: lies,
        beside: growth._anchor?.host?.beside(Overlay.of(context), safe),
        direction: Directionality.of(context),
        safe: safe,
        scrim: p.backdrop,
        edge: p.ink,
        ground: p.surface1,
        declared: p.declared,
        child: Material(
          type: MaterialType.transparency,
          child: CloudyGround(
            tone: CloudyTone.plain,
            child: IntrinsicWidth(child: child),
          ),
        ),
      ),
    );
  }
}

/// The panel [row] lies in: the control it hangs on, and where its card stands
/// on the screen. Null for a part in no panel. Internal.
({CloudyOpener? control, Rect? card})? cloudyPanelOf(CloudyOpener row) {
  final growth = row.context
      .findAncestorWidgetOfExactType<CloudyGrownPanel>()
      ?.growth;
  if (growth == null) return null;
  final panel = growth._panel;
  return (
    control: growth._anchor?._press,
    card: panel == null || !panel.attached
        ? null
        : MatrixUtils.transformRect(
            panel.getTransformTo(null),
            panel._pose.card,
          ),
  );
}

/// What the system covers of the screen, the keyboard included. An
/// [OverlayPortal]'s child is told all of it, whatever the page around its
/// control left out. Internal.
EdgeInsets cloudyOverlayInsets(BuildContext context) {
  final media = MediaQuery.of(context);
  return EdgeInsets.fromLTRB(
    media.padding.left,
    media.padding.top,
    media.padding.right,
    math.max(media.padding.bottom, media.viewInsets.bottom),
  );
}

/// The room over and under a row that opens.
typedef _Beside = ({double above, double below});

class _Grown extends SingleChildRenderObjectWidget {
  const _Grown({
    required this.growth,
    required this.onReopen,
    required this.least,
    required this.lies,
    required this.beside,
    required this.direction,
    required this.safe,
    required this.scrim,
    required this.edge,
    required this.ground,
    required this.declared,
    required super.child,
  });

  final CloudyPanelGrowth growth;
  final VoidCallback? onReopen;
  final double least;
  final ValueGetter<double?>? lies;
  final _Beside? beside;
  final TextDirection direction;
  final EdgeInsets safe;
  final Color scrim;
  final Color edge;
  final Color ground;
  final Map<int, CloudyChannels> declared;

  @override
  _RenderGrown createRenderObject(BuildContext context) =>
      _RenderGrown(growth)..take(this);

  @override
  void updateRenderObject(BuildContext context, _RenderGrown renderObject) =>
      renderObject.take(this);
}

/// How the card is drawn in one frame, and where on it the panel lies.
typedef _Pose = ({
  Rect card,
  Offset at,
  BorderRadius corners,
  Color fill,
  Offset contentAt,
  double content,
  double page,
  double whole,
  Rect? within,
});

class _RenderGrown extends RenderBox
    with RenderObjectWithChildMixin<RenderBox> {
  _RenderGrown(this._growth);

  CloudyPanelGrowth _growth;
  VoidCallback? _onReopen;
  double _least = 0;
  ValueGetter<double?>? _lies;
  _Beside? _beside;
  TextDirection _direction = TextDirection.ltr;
  EdgeInsets _safe = EdgeInsets.zero;

  // Whether it comes out of a row that stays as it is.
  bool get _hosted => _beside != null && _growth._anchor?.host != null;
  Color _edge = const Color(0x00000000);
  Color _scrim = const Color(0x00000000);
  Color _ground = const Color(0x00000000);
  Map<int, CloudyChannels> _declared = const {};

  void take(_Grown panel) {
    if (!identical(_growth, panel.growth)) {
      _reshape.dispose();
      if (attached) _leave();
      _growth = panel.growth;
      if (attached) _join();
    }
    _onReopen = panel.onReopen;
    _lies = panel.lies;
    _direction = panel.direction;
    if (_beside != panel.beside) {
      _beside = panel.beside;
      markNeedsLayout();
    }
    if (_least != panel.least) {
      _least = panel.least;
      markNeedsLayout();
    }
    if (_safe != panel.safe) {
      _safe = panel.safe;
      // The keyboard brings its own movement along.
      _laidIn = null;
      markNeedsLayout();
    }
    if (_scrim != panel.scrim ||
        _edge != panel.edge ||
        _ground != panel.ground) {
      _edge = panel.edge;
      _scrim = panel.scrim;
      _ground = panel.ground;
      markNeedsPaint();
    }
    _declared = panel.declared;
  }

  void _join() => _growth
    .._panel = this
    .._lastPanel = this;

  void _leave() {
    if (identical(_growth._panel, this)) _growth._panel = null;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _join();
  }

  @override
  void detach() {
    _leave();
    super.detach();
  }

  // The page under it is not painted again while it moves.
  @override
  bool get isRepaintBoundary => true;

  /// Its picture as last painted.
  OffsetLayer? get picture => layer as OffsetLayer?;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  // Rows that change while it is open: the card glides to its new size.
  late final CloudyReshape _reshape = CloudyReshape(_reshaped);
  BoxConstraints? _laidIn;
  Size? _laidOut;
  Rect? _before;

  void _reshaped() {
    markNeedsPaint();
    if (!_reshape.moving) markNeedsSemanticsUpdate();
  }

  @override
  void performLayout() {
    size = constraints.biggest;
    final room = _room;
    final beside = _beside;
    final widest = beside != null
        ? _growth._anchor?.host?.width ?? 0
        : math.min(math.max<double>(0, room.width), _column);
    final highest = beside != null
        ? math.max<double>(0, math.max(beside.above, beside.below))
        : math.max<double>(0, room.height);
    final fits = BoxConstraints(
      minWidth: math.min(
        beside != null
            ? widest
            : math.max(
                _least,
                (_growth._anchor?.width ?? 0) + 2 * CloudySpace.lap,
              ),
        widest,
      ),
      maxWidth: widest,
      maxHeight: highest,
    );
    child!.layout(fits, parentUsesSize: true);
    if (child!.size.height >= highest) {
      child!.layout(
        fits.copyWith(maxHeight: highest * _long),
        parentUsesSize: true,
      );
    }
    final sizeNow = child!.size;
    if (_laidIn == constraints && _laidOut != sizeNow) _before ??= _end;
    _wholes = null;
    _laidIn = constraints;
    _laidOut = sizeNow;
    _end = null;
  }

  static const double _column = CloudyLayout.column;

  // How much of the room a panel takes that has to scroll anyway.
  static const double _long = 0.66;

  Rect get _room =>
      _safe.deflateRect(Offset.zero & size).deflate(CloudySpace.edge);

  Rect? _end;

  /// Where it stands once open. It is found once per layout, so a page that
  /// scrolls by itself does not carry an open panel along.
  Rect get end {
    final end = _end;
    if (end != null) return end;
    final panel = child!.size;
    final button =
        _growth._anchor?.stand(this)?.hook ??
        Rect.fromCenter(center: size.center(Offset.zero), width: 0, height: 0);
    // Asked in any case: a long list scrolls to its picked one with it.
    final lies = _lies?.call();
    if (_beside case final beside? when _hosted) {
      // Out of the row's lower edge, or its upper one where only that has room.
      return _end =
          Offset(
            button.left,
            panel.height <= beside.below
                ? button.bottom
                : button.top - panel.height,
          ) &
          panel;
    }
    final room = _room;
    double keep(double at, double low, double high) =>
        at.clamp(low, math.max(low, high));
    return _end =
        Offset(
          keep(
            button.center.dx <= size.width / 2
                ? button.left - CloudySpace.lap
                : button.right + CloudySpace.lap - panel.width,
            room.left,
            room.right - panel.width,
          ),
          keep(
            lies != null
                ? button.center.dy - lies
                : button.center.dy > size.height / 2
                ? button.bottom + CloudySpace.lap - panel.height
                : button.top - CloudySpace.lap,
            room.top,
            room.bottom - panel.height,
          ),
        ) &
        panel;
  }

  // Where the card is once open, on its way there after a change of its rows.
  // The new place is only known while painting, when nothing may ask for
  // another frame: this one shows the old place, and the glide leaves it next.
  Rect get _place {
    final before = _before;
    if (before == null) return _reshape.at(end);
    if (!_handing) {
      _handing = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _handing = false;
        final before = _before;
        final context = _growth._anchor?._context;
        _before = null;
        if (before == null || !attached || context == null) return;
        _reshape.shove(_growth._vsync, context, before, end);
      });
    }
    return _reshape.at(before);
  }

  bool _handing = false;

  _Stand? _start;

  // Whether the card comes out of its control: decided as a move begins and
  // kept while it is turned round.
  bool? _grows;

  /// Whether the card stands for its control now.
  bool get stands => hasSize && _start != null && _grows != false;

  /// Whether the open panel lies over the whole control.
  bool get covers {
    if (_hosted) return true;
    final box = _start!.box;
    return end.expandToInclude(box) == end;
  }

  // The control's own content goes as the panel's comes: neither picture of the
  // card is empty, and where one of them can be read the other cannot.
  static const double _contentWhole = 0.02;
  static const double _contentGone = 0.13;
  static const double _pageBegins = 0.08;
  static const double _pageThere = 0.2;

  // From here on the card is over the page, not in the list of its control.
  static const double _free = 0.3;

  _Pose get _pose {
    // It closes a little ahead of its spring, whose last bit of way is long;
    // what comes out of a row gives way to nothing.
    final hosted = _hosted;
    final t = (hosted ? _growth.share : cloudyAhead(_growth._open)).clamp(
      0.0,
      1.0,
    );
    final place = _place;
    final fades = _growth._fades;
    final live = fades && !hosted ? null : _growth._anchor?.stand(this);
    if (t == 1 && !_growth._flying) {
      _grows = null;
    } else {
      _grows ??=
          live != null && (_growth._leaving || live.box.overlaps(live.shown));
    }
    final start = _start = fades && !hosted || _grows == false
        ? null
        : live ?? _start;
    if (start == null || fades) {
      return (
        card: start == null ? place : place.expandToInclude(start.box),
        at: place.topLeft,
        corners: start == null ? CloudyRadii.allMenu : CloudyRadii.allBlock,
        fill: _ground,
        contentAt: start?.corner ?? Offset.zero,
        content: 0,
        page: cloudyStillWords(t),
        whole: cloudyStillGround(t),
        within: null,
      );
    }
    final box = start.box;
    final card = cloudyUnfolded(
      box,
      hosted ? place.expandToInclude(box) : place,
      t,
    );
    // A row that opens stays as it is on its card.
    final content = live == null
        ? 0.0
        : hosted
        ? 1.0
        : 1 - _ramp(t, _contentWhole, _contentGone);
    // The control's content stays where it is as long as the card is round it.
    double carry(double at, double length, double low, double high) =>
        at.clamp(low, math.max(low, high - length)) - at;
    final screen = Offset.zero & size;
    final within = Rect.lerp(
      start.shown.intersect(screen),
      screen,
      _ramp(t, 0, _free),
    )!;
    return (
      card: card,
      at: cloudyLying(place, card, _direction),
      corners: BorderRadius.lerp(
        _drawn(start.corners, box.size),
        hosted ? CloudyRadii.allBlock : CloudyRadii.allMenu,
        _ramp(t, 0, _shapes),
      )!,
      fill: hosted
          ? _ground
          : cloudyOklabLerp(start.fill, _ground, 1 - content, _declared),
      contentAt:
          start.corner +
          Offset(
            carry(box.left, box.width, card.left, card.right),
            carry(box.top, box.height, card.top, card.bottom),
          ),
      content: content,
      page: hosted ? 1.0 : _ramp(t, _pageBegins, _pageThere),
      // The control went while its panel was closing into it.
      whole: live == null ? _ramp(t, 0, _free) : 1,
      within: within.isEmpty
          ? Rect.zero
          : within.expandToInclude(card) == within
          ? null
          : within,
    );
  }

  // A finger and a screen reader find its rows where they come to rest, from
  // the first picture on.
  Offset get _childAt => _place.topLeft;

  /// The row the finger that opened it is on: none before the rows are about
  /// where they come to rest.
  RenderCloudySlideRow? _rowAt(Offset global) {
    if (_growth._leaving || _growth.share < _reached) return null;
    final result = BoxHitTestResult();
    final at = globalToLocal(global);
    if (!_pose.card.contains(at)) return null;
    child!.hitTest(result, position: at - _childAt);
    return result.path
        .map((entry) => entry.target)
        .whereType<RenderCloudySlideRow>()
        .where((row) => row.onPick != null)
        .firstOrNull;
  }

  static const double _reached = 0.7;

  // The rows of the panel, looked up once for a way.
  CloudyWholes? _wholes;

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final at = _childAt;
    transform.translateByDouble(at.dx, at.dy, 0, 1);
  }

  // Open, it answers for the whole screen: a tap beside it only closes it.
  // Closing, it takes a tap on its card, and all else is the page's: a finger
  // that drags on the card scrolls the list under it.
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position)) return false;
    if (_growth._leaving) {
      if (_onReopen != null && _pose.card.contains(position)) {
        result.add(BoxHitTestEntry(this, position));
      }
      return false;
    }
    if (_growth.arrived) {
      result.addWithPaintOffset(
        offset: _childAt,
        position: position,
        hitTest: (result, at) => child!.hitTest(result, position: at),
      );
    }
    result.add(BoxHitTestEntry(this, position));
    return true;
  }

  // The first to hear the finger, so it wins a tap from what lies under the
  // card, and a list that scrolls wins a drag from it.
  late final TapGestureRecognizer _again = TapGestureRecognizer(
    debugOwner: this,
  )..onTap = _reopen;

  void _reopen() {
    if (_growth._leaving) _onReopen?.call();
  }

  @override
  void handleEvent(PointerEvent event, BoxHitTestEntry entry) {
    if (event is PointerDownEvent && _growth._leaving) _again.addPointer(event);
  }

  final LayerHandle<ClipRRectLayer> _clip = LayerHandle<ClipRRectLayer>();
  final LayerHandle<ClipRectLayer> _edgeOff = LayerHandle<ClipRectLayer>();
  final LayerHandle<OpacityLayer> _whole = LayerHandle<OpacityLayer>();
  final LayerHandle<OpacityLayer> _contentFade = LayerHandle<OpacityLayer>();

  @override
  void dispose() {
    _reshape.dispose();
    _again.dispose();
    _clip.layer = null;
    _edgeOff.layer = null;
    _whole.layer = null;
    _contentFade.layer = null;
    super.dispose();
  }

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    final pose = _pose;
    final dim = _growth._open.value.clamp(0.0, 1.0);
    if (dim > 0) {
      context.canvas.drawRect(
        offset & size,
        Paint()..color = _scrim.withValues(alpha: _scrim.a * dim),
      );
    }
    _whole.layer = cloudyFaded(context, offset, pose.whole, _whole.layer, (
      context,
      offset,
    ) {
      final within = pose.within;
      if (within == null) {
        _edgeOff.layer = null;
        return _paintCard(context, offset, pose);
      }
      _edgeOff.layer = context.pushClipRect(
        needsCompositing,
        offset,
        within,
        (context, offset) => _paintCard(context, offset, pose),
        oldLayer: _edgeOff.layer,
      );
    });
    // Where nothing travels, a row that opens is there all the while and only
    // what it opens into fades.
    if (_growth._fades && stands && _hosted) {
      _growth._anchor?.paintContent(context, offset + pose.contentAt);
    }
  }

  void _paintCard(PaintingContext context, Offset offset, _Pose pose) {
    final outline = pose.corners.toRRect(pose.card);
    _clip.layer = context.pushClipRRect(
      needsCompositing,
      offset,
      pose.card,
      outline,
      (context, offset) {
        context.canvas.drawRect(
          pose.card.shift(offset),
          Paint()..color = pose.fill,
        );
        cloudyPaintUnfolded(
          context,
          offset,
          child!,
          at: pose.at,
          card: pose.card,
          ground: pose.fill,
          opacity: pose.page,
          wholes: () => _wholes ??= CloudyWholes.of(child!),
        );
        _contentFade.layer = cloudyFaded(
          context,
          offset,
          // At rest the control draws itself, under the panel; a row that opens
          // stays on its card, over the scrim.
          _growth._flying || _hosted ? pose.content : 0,
          _contentFade.layer,
          (context, offset) =>
              _growth._anchor?.paintContent(context, offset + pose.contentAt),
        );
      },
      oldLayer: _clip.layer,
    );
    cloudyPaintInkEdge(
      context.canvas,
      outline.shift(offset),
      _edge,
      _growth._fades || _start == null
          ? 1
          : _hosted
          ? _growth.share
          : cloudyAhead(_growth._open),
    );
  }
}

/// Paints inside the clip's own curve, above the panel's content. Internal.
void cloudyPaintInkEdge(Canvas canvas, RRect outline, Color ink, double share) {
  if (outline.isEmpty || share <= 0) return;
  final paint = Paint()
    ..color = ink.withValues(alpha: ink.a * _ramp(share, 0, _shapes));
  final inner = outline.deflate(1.5);
  if (inner.isEmpty) {
    canvas.drawRRect(outline, paint);
  } else {
    canvas.drawDRRect(outline, inner, paint);
  }
}

// A pill's radius is as large as it likes and drawn as half of what is there:
// on its way to another it starts from what is drawn.
BorderRadius _drawn(BorderRadius corners, Size box) {
  final most = Radius.circular(box.shortestSide / 2);
  Radius held(Radius radius) =>
      Radius.elliptical(math.min(radius.x, most.x), math.min(radius.y, most.y));
  return BorderRadius.only(
    topLeft: held(corners.topLeft),
    topRight: held(corners.topRight),
    bottomLeft: held(corners.bottomLeft),
    bottomRight: held(corners.bottomRight),
  );
}

double _ramp(double t, double from, double to) =>
    ((t - from) / (to - from)).clamp(0.0, 1.0);

// A panel that only fades: its ground comes before its words, or they would be
// read through those of the page.
/// How much of the ground of a card that only fades in is there at [t].
/// Internal.
double cloudyStillGround(double t) => _ramp(t, 0, 0.25);

/// How much of the words on it is there at [t]. Internal.
double cloudyStillWords(double t) => _ramp(t, 0.2, 0.7);

/// A card on its way from [least] to [whole], [t] of it done. It is wide early:
/// a line has its room before the next one comes. One that comes out of an edge
/// is high as early, or it would hang there with nothing on it. Internal.
Rect cloudyUnfolded(Rect least, Rect whole, double t) {
  final left = 1 - t.clamp(0.0, 1.0);
  final wide = 1 - left * left;
  final high = least.height == 0 ? wide : 1 - left;
  return Rect.fromLTRB(
    least.left + (whole.left - least.left) * wide,
    least.top + (whole.top - least.top) * high,
    least.right + (whole.right - least.right) * wide,
    least.bottom + (whole.bottom - least.bottom) * high,
  );
}

// The way over which a card takes the corners of its panel.
const double _shapes = 0.24;

/// Where a panel lies on its [card] on the way to [whole]: in its last size all
/// the time, up and down in its last place, and its lines begin at the edge of
/// the card they are read from. Internal.
Offset cloudyLying(Rect whole, Rect card, TextDirection direction) => Offset(
  direction == TextDirection.ltr ? card.left : card.right - whole.width,
  whole.top,
);

// Over how much of a card its lines fade out toward an edge that is still on
// its way over them.
const double _soft = 40;

/// Paints [panel] with its corner [at] a place on [card], as much of it as
/// there is room for: line by line, each once the card is under all of it, and
/// one that is longer than the card fades into its [ground]. A line that
/// something [passing] over the panel would cover is not there. A panel whose
/// last things keep [margin] off its edge shows them as soon as that alone is
/// missing. Internal.
void cloudyPaintUnfolded(
  PaintingContext context,
  Offset offset,
  RenderBox panel, {
  required Offset at,
  required Rect card,
  required Color ground,
  required CloudyWholes Function() wholes,
  double opacity = 1,
  List<CloudyPassing> passing = const [],
  double margin = 0,
}) {
  if (opacity <= 0) return;
  final place = at & panel.size;
  void whole(PaintingContext context, Offset offset) =>
      context.paintChild(panel, offset);
  if (opacity >= 1 &&
      passing.isEmpty &&
      card.top <= place.top + 0.01 &&
      card.bottom >= place.bottom - 0.01) {
    whole(context, offset + at);
  } else {
    wholes().paint(
      context,
      offset + at,
      panel,
      whole,
      from: math.max(0, card.top - place.top - margin),
      to: math.min(panel.size.height, card.bottom - place.top + margin),
      opacity: opacity,
      passing: passing,
    );
  }
  void fade(double over, {required bool right}) {
    if (over <= 0.01) return;
    // Its last pixels hide nothing but the panel's own margin.
    final soft = math.min(_soft * _ramp(over, 0, _soft), card.width / 2);
    final edge = right
        ? Rect.fromLTRB(card.right - soft, card.top, card.right, card.bottom)
        : Rect.fromLTRB(card.left, card.top, card.left + soft, card.bottom);
    if (edge.isEmpty) return;
    final clear = ground.withValues(alpha: 0);
    context.canvas.drawRect(
      edge.shift(offset),
      Paint()
        ..shader = LinearGradient(
          colors: right ? [clear, ground, ground] : [ground, ground, clear],
          stops: right ? const [0, 0.8, 1] : const [0, 0.2, 1],
        ).createShader(edge.shift(offset)),
    );
  }

  fade(place.right - card.right, right: true);
  fade(card.left - place.left, right: false);
}

/// Where [open] will be in a moment while it closes, where it is while it
/// opens. A spring comes to rest slowly: what a closing panel gives way to
/// comes by this, or it would only come once nothing seems to move any more.
/// Internal.
double cloudyAhead(ValueListenable<double> open) =>
    cloudyAheadOf(open.value, open is CloudyGlide ? open.speed : 0);

/// [cloudyAhead] for what stands at [at] and moves at [speed] a second.
/// Internal.
double cloudyAheadOf(double at, double speed) =>
    at + math.min(speed, 0) * _moment;

// In seconds: what comes is half there as what goes is nearly gone.
const double _moment = 0.042;

/// Sends [glide] back to 0 from [by] further off, at the speed it has: for a
/// thing drawn that far from a place it was just moved from. Internal.
void cloudyShove(CloudyGlide glide, BuildContext context, double by) {
  if (by == 0) return;
  final speed = glide.speed;
  glide
    ..hold(glide.value + by)
    ..go(context, 0, speed: speed);
}

/// A box whose size changes at once in the layout and is drawn gliding there,
/// each edge by itself. Internal.
class CloudyReshape {
  /// Runs [_moved] with every frame of it.
  CloudyReshape(this._moved);

  final VoidCallback _moved;
  final List<CloudyGlide?> _edges = List.filled(4, null);

  /// Whether an edge is on its way.
  bool get moving => _edges.any((edge) => edge?.moving ?? false);

  /// Goes on from [was] to [now].
  void shove(TickerProvider vsync, BuildContext context, Rect was, Rect now) {
    final off = [
      was.left - now.left,
      was.top - now.top,
      was.right - now.right,
      was.bottom - now.bottom,
    ];
    for (final (i, by) in off.indexed) {
      if (by == 0) continue;
      final edge = _edges[i] ??= CloudyGlide(vsync: vsync)..addListener(_moved);
      cloudyShove(edge, context, by);
    }
  }

  /// [place] as it is drawn now.
  Rect at(Rect place) {
    double off(int edge) => _edges[edge]?.value ?? 0;
    return Rect.fromLTRB(
      place.left + off(0),
      place.top + off(1),
      place.right + off(2),
      place.bottom + off(3),
    );
  }

  /// Frees its tickers.
  void dispose() {
    for (var i = 0; i < _edges.length; i++) {
      _edges[i]?.dispose();
      _edges[i] = null;
    }
  }
}

/// Whether a text field has the keys, and on a phone its keyboard: a panel a
/// finger uses leaves it both. Internal.
bool get cloudyTyping =>
    FocusManager.instance.primaryFocus?.context
        ?.findAncestorWidgetOfExactType<EditableText>() !=
    null;

/// Paints [painter] at [opacity]: nothing at none, and no layer when whole.
/// Internal.
OpacityLayer? cloudyFaded(
  PaintingContext context,
  Offset offset,
  double opacity,
  OpacityLayer? old,
  PaintingContextCallback painter,
) {
  if (opacity <= 0) return null;
  if (opacity >= 1) {
    painter(context, offset);
    return null;
  }
  return context.pushOpacity(
    offset,
    (opacity * 255).round(),
    painter,
    oldLayer: old,
  );
}

/// The last picture of a panel whose control left the tree, going out where it
/// stood. It waits in the overlay from the panel's opening on, because a tree
/// being taken down can mount nothing.
class _Ghost {
  final GlobalKey<_GhostViewState> _view = GlobalKey();
  OverlayEntry? _entry;
  _RenderGhost? _render;
  bool _over = false;

  void insert(OverlayState overlay) {
    if (_over || _entry != null) return;
    overlay.insert(
      _entry = OverlayEntry(builder: (context) => _GhostView(this, key: _view)),
    );
  }

  void haunt(_RenderGrown? panel) => _render?.picture = panel?.picture;

  void rest() => _render?.picture = null;

  /// The control is gone for good.
  void leave() {
    final view = _view.currentState;
    if (view == null || _render?.picture == null) return remove();
    view.goOut();
  }

  void remove() {
    if (_over) return;
    _over = true;
    final entry = _entry;
    _entry = null;
    if (entry == null) return;
    // It can end while the tree is being built or taken down.
    WidgetsBinding.instance
      ..addPostFrameCallback(
        (_) => entry
          ..remove()
          ..dispose(),
      )
      ..ensureVisualUpdate();
  }
}

class _GhostView extends StatefulWidget {
  const _GhostView(this.ghost, {super.key});

  final _Ghost ghost;

  @override
  State<_GhostView> createState() => _GhostViewState();
}

class _GhostViewState extends State<_GhostView>
    with SingleTickerProviderStateMixin {
  late final CloudyGlide _left = CloudyGlide(vsync: this, value: 1)
    ..addListener(_tick);

  void _tick() {
    if (!_left.moving) widget.ghost.remove();
  }

  // Called while the tree is taken down: reads nothing from it.
  void goOut() => _left.go(context, 0, moves: false);

  @override
  void dispose() {
    _left.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _GhostBox(widget.ghost, _left);
}

class _GhostBox extends LeafRenderObjectWidget {
  const _GhostBox(this.ghost, this.left);

  final _Ghost ghost;
  final ValueListenable<double> left;

  @override
  _RenderGhost createRenderObject(BuildContext context) =>
      ghost._render = _RenderGhost(left);
}

class _RenderGhost extends RenderBox {
  _RenderGhost(this._left);

  final ValueListenable<double> _left;
  final LayerHandle<OffsetLayer> _picture = LayerHandle<OffsetLayer>();
  final LayerHandle<OpacityLayer> _fade = LayerHandle<OpacityLayer>();

  OffsetLayer? get picture => _picture.layer;
  set picture(OffsetLayer? value) {
    if (identical(value, _picture.layer)) return;
    _picture.layer = value;
    if (attached) markNeedsPaint();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  bool get isRepaintBoundary => true;

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  bool hitTestSelf(Offset position) => false;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _left.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _left.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final picture = _picture.layer;
    if (picture == null) return;
    _fade.layer = context.pushOpacity(
      offset,
      (_left.value.clamp(0.0, 1.0) * 255).round(),
      (context, offset) => context.addLayer(picture),
      oldLayer: _fade.layer,
    );
  }

  @override
  void dispose() {
    _picture.layer = null;
    _fade.layer = null;
    super.dispose();
  }
}

/// How a panel on `ground` comes out of its control, whose place on the screen
/// is `out`: null when there is none. `vsync` runs a later resize. Internal.
typedef CloudyUnfold = ({
  ValueGetter<Rect?> out,
  Color ground,
  Color edge,
  TickerProvider vsync,
});

/// A panel an app puts beside its control, as [share] goes from 0 to 1. It
/// comes out of the control's edge, solid all the way, so its words never lie
/// over the page's, and goes back there; one with no control to be found comes
/// out of its [origin]. Without [unfold] it grows a little about
/// [origin] as one piece. A frame of it paints and does nothing else. Internal.
class CloudyArriving extends SingleChildRenderObjectWidget {
  /// Shows [child] as far as [share] says.
  const CloudyArriving({
    required this.share,
    required Widget super.child,
    super.key,
    this.origin = Alignment.center,
    this.unfold,
  });

  /// How far it is there.
  final ValueListenable<double> share;

  /// The point it grows from where it has no control.
  final AlignmentGeometry origin;

  /// How it comes out; null for one made of glass, whose material takes no
  /// other clip.
  final CloudyUnfold? unfold;

  @override
  RenderCloudyArriving createRenderObject(BuildContext context) =>
      RenderCloudyArriving(share, context).._take(this);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyArriving renderObject,
  ) => renderObject.._take(this);
}

/// The box behind [CloudyArriving]. Internal.
class RenderCloudyArriving extends RenderProxyBox {
  /// A box moved by [_share].
  RenderCloudyArriving(this._share, this._context);

  final BuildContext _context;
  ValueListenable<double> _share;
  Alignment _origin = Alignment.center;
  CloudyUnfold? _unfold;
  bool _still = false;

  void _take(CloudyArriving widget) {
    if (!identical(_share, widget.share)) {
      if (attached) _share.removeListener(_moved);
      _share = widget.share;
      if (attached) _share.addListener(_moved);
    }
    _origin = widget.origin.resolve(Directionality.of(_context));
    _unfold = widget.unfold;
    _still = cloudyReduceMotion(_context);
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _share.addListener(_moved);
  }

  @override
  void detach() {
    _share.removeListener(_moved);
    super.detach();
  }

  void _moved() {
    markNeedsPaint();
    // A screen reader finds it where it comes to rest.
    if (_share.value == 1) markNeedsSemanticsUpdate();
  }

  // What it holds changed: it glides to its new size. Room that changed (the
  // keyboard, a window) brings its own movement along.
  late final CloudyReshape _reshape = CloudyReshape(_reshaped);
  BoxConstraints? _laidIn;
  Size? _laidOut;

  void _reshaped() {
    markNeedsPaint();
    if (!_reshape.moving) markNeedsSemanticsUpdate();
  }

  @override
  void performLayout() {
    super.performLayout();
    final was = _laidOut;
    final unfold = _unfold;
    if (unfold != null &&
        was != null &&
        was != size &&
        _laidIn == constraints) {
      _reshape.shove(
        unfold.vsync,
        _context,
        // What it hangs from stays.
        _origin.inscribe(was, Offset.zero & size),
        Offset.zero & size,
      );
    }
    _laidIn = constraints;
    _laidOut = size;
    _wholes = null;
  }

  // Its lines, looked up once for a way.
  CloudyWholes? _wholes;

  // Solid before it is half way, or what lies under it reads through its words.
  static const double _solid = 0.5;
  // The first and the last pixels of one that comes out of its control.
  static const double _outGone = 0.01;
  static const double _outSolid = 0.06;

  /// How much of it shows.
  double get opacity => _still && _unfold != null
      ? cloudyStillGround(_share.value)
      : _still
      ? _share.value.clamp(0.0, 1.0)
      : _unfold == null
      ? _ramp(cloudyAhead(_share), 0, _solid)
      : _ramp(_share.value, _outGone, _outSolid);

  Rect get _whole => _reshape.at(Offset.zero & size);

  // Its control, in its box.
  Rect? get _control => switch (_unfold?.out()) {
    null => null,
    final at => MatrixUtils.transformRect(
      Matrix4.inverted(getTransformTo(null)),
      at,
    ),
  };

  // How far a panel may lap over the edge it comes out of.
  static const double _lapped = 12;

  // What it comes out of: the edge of its control that faces it, or the edge
  // its origin is on. One that lies over its control or beside it comes out of
  // the whole of that.
  Rect get _least {
    final control = _control;
    if (control == null) {
      return _origin.inscribe(
        Size(
          math.min(CloudyControls.hit, size.width),
          _origin.y.abs() < 1 ? math.min(CloudyControls.hit, size.height) : 0,
        ),
        Offset.zero & size,
      );
    }
    final double edge;
    if (control.bottom <= _lapped) {
      edge = control.bottom;
    } else if (control.top >= size.height - _lapped) {
      edge = control.top;
    } else {
      return control;
    }
    return Rect.fromLTRB(control.left, edge, control.right, edge);
  }

  /// Its corners: the one at its control is tight, as that of a message is at
  /// the person who said it. A panel that hangs from the middle of its control,
  /// or beside it, has none.
  BorderRadius get corners {
    final whole = _whole;
    final control = _control;
    final Alignment at;
    if (control == null) {
      at = _origin;
    } else {
      final least = _least;
      final off =
          (control.left - whole.left).abs() -
          (control.right - whole.right).abs();
      at = Alignment(
        off.abs() < CloudySpace.inset ? 0 : off.sign,
        least.height > 0
            ? 0
            : least.top <= _lapped
            ? -1
            : 1,
      );
    }
    Radius corner(double x, double y) => Radius.circular(
      at.x == x && at.y == y ? CloudyRadii.word : CloudyRadii.menu,
    );
    return BorderRadius.only(
      topLeft: corner(-1, -1),
      topRight: corner(1, -1),
      bottomLeft: corner(-1, 1),
      bottomRight: corner(1, 1),
    );
  }

  /// The part of it that is out, in its box.
  Rect get card => _unfold == null || _still
      ? _whole
      : cloudyUnfolded(_least, _whole, _share.value.clamp(0.0, 1.0));

  /// Its place and size at rest, where a finger and a screen reader find it;
  /// one piece of glass is found where it is drawn.
  Matrix4 get pose {
    if (_unfold != null) {
      final at = _whole.topLeft;
      return Matrix4.translationValues(at.dx, at.dy, 0);
    }
    if (_still) return Matrix4.identity();
    final at = _origin.alongSize(size);
    final scale = 1 - _shrinks * (1 - _share.value);
    return Matrix4.translationValues(at.dx, at.dy, 0)
      ..scaleByDouble(scale, scale, 1, 1)
      ..translateByDouble(-at.dx, -at.dy, 0, 1);
  }

  static const double _shrinks = 0.04;

  @override
  bool get alwaysNeedsCompositing => child != null;

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.multiply(pose);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      (_unfold == null || card.contains(position)) &&
      result.addWithPaintTransform(
        transform: pose,
        position: position,
        hitTest: (result, at) => super.hitTestChildren(result, position: at),
      );

  final LayerHandle<OpacityLayer> _fade = LayerHandle<OpacityLayer>();
  final LayerHandle<TransformLayer> _move = LayerHandle<TransformLayer>();
  final LayerHandle<ClipRRectLayer> _clip = LayerHandle<ClipRRectLayer>();

  @override
  void dispose() {
    _reshape.dispose();
    _fade.layer = null;
    _move.layer = null;
    _clip.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) return;
    _fade.layer = cloudyFaded(
      context,
      offset,
      opacity,
      _fade.layer,
      _unfold == null ? _paintMoved : _paintUnfolded,
    );
  }

  void _paintMoved(PaintingContext context, Offset offset) {
    _clip.layer = null;
    final pose = this.pose;
    if (pose.isIdentity()) {
      _move.layer = null;
      super.paint(context, offset);
      return;
    }
    _move.layer = context.pushTransform(
      needsCompositing,
      offset,
      pose,
      super.paint,
      oldLayer: _move.layer,
    );
  }

  void _paintUnfolded(PaintingContext context, Offset offset) {
    _move.layer = null;
    final card = this.card;
    final outline = corners.toRRect(card);
    _clip.layer = context.pushClipRRect(
      needsCompositing,
      offset,
      card,
      outline,
      (context, offset) {
        context.canvas.drawRect(
          card.shift(offset),
          Paint()..color = _unfold!.ground,
        );
        cloudyPaintUnfolded(
          context,
          offset,
          child!,
          at: _still
              ? card.topLeft
              : cloudyLying(_whole, card, Directionality.of(_context)),
          opacity: _still ? cloudyStillWords(_share.value) : 1,
          card: card,
          ground: _unfold!.ground,
          wholes: () => _wholes ??= CloudyWholes.of(child!),
        );
      },
      oldLayer: _clip.layer,
    );
    cloudyPaintInkEdge(context.canvas, outline.shift(offset), _unfold!.edge, 1);
  }
}
