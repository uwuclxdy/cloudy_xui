// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// What lies in a sheet: its head, beside the handle, and several pages in one
// sheet, each with its own place, moved over each other by painting alone.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/code_selection.dart' show cloudyCopiesDrawn;
import 'package:cloudy_xui/src/glass.dart' show CloudyGlassSupport;
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/overlay_route.dart' show CloudyFingerTrail;
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/sheet.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/gestures.dart' show HorizontalDragGestureRecognizer;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show PredictiveBackEvent;
import 'package:material_ui/material_ui.dart';

/// The head of a sheet, or of a page in it: its [title] beside the handle, a
/// back arrow with [onBack], and room at its [end] for one small thing (a
/// count, a pill, a button). It pads itself.
///
/// A finger on the title drags the sheet.
///
/// ```dart
/// Column(
///   children: [
///     CloudySheetHead('${files.length} files changed'),
///     Expanded(child: ListView(children: rows)),
///   ],
/// )
/// ```
class CloudySheetHead extends StatelessWidget {
  /// A head that says [title].
  const CloudySheetHead(
    this.title, {
    super.key,
    this.note,
    this.end,
    this.onBack,
    this.backLabel,
    this.semanticLabel,
  });

  /// What the sheet or the page shows, on up to three lines.
  final String title;

  /// What a screen reader says for the title; [title] when null.
  final String? semanticLabel;

  /// One quiet line under the title; null for none.
  final String? note;

  /// What stands at the title's end; null for nothing.
  final Widget? end;

  /// Runs on the back arrow; null shows none.
  final VoidCallback? onBack;

  /// What a screen reader calls the arrow; Flutter's own word when null.
  final String? backLabel;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final safe = MediaQuery.paddingOf(context);
    return Padding(
      padding: EdgeInsetsDirectional.only(
        start: onBack == null ? CloudySpace.inset : 0,
        end: CloudySpace.inset,
      ).add(EdgeInsets.only(left: safe.left, right: safe.right)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: CloudyControls.button),
        child: Row(
          children: [
            if (onBack case final onBack?)
              CloudyPressable(
                onPressed: onBack,
                semanticLabel:
                    backLabel ??
                    MaterialLocalizations.of(context).backButtonTooltip,
                groundInset: const EdgeInsets.symmetric(
                  horizontal: CloudySpace.loose,
                ),
                child: SizedBox(
                  width: CloudyControls.hit,
                  height: CloudyControls.button,
                  child: Center(
                    child: IconTheme(
                      data: IconThemeData(color: p.text),
                      child: CloudyIcon(
                        Directionality.of(context) == TextDirection.ltr
                            ? CloudyIcons.arrowLeft
                            : CloudyIcons.arrowRight,
                      ),
                    ),
                  ),
                ),
              ),
            if (onBack != null) const SizedBox(width: CloudySpace.loose),
            Expanded(
              // The finger goes through to the handle and the sheet.
              child: IgnorePointer(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      header: true,
                      child: CloudySwap(
                        state: title,
                        focus: false,
                        room: CloudySwapRoom.glides,
                        inTurn: true,
                        child: cloudyCopiesDrawn(
                          title,
                          Text(
                            title,
                            semanticsLabel: semanticLabel,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: CloudyType.name.copyWith(color: p.text),
                          ),
                        ),
                      ),
                    ),
                    if (note case final note?)
                      Text(
                        note,
                        style: CloudyType.note.copyWith(color: p.text4),
                      ),
                  ],
                ),
              ),
            ),
            if (end case final end?)
              Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: CloudySpace.inset,
                ),
                child: end,
              ),
          ],
        ),
      ),
    );
  }
}

/// One page of a [CloudySheetPages].
@immutable
class CloudySheetPage {
  /// A page called [title].
  const CloudySheetPage({
    required this.id,
    required this.title,
    required this.body,
    this.end,
  });

  /// The id of the thing it shows: a page that comes back under the same id
  /// keeps its place and its state.
  final Object id;

