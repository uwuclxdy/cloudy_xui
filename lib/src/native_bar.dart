// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The iOS 26+ bars' Flutter side: on iOS with Liquid Glass the top bar and
// the tab bar are Apple's own UINavigationBar and UITabBar, each in a platform
// view of the plugin (`ios/.../NativeBars.swift`). Dart sends the bar as data
// and hears back what the user did and how far the bar reaches into the screen:
// the bar is that high, and `CloudyScreen` hands its height to the page's body
// as padding. It also holds the page-colour fade a floating bar sits on, and
// what keeps a row that is brought into sight clear of the bars. Internal.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/glass.dart';
import 'package:cloudy_xui/src/marks.dart' show cloudyDraws;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Whether the bars and the families with a native path
/// (`native_control.dart`) are Apple's own here: iOS with Liquid Glass (26+),
/// Reduce Transparency or not, since Apple's own handle it themselves.
bool cloudyNativeApple() =>
    !kIsWeb &&
    defaultTargetPlatform == TargetPlatform.iOS &&
    CloudyGlassSupport.instance.available;

/// How far Apple's tab bar in [child] reaches over the OS inset under it. A
/// page takes the safe area out of its `MediaQuery`, where a `SafeArea` round
/// the bar would lift it off the screen's edge.
class CloudyBarInset extends InheritedWidget {
  /// Tells the bar in [child] of [bottom].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyBarInset({required this.bottom, required super.child, super.key});

  /// The inset's height.
  final double bottom;

  /// The inset under the bar at [context].
  static double of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CloudyBarInset>()?.bottom ??
      MediaQuery.paddingOf(context).bottom;

  @override
  bool updateShouldNotify(CloudyBarInset oldWidget) =>
      bottom != oldWidget.bottom;
}

/// The render object of a page whose body goes on under Apple's bars.
mixin CloudyBarsOver on RenderBox {
  /// How much of the body's top and bottom the bars lie over, in the body's
  /// own coordinates.
  EdgeInsets get barsOver;

  /// The page's body.
  RenderBox get body;

  // Every list in the body and how many it lies in, the one that moved last at
  // the end. A list gets another position, hides or goes without a word: what
  // it is now is asked of it each time.
  final Map<ScrollableState, int> _lists = {};

  /// Hears a list in the body.
  void hearList(ScrollMetricsNotification moved) {
    _lists.removeWhere((list, _) => !list.mounted);
    final list = moved.context.findAncestorStateOfType<ScrollableState>();
    if (list == null) return;
    _lists
      ..remove(list)
      ..[list] = moved.depth;
  }

  /// The body's own lists that are drawn and go up and down, the one that moved
  /// last first. The words of a field are no list.
  Iterable<ScrollPosition> get lists => [
    for (final MapEntry(key: list, value: depth) in _lists.entries)
      if (depth == 0 && _isDrawn(_boxOf(list)))
        if (list.context.findAncestorWidgetOfExactType<EditableText>() == null)
          if (list.position case final at
              when at.axis == Axis.vertical && at.hasContentDimensions)
            at,
  ].reversed;

  bool _isDrawn(RenderObject? box) {
    if (box == null || box == this) return box != null;
    final parent = box.parent;
    return parent != null && cloudyDraws(parent, box) && _isDrawn(parent);
  }

  // Null for a list that is gone, in the frame it goes in too, where its
  // context answers nothing.
  static RenderObject? _boxOf(ScrollableState list) =>
      list.mounted ? (list.context as Element).renderObject : null;

  // Null as well for one that goes sideways, and for a [NestedScrollView]: its
  // two lists move as one, and a step of the outer one throws the inner back.
  ScrollPosition? _listOf(RenderObject viewport) {
    final lists = {
      for (final list in _lists.keys) ?_boxOf(list): list.position,
    };
    RenderObject? at = viewport;
    while (at != null && at != this && !lists.containsKey(at)) {
      at = at.parent;
    }
    final list = lists[at];
    final nested = list?.context.storageContext
        .findAncestorStateOfType<NestedScrollViewState>();
    return nested == null && list?.axis == Axis.vertical ? list : null;
  }

  // Whether what is on its way into sight has left the bars' room itself.
  bool _hasRoom = false;

  // A list brings a row to its own edge, which lies under the bars: it goes on
  // until the row is clear of them. A list that glides there does not say where
  // it will come to rest, and is left alone.
  @override
  void showOnScreen({
    RenderObject? descendant,
    Rect? rect,
    Duration duration = Duration.zero,
    Curve curve = Curves.ease,
  }) {
    var to = rect;
    if (!_hasRoom &&
        rect != null &&
        descendant is RenderAbstractViewport &&
        barsOver != EdgeInsets.zero) {
      final at = MatrixUtils.transformRect(
        descendant.getTransformTo(body),
        rect,
      );
      final high = body.size.height;
      final up = at.top - barsOver.top;
      final down = at.bottom - high + barsOver.bottom;
      // An edge beyond the list's own is of a row higher than the page.
      final by = up < 0 && at.top > -precisionErrorTolerance
          ? up
          : down > 0 && at.bottom < high + precisionErrorTolerance
          ? (up < 0 ? down : math.min(up, down))
          : 0;
      final list = by == 0 ? null : _listOf(descendant);
      if (list != null &&
          (duration == Duration.zero || !list.isScrollingNotifier.value)) {
        final way = list.axisDirection == AxisDirection.up ? -1 : 1;
        final from = list.pixels;
        final goal = clampDouble(
          from + way * by,
          list.minScrollExtent,
          list.maxScrollExtent,
        );
        unawaited(list.moveTo(goal, duration: duration, curve: curve));
        to = rect.translate(0, way * (from - goal));
      }
    }
    super.showOnScreen(
      descendant: descendant,
      rect: to,
      duration: duration,
      curve: curve,
    );
  }
}

