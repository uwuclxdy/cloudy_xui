// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The frame of a phone page: its head at the top, its foot at the bottom, its
// body between them, in one column on a wide window. While the page grows out
// of a row the frame hands its pieces to the edges they belong to: the head
// goes with the page's top, the foot with its bottom, and nothing is laid out
// for it.
//
// A foot with the package's own tabs floats over the body and folds as a person
// reads on (foot_fold.dart). On iOS 26+ Apple's bars are glass: a head that is
// a top bar and a foot that is a tab bar, whatever is round them, float too.
// The body has the heights of what floats in its padding, and is built once
// that is laid out, so it has them in the frame they change in.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui show Gradient;

import 'package:cloudy_xui/src/composer_box.dart' show cloudySlimHigh;
import 'package:cloudy_xui/src/field.dart' show CloudyField;
import 'package:cloudy_xui/src/field_box.dart' show CloudyTextLine;
import 'package:cloudy_xui/src/foot.dart'
    show CloudyFoot, CloudyFootPlace, CloudyKeyboardOver;
import 'package:cloudy_xui/src/foot_fold.dart';
import 'package:cloudy_xui/src/input.dart' show CloudyInput;
import 'package:cloudy_xui/src/list_end.dart';
import 'package:cloudy_xui/src/marks.dart' show cloudyDraws;
import 'package:cloudy_xui/src/native_bar.dart'
    show CloudyBarInset, CloudyBarsOver, cloudyNativeApple;
import 'package:cloudy_xui/src/opening.dart';
import 'package:cloudy_xui/src/page_keyboard.dart';
import 'package:cloudy_xui/src/page_room.dart' show CloudyPageBody;
import 'package:cloudy_xui/src/reduce_motion.dart' show cloudyReduceMotion;
import 'package:cloudy_xui/src/screen_notice.dart' show CloudyScreenNotice;
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/tab_bar.dart' show CloudyTabBar;
import 'package:cloudy_xui/src/tab_pages.dart'
    show CloudyTabsPlace, CloudyTabsScope;
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/toast.dart' show CloudyToastClearance;
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/top_bar.dart' show CloudyTopBar;
import 'package:flutter/foundation.dart'
    show kDebugMode, precisionErrorTolerance;
import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';

/// Builds a page's body with the padding its scroller takes: [CloudySpace.edge]
/// to the sides, more in a wide window so the content keeps its column, the
/// strips under the head and over the foot where what scrolls fades out, the
/// safe area under the last row when the page has no foot, the height of a foot
/// with tabs, which floats over the body, and those of Apple's bars on iOS 26+,
/// which do too.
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
/// Give the `padding` to what scrolls: the page runs on under a foot with tabs,
/// and on an iPhone with iOS 26+ under Apple's top bar, and only the `padding`
/// keeps its first and last row clear of them. To bring a block into sight call
/// `context.findRenderObject()!.showOnScreen()` with the block's `context` and
/// no duration: it comes to rest clear of the bars, where
/// `Scrollable.ensureVisible` stops under them.
///
/// In a window wider than [CloudyLayout.column] its content stands in a centred
/// column of the phone's own sizes, and the body still scrolls under a mouse
/// anywhere in the window. The page clears the status bar and the keyboard by
/// itself: its body sees no safe area. The system's icons stand out against the
/// theme. A page that chooses them itself puts an
/// `AnnotatedRegion<SystemUiOverlayStyle>` at the top of its body; a region
/// round the whole page does not win.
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
  /// not from now, or the connection is gone.
  ///
  /// It comes and goes by itself when this turns from null and back. The page
  /// moves down for it; a list that is scrolled, or that a finger is on, stays
  /// where it is under the finger, and the line comes in over its top.
  final CloudyScreenNotice? notice;

  /// The body, between the head and the foot.
  final CloudyScreenBody body;

  /// What stands at the page's bottom: a typing box, a search box, the tabs. It
  /// lies [CloudySpace.edge] off the sides and off the safe area or the
  /// keyboard.
  ///
  /// Tabs, alone or in a `CloudyFoot`, float over the body and the keyboard
  /// comes over them. As a person scrolls the page's own list on they fold into
  /// one round button, and as they go back they unfold.
  final Widget? foot;

  @override
  State<CloudyScreen> createState() => _CloudyScreenState();
}

