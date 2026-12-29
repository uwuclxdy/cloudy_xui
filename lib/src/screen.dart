// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The frame of a phone page: its head at the top, its foot at the bottom, its
// body between them, in one column on a wide window. While the page grows out
// of a row the frame hands its pieces to the edges they belong to: the head
// goes with the page's top, the foot with its bottom, and nothing is laid out
// for it.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/foot.dart' show CloudyFoot, CloudyKeyboardOver;
import 'package:cloudy_xui/src/opening.dart';
import 'package:cloudy_xui/src/page_keyboard.dart';
import 'package:cloudy_xui/src/page_room.dart' show CloudyPageBody;
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/tab_bar.dart' show CloudyTabBar;
import 'package:cloudy_xui/src/tab_pages.dart'
    show CloudyTabsPlace, CloudyTabsScope;
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/toast.dart' show CloudyToastClearance;
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Builds a page's body with the padding its scroller takes: [CloudySpace.edge]
/// to the sides, more in a wide window so the content keeps its column, the
/// strips under the head and over the foot where what scrolls fades out, and
/// the safe area under the last row when the page has no foot.
typedef CloudyScreenBody = Widget Function(
  BuildContext context,
  EdgeInsets padding,
);

/// A page in the phone look.
///
/// ```dart
/// CloudyScreen(
///   head: const SettingsHead(),
///   body: (context, padding) => ListView(padding: padding, children: rows),
/// )
/// ```
///
/// In a window wider than [CloudyLayout.column] its content stands in a centred
/// column of the phone's own sizes, and the body still scrolls under a mouse
/// anywhere in the window. The page clears the status bar and the keyboard by
/// itself: its body sees no safe area.
///
/// `CloudyTabPages` and a `CloudyTabBar` anywhere in it go together by
/// themselves, and a `CloudyEmptyState` alone in the body's scroll view fills
/// the page.
///
/// While it grows out of a row its body goes with its head; one whose list
/// starts at the end (`reverse: true`, a chat) and has more than fits goes with
/// the foot.
class CloudyScreen extends StatefulWidget {
  /// A page of [head], [notice], [body] and [foot].
  const CloudyScreen({
    required this.body,
    super.key,
    this.head,
    this.notice,
    this.foot,
  });

  /// The page's head: at least [CloudyControls.head] tall, never scrolled. It
  /// spans the column; it pads itself.
  final Widget? head;

  /// One line under the head, for as long as it is so: what the page shows is
  /// not from now, or the connection is gone. A `CloudyScreenNotice` is one.
  ///
  /// It comes and goes by itself when this turns from null and back. The page
  /// moves down for it; a list that is scrolled, or that a finger is on, stays
  /// where it is under the finger, and the line comes in over its top.
  final Widget? notice;

  /// The body, between the head and the foot.
  final CloudyScreenBody body;

  /// What stands at the page's bottom: a typing box, a search box, the tabs. It
  /// lies [CloudySpace.edge] off the sides and off the safe area or the
  /// keyboard.
  ///
  /// Tabs with no field and no `CloudyFoot` round them stay where they are, and
  /// the keyboard comes over them.
  final Widget? foot;

  @override
  State<CloudyScreen> createState() => _CloudyScreenState();
}

class _CloudyScreenState extends State<CloudyScreen> {
  // Kept between the frames of a keyboard, which only move the foot, so they
  // build no row. Every rebuild from above builds the body anew: one that is a
  // method of the app's state equals itself whatever that state has become.
  EdgeInsets? _padding;
  Widget _built = const SizedBox.shrink();

  final CloudyTabsPlace _tabs = CloudyTabsPlace();
  final GlobalKey _foot = GlobalKey();

  // Whether the foot is there for its tabs alone, whatever is round them.
  bool _onlyTabs() {
    var tabs = false;
    var more = false;
    void look(Element at) {
      switch (at.widget) {
        case CloudyTabBar():
          tabs = true;
        case CloudyFoot() || EditableText():
          more = true;
        case _ when !more:
          at.visitChildren(look);
      }
    }

    (_foot.currentContext as Element?)?.visitChildren(look);
    return tabs && !more;
  }