  /// Its title, in a [CloudySheetHead].
  final String title;

  /// What stands at the title's end; null for nothing.
  final Widget? end;

  /// Builds what lies under the head: `(context, scroll) => ListView(...)`.
  /// Its scroll view needs no controller: each page keeps its own place, and
  /// hands its drag to the sheet. The one it is given is for an app that
  /// scrolls the page itself; a list with another one keeps its drag, and makes
  /// a sheet that fits half the screen high.
  final CloudySheetBuilder body;
}

/// Several pages in one sheet: a list, and over it the thing picked in it.
///
/// The app says which pages are open, from the first to the one in sight, as
/// it says everything else: a page that is added slides in over the one
/// before it, which gives way; one that is taken out slides off again, and one
/// that comes back while it still leaves turns round where it stands. The page
/// below keeps its scroll place and its state.
///
/// ```dart
/// showCloudySheet<void>(
///   context: context,
///   fits: true,
///   builder: (context, scroll) => ValueListenableBuilder(
///     valueListenable: open,
///     builder: (context, file, _) => CloudySheetPages(
///       onBack: () => open.value = null,
///       pages: [
///         CloudySheetPage(
///           id: 'files',
///           title: '3 files changed',
///           body: (context, scroll) => ListView(children: files),
///         ),
///         if (file != null)
///           CloudySheetPage(
///             id: file.path,
///             title: file.name,
///             body: (context, scroll) => ListView(children: file.lines),
///           ),
///       ],
///     ),
///   ),
/// );
/// ```
///
/// With `fits: true` the sheet is as high as the page in sight, up to half the
/// screen, and changes its height as one page slides over the other. A page
/// may hold a plain `ListView`, or a column that is as high as it is.
///
/// Back in any form (the arrow, the system's button and gesture, Escape) runs
/// [onBack] while more than one page is open, and closes the sheet from the
/// first one; on iOS a swipe from the edge of the screen goes back from page to
/// page. A drag down and a tap beside the sheet close it from any page.
class CloudySheetPages extends StatefulWidget {
  /// The pages open now.
  const CloudySheetPages({
    required this.pages,
    required this.onBack,
    super.key,
  });

  /// The open pages, the first at the bottom. Never empty.
  final List<CloudySheetPage> pages;

  /// Takes the last page out of [pages].
  final VoidCallback onBack;

  @override
  State<CloudySheetPages> createState() => _CloudySheetPagesState();
}

/// A page while it is on the screen, on its way out included.
class _Shown {
  _Shown(this._page, this.scroll, this.at)
    : focus = FocusScopeNode(debugLabel: 'CloudySheetPage ${_page.id}');

  CloudySheetPage _page;
  CloudySheetPage get page => _page;
  set page(CloudySheetPage value) {
    _page = value;
    _body = null;
  }

  final ScrollController scroll;

  /// How far it covers the page before it, 0 to 1.
  final CloudyGlide at;
  final FocusScopeNode focus;
  final GlobalKey key = GlobalKey();
  bool leaving = false;

  /// Where its body is measured; null in a sheet that does not fit its pages,
  /// and before it is built.
  _RenderFit? fit;

  /// Whether another page covers it whole: what turns or runs in it rests. A
  /// page of which something can still be seen goes on.
  final ValueNotifier<bool> hidden = ValueNotifier(false);

  Widget? _body;

  /// Its head and what lies under it, built anew only when the app says
  /// something new: a page that comes or goes over it builds none of its rows.
  Widget body(VoidCallback? onBack, VoidCallback onLaid) => _body ??= _PageBody(
    key: key,
    shown: this,
    onBack: onBack,
    onLaid: onLaid,
  );

  void dispose() {
    scroll.dispose();
    at.dispose();
    focus.dispose();
    hidden.dispose();
  }
}