/// Brings [rect] of [descendant], or of [box] itself, into sight from [box] on
/// up, clear of the bars of the pages it lies in. What moves with a [duration]
/// takes this one: `showOnScreen` leaves the bars' room by itself only where
/// the list's place is known at once.
void cloudyShow(
  RenderObject box, {
  RenderObject? descendant,
  Rect? rect,
  Duration duration = Duration.zero,
  Curve curve = Curves.ease,
}) {
  final what = descendant ?? box;
  final pages = [
    for (var at = box.parent; at != null; at = at.parent)
      if (at case final CloudyBarsOver page) page.._hasRoom = true,
  ];
  double most(double Function(EdgeInsets) side) =>
      pages.map((page) => side(page.barsOver)).fold(0, math.max);
  final room = EdgeInsets.only(
    top: most((over) => over.top),
    bottom: most((over) => over.bottom),
  );
  try {
    box.parent?.showOnScreen(
      descendant: what,
      rect: room.inflateRect(rect ?? what.paintBounds),
      duration: duration,
      curve: curve,
    );
  } finally {
    for (final page in pages) {
      page._hasRoom = false;
    }
  }
}

/// How much of [box] lies under the top bar of a page it lies in.
double cloudyUnderBar(RenderBox box) {
  var under = 0.0;
  for (var at = box.parent; at != null; at = at.parent) {
    if (at is CloudyBarsOver && at.barsOver.top > 0) {
      final y = box.localToGlobal(Offset.zero, ancestor: at.body).dy;
      under = math.max(under, at.barsOver.top - y);
    }
  }
  return under;
}

/// The fade a floating bar sits on: the page colour [color], solid from the
/// bar's screen edge through the OS [inset] (the status bar, the home
/// indicator), clear at the bar's far edge, [extent] from the screen edge;
/// solid throughout when [extent] does not pass [inset]. A top bar's ground
/// holds down to [words], the lower edge of the last line of words it shows
/// (else the title's share of the bar), and lets go below it. A press on it
/// reaches the page.
class CloudyBarFade extends StatelessWidget {
  /// Constructs a [CloudyBarFade].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyBarFade({
    required this.color,
    required this.inset,
    required this.extent,
    required this.bottom,
    this.words,
    super.key,
  });

  /// The page colour.
  final Color color;

  /// The OS inset at the bar's screen edge.
  final double inset;

  /// How far the bar reaches into the screen, [inset] included.
  final double extent;

  /// Whether the bar sits on the bottom edge (the tab bar), else the top.
  final bool bottom;

  /// How far the bar's last line of words reaches from the same edge as
  /// [extent]; null holds the ground to the title's share instead.
  final double? words;

  @override
  Widget build(BuildContext context) {
    final hold = switch (words) {
      final words? when extent > 0 => (words / extent).clamp(_solid, 1.0),
      _ => _solid + (1 - _solid) * _title,
    };
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: bottom ? Alignment.bottomCenter : Alignment.topCenter,
            end: bottom ? Alignment.topCenter : Alignment.bottomCenter,
            stops: [0, _solid, if (!bottom) hold, 1],
            colors: [
              color,
              color,
              if (!bottom) color.withValues(alpha: 0.85),
              color.withValues(alpha: 0),
            ],
          ),
        ),
      ),
    );
  }

  double get _solid => extent > inset ? inset / extent : 1;

  // The tabs stand on glass. A title stands on the fade alone: down to its
  // lower edge the rows under it must not run into its letters.
  static const double _title = 0.7;
}