  @override
  void didUpdateWidget(CloudyScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _padding = null;
  }

  Widget _body(EdgeInsets padding) {
    if (_padding == padding) return _built;
    _padding = padding;
    final body = widget.body;
    return _built = Builder(
      builder: (context) => NotificationListener<ScrollMetricsNotification>(
        onNotification: (notification) {
          if (notification.depth == 0) {
            context.findAncestorRenderObjectOfType<_RenderFrame>()?.bodyScrolls(
              notification.metrics,
              Scrollable.maybeOf(notification.context)?.position,
            );
          }
          return false;
        },
        child: CloudyPageBody(child: body(context, padding)),
      ),
    );
  }

  // A row's mark and name leave from the card's first line, so the page's back
  // arrow comes in under them: that far down, the status bar included.
  static const double _clear = 36;

  @override
  Widget build(BuildContext context) => CloudyTabsScope(
    place: _tabs,
    child: CloudyPageKeyboard(child: Builder(builder: _page)),
  );

  Widget _page(BuildContext context) {
    final CloudyScreen(:head, :foot) = widget;
    final p = CloudyTokens.of(context).palette;
    final media = MediaQuery.of(context);
    final safe = media.padding;
    // The keyboard covers the safe area under it, which `padding` takes back as
    // it comes: what stands on the safe area stands still until it is covered.
    final under = math.max(safe.bottom, media.viewPadding.bottom);
    final floor = math.max(under, media.viewInsets.bottom);
    // Kept while only the height changes: a foot that grows builds nothing.
    double? width;
    late Widget made;
    return Material(
      color: p.bg,
      textStyle: CloudyType.reading.copyWith(color: p.text),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (width == constraints.maxWidth) return made;
          width = constraints.maxWidth;
          final wide = constraints.maxWidth - safe.left - safe.right;
          final beside = math.max<double>(0, (wide - CloudyLayout.column) / 2);
          final column = EdgeInsets.only(
            left: safe.left + beside,
            right: safe.right + beside,
          );
          final edges =
              column + const EdgeInsets.symmetric(horizontal: CloudySpace.edge);
          return made = MediaQuery(
            data: media.copyWith(
              padding: EdgeInsets.zero,
              viewPadding: EdgeInsets.zero,
              viewInsets: EdgeInsets.zero,
            ),
            child: _Frame(
              opening: cloudyOpeningOf(context),
              under: math.max(0, _clear - safe.top),
              ground: p.bg,
              fades: (head: head != null, foot: foot != null),
              keyboard: (high: media.viewInsets.bottom, over: floor - under),
              onlyTabs: _onlyTabs,
              head: RepaintBoundary(
                child: Padding(
                  padding: column + EdgeInsets.only(top: safe.top),
                  child: head == null
                      ? null
                      : ConstrainedBox(
                          constraints: const BoxConstraints(
                            minHeight: CloudyControls.head,
                          ),
                          child: head,
                        ),
                ),
              ),
              notice: RepaintBoundary(
                child: Padding(
                  padding: column,
                  // The line goes with the room's lower edge, out from under
                  // the head; words that need another line move it too.
                  child: CloudySwap(
                    room: CloudySwapRoom.glides,
                    inTurn: true,
                    alignment: Alignment.bottomCenter,
                    child: widget.notice,
                  ),
                ),
              ),
              foot: RepaintBoundary(
                key: _foot,
                child: Padding(
                  padding:
                      edges +
                      EdgeInsets.only(
                        top: foot == null ? 0 : CloudySpace.edge,
                        bottom: foot == null
                            ? media.viewInsets.bottom
                            : CloudySpace.edge + floor,
                      ),
                  child: foot == null
                      ? null
                      : CloudyKeyboardOver(
                          height: CloudyKeyboardOver.over(
                            media.viewInsets.bottom,
                            under,
                          ),
                          // What the stack says never lies on the foot.
                          child: CloudyToastClearance(child: foot),
                        ),
                ),
              ),
              body: RepaintBoundary(
                child: _body(
                  edges +
                      EdgeInsets.only(
                        top: head == null ? CloudySpace.edge / 2 : _softEdge,
                        bottom: foot == null
                            ? CloudySpace.edge + safe.bottom
                            : _softEdge,
                      ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

enum _Piece { body, notice, head, foot }

/// The space between what scrolls and the head or the foot, where a row on its
/// way under them fades out: a list at either end leaves it empty. It lies
/// beside them and never on them, or ghosts of the rows would run through the
/// head's second line.
const double _softEdge = CloudySpace.edge;

/// Where a page's body fades out.
typedef _Fades = ({bool head, bool foot});

/// How high the keyboard stands, and how much of that is over the safe area.
typedef _Keyboard = ({double high, double over});

class _Frame extends SlottedMultiChildRenderObjectWidget<_Piece, RenderBox> {
  const _Frame({
    required this.opening,
    required this.under,
    required this.ground,
    required this.fades,
    required this.keyboard,
    required this.onlyTabs,
    required this.head,
    required this.notice,
    required this.body,
    required this.foot,
  });

  final CloudyOpening? opening;
  final double under;
  final Color ground;
  final _Fades fades;
  final _Keyboard keyboard;
  final ValueGetter<bool> onlyTabs;
  final Widget head;
  final Widget notice;
  final Widget body;
  final Widget foot;

  @override
  Iterable<_Piece> get slots => _Piece.values;

  @override
  Widget childForSlot(_Piece slot) => switch (slot) {
    _Piece.body => body,
    _Piece.notice => notice,
    _Piece.head => head,
    _Piece.foot => foot,
  };

  @override
  _RenderFrame createRenderObject(BuildContext context) =>
      _RenderFrame(onlyTabs)
        ..opening = opening
        ..under = under
        ..ground = ground
        ..fades = fades
        ..keyboard = keyboard;

  @override
  void updateRenderObject(BuildContext context, _RenderFrame renderObject) =>
      renderObject
        ..opening = opening
        ..under = under
        ..ground = ground
        ..fades = fades
        ..keyboard = keyboard;
}

class _RenderFrame extends RenderBox
    with SlottedContainerRenderObjectMixin<_Piece, RenderBox> {
  _RenderFrame(this._onlyTabs);

  final ValueGetter<bool> _onlyTabs;

  /// What moves the page; null for a page nothing of ours moves.
  CloudyOpening? get opening => _opening;
  CloudyOpening? _opening;
  set opening(CloudyOpening? value) {
    if (identical(value, _opening)) return;
    if (attached) _leave();
    _opening = value;
    if (attached) _join();
    markNeedsPaint();
  }

  /// How much lower the head leaves its row than the page's top: read only
  /// while the page moves, which repaints it anyway.
  double under = 0;

  /// What the body fades into.
  Color get ground => _ground;
  Color _ground = const Color(0x00000000);
  set ground(Color value) {
    if (value == _ground) return;
    _ground = value;
    markNeedsPaint();
  }

  /// Which of its edges fade.
  _Fades get fades => _fades;
  _Fades _fades = (head: false, foot: false);
  set fades(_Fades value) {
    if (value == _fades) return;
    _fades = value;
    markNeedsLayout();
  }

  double get _below => _fades.foot ? _softEdge : 0;

  /// The keyboard over the page.
  _Keyboard get keyboard => _keyboard;
  _Keyboard _keyboard = (high: 0, over: 0);
  set keyboard(_Keyboard value) {
    if (value == _keyboard) return;
    _keyboard = value;
    markNeedsLayout();
  }

  // How far over the foot's upper edge the body ends, for a keyboard that has
  // come over tabs which stay.
  double _short = 0;

  bool get _footIsUnder => _short > 0;

  // Whether the body's list rests at its end and has more than fits.
  bool _atEnd = false;

  // The body's own list, for a notice that comes in over it.
  ScrollPosition? _list;

  /// Hears the body's list. A page already in sight keeps its way until it
  /// has arrived.
  void bodyScrolls(ScrollMetrics metrics, ScrollPosition? list) {
    if (list != null) _list = list;
    final atEnd =
        metrics.axisDirection == AxisDirection.up &&
        metrics.maxScrollExtent > 0;
    if (atEnd == _atEnd || (_mover?.showing ?? false)) return;
    _atEnd = atEnd;
    markNeedsPaint();
  }

  // The outermost frame of the page is the one its opening moves; a frame in a
  // tab of the page goes with it.
  void _join() {
    final opening = _opening;
    if (opening == null || opening.frame != null) return;
    opening
      ..frame = this
      ..addListener(markNeedsPaint);
    markNeedsCompositingBitsUpdate();
  }

  void _leave() {
    final opening = _opening;
    if (opening == null || !identical(opening.frame, this)) return;
    opening
      ..frame = null
      ..removeListener(markNeedsPaint);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    CloudyOpening.joinPage(_closedOver);
    _join();
  }

  @override
  void detach() {
    CloudyOpening.leavePage(_closedOver);
    _echo?.cancel();
    _echo = null;
    _leave();
    super.detach();
  }

  // Where a page over this one was closed a moment ago: the second half of a
  // double tap on its back lands here once that page is out of the way.
  Rect _place = Rect.zero;
  Timer? _echo;

  void _closedOver(Rect place) {
    _place = place;
    _echo?.cancel();
    _echo = Timer(kDoubleTapTimeout, () => _echo = null);
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (_echo != null && _place.contains(localToGlobal(position))) {
      result.add(BoxHitTestEntry(this, position));
      return true;
    }
    return super.hitTest(result, position: position);
  }

  RenderBox get _head => childForSlot(_Piece.head)!;
  RenderBox get _notice => childForSlot(_Piece.notice)!;
  RenderBox get _body => childForSlot(_Piece.body)!;
  RenderBox get _foot => childForSlot(_Piece.foot)!;

  // The order a screen reader and the paint take: the body lies under both.
  @override
  Iterable<RenderBox> get children => [
    for (final piece in const [
      _Piece.head,
      _Piece.notice,
      _Piece.body,
      _Piece.foot,
    ])
      ?childForSlot(piece),
  ];

  double _headBottom = 0;
  double _bodyTop = 0;
  double _footTop = 0;
  double? _noticeHeight;

  // A list that lies at its beginning goes down with the page. One that is
  // scrolled, or that a finger is on, stays where it is on the screen: its
  // window moves by [by], and it scrolls by as much in the same frame.
  void _holdList(double by) {
    final list = _list;
    if (by == 0 ||
        list == null ||
        list.axisDirection != AxisDirection.down ||
        !list.hasPixels ||
        !list.hasContentDimensions ||
        !list.context.storageContext.mounted) {
      return;
    }
    final over = list.pixels - list.minScrollExtent;
    if (by > 0) {
      if (over > 0 || list.isScrollingNotifier.value) list.correctBy(by);
    } else if (over > 0) {
      list.correctBy(math.max(by, -over));
    }
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    size = constraints.biggest;
    final loose = BoxConstraints(
      minWidth: size.width,
      maxWidth: size.width,
      maxHeight: size.height,
    );
    _head.layout(loose, parentUsesSize: true);
    _foot.layout(loose, parentUsesSize: true);
    _notice.layout(loose, parentUsesSize: true);
    final notice = _notice.size.height;
    _holdList(notice - (_noticeHeight ?? notice));
    _noticeHeight = notice;
    _headBottom = _head.size.height;
    _bodyTop = _headBottom + notice;
    // The foot is made to stand on the keyboard; tabs alone stay down.
    final stays = _keyboard.over > 0 && _fades.foot && _onlyTabs();
    final foot = _foot.size.height - (stays ? _keyboard.over : 0);
    _footTop = math.max(_bodyTop, size.height - foot);
    _short = stays
        ? (_footTop + _below - (size.height - _keyboard.high)).clamp(
            0,
            _footTop - _bodyTop,
          )
        : 0;
    _body
      ..layout(
        BoxConstraints.tightFor(
          width: size.width,
          height: _footTop - _short - _bodyTop + _below,
        ),
      )
      ..getDistanceToBaseline(TextBaseline.alphabetic, onlyReal: true);
  }

  // Tabs under a keyboard are not there for a screen reader either.
  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    for (final piece in children) {
      if (!_footIsUnder || !identical(piece, _foot)) visitor(piece);
    }
  }

  CloudyOpening? get _mover {
    final opening = _opening;
    return opening != null && identical(opening.frame, this) ? opening : null;
  }

  Offset _at(RenderBox piece) {
    final mover = _mover;
    final head = mover?.headShift(_head, under) ?? Offset.zero;
    if (identical(piece, _head)) return head;
    if (identical(piece, _notice)) return head + Offset(0, _headBottom);
    final foot = mover?.footShift() ?? Offset.zero;
    if (identical(piece, _foot)) return foot + Offset(0, _footTop);
    return (_atEnd ? foot : head) + Offset(0, _bodyTop);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final at = _at(child);
    transform.translateByDouble(at.dx, at.dy, 0, 1);
  }

  // The body shows between the head and the foot, wherever they stand.
  Rect get _window {
    final top = _at(_head).dy + _bodyTop;
    return Rect.fromLTRB(
      _at(_head).dx,
      top,
      _at(_head).dx + size.width,
      math.max(top, _at(_foot).dy - _short),
    );
  }

  // It fades out over the edge it keeps free there.
  Rect get _seen {
    final window = _window;
    return Rect.fromLTRB(
      window.left,
      window.top,
      window.right,
      window.bottom + _below,
    );
  }

  void _fadeOut(Canvas canvas, Rect seen) {
    void strip(Rect at, {required bool down}) => canvas.drawRect(
      at,
      Paint()
        ..shader = LinearGradient(
          begin: down ? Alignment.bottomCenter : Alignment.topCenter,
          end: down ? Alignment.topCenter : Alignment.bottomCenter,
          colors: [_ground, _ground.withValues(alpha: 0)],
        ).createShader(at),
    );
    if (_fades.head) {
      strip(seen.topLeft & Size(seen.width, _softEdge), down: false);
    }
    if (_below > 0) {
      strip(
        Rect.fromLTRB(seen.left, seen.bottom - _below, seen.right, seen.bottom),
        down: true,
      );
    }
  }

  @override
  Rect? describeApproximatePaintClip(RenderBox child) =>
      identical(child, _body) ? _window : null;

  final LayerHandle<ClipRectLayer> _clip = LayerHandle<ClipRectLayer>();
  final LayerHandle<OpacityLayer> _footFade = LayerHandle<OpacityLayer>();

  // The foot fades in on a layer of its own.
  @override
  bool get alwaysNeedsCompositing => _mover != null;

  @override
  void dispose() {
    _clip.layer = null;
    _footFade.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    _clip.layer = context.pushClipRect(needsCompositing, offset, _seen, (
      context,
      offset,
    ) {
      context.paintChild(_body, offset + _at(_body));
      _fadeOut(context.canvas, _seen.shift(offset));
    }, oldLayer: _clip.layer);
    context.paintChild(_notice, offset + _at(_notice));
    final foot = offset + _at(_foot);
    final shows = _mover?.footShows ?? 1;
    _footFade.layer = shows == 0 || shows == 1
        ? null
        : context.pushOpacity(
            foot,
            (shows * 255).round(),
            (context, at) => context.paintChild(_foot, at),
            oldLayer: _footFade.layer,
          );
    if (shows == 1) context.paintChild(_foot, foot);
    context.paintChild(_head, offset + _at(_head));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final live = _mover?.bodyLive ?? true;
    for (final piece in [
      _head,
      if (live) ...[_foot, _notice, _body],
    ]) {
      final hit = result.addWithPaintOffset(
        offset: _at(piece),
        position: position,
        hitTest: (result, at) => piece.hitTest(result, position: at),
      );
      if (hit) return true;
    }
    return false;
  }
}