class _CloudySheetPagesState extends State<CloudySheetPages>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  final List<_Shown> _shown = [];
  CloudySheetRoute<Object?>? _sheet;

  _Shown get _open => _shown.lastWhere((page) => !page.leaving);
  bool get _first => _shown.where((page) => !page.leaving).length < 2;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sheet = CloudySheetScope.maybeOf(context);
    for (final page in widget.pages) {
      _shown.add(_make(page, at: 1));
    }
    _settle();
    _hide();
  }

  @override
  void didUpdateWidget(CloudySheetPages oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = _open;
    final now = {for (final page in widget.pages) page.id: page};
    for (final shown in _shown) {
      if (now.remove(shown.page.id) case final page?) {
        shown.page = page;
        if (shown.leaving) _send(shown, 1);
      } else if (!shown.leaving) {
        _send(shown, 0, speed: identical(shown, _letGoOf) ? _letGoAt : null);
      }
    }
    for (final page in now.values) {
      final shown = _make(page, at: 0);
      _shown.add(shown);
      _send(shown, 1);
    }
    _settle();
    if (!identical(before, _open)) {
      final focus = _open.focus;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && focus.context != null) focus.requestFocus();
      });
    }
  }

  @override
  void activate() {
    super.activate();
    _stands = null;
    _settle();
  }

  // Before what comes in its place is laid out.
  @override
  void deactivate() {
    _sheet
      ?..untold()
      ..ask = null
      ..pageBack = null
      ..reader = null
      ..landed = null;
    super.deactivate();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _swipe.dispose();
    for (final page in _shown) {
      page.dispose();
    }
    super.dispose();
  }

  _Shown _make(CloudySheetPage page, {required double at}) {
    final sheet = _sheet;
    final shown = _Shown(
      page,
      sheet == null
          ? ScrollController()
          : CloudySheetScrollController(sheet, onLaid: _refit),
      CloudyGlide(vsync: this, value: at, spring: CloudyMotion.page),
    );
    shown.at.addListener(() {
      _hide();
      _fit();
      _arrived(shown);
    });
    return shown;
  }

  // How high the pages are for the sheet now.
  double? _stands;
  bool _passes = false;
  bool _asked = false;

  void _laid() {
    if (_asked || !(_sheet?.fits ?? false)) return;
    _asked = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _asked = false;
      _refit();
    });
  }

  // What changes in a page while it is on its way waits until it is there.
  void _refit() {
    if (mounted && !_passes) _fit();
  }

  // A sheet that fits its content is as high as the page in front, and between
  // two of them as far as the one has slid over the other.
  void _fit() {
    final (high, pass) = _read();
    if (high == null) return;
    if (pass != null) {
      _passes = true;
      pass();
    } else if (_passes || ((_stands ?? -1) - high).abs() > 0.01) {
      _passes = false;
      _sheet!.stand(_stands = high);
      _laid();
    }
  }

  // The sheet asks in the layout that gives it other room, as a keyboard comes.
  double? _ask() {
    if (_passes) return null;
    final (high, pass) = _read();
    return pass == null ? _stands = high : null;
  }

  // How high the pages are as they stand now, and what takes the sheet there
  // while one is on its way.
  (double?, VoidCallback?) _read() {
    final sheet = _sheet;
    final pages = context.findRenderObject() as RenderBox?;
    if (sheet == null || !sheet.fits || !(pages?.hasSize ?? false)) {
      return (null, null);
    }
    final room = pages!.size.height;
    final frame = sheet.frame!;
    final from = pages.localToGlobal(Offset.zero, ancestor: frame).dy;
    final over = from - sheet.contentAt.dy;
    final below = frame.size.height - from - room;
    final still = cloudyReduceMotion(context);
    double? high;
    VoidCallback? pass;
    for (final page in _shown) {
      final fit = page.fit;
      if (fit == null || !fit.hasSize) continue;
      if (!_passes) fit.look(over: over, below: below);
      // More than the half stop is all the same to the sheet.
      final own = math.min(sheet.halfCard, over + room + fit.short + below);
      final share = page.at.value.clamp(0.0, 1.0);
      // Under reduced motion it changes while neither page is seen.
      final at = still ? share.roundToDouble() : share;
      final under = high;
      if (under == null || at >= 1) {
        (high, pass) = (own, null);
      } else if (at > 0) {
        high = under + (own - under) * at;
        pass = () => sheet.pass(under, own, at, of: page);
      }
    }
    return (high, pass);
  }

  void _settle() {
    _sheet
      ?..ask = _ask
      ..pageBack = _first ? null : _back
      ..reader = _open.scroll
      ..landed = _first ? null : _landed;
  }

  void _hide() {
    var covered = false;
    for (final page in _shown.reversed) {
      page.hidden.value = covered;
      if (!page.leaving && page.at.value >= 1) covered = true;
    }
  }

  void _back() => widget.onBack();

  void _send(_Shown page, double to, {double? speed}) {
    page.leaving = to == 0;
    // Under reduced motion the pages stand still and one fades after the other.
    page.at.go(context, to, speed: speed, moves: false);
    // A finger has taken it all the way off: no frame is left to tell.
    _arrived(page);
  }

  void _arrived(_Shown page) {
    if (!page.leaving || page.at.value > 0) return;
    // Its widgets let go of what it holds in the frame that drops them.
    scheduleMicrotask(() {
      if (!mounted || !page.leaving || !_shown.contains(page)) return;
      setState(() => _shown.remove(page));
      WidgetsBinding.instance.addPostFrameCallback((_) => page.dispose());
    });
  }

  // Both back gestures hold the page at the finger, from wherever it stands,
  // and let go of it at the finger's speed.
  _Shown? _held;
  double _heldAt = 1;

  // The page a finger has just let go of, and its speed, until the app has
  // taken it out.
  _Shown? _letGoOf;
  double _letGoAt = 0;

  bool _hold() {
    final sheet = _sheet;
    if (sheet == null ||
        !sheet.isCurrent ||
        sheet.held ||
        _first ||
        _held != null ||
        cloudyReduceMotion(context)) {
      return false;
    }
    final page = _held = _open;
    page.at.hold(_heldAt = page.at.value.clamp(0.0, 1.0));
    return true;
  }

  // The app can take the page away under the finger: then it is gone.
  void _drag(double to) {
    if (_held case final page? when !page.leaving) {
      page.at.hold(to.clamp(0.0, 1.0));
    }
  }

  void _letGo(double speed, {required bool closes}) {
    final page = _held;
    _held = null;
    if (page == null || page.leaving) return;
    if (!closes || _first || !identical(page, _open)) {
      return page.at.go(context, 1, speed: speed);
    }
    _letGoOf = page;
    _letGoAt = speed;
    _back();
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        _letGoOf = null;
        // The app keeps it.
        if (mounted && !page.leaving && _held == null) page.at.go(context, 1);
      })
      ..ensureVisualUpdate();
  }

  // Android's gesture, through the system.
  final CloudyFingerTrail _trail = CloudyFingerTrail();

  void _follow(PredictiveBackEvent backEvent) {
    _drag(_heldAt * (1 - backEvent.progress));
    if (_held case final page?) _trail.add(page.at.value);
  }

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    if (backEvent.isButtonEvent || !_hold()) return false;
    _trail.clear();
    _follow(backEvent);
    return true;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) =>
      _follow(backEvent);

  @override
  void handleCommitBackGesture() => _letGo(_trail.speed, closes: true);

  @override
  void handleCancelBackGesture() => _letGo(0, closes: false);

  // Apple's gesture, on Apple's strip. The strip reaches out to the edge of
  // the screen, past the margin beside the card.
  static const double _strip = 20;

  late final HorizontalDragGestureRecognizer _swipe =
      HorizontalDragGestureRecognizer(debugOwner: this)
        ..onStart = ((_) => _hold())
        ..onUpdate = (details) {
          if (_held case final page?) {
            _drag(page.at.value - _share(details.primaryDelta!));
          }
        }
        ..onEnd = (details) {
          final speed = _share(details.primaryVelocity!);
          // Apple's rule: a flick decides by its direction, a rest by the half.
          final closes = speed.abs() >= 1
              ? speed > 0
              : (_held?.at.value ?? 1) < 0.5;
          _letGo(-speed, closes: closes);
        }
        ..onCancel = () => _letGo(0, closes: false);

  double _share(double dx) {
    final width = context.size!.width;
    return Directionality.of(context) == TextDirection.rtl
        ? -dx / width
        : dx / width;
  }

  void _landed(PointerDownEvent event) {
    if (Theme.of(context).platform != TargetPlatform.iOS ||
        cloudyReduceMotion(context)) {
      return;
    }
    final box = context.findRenderObject()! as RenderBox;
    final at = box.globalToLocal(event.position);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final safe = MediaQuery.paddingOf(context);
    final inward = rtl ? box.size.width - at.dx : at.dx;
    if (at.dy >= 0 &&
        inward <= math.max(_strip, rtl ? safe.right : safe.left)) {
      _swipe.addPointer(event);
    }
  }

  @override
  Widget build(BuildContext context) {
    final open = _open;
    final p = CloudyTokens.of(context).palette;
    return _Pages(
      fades: cloudyReduceMotion(context),
      sheet: _sheet,
      ground: _sheet == null || CloudyGlassSupport.instance.value
          ? null
          : p.surface1,
      scrim: p.backdrop,
      children: [
        for (final (i, shown) in _shown.indexed)
          _PageSlot(
            key: ValueKey(shown.page.id),
            page: shown,
            open: identical(shown, open),
            child: ValueListenableBuilder(
              valueListenable: shown.hidden,
              builder: (context, hidden, child) =>
                  TickerMode(enabled: !hidden, child: child!),
              child: ExcludeFocus(
                excluding: !identical(shown, open),
                child: FocusScope(
                  node: shown.focus,
                  child: Semantics(
                    scopesRoute: i > 0,
                    namesRoute: i > 0,
                    label: i > 0 ? shown.page.title : null,
                    explicitChildNodes: true,
                    child: RepaintBoundary(
                      child: shown.body(i > 0 ? _back : null, _laid),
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

class _PageBody extends StatelessWidget {
  const _PageBody({
    required this.shown,
    required this.onBack,
    required this.onLaid,
    super.key,
  });

  final _Shown shown;
  final VoidCallback? onBack;
  final VoidCallback onLaid;

  @override
  Widget build(BuildContext context) {
    final page = shown.page;
    final scroll = shown.scroll;
    final sheet = CloudySheetScope.maybeOf(context);
    final body = CloudySheetScrollController.give(
      scroll,
      Builder(builder: (context) => page.body(context, scroll)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CloudySheetHead(page.title, end: page.end, onBack: onBack),
        Expanded(
          child: switch (scroll) {
            CloudySheetScrollController() when sheet!.fits => _Fit(
              shown: shown,
              sheet: sheet,
              scroll: scroll,
              onLaid: onLaid,
              child: body,
            ),
            _ => body,
          },
        ),
      ],
    );
  }
}

/// The body of a page whose sheet fits it: measured, whatever room it has.
class _Fit extends SingleChildRenderObjectWidget {
  const _Fit({
    required this.shown,
    required this.sheet,
    required this.scroll,
    required this.onLaid,
    required super.child,
  });

  final _Shown shown;
  final CloudySheetRoute<Object?> sheet;
  final CloudySheetScrollController scroll;
  final VoidCallback onLaid;

  @override
  _RenderFit createRenderObject(BuildContext context) =>
      shown.fit = _RenderFit(sheet, scroll, onLaid);
}

class _RenderFit extends RenderProxyBox {
  _RenderFit(this._sheet, this._scroll, this._onLaid);

  final CloudySheetRoute<Object?> _sheet;
  final CloudySheetScrollController _scroll;
  final VoidCallback _onLaid;

  double _room = 0;
  double _whole = 0;
  double _high = 0;
  (double, double) _in = (0, 0);

  /// How much higher the page has to be to show all of it.
  double get short => _whole - _room;

  // Its content has changed; a sheet that only gives it other room does not
  // ask for a layout.
  bool _anew = true;

  @override
  void markNeedsLayout() {
    _anew = true;
    super.markNeedsLayout();
  }

  double _over = 0;
  double _below = 0;

  /// Measures it again: a list can grow without a layout of this. [over] and
  /// [below] are how much of the sheet lies over the pages and under them.
  void look({required double over, required double below}) {
    if ((over - _over).abs() + (below - _below).abs() > 0.01) {
      _over = over;
      _below = below;
      markNeedsLayout();
    }
    _measure();
  }

  // Only what lies under it keeps it off the home bar.
  void _measure() => _whole = _scroll.wholeOf(
    child!,
    _high,
    _sheet.homeBar + CloudySpace.between - CloudySpace.edge - _below,
  );

  void _lay(double high) {
    _high = high;
    child!.layout(
      BoxConstraints(
        minWidth: size.width,
        maxWidth: size.width,
        maxHeight: high,
      ),
      parentUsesSize: true,
    );
  }

  @override
  void performLayout() {
    size = constraints.biggest;
    _room = size.height;
    _scroll.body = child;
    final most = _sheet.halfCard;
    if (_anew || _in != (size.width, most)) {
      _anew = false;
      _in = (size.width, most);
      // One that is scrolled would lose its place in more room.
      final scrolled = _scroll.hasClients && _scroll.offset > 0;
      _lay(scrolled ? _high : math.max(_room, most));
      invokeLayoutCallback<BoxConstraints>((_) => _measure());
    }
    // On its way it is as high from the start as it is once it is there, and
    // the card uncovers it: nothing in it is squeezed, or laid out anew in
    // every frame. The column round it knows what the head takes.
    final page = (parent! as RenderBox).constraints.maxHeight;
    final ends = most - CloudySpace.handle - _over - _below - (page - _room);
    _lay(math.max(_room, math.min(_whole, ends)));
    // What a list no higher than its rows leaves free lies under it too.
    _scroll.under = _below + _high - child!.size.height;
    _onLaid();
  }

  final LayerHandle<ClipRectLayer> _clip = LayerHandle<ClipRectLayer>();

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  // What lies under the pages in the sheet shows nothing of them.
  @override
  void paint(PaintingContext context, Offset offset) {
    if (_high <= _room) {
      _clip.layer = null;
      return super.paint(context, offset);
    }
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      super.paint,
      oldLayer: _clip.layer,
    );
  }
}

class _PageData extends ContainerBoxParentData<RenderBox> {
  _Shown? page;
  bool open = false;

  CloudyGlide? get at => page?.at;
}

class _PageSlot extends ParentDataWidget<_PageData> {
  const _PageSlot({
    required this.page,
    required this.open,
    required super.child,
    super.key,
  });

  final _Shown page;
  final bool open;

  @override
  void applyParentData(RenderObject renderObject) {
    final data = renderObject.parentData! as _PageData;
    if (identical(data.page, page) && data.open == open) return;
    final pages = renderObject.parent as _RenderPages?;
    pages?._follow(data.at, page.at);
    data
      ..page = page
      ..open = open;
    pages
      ?..markNeedsPaint()
      ..markNeedsSemanticsUpdate();
  }

  @override
  Type get debugTypicalAncestorWidgetClass => _Pages;
}

/// The pages over each other. A page that comes slides in from the end as a
/// card as high as the sheet, over the one below, which gives way under it and
/// goes dark. On glass, and outside a sheet, no page has a ground: there the
/// one below shows only beside the one that comes.
class _Pages extends MultiChildRenderObjectWidget {
  const _Pages({
    required this.fades,
    required this.sheet,
    required this.ground,
    required this.scrim,
    required super.children,
  });

  final bool fades;
  final CloudySheetRoute<Object?>? sheet;
  final Color? ground;
  final Color scrim;

  @override
  _RenderPages createRenderObject(BuildContext context) =>
      _RenderPages(sheet)..take(this, Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, _RenderPages renderObject) =>
      renderObject.take(this, Directionality.of(context));
}

class _RenderPages extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _PageData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _PageData> {
  _RenderPages(this._sheet);

  final CloudySheetRoute<Object?>? _sheet;
  bool _fades = false;
  Color? _ground;
  Color _scrim = const Color(0x00000000);
  TextDirection _direction = TextDirection.ltr;

  void take(_Pages pages, TextDirection direction) {
    if (_fades == pages.fades &&
        _ground == pages.ground &&
        _scrim == pages.scrim &&
        _direction == direction) {
      return;
    }
    _fades = pages.fades;
    _ground = pages.ground;
    _scrim = pages.scrim;
    _direction = direction;
    markNeedsPaint();
  }

  /// How much of its width a page gives way as another covers it.
  static const double _givesWay = 0.28;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _PageData) child.parentData = _PageData();
  }

  void _follow(CloudyGlide? old, CloudyGlide next) {
    if (!attached) return;
    old?.removeListener(_slid);
    next.addListener(_slid);
  }

  void _slid() {
    markNeedsPaint();
    // A screen reader hears where things are once they stand.
    if (!getChildrenAsList().any((c) => _data(c).at?.moving ?? false)) {
      markNeedsSemanticsUpdate();
    }
  }

  static _PageData _data(RenderBox child) => child.parentData! as _PageData;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    for (final child in getChildrenAsList()) {
      _data(child).at?.addListener(_slid);
    }
  }

  @override
  void detach() {
    for (final child in getChildrenAsList()) {
      _data(child).at?.removeListener(_slid);
    }
    super.detach();
  }

  @override
  void remove(RenderBox child) {
    _data(child).at?.removeListener(_slid);
    super.remove(child);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    size = constraints.biggest;
    _layPages();
    if (constraints.hasTightHeight || _openPage == null) return;
    // A sheet that is as high as its content asks how high that is. Once it has
    // been told, the pages take the room it gives them.
    if (_data(_openPage!).page?.fit case final fit? when !fit._sheet.told) {
      size = constraints.constrain(Size(size.width, size.height + fit.short));
      _layPages();
    }
  }

  void _layPages() {
    final whole = BoxConstraints.tight(size);
    for (final child in getChildrenAsList()) {
      child.layout(whole);
    }
  }

  // How far the pages over [child] cover it together, 0 to 1: one that goes
  // while another comes never sends the page below back and forth.
  double _covered(RenderBox child) {
    var free = 1.0;
    for (var over = childAfter(child); over != null; over = childAfter(over)) {
      free *= 1 - (_data(over).at?.value ?? 0).clamp(0.0, 1.0);
    }
    return 1 - free;
  }

  double _shiftOf(RenderBox child) {
    if (_fades) return 0;
    final first = identical(child, firstChild);
    final at = first ? 1.0 : (_data(child).at?.value ?? 1);
    final way = (1 - at) - _givesWay * _covered(child);
    return way * size.width * (_direction == TextDirection.rtl ? -1 : 1);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.translateByDouble(_shiftOf(child), 0, 0, 1);

  @override
  bool paintsChild(RenderBox child) => _covered(child) < 1;

  @override
  bool get alwaysNeedsCompositing => childCount > 1;

  double _at(RenderBox child) => (_data(child).at?.value ?? 1).clamp(0.0, 1.0);

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_fades) return _paintFaded(context, offset);
    final reach = _reach();
    for (final child in getChildrenAsList()) {
      if (_covered(child) >= 1) continue;
      if (!identical(child, firstChild)) {
        _paintGround(context.canvas, offset, child, reach);
      }
      void page(PaintingContext context, Offset offset) =>
          context.paintChild(child, offset.translate(_shiftOf(child), 0));
      final over = childAfter(child);
      if (_ground != null || over == null) {
        page(context, offset);
        continue;
      }
      // Without a ground the page over it cannot hide it.
      var open = double.infinity;
      for (RenderBox? next = over; next != null; next = childAfter(next)) {
        open = math.min(open, _edgeOf(next, reach));
      }
      context.pushClipRect(
        needsCompositing,
        offset,
        _fromStart(-reach.left, open, reach),
        page,
      );
    }
  }

  // The page's card and, beside it, the scrim over what it covers.
  void _paintGround(
    Canvas canvas,
    Offset offset,
    RenderBox child,
    EdgeInsets reach,
  ) {
    final at = _at(child);
    final edge = _edgeOf(child, reach);
    final beside = edge + reach.left;
    if (at <= 0 || beside <= 0) return;
    final ground = _ground;
    final corner = ground == null ? 0.0 : math.min(CloudyRadii.block, beside);
    canvas.drawRect(
      _fromStart(-reach.left, edge + corner, reach).shift(offset),
      Paint()..color = _scrim.withValues(alpha: _scrim.a * at),
    );
    if (ground == null) return;
    final card = _fromStart(edge, size.width + reach.right, reach);
    final round = Radius.circular(corner);
    canvas.drawRRect(
      (_direction == TextDirection.rtl
              ? RRect.fromRectAndCorners(
                  card,
                  topRight: round,
                  bottomRight: round,
                )
              : RRect.fromRectAndCorners(
                  card,
                  topLeft: round,
                  bottomLeft: round,
                ))
          .shift(offset),
      Paint()..color = ground,
    );
  }

  // Where the leading edge of the page's card stands, from the start: it
  // crosses the whole sheet, its margins too.
  double _edgeOf(RenderBox child, EdgeInsets reach) {
    final at = _at(child);
    return (1 - at) * (size.width + reach.right) -
        at * reach.left -
        _givesWay * _covered(child) * size.width;
  }

  Rect _fromStart(double from, double to, EdgeInsets reach) {
    final rtl = _direction == TextDirection.rtl;
    return Rect.fromLTRB(
      rtl ? size.width - to : from,
      -reach.top,
      rtl ? size.width - from : to,
      size.height,
    );
  }

  // How far the sheet's card goes on beyond the pages when they are all it
  // holds: up behind its handle, and to the sides at the full stop.
  EdgeInsets _reach() {
    final sheet = _sheet;
    final frame = sheet?.frame;
    if (sheet == null || frame == null) return EdgeInsets.zero;
    final at = MatrixUtils.transformPoint(getTransformTo(frame), Offset.zero);
    if ((at - sheet.contentAt).distance > 0.5) return EdgeInsets.zero;
    return EdgeInsets.fromLTRB(at.dx, at.dy, at.dx, 0);
  }

  // Under reduced motion one page is gone before the other comes: two pages of
  // words never lie over each other.
  void _paintFaded(PaintingContext context, Offset offset) {
    for (final child in getChildrenAsList()) {
      final first = identical(child, firstChild);
      final comes = first ? 1.0 : math.max(0, 2 * _at(child) - 1);
      final goes = math.max(0, 1 - 2 * _covered(child));
      final shows = (comes * goes * 255).round();
      if (shows == 0) continue;
      if (shows == 255) {
        context.paintChild(child, offset);
        continue;
      }
      context.pushOpacity(
        offset,
        shows,
        (context, offset) => context.paintChild(child, offset),
      );
    }
  }

  RenderBox? get _openPage {
    for (final child in getChildrenAsList()) {
      if (_data(child).open) return child;
    }
    return null;
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (_openPage case final page?) visitor(page);
  }

  // The page that is open takes every tap, on its way too.
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final page = _openPage;
    if (page == null) return false;
    return result.addWithPaintOffset(
      offset: Offset(_shiftOf(page), 0),
      position: position,
      hitTest: (result, at) => page.hitTest(result, position: at),
    );
  }
}