/// One native bar: the platform view built from [payload], an `update` sent
/// whenever [signature] changes, every native event but the extent handed
/// to [onEvent], the extent and the reach of the bar's last line of words
/// (null when it has none to tell) to [onExtent]. A report it cannot read
/// goes to [FlutterError.reportError] and changes nothing; an exception the
/// app's callback for an event throws goes there too.
class CloudyNativeBar extends StatefulWidget {
  /// Constructs a [CloudyNativeBar].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyNativeBar({
    required this.name,
    required this.viewType,
    required this.payload,
    required this.signature,
    required this.onEvent,
    required this.onExtent,
    super.key,
  });

  /// The bar as error text names it: `top bar`, `tab bar`.
  final String name;

  /// The plugin's view type.
  final String viewType;

  /// The whole bar as data.
  final Map<String, Object?> payload;

  /// What [payload] says, minus its image bytes: an update goes out when it
  /// changes.
  final String signature;

  /// A native event: its method and arguments. Returns the app's callback
  /// the event runs, once the bar's own response to it ran, or null for a
  /// method the bar does not know or a payload it cannot read, having done
  /// nothing.
  final VoidCallback? Function(String method, Object? arguments) onEvent;

  /// The bar's reported extent: finite and above 0; and how far its last line
  /// of words reaches from the same edge, when it reports one.
  final void Function(double extent, double? words) onExtent;

  @override
  State<CloudyNativeBar> createState() => CloudyNativeBarState();
}

/// The native bar's channel.
class CloudyNativeBarState extends State<CloudyNativeBar> {
  MethodChannel? _channel;
  String? _sent;

  // The payload the view is created from: the one of the first build.
  late final String _createdWith;

  @override
  void initState() {
    super.initState();
    _createdWith = widget.signature;
  }

  @override
  void didUpdateWidget(CloudyNativeBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.signature != _sent) send();
  }

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  /// Sends the current payload, if the view exists yet.
  void send() {
    final channel = _channel;
    if (channel == null) return;
    _sent = widget.signature;
    unawaited(
      channel
          .invokeMethod<void>('update', widget.payload)
          .catchError(
            (Object error, StackTrace stack) => cloudyReport(
              error,
              stack,
              'while updating the native ${widget.name}',
            ),
          ),
    );
  }

  void _onCreated(int id) {
    _channel = MethodChannel('${widget.viewType}/$id')
      ..setMethodCallHandler(_onNative);
    _sent = _createdWith;
    // The view was built from the first payload; a later one goes out now.
    if (_sent != widget.signature) send();
  }

  Future<Object?> _onNative(MethodCall call) async {
    switch ((call.method, call.arguments)) {
      // Native reports only a laid-out bar.
      case ('extent', final Map<Object?, Object?> report):
        final extent = report['extent'];
        final words = report['words'];
        if (extent is! double || extent <= 0 || !extent.isFinite) {
          _malformed(call, 'expected {extent: finite double > 0}');
        }
        if (words != null &&
            (words is! double || words <= 0 || !words.isFinite)) {
          _malformed(
            call,
            'expected {extent: finite double > 0, words: finite double > 0}',
          );
        }
        widget.onExtent(extent, words as double?);
      case ('extent', _):
        _malformed(call, 'expected {extent: finite double > 0}');
      case (final String method, final Object? arguments):
        final callback =
            widget.onEvent(method, arguments) ??
            _malformed(call, 'not a ${widget.name} event');
        cloudyRunAppCallback(
          "while handling the native ${widget.name}'s $method event",
          callback,
        );
    }
    return null;
  }

  Never _malformed(MethodCall call, String expected) {
    final error = ArgumentError.value(call.arguments, call.method, expected);
    // Native sends its reports without a reply handler, so the error reply
    // alone would vanish.
    cloudyReport(
      error,
      StackTrace.current,
      "while reading the native ${widget.name}'s ${call.method} report "
      '${cloudyRepr(call.arguments)}',
    );
    throw error;
  }

  @override
  Widget build(BuildContext context) {
    return UiKitView(
      viewType: widget.viewType,
      creationParams: widget.payload,
      creationParamsCodec: const StandardMessageCodec(),
      // Apple's bar takes the whole touch: its press, lens and drag.
      gestureRecognizers: const <Factory<OneSequenceGestureRecognizer>>{
        Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
      },
      onPlatformViewCreated: _onCreated,
    );
  }
}