class _CloudyScreenState extends State<CloudyScreen>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  late final CloudyFootFold _fold = CloudyFootFold(
    this,
    vsync: this,
    pages: (list) => _render?.isPage(list) ?? false,
  );

  _RenderFrame? get _render =>
      _frame.currentContext?.findRenderObject() as _RenderFrame?;

  // Kept between the frames of a keyboard, which only move the foot, so they
  // build no row. Every rebuild from above builds the body anew: one that is a
  // method of the app's state equals itself whatever that state has become.
  (EdgeInsets, bool)? _padding;
  Widget _built = const SizedBox.shrink();

  final CloudyTabsPlace _tabs = CloudyTabsPlace();
  final GlobalKey _frame = GlobalKey();
  final GlobalKey _head = GlobalKey();
  final GlobalKey _foot = GlobalKey();

  _Holds _inHead() => _look<CloudyTopBar>(_head);
  _Holds _inFoot() => _look<CloudyTabBar>(_foot);

  // What is in the head or the foot, whatever is round it.
  static _Holds _look<Bar extends Widget>(GlobalKey piece) {
    var (bar, typed, more, lined) = (false, false, false, false);
    var held = false;
    void look(Element at) {
      switch (at.widget) {
        case final Bar found:
          bar = true;
          if (found case CloudyTopBar(:final meta, :final mark, :final end)) {
            // A text stands in Apple's bar itself.
            lined = lined || (meta is Widget ? meta : mark ?? end) != null;
          }
        case CloudyFoot():
          typed = true;
          held = CloudyFootPlace.holdsTabs(at);
        case EditableText():
          typed = true;
        case _ when !typed:
          var last = at is RenderObjectElement;
          at.visitChildren((child) {
            last = false;
            look(child);
          });
          // A gap draws nothing.
          final gap =
              at.renderObject is RenderConstrainedBox ||
              at.renderObject is RenderPadding;
          more = more || at.widget is RichText || last && !gap;
      }
    }

    (piece.currentContext as Element?)?.visitChildren(look);
    final only = bar && !typed;
    return (only: only, alone: only && !more, held: held, lined: lined);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    FocusManager.instance.addListener(_focused);
    assert(_looksUnderFoot(), 'reports by itself');
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    FocusManager.instance.removeListener(_focused);
    _fold.dispose();
    super.dispose();
  }

  // A key that takes the focus to a row brings it to the list's own edge, which
  // lies under a foot that floats.
  void _focused() {
    final focus = FocusManager.instance.primaryFocus;
    if (_fold.circle == 0 || focus is FocusScopeNode || !_byKey) return;
    var here = false;
    focus?.context?.visitAncestorElements(
      (at) => !(here = at == _frame.currentContext),
    );
    if (here) focus!.context!.findRenderObject()?.showOnScreen();
  }

  static bool get _byKey =>
      FocusManager.instance.highlightMode == FocusHighlightMode.traditional;

  // iOS: a tap on the clock.
  @override
  void handleStatusBarTap() {
    final onTop = CloudyOpener.routesAround(context)
        .every((route) => route.isCurrent);
    if (!onTop) return;
    _render?.toStart(
      cloudyReduceMotion(context) ? Duration.zero : CloudyMotion.toEnd,
    );
  }

  @override
  void didUpdateWidget(CloudyScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _padding = null;
  }

  // [over] is what lies under the bars that float, and [beside] the room
  // besides.
  Widget _body(EdgeInsets beside, EdgeInsets over, {required bool settling}) {
    final padding = beside + over;
    if (_padding == (padding, settling)) return _built;
    _padding = (padding, settling);
    final body = widget.body;
    final given = kDebugMode ? _Watched(padding, _take) : padding;
    return _built = Builder(
      builder: (context) => NotificationListener<ScrollMetricsNotification>(
        onNotification: (notification) {
          final frame = context.findAncestorRenderObjectOfType<_RenderFrame>()
            ?..hearList(notification);
          assert(_takesPadding(frame, notification), 'reports by itself');
          return false;
        },
        child: NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            _fold.hear(notification);
            return false;
          },
          child: Listener(
            onPointerDown: _fold.touch,
            child: CloudyUnderBars(
              over,
              settling: settling,
              taken: () => _taken = _tookFoot = true,
              child: CloudyListEnds(
                ends: CloudyEnds.all,
                child: CloudyPageBody(child: body(context, given)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Debug builds only: whether anything in the body has asked how much room to
  // leave over its first row, and under its last one, and whether the app's
  // author has been told of one that has not.
  bool _taken = false;
  bool _tookFoot = false;
  bool _told = false;

  void _take({required bool foot}) => foot ? _tookFoot = true : _taken = true;

  // Reports, once, a list that goes on under a foot which floats and leaves no
  // room for it at its end, or whose first words lie under the top bar, or
  // would on an iPhone. Words alone: a picture may be meant to go on under the
  // bar.
  bool _takesPadding(_RenderFrame? frame, ScrollMetricsNotification of) {
    final ScrollMetricsNotification(:depth, :metrics, :context) = of;
    if (_told || metrics.axis != Axis.vertical) return true;
    final list = context.findAncestorStateOfType<ScrollableState>();
    final foot =
        !_tookFoot && list != null && (frame?.coversFoot(list) ?? false);
    final ignores =
        foot ||
        depth == 0 &&
            metrics.axisDirection == AxisDirection.down &&
            !_taken &&
            metrics.extentBefore == 0 &&
            _inHead().alone &&
            (frame?.coversWords(context.findRenderObject()) ?? false);
    if (!ignores) return true;
    final covers = foot
        ? 'The foot covers the last row'
        : cloudyNativeApple()
        ? 'The top bar covers the first row'
        : 'On an iPhone with iOS 26+ the top bar would cover the first row';
    _tell(_ofList(covers));
    return true;
  }

  static String _ofList(String covers) =>
      '$covers of this list. Give it the padding: '
      'body: (context, padding) => ListView(padding: padding, ...).';

  // Looks after every frame for what lies under the open foot, and reports it
  // once nothing moves any more, or, in an app that never rests, once it has
  // been there this many frames.
  static const int _long = 120;
  int _seen = 0;

  bool _looksUnderFoot() {
    final binding = WidgetsBinding.instance;
    binding.addPostFrameCallback((_) {
      if (!mounted || _told) return;
      final what = _render == null ? null : _under(_render!);
      _seen = what == null ? 0 : _seen + 1;
      final stays = _seen > _long || !binding.hasScheduledFrame;
      if (what != null && stays) _tell(what);
      _looksUnderFoot();
    });
    return true;
  }

  String? _under(_RenderFrame frame) {
    if (frame.underFoot case final words?) {
      return 'The foot covers "$words". Put the body into the padding: '
          'body: (context, padding) => Padding(padding: padding, child: ...).';
    }
    // One reader of the padding speaks for no other list.
    bool ends(ScrollPosition at) =>
        frame.coversFoot(at.context as ScrollableState, taken: true);
    return _tookFoot && frame.lists.any(ends)
        ? _ofList('The foot covers the last row')
        : null;
  }

  void _tell(String what) {
    _told = true;
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: FlutterError(
          'The body of a CloudyScreen ignores its padding.\n$what',
        ),
        library: 'cloudy_xui',
        context: ErrorDescription('while looking at the body of a page'),
      ),
    );
  }

  // The foot stays open while a key has the focus in it.
  Widget _watched(Widget foot) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    includeSemantics: false,
    onFocusChange: (has) => _fold.hold(_Holder.focus, on: has && _byKey),
    child: foot,
  );

  // A row's mark and name leave from the card's first line, so the page's back
  // arrow comes in under them: that far down, the status bar included.
  static const double _clear = 36;

  @override
  Widget build(BuildContext context) {
    // Android names the icons, iOS the ground under them.
    final ground = Theme.of(context).brightness;
    final icons = ground == Brightness.light
        ? Brightness.dark
        : Brightness.light;
    const clear = Color(0x00000000);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: clear,
        systemNavigationBarColor: clear,
        statusBarIconBrightness: icons,
        systemNavigationBarIconBrightness: icons,
        statusBarBrightness: ground,
      ),
      child: CloudyTabsScope(
        place: _tabs,
        child: CloudyPageKeyboard(
          child: CloudyListEnds.long(child: Builder(builder: _page)),
        ),
      ),
    );
  }

  Widget _page(BuildContext context) {
    final CloudyScreen(:head, :foot) = widget;
    final p = CloudyTokens.of(context).palette;
    final media = MediaQuery.of(context);
    // The bars of a page round this one, which float over it.
    final over = CloudyUnderBars.of(context);
    final clock = media.padding.top;
    final safe = media.padding + over;
    // The keyboard covers the safe area under it, which `padding` takes back as
    // it comes: what stands on the safe area stands still until it is covered.
    final under = math.max(safe.bottom, media.viewPadding.bottom + over.bottom);
    final floor = math.max(under, media.viewInsets.bottom);
    _fold
      ..under = under
      ..slim = cloudySlimHigh(
        CloudyTextLine.of(context, CloudyType.reading).height,
      )
      // Over a thin gesture bar the tabs stand at one height, whatever it is.
      ..low = under < _thin ? _low : under + CloudySpace.edge
      ..hold(_Holder.reader, on: media.accessibleNavigation)
      ..hold(_Holder.keyboard, on: media.viewInsets.bottom > 0);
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
              key: _frame,
              opening: cloudyOpeningOf(context),
              under: math.max(0, _clear - safe.top),
              ground: p.bg,
              clock: clock,
              fades: (head: head != null, foot: foot != null),
              keyboard: (high: media.viewInsets.bottom, over: floor - under),
              fold: _fold,
              // With no head of its own the page runs on under the bar that
              // floats over it.
              inHead: head == null
                  ? () => (
                      only: false,
                      alone: safe.top > clock,
                      held: false,
                      lined: false,
                    )
                  : _inHead,
              inFoot: _inFoot,
              head: RepaintBoundary(
                key: _head,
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
                child: LayoutBuilder(
                  builder: (context, room) {
                    final stands = (room as _Room).stands;
                    return Padding(
                      padding: switch (stands) {
                        // Apple places its own bar, from the screen's edge.
                        _Stands.apple => EdgeInsets.zero,
                        _Stands.floats =>
                          edges + EdgeInsets.only(bottom: _fold.low),
                        _Stands.docks =>
                          edges +
                              EdgeInsets.only(
                                top: foot == null ? 0 : CloudySpace.edge,
                                bottom: foot == null
                                    ? media.viewInsets.bottom
                                    : CloudySpace.edge + floor,
                              ),
                      },
                      child: foot == null
                          ? null
                          : CloudyKeyboardOver(
                              height: CloudyKeyboardOver.over(
                                media.viewInsets.bottom,
                                under,
                              ),
                              child: CloudyBarInset(
                                bottom: stands == _Stands.apple ? under : 0,
                                child: CloudyFootScope(
                                  fold: _fold,
                                  floats: stands == _Stands.floats,
                                  // What the stack says never lies on the foot.
                                  child: _watched(
                                    CloudyToastClearance(child: foot),
                                  ),
                                ),
                              ),
                            ),
                    );
                  },
                ),
              ),
              body: RepaintBoundary(
                child: LayoutBuilder(
                  builder: (context, room) => _body(
                    edges +
                        EdgeInsets.only(
                          top: head == null ? CloudySpace.edge / 2 : _softEdge,
                          bottom: foot == null
                              ? CloudySpace.edge + safe.bottom
                              : _softEdge,
                        ),
                    (room as _Room).over,
                    settling: room.settling,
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

/// What of the page itself holds its foot open.
enum _Holder { reader, keyboard, focus }

/// How a foot stands: under the body, over it, or over it as Apple's bar.
enum _Stands { docks, floats, apple }

/// The space between what scrolls and the head or the foot, where a row on its
/// way under them fades out: a list at either end leaves it empty. It lies
/// beside them and never on them, or ghosts of the rows would run through the
/// head's second line.
const double _softEdge = CloudySpace.edge;

/// The height of a safe area under which it is a gesture bar, and how high tabs
/// that float stand over the screen's edge there.
const double _thin = 32;
const double _low = 14;

/// Where a page's body fades out.
typedef _Fades = ({bool head, bool foot});

/// How high the keyboard stands, and how much of that is over the safe area.
typedef _Keyboard = ({double high, double over});

/// Whether a head or a foot is there for its bar, though something may be drawn
/// beside it, whether the bar is alone in it, whether a [CloudyFoot] holds it,
/// and whether a line of ours stands under it on the page's ground.
typedef _Holds = ({bool only, bool alone, bool held, bool lined});

/// The room a page gives its foot, and its body: how much of the body's top and
/// bottom lies under bars that float.
class _Room extends BoxConstraints {
  _Room.piece(Size size, {this.stands = _Stands.docks})
    : over = EdgeInsets.zero,
      settling = false,
      super(minWidth: size.width, maxWidth: size.width, maxHeight: size.height);

  _Room.body(super.size, this.over, {required this.settling})
    : stands = _Stands.docks,
      super.tight();

  final _Stands stands;
  final EdgeInsets over;
  final bool settling;

  // What is built with the room is built anew as this changes.
  @override
  bool operator ==(Object other) =>
      other is _Room &&
      super == other &&
      stands == other.stands &&
      over == other.over &&
      settling == other.settling;

  @override
  int get hashCode => Object.hash(super.hashCode, stands, over, settling);
}

/// Tells the pages in a page's body how much of them lies under its bars.
/// Internal.
class CloudyUnderBars extends InheritedWidget {
  /// Marks a body under [over], told as [taken].
  const CloudyUnderBars(
    this.over, {
    required this.taken,
    required super.child,
    this.settling = false,
    super.key,
  });

  /// How much of the page lies under its bars.
  final EdgeInsets over;

  /// Hears that a page has made room for it.
  final VoidCallback taken;

  /// Whether a part of the foot is on its way in or out.
  final bool settling;

  /// The room under the bars over [context], heard as taken.
  static EdgeInsets of(BuildContext context) {
    final bars = context.dependOnInheritedWidgetOfExactType<CloudyUnderBars>();
    bars?.taken();
    return bars?.over ?? EdgeInsets.zero;
  }

  @override
  bool updateShouldNotify(CloudyUnderBars oldWidget) =>
      over != oldWidget.over || settling != oldWidget.settling;
}

/// A padding that tells when its [top] or its [bottom] is read.
class _Watched extends EdgeInsets {
  _Watched(EdgeInsets of, this._read)
    : super.fromLTRB(of.left, of.top, of.right, of.bottom);

  final void Function({required bool foot}) _read;

  @override
  double get top {
    _read(foot: false);
    return super.top;
  }

  @override
  double get bottom {
    _read(foot: true);
    return super.bottom;
  }
}

class _Frame extends SlottedMultiChildRenderObjectWidget<_Piece, RenderBox> {
  const _Frame({
    required super.key,
    required this.opening,
    required this.under,
    required this.ground,
    required this.clock,
    required this.fades,
    required this.keyboard,
    required this.fold,
    required this.inHead,
    required this.inFoot,
    required this.head,
    required this.notice,
    required this.body,
    required this.foot,
  });

  final CloudyOpening? opening;
  final double under;
  final Color ground;
  final double clock;
  final _Fades fades;
  final _Keyboard keyboard;
  final CloudyFootFold fold;
  final ValueGetter<_Holds> inHead;
  final ValueGetter<_Holds> inFoot;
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
      _RenderFrame(inFoot, fold)..take(this);

  @override
  void updateRenderObject(BuildContext context, _RenderFrame renderObject) =>
      renderObject.take(this);
}

/// The clip around the body: it hides what is drawn above the body's window,
/// and still lets an annotation a page puts at the top of its body be found
/// under the clock: above [top], the body's own coordinates are the page's.
class _BodyClip extends ClipRectLayer {
  /// Where the body's box starts in the layer's coordinates.
  double top = 0;

  /// How far the body's box lies below the page's top.
  Offset look = Offset.zero;

  @override
  bool findAnnotations<S extends Object>(
    AnnotationResult<S> result,
    Offset localPosition, {
    required bool onlyFirst,
  }) {
    final at = localPosition.dy < top ? localPosition + look : localPosition;
    for (var child = lastChild; child != null; child = child.previousSibling) {
      final absorbed = child.findAnnotations<S>(
        result,
        at,
        onlyFirst: onlyFirst,
      );
      if (absorbed) return true;
      if (onlyFirst && result.entries.isNotEmpty) return absorbed;
    }
    return false;
  }
}

class _RenderFrame extends RenderBox
    with SlottedContainerRenderObjectMixin<_Piece, RenderBox>, CloudyBarsOver {
  _RenderFrame(this._inFoot, this._fold);

  final ValueGetter<_Holds> _inFoot;
  final CloudyFootFold _fold;
  late ValueGetter<_Holds> _inHead;

  void take(_Frame frame) {
    _inHead = frame.inHead;
    opening = frame.opening;
    under = frame.under;
    ground = frame.ground;
    clock = frame.clock;
    fades = frame.fades;
    keyboard = frame.keyboard;
  }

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

  double get _below =>
      _fades.foot && _footStands == _Stands.docks ? _softEdge : 0;

  /// How high the status bar is: the head brings no ground under it.
  double clock = 0;

  // Whether the head is Apple's glass over the body, and how the foot stands.
  bool _headFloats = false;
  _Stands _footStands = _Stands.docks;

  // How much the head stands on the page's ground, down to an edge where the
  // rows fade out: whole, but where Apple's bar floats over them with no line
  // of ours under it. A notice on its way brings the ground along, which is
  // whole before a word of the notice shows.
  double _grounded = 0;
  static const double _least = 2 * _softEdge;

  /// The keyboard over the page.
  _Keyboard get keyboard => _keyboard;
  _Keyboard _keyboard = (high: 0, over: 0);
  set keyboard(_Keyboard value) {
    if (value == _keyboard) return;
    _keyboard = value;
    markNeedsLayout();
  }

  // How far over the foot's upper edge the body ends, for a keyboard that has
  // come over tabs which stay; less than none where it goes on under them.
  double _short = 0;

  // How much of the body's lower end lies under the package's own tabs, which
  // float, or under the keyboard: as much as the open foot takes at rest,
  // whatever stands over it now. The body's lower edge goes along instead, so a
  // keyboard on its way and a box that grows build nothing in it. Only one that
  // grows by more than there is room for adds a step, and one that comes or
  // goes with a tab changes it once it stands.
  double _over = 0;
  static const double _step = 96;

  double _overFor(double need) {
    if (_over > 0 && _fold.comes) return _over;
    final rest = _fold.rest;
    final more = need - rest - precisionErrorTolerance;
    return rest + math.max(0, (more / _step).ceil()) * _step;
  }

  /// Whether the lowest row [list] shows lies under the open foot. Where the
  /// page has [taken] the padding somewhere, only words a list leaves there at
  /// its end tell that this one did not.
  bool coversFoot(ScrollableState list, {bool taken = false}) {
    if (_footStands != _Stands.floats || _fold.comes || !draws(list)) {
      return false;
    }
    // Of the two lists of a [NestedScrollView] the inner one has the rows.
    final context = list.context as Element;
    final over = Scrollable.maybeOf(context, axis: Axis.vertical);
    final nested = context.findAncestorStateOfType<NestedScrollViewState>();
    if ((nested == null) != (over == null) ||
        context.findAncestorWidgetOfExactType<EditableText>() != null) {
      return false;
    }
    final at = list.position;
    final left = _fromTop(at) ? at.extentAfter : at.extentBefore;
    if (taken && left > precisionErrorTolerance) return false;
    final box = context.renderObject! as RenderBox;
    var low = double.negativeInfinity;
    void look(RenderObject at) {
      final ends = taken
          ? at is RenderParagraph
          : at.parent is RenderSliver || at.parent is RenderAbstractViewport;
      if (at == box || at is! RenderBox || !ends) return at.visitChildren(look);
      final end = math.min(bottomOf(at), bottomOf(box));
      // A row that is kept alive out of sight stands nowhere.
      if (end > low) low = end;
    }

    look(box);
    return low > _footTop + 1;
  }

  /// The first words that lie under the open foot and in no list, or what a
  /// field there is called; null while the page moves. Debug builds only.
  String? get underFoot {
    if (_footStands != _Stands.floats || (_mover?.flying ?? false)) return null;
    final top = size.height - _fold.rest + 1;
    String? found;
    // Whether there are words, a field or a list in [at].
    bool look(RenderObject at) {
      if (at.debugNeedsLayout) return false;
      // The pages of a [PageView] are no list.
      final pages = at is RenderViewportBase && at.axis == Axis.horizontal;
      if (at is RenderAbstractViewport && !pages) return true;
      if (at is RenderBox && (at is RenderParagraph || at is RenderEditable)) {
        if (bottomOf(at) > top) found ??= _nameOf(at);
        return true;
      }
      final parts = <RenderObject>[];
      at.visitChildren(parts.add);
      var says = false;
      for (final part in at is RenderStack ? parts.reversed : parts) {
        if (!cloudyDraws(at, part) || !look(part)) continue;
        says = true;
        // What lies behind a part that fills a stack is there to be looked at.
        if (at is RenderStack && at.size == (part as RenderBox).size) break;
      }
      return says;
    }

    look(_body);
    return found;
  }

  // The words [at] draws, or what a field with none is called.
  static String? _nameOf(RenderBox at) {
    final here = (at.debugCreator! as DebugCreator).element;
    final input = here.findAncestorWidgetOfExactType<CloudyInput>();
    return [
      if (at is RenderParagraph) at.text.toPlainText(),
      if (at is RenderEditable) ...[
        if (!at.obscureText) ?at.text?.toPlainText(),
        ?here.findAncestorWidgetOfExactType<CloudyField>()?.label,
        ?input?.semanticLabel,
        ?input?.placeholder,
      ],
    ].where(RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch).firstOrNull;
  }

  bool get _footIsUnder => _short > 0;

  // A list that starts at its end (a chat) stays where it is, whatever comes
  // over it.
  static bool _fromTop(ScrollPosition list) =>
      list.axisDirection == AxisDirection.down;

  // Whether the body goes with the foot: its list starts at its end and has
  // more than fits. A page already in sight keeps its way until it has arrived.
  bool? _way;
  bool get _withFoot {
    final mover = _mover;
    if (mover == null || !mover.showing) _way = null;
    if (mover == null || !mover.flying) return false;
    if (_way case final way?) return way;
    final list = lists.firstOrNull;
    final way = list != null && !_fromTop(list) && list.maxScrollExtent > 0;
    if (mover.showing) _way = way;
    return way;
  }

  /// Takes the body's list to its start, if it is what a person sees.
  void toStart(Duration duration) {
    final list = lists.where(_fromTop).where(_inSight).firstOrNull;
    unawaited(
      list?.moveTo(
        list.minScrollExtent,
        duration: duration,
        curve: Curves.easeOutCubic,
      ),
    );
  }

  // Whether no menu or page is laid over [list].
  bool _inSight(ScrollPosition list) {
    final storage = list.context.storageContext;
    final box = storage.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return false;
    final shown = MatrixUtils.transformRect(getTransformTo(null), _window);
    final rect = shown.intersect(box.localToGlobal(Offset.zero) & box.size);
    if (rect.isEmpty) return false;
    final hit = HitTestResult();
    WidgetsBinding.instance.hitTestInView(
      hit,
      rect.center,
      View.of(storage).viewId,
    );
    return hit.path.any((entry) => entry.target == box);
  }

  /// Whether the first words of [list] lie under the head, or would if the body
  /// went on under it.
  bool coversWords(RenderObject? list) {
    var covers = false;
    void look(RenderObject at) {
      if (covers) return;
      if (at is RenderParagraph && at.hasSize && !at.size.isEmpty) {
        final top = at.localToGlobal(Offset.zero, ancestor: this).dy;
        covers = top - _bodyTop < _headBottom;
        return;
      }
      at.visitChildren(look);
    }

    list?.visitChildren(look);
    return covers;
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

  @override
  EdgeInsets get barsOver => EdgeInsets.only(
    top: _headFloats ? _headBottom : 0,
    bottom: _footStands == _Stands.floats ? _over : math.max(0, -_short),
  );

  @override
  RenderBox get body => _body;

  // How far down the head goes, and the notice under it.
  double _headBottom = 0;
  double _top = 0;
  double _bodyTop = 0;
  double _footTop = 0;
  double? _noticeHeight;

  // Where the first row lies in a list at its start.
  double? _first;

  // A list that lies at its beginning goes down with the page. One that is
  // scrolled, or that a finger is on, stays where it is on the screen: its
  // window moves by [by], and it scrolls by as much in the same frame.
  void _holdList(double by) {
    final list = by == 0 ? null : lists.where(_fromTop).firstOrNull;
    if (list == null) return;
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
    final glass = cloudyNativeApple();
    final room = _Room.piece(size);
    _head.layout(room, parentUsesSize: true);
    _notice.layout(room, parentUsesSize: true);
    _foot.layout(_Room.piece(size, stands: _footStands), parentUsesSize: true);
    // What is in the foot is known once it is built.
    final foot = _fades.foot ? _inFoot() : null;
    final alone = foot?.alone ?? false;
    final stands = glass
        ? (alone ? _Stands.apple : _Stands.docks)
        : alone || (foot?.held ?? false)
        ? _Stands.floats
        : _Stands.docks;
    if (stands != _footStands) {
      _footStands = stands;
      _foot.layout(_Room.piece(size, stands: stands), parentUsesSize: true);
    }
    final floats = stands == _Stands.floats;
    if (!floats) _fold.stand();
    _headBottom = _head.size.height;
    final notice = _notice.size.height;
    final top = _top = _headBottom + notice;
    final floated = _headFloats;
    final head = glass ? _inHead() : null;
    _headFloats = head?.alone ?? false;
    _grounded = switch (head) {
      _Holds(alone: true, lined: false) => math.min(1, notice / _least),
      _ => _fades.head ? 1 : 0,
    };
    final first = top + (_fades.head ? _softEdge : CloudySpace.edge / 2);
    _holdList(
      floated || _headFloats
          ? first - (_first ?? first)
          : notice - (_noticeHeight ?? notice),
    );
    _first = first;
    _noticeHeight = notice;
    _bodyTop = _headFloats ? notice : top;
    // The foot is made to stand on the keyboard; tabs alone stay down.
    final stays =
        stands == _Stands.docks && _keyboard.over > 0 && (foot?.only ?? false);
    final high = _foot.size.height - (stays ? _keyboard.over : 0);
    _footTop = math.max(top, size.height - high);
    final edge = size.height - _keyboard.high;
    _short = floats
        ? _footTop - math.max(top, edge)
        : stands == _Stands.apple
        ? edge < _footTop
              ? _footTop - math.max(top, edge)
              : _footTop - size.height
        : stays
        ? (_footTop + _below - edge).clamp(0, _footTop - top)
        : 0;
    if (floats) _over = _overFor(math.max(0, -_short));
    final bottom = floats
        ? _footTop - math.max(0, _short) + _over
        : _footTop - _short;
    _body
      ..layout(
        _Room.body(
          Size(size.width, bottom - _bodyTop + _below),
          barsOver,
          settling: _fades.foot && _fold.settling,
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
    return (_withFoot ? foot : head) + Offset(0, _bodyTop);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final at = _at(child);
    transform.translateByDouble(at.dx, at.dy, 0, 1);
  }

  // The body shows between the head and the foot, wherever they stand: what
  // lies under Apple's glass nobody has read. Round a foot that folds it shows
  // down to its own end.
  Rect get _window {
    final top = _at(_head).dy + _top;
    final short = _footStands == _Stands.floats ? _short : math.max(0, _short);
    return Rect.fromLTRB(
      _at(_head).dx,
      top,
      _at(_head).dx + size.width,
      math.max(top, _at(_foot).dy - short),
    );
  }

  // It fades out over the edge it keeps free there, or goes on under the glass.
  Rect get _seen {
    final window = _window;
    return Rect.fromLTRB(
      window.left,
      _headFloats && _grounded < 1 ? _at(_head).dy : window.top,
      window.right,
      math.max(window.bottom, _at(_foot).dy - _short) + _below,
    );
  }

  void _fadeOut(Canvas canvas, Rect seen) {
    void strip(Rect at, Color from, {required bool down}) => canvas.drawRect(
      at,
      Paint()
        ..shader = LinearGradient(
          begin: down ? Alignment.bottomCenter : Alignment.topCenter,
          end: down ? Alignment.topCenter : Alignment.bottomCenter,
          colors: [from, from.withValues(alpha: 0)],
        ).createShader(at),
    );
    if (_grounded > 0) {
      final edge = seen.topLeft + Offset(0, _window.top - _seen.top);
      strip(edge & Size(seen.width, _softEdge), _headGround, down: false);
    }
    if (_below > 0) {
      strip(
        Rect.fromLTRB(seen.left, seen.bottom - _below, seen.right, seen.bottom),
        _ground,
        down: true,
      );
    }
  }

  Color get _headGround =>
      _grounded == 1 ? _ground : _ground.withValues(alpha: _grounded);

  @override
  Rect? describeApproximatePaintClip(RenderBox child) =>
      identical(child, _body) ? _window : null;

  final LayerHandle<ClipRectLayer> _clip = LayerHandle<ClipRectLayer>();
  final LayerHandle<ClipRectLayer> _line = LayerHandle<ClipRectLayer>();
  final LayerHandle<OpacityLayer> _footFade = LayerHandle<OpacityLayer>();

  // The foot fades in on a layer of its own.
  @override
  bool get alwaysNeedsCompositing => _mover != null;

  @override
  void dispose() {
    _clip.layer = null;
    _line.layer = null;
    _footFade.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final clip = _seen.shift(offset);
    void body(PaintingContext context, Offset offset) {
      context.paintChild(_body, offset + _at(_body));
      _fadeOut(context.canvas, _seen.shift(offset));
    }

    if (needsCompositing) {
      final layer = (_clip.layer as _BodyClip?) ?? _BodyClip();
      final look = _at(_body);
      layer
        ..clipRect = clip
        ..clipBehavior = Clip.hardEdge
        ..look = look
        ..top = offset.dy + look.dy;
      _clip.layer = layer;
      context.pushLayer(layer, body, offset, childPaintBounds: clip);
    } else {
      _clip.layer = null;
      context.pushClipRect(false, offset, _seen, body);
    }
    if (_headFloats) {
      final head = offset + _at(_head);
      final notice = offset + _at(_notice);
      if (_grounded < 1) {
        final high = _window.top - _seen.top;
        context.canvas
          ..drawRect(head & Size(size.width, clock), Paint()..color = _ground)
          ..drawRect(
            head & Size(size.width, high),
            Paint()..color = _headGround,
          );
      }
      // The notice comes out from under Apple's bar, which would show it.
      _line.layer = context.pushClipRect(
        needsCompositing,
        notice,
        Offset.zero & _notice.size,
        (context, at) => context.paintChild(_notice, at),
        oldLayer: _line.layer,
      );
    } else {
      context.paintChild(_notice, offset + _at(_notice));
    }
    final foot = offset + _at(_foot);
    final shows = _mover?.footShows ?? 1;
    _footFade.layer = shows == 0 || shows == 1
        ? null
        : context.pushOpacity(
            foot,
            (shows * 255).round(),
            _paintFoot,
            oldLayer: _footFade.layer,
          );
    if (shows == 1) _paintFoot(context, foot);
    context.paintChild(_head, offset + _at(_head));
  }

  // The page's ground comes in over the rows under a foot that floats, so that
  // no word of theirs runs into one of the foot. Its places are those of the
  // open foot, folded or not.
  void _paintFoot(PaintingContext context, Offset offset) {
    if (_footStands == _Stands.floats) {
      final CloudyFootFold(:low, :circle, box: (:share, :lift)) = _fold;
      final Size(:width, :height) = _foot.size;
      const over = 2 * _softEdge;
      final at = Rect.fromLTRB(0, -over, width, height).shift(offset);
      // Each by its height over the screen's edge, and how much there is of the
      // ground.
      final places = [
        (height + over, 0.0),
        (low + circle + (lift - circle) * share, 0.48 - 0.36 * share),
        (low + circle, 0.48 + 0.04 * share),
        (low, 0.94),
        (0.0, 1.0),
      ];
      context.canvas.drawRect(
        at,
        Paint()
          ..shader = ui.Gradient.linear(
            at.topLeft,
            at.bottomLeft,
            [for (final (_, much) in places) _ground.withValues(alpha: much)],
            [for (final (up, _) in places) 1 - up / at.height],
          ),
      );
    }
    context.paintChild(_foot, offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final live = _mover?.bodyLive ?? true;
    // No finger reaches a row through the bar or the notice over it.
    final covered = _headFloats && position.dy < _window.top;
    for (final piece in [
      _head,
      if (live) ...[_foot, _notice, if (!covered) _body],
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
