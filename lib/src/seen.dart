// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The rule for a press nobody may make unseen: it works only once everything
// it decides about has been in sight, without a gap, and has then stood still
// with its button for a moment. Used by the permission card; any other Allow
// takes the same three pieces.
//
// It reads the screen itself, after each frame until all of it stands, then a
// few times a second while frames come: where the parts lie, what clips them,
// what lies over them, and the very words that were shown. A word that changes,
// a line that wraps anew, a part that joins: it starts over for that part. No
// frame means nothing moved, so a card at rest costs nothing unless something
// lies over its controls.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/fade.dart' show RenderCloudyFade;
import 'package:cloudy_xui/src/foundations.dart';
import 'package:cloudy_xui/src/native_bar.dart' show cloudyShow;
import 'package:cloudy_xui/src/tap_guard.dart' show CloudyTapGuardWords;
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Whether [context] or something over it is to be built again before the next
/// frame: what a press there decides about may be another thing by then.
/// Internal.
bool cloudyBuildPends(BuildContext context) {
  final element = context as Element;
  var pends = element.dirty;
  if (pends) return true;
  element.visitAncestorElements((ancestor) => !(pends = ancestor.dirty));
  return pends;
}

/// How far a [CloudySeenGate] is.
enum CloudySeen {
  /// Some of what it covers has not been in sight.
  unseen,

  /// All of it has; it has yet to stand still for a moment.
  settling,

  /// A press goes through.
  ready,
}

/// Holds a press back until what it decides about has been seen.
///
/// An app's own press that no finger may make unseen — "Allow" in a row that
/// glides, "Delete" in a card that has just come — takes the seen family, all
/// three pieces: this `CloudySeenScope` round them, a [CloudySeenTarget] round
/// everything the press decides about, and a [CloudySeenGate] round the
/// control.
///
/// Every [CloudySeenTarget] under it has to pass through sight, all of its
/// height and with no gap, in as many steps as the reader's scrolling takes.
/// Then the buttons under a [CloudySeenGate] have to stand still for [after]. A
/// target that joins, changes its words or wraps anew has to be seen again.
///
/// ```dart
/// CloudySeenScope(
///   child: Column(
///     children: [
///       CloudySeenTarget(child: CloudyExactText(command)),
///       CloudySeenGate(
///         onPressed: allow,
///         builder: (context, seen, press) => CloudyPressable(
///           semanticLabel: 'Allow',
///           onPressed: press,
///           child: Text('Allow'),
///         ),
///       ),
///     ],
///   ),
/// )
/// ```
///
/// What it cannot see: a picture that is swapped for another of the same size,
/// a drawing over a part or a gate that takes no touch, and whether anybody
/// read it.
class CloudySeenScope extends StatefulWidget {
  /// Watches what lies in [child].
  const CloudySeenScope({
    required this.child,
    super.key,
    this.id,
    this.holds = false,
    this.after = CloudyMotion.steady,
  });

  /// What is decided about: another [id] starts over with everything.
  final Object? id;

  /// Whether something to decide by is still to come. No press goes through
  /// until it is false again and all has then stood still for [after].
  final bool holds;

  /// How long it all stands still before a press goes through, and how long a
  /// control waits each time it comes into sight; a part of it that something
  /// lay over waits as long by itself. Under half a second a gate that waits
  /// for no reading may still fade in and glide its last 16 px meanwhile.
  final Duration after;

  /// The parts and the gates.
  final Widget child;

  /// Starts the wait over in the scope around [context]: a press now means
  /// something else than it did, though nothing has moved.
  static void restart(BuildContext context) {
    context.getInheritedWidgetOfExactType<_SeenScope>()?.state._restart();
    SchedulerBinding.instance.scheduleFrame();
  }

  @override
  State<CloudySeenScope> createState() => _CloudySeenScopeState();
}

class _CloudySeenScopeState extends State<CloudySeenScope>
    with WidgetsBindingObserver {
  final Set<_RenderSeenTarget> _parts = {};
  final Set<_CloudySeenGateState> _gates = {};
  // The first frame has yet to say whether something is out of sight.
  final _SeenNow _seen = _SeenNow(CloudySeen.settling);
  Timer? _still;
  bool _away = false;

  static final Set<_CloudySeenScopeState> _all = {};
  static SchedulerBinding? _heard;

  @override
  void initState() {
    super.initState();
    // Persistent callbacks run in the order they came, so this one reads the
    // frame after it is laid out and painted. It can never be taken back.
    final binding = SchedulerBinding.instance;
    if (!identical(_heard, binding)) {
      _heard = binding;
      binding.addPersistentFrameCallback((_) {
        for (final (i, scope) in _all.toList().indexed) {
          scope._rests ? scope._lookSoon(i) : scope._look();
        }
      });
    }
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    _away = state != null && state != AppLifecycleState.resumed;
  }

  @override
  void activate() {
    super.activate();
    _all.add(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _all.add(this);
  }

  @override
  void deactivate() {
    _all.remove(this);
    _restart();
    super.deactivate();
  }

  @override
  void didUpdateWidget(CloudySeenScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id == widget.id) return;
    for (final part in _parts) {
      part.forget();
    }
    _restart();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _still?.cancel();
    _later?.cancel();
    _seen.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _away = state != AppLifecycleState.resumed;
    if (_away) _look();
    // It runs no frame while away, and the clock starts anew on one.
    SchedulerBinding.instance.scheduleFrame();
  }

  // Whether it waits again only because it has [moved] since it was ready, as
  // when something beside it folds. It keeps its look then: one that goes dull
  // and bright again at every move says nothing. A press goes through no sooner
  // for it, and one that comes too early takes the look away.
  bool _onlyMoved = false;

  /// Starts the clock over: something moved, or a press came too early.
  void _restart({bool moved = false}) {
    _still?.cancel();
    _still = null;
    if (_now == CloudySeen.ready) {
      _onlyMoved = moved;
      _say(CloudySeen.settling);
    } else if (!moved && _onlyMoved) {
      _onlyMoved = false;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) _seen.tell();
      });
    }
  }

  // A gate may be building now, so it hears of it with the next frame.
  void _say(CloudySeen seen) {
    if (_now == seen) return;
    // A finger that is down now came for what stood there until now.
    if (_now == CloudySeen.ready) {
      for (final gate in _gates) {
        gate._outrun();
      }
    }
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      _pending = seen;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted && _pending != null) _seen.value = _pending!;
        _pending = null;
      });
    } else {
      _pending = null;
      _seen.value = seen;
    }
  }

  CloudySeen? _pending;

  /// What holds now, a change on its way to the gates included.
  CloudySeen get _now => _pending ?? _seen.value;

  /// Whether a frame still to be drawn can change what a press decides about:
  /// an ancestor to be built again may hand in another widget, and a part to
  /// be built again may show other words.
  bool _pendingBuild() {
    if (cloudyBuildPends(context)) return true;
    for (final part in _parts) {
      if (part.pendingBuild) return true;
    }
    return false;
  }

  // The pages, sheets and menus that came over it, until they are gone: one
  // that leaves still hides it, though it takes no touch any more.
  final Set<ModalRoute<Object?>> _over = {};

  bool get _onTop {
    BuildContext? at = context;
    while (at != null) {
      final navigator = at.findAncestorStateOfType<NavigatorState>();
      if (!(ModalRoute.isCurrentOf(at) ?? true)) {
        // Only asks which page is on top: it pops none.
        navigator?.popUntil((top) {
          if (top is ModalRoute) _over.add(top);
          return true;
        });
        return false;
      }
      at = navigator?.context;
    }
    // One that is still on a navigator has come to lie under it.
    _over.removeWhere((page) => page.isActive || page.subtreeContext == null);
    return _over.isEmpty;
  }

  // Whether nothing in it waits and nothing lies over its controls. What comes
  // there can give no sign, as a part that begins to take touches where it is,
  // and a look in every frame costs too much. So at rest it looks about eight
  // times a second, the [i]th not with the others: nobody has aimed at what was
  // there for less. A finger and a press look for themselves.
  bool get _rests =>
      _onTop &&
      (_parts.isEmpty || _now == CloudySeen.ready) &&
      _gates.every((gate) => gate._ownStill && gate._covers.isEmpty);

  Timer? _later;
  void _lookSoon(int i) {
    if (_later?.isActive ?? false) return;
    _later = Timer(Duration(milliseconds: 100 + i % 6 * 10), _look);
  }

  /// Reads the screen as it is drawn. Whether nothing has changed since the
  /// last time and all of it has been seen.
  bool _look() {
    if (!mounted) return false;
    final shown = _onTop && !_away && TickerMode.valuesOf(context).enabled;
    // Nothing to hold back: an answered card costs nothing in a long chat.
    if (_gates.every((gate) => gate.widget.onPressed == null)) {
      for (final gate in _gates) {
        gate._hide();
      }
      _restart();
      return false;
    }
    final view = shown ? _window() : Rect.zero;
    var whole = _parts.isNotEmpty;
    var same = shown;
    for (final part in _parts) {
      if (!part.look(view)) same = false;
      if (!part.whole) whole = false;
    }
    for (final gate in _gates) {
      if (!gate._stands(view)) same = false;
    }
    if (!whole) {
      _still?.cancel();
      _still = null;
      // No press goes through in either state. What is only on its way in is
      // nothing to go looking for.
      final comes =
          ModalRoute.of(context)?.animation?.status ==
              AnimationStatus.forward ||
          _parts.every((part) => part.whole || part.arrives);
      _onlyMoved = false;
      _say(
        comes && _parts.isNotEmpty ? CloudySeen.settling : CloudySeen.unseen,
      );
      return false;
    }
    final holds = widget.holds;
    if (!same || holds) {
      _restart(moved: shown && !holds && !_parts.any((part) => part.changed));
    }
    if (_now == CloudySeen.unseen) _say(CloudySeen.settling);
    if (shown && !holds && _now != CloudySeen.ready) {
      _still ??= Timer(widget.after, _settled);
    }
    return same && !holds;
  }

  void _settled() {
    _still = null;
    if (!mounted || !_look()) return;
    if (_parts.any((part) => part.covered(context))) {
      // It stands still, and no press will go through: no move any more.
      if (_onlyMoved) {
        _restart();
        SchedulerBinding.instance.scheduleFrame();
      }
      _still?.cancel();
      _still = Timer(widget.after, _settled);
      return;
    }
    _still?.cancel();
    _still = null;
    _say(CloudySeen.ready);
  }

  // The part of the screen that shows: what the keyboard covers does not.
  Rect _window() {
    final view = View.of(context);
    final ratio = view.devicePixelRatio;
    final size = view.physicalSize / ratio;
    return Rect.fromLTRB(
      0,
      0,
      size.width,
      size.height - view.viewInsets.bottom / ratio,
    );
  }

  // A press: whether it goes through. One that comes too early costs the wait
  // again.
  bool _lets() {
    if (_now == CloudySeen.ready &&
        _look() &&
        _now == CloudySeen.ready &&
        !_parts.any((part) => part.covered(context))) {
      return true;
    }
    _restart();
    SchedulerBinding.instance.scheduleFrame();
    return false;
  }

  void _showRest() {
    final view = _window();
    final parts = _parts.where((part) => part.attached && !part.whole).toList()
      ..sort((a, b) => a.away(view).compareTo(b.away(view)));
    for (final part in parts) {
      if (part.showRest(view)) return;
    }
  }

  @override
  Widget build(BuildContext context) =>
      _SeenScope(state: this, child: widget.child);
}

/// What holds now. Also told when only the look that goes with it changes.
class _SeenNow extends ValueNotifier<CloudySeen> {
  _SeenNow(super._value);

  void tell() => notifyListeners();
}

class _SeenScope extends InheritedWidget {
  const _SeenScope({required this.state, required super.child});

  final _CloudySeenScopeState state;

  static _CloudySeenScopeState? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SeenScope>()?.state;

  @override
  bool updateShouldNotify(_SeenScope oldWidget) => state != oldWidget.state;
}

/// Something a [CloudySeenGate] of the same [CloudySeenScope] waits for.
///
/// All of it counts, whatever it holds: a text cut with dots or by its box is
/// never seen whole, and of a list or a line that scrolls inside it every part
/// has to have been scrolled into sight.
class CloudySeenTarget extends StatefulWidget {
  /// Waits for [child].
  const CloudySeenTarget({required this.child, super.key});

  /// What has to be seen.
  final Widget child;

  @override
  State<CloudySeenTarget> createState() => _CloudySeenTargetState();
}

class _CloudySeenTargetState extends State<CloudySeenTarget> {
  final Map<BuildContext, _Spans> _inner = {};

  bool _heard(ScrollMetrics metrics, BuildContext? context) {
    if (context == null || !metrics.hasContentDimensions) return false;
    _inner.putIfAbsent(context, _Spans.new)
      ..need(
        metrics.minScrollExtent,
        metrics.maxScrollExtent + metrics.viewportDimension,
      )
      ..add(metrics.pixels, metrics.pixels + metrics.viewportDimension);
    return false;
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollMetricsNotification>(
        onNotification: (note) => _heard(note.metrics, note.context),
        child: NotificationListener<ScrollNotification>(
          onNotification: (note) => _heard(note.metrics, note.context),
          child: _SeenTarget(
            scope: _SeenScope.of(context),
            inner: _inner,
            element: context as Element,
            child: widget.child,
          ),
        ),
      );
}

/// A render object that draws a child on its way in or out. While it [veils]
/// one, nothing in that child counts as seen, and a gate that waits for it says
/// it is settling, because it will stand there by itself. Internal.
abstract interface class CloudySeenVeil {
  /// Whether [child] is not drawn at its full strength yet.
  bool veils(RenderObject child);
}

/// The stretches of a length that have been in sight.
class _Spans {
  double _from = 0;
  double _to = 0;
  final List<(double, double)> _seen = [];

  // A pixel's edge may fall between two frames' readings.
  static const double _hair = 0.5;

  /// The length that counts. Another one starts over.
  void need(double from, double to) {
    if ((from - _from).abs() < _hair && (to - _to).abs() < _hair) return;
    _from = from;
    _to = to;
    _seen.clear();
  }

  void clear() => _seen.clear();

  void add(double from, double to) {
    if (to - from <= 0) return;
    var low = from;
    var high = to;
    _seen.removeWhere((span) {
      if (span.$2 < low - _hair || span.$1 > high + _hair) return false;
      low = math.min(low, span.$1);
      high = math.max(high, span.$2);
      return true;
    });
    _seen
      ..add((low, high))
      ..sort((a, b) => a.$1.compareTo(b.$1));
  }

  bool get whole =>
      _to - _from < _hair ||
      _seen.any((span) => span.$1 <= _from + _hair && span.$2 >= _to - _hair);

  /// The stretch nobody has seen that lies nearest to what shows [now], and
  /// whether it lies above it.
  (double, double, {bool above})? gap((double, double)? now) {
    if (whole) return null;
    final gaps = <(double, double)>[];
    var at = _from;
    for (final (from, to) in _seen) {
      if (from > at + _hair) gaps.add((at, from));
      at = math.max(at, to);
    }
    if (at < _to - _hair) gaps.add((at, _to));
    if (now == null) return (gaps.first.$1, gaps.first.$2, above: false);
    double away((double, double) gap) =>
        gap.$1 >= now.$2 - _hair ? gap.$1 - now.$2 : now.$1 - gap.$2;
    final near = gaps.reduce((a, b) => away(b) < away(a) ? b : a);
    return (near.$1, near.$2, above: near.$1 < now.$1);
  }
}

class _SeenTarget extends SingleChildRenderObjectWidget {
  const _SeenTarget({
    required this.scope,
    required this.inner,
    required this.element,
    required super.child,
  });

  final _CloudySeenScopeState? scope;
  final Map<BuildContext, _Spans> inner;
  final Element element;

  @override
  _RenderSeenTarget createRenderObject(BuildContext context) {
    assert(scope != null, 'A CloudySeenTarget stands in a CloudySeenScope.');
    return _RenderSeenTarget(inner)
      ..scope = scope
      ..element = element;
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSeenTarget renderObject,
  ) => renderObject
    ..scope = scope
    ..element = element;
}

class _RenderSeenTarget extends RenderProxyBox {
  _RenderSeenTarget(this._inner);

  final Map<BuildContext, _Spans> _inner;
  final _Spans _spans = _Spans();

  /// Its element: a build still to come in its subtree may show other words.
  Element? element;

  /// Whether some element in its subtree is to be built again.
  bool get pendingBuild {
    final root = element;
    if (root == null) return false;
    var dirty = false;
    void visit(Element element) {
      if (dirty) return;
      if (element.dirty) {
        dirty = true;
        return;
      }
      element.visitChildren(visit);
    }

    visit(root);
    return dirty;
  }

  _CloudySeenScopeState? _scope;
  _CloudySeenScopeState? get scope => _scope;
  set scope(_CloudySeenScopeState? value) {
    if (identical(value, _scope)) return;
    if (attached) _scope?._parts.remove(this);
    _scope = value;
    if (attached) _scope?._parts.add(this);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _scope?._parts.add(this);
  }

  @override
  void detach() {
    _scope?._parts.remove(this);
    forget();
    super.detach();
  }

  // The words as they were last read, each with its size, and where they stood.
  List<(InlineSpan, Size)> _words = const [];
  Rect _place = Rect.zero;
  bool _cut = false;

  void forget() {
    _spans.clear();
    _words = const [];
    for (final spans in _inner.values) {
      spans.clear();
    }
  }

  bool get whole =>
      hasSize &&
      !_cut &&
      _spans.whole &&
      _inner.entries.every((entry) => !entry.key.mounted || entry.value.whole);

  /// Whether it has not been seen only because it is still on its way in.
  bool get arrives => attached && !whole && _coming;

  // Whether something in it is on its way in: drawn or not, it is what a press
  // is about from now on.
  bool _fills = false;

  bool get _coming {
    if (_fills) return true;
    RenderObject at = this;
    for (var up = at.parent; up != null; up = up.parent) {
      if (up case final CloudySeenVeil veil when veil.veils(at)) return true;
      at = up;
    }
    return false;
  }

  /// How far it lies out of [view]; 0 where some of it stands in it.
  double away(Rect view) =>
      math.max(0, math.max(view.top - _place.bottom, _place.top - view.bottom));

  /// Whether the last look found other words in it than the one before.
  bool changed = false;

  /// Reads it as it stands in [view]; whether it stands there unchanged.
  bool look(Rect view) {
    if (!attached || !hasSize) return false;
    _inner.removeWhere((context, _) => !context.mounted);
    _spans.need(0, size.height);
    final same = _read();
    changed = !same;
    if (!same) forget();
    if (!same) _read();
    final place = MatrixUtils.transformRect(
      getTransformTo(null),
      Offset.zero & size,
    );
    // As a gate's: from where it began to stand, so a creep is a move.
    final stands = _near(place, _place, 0.5);
    if (!stands) _place = place;
    final shown = _shownIn(view);
    if (shown != null) _spans.add(shown.$1, shown.$2);
    return same && stands && !_coming;
  }

  static bool _near(Rect a, Rect b, double by) =>
      (a.left - b.left).abs() < by &&
      (a.top - b.top).abs() < by &&
      (a.right - b.right).abs() < by &&
      (a.bottom - b.bottom).abs() < by;

  bool _read() {
    final words = <(InlineSpan, Size)>[];
    var cut = false;
    _fills = false;
    void visit(RenderObject at) {
      if (at is RenderParagraph && at.hasSize) {
        words.add((at.text, at.size));
        final needs = at.textSize;
        if (at.didExceedMaxLines ||
            needs.width > at.size.width + 1 ||
            needs.height > at.size.height + 1) {
          cut = true;
        }
      }
      at.visitChildren((child) {
        if (at case final CloudySeenVeil veil when veil.veils(child)) {
          _fills = true;
        }
        if (at.paintsChild(child)) visit(child);
      });
    }

    visit(this);
    if (cut && !_cut) {
      debugPrint(
        'CloudySeenTarget: a text in it is cut, so its gate stays shut: give '
        'it room to be read whole.',
      );
    }
    _cut = cut;
    final same = listEquals(words, _words);
    if (!same) _words = words;
    return same;
  }

  // What of the box at [context] shows in [view], empty when that is nothing,
  // and how strongly it is drawn.
  static (Rect, double) _sightOf(BuildContext context, Rect view) {
    var at = context.findRenderObject()!;
    var rect = Offset.zero & (at as RenderBox).size;
    final sliver = context.findAncestorWidgetOfExactType<SliverVisibility>();
    var light = Visibility.of(context) && (sliver?.visible ?? true) ? 1.0 : 0.0;
    // From here to the screen, each box may clip what lies in it, or draw
    // none of it.
    for (var up = at.parent; up != null && up is! RenderView; up = up.parent) {
      light *= switch (up) {
        RenderOpacity(:final opacity) ||
        RenderSliverOpacity(:final opacity) ||
        RenderCloudyFade(:final opacity) => opacity,
        RenderAnimatedOpacityMixin(:final opacity) => opacity.value,
        _ => up.paintsChild(at) ? 1 : 0,
      };
      final clip = up.describeApproximatePaintClip(at);
      final matrix = Matrix4.identity();
      up.applyPaintTransform(at, matrix);
      rect = MatrixUtils.transformRect(matrix, rect);
      if (clip != null) rect = rect.intersect(clip);
      // Nobody makes out what is fainter than a tenth.
      if (light < 0.1 || rect.isEmpty) return (Rect.zero, 0);
      at = up;
    }
    return (rect.intersect(view), light);
  }

  // The stretch of its height that shows, over its whole width.
  (double, double)? _shownIn(Rect view) {
    if (_coming) return null;
    final (rect, _) = _sightOf(element!, view);
    final place = MatrixUtils.transformRect(
      getTransformTo(null),
      Offset.zero & size,
    );
    if (rect.height <= 0 || rect.width < place.width - 1) return null;
    final scale = size.height / place.height;
    return ((rect.top - place.top) * scale, (rect.bottom - place.top) * scale);
  }

  /// Whether something that takes a touch lies over what shows of it.
  bool covered(BuildContext scope) {
    final view = View.maybeOf(scope);
    if (view == null || !attached) return true;
    final ratio = view.devicePixelRatio;
    final window = Offset.zero & view.physicalSize / ratio;
    final shown = _shownIn(window);
    if (shown == null) return false;
    final root = scope.findRenderObject()!;
    const step = 24.0;
    final steps = math.max(1, ((shown.$2 - shown.$1) / step).ceil());
    for (var i = 0; i <= steps; i++) {
      final at = shown.$1 + (shown.$2 - shown.$1) * (i + 0.5) / (steps + 1);
      final global = localToGlobal(Offset(size.width / 2, at));
      if (!CloudyTapGuardWords.reaches(root, global, view.viewId)) return true;
    }
    return false;
  }

  /// Brings the stretch nobody has seen that lies next to what shows into
  /// sight, a page at most: one press must not rush past all of it.
  bool showRest(Rect view) {
    if (_spans.gap(_shownIn(view)) case (final from, final to, :final above)) {
      final page = math.min(to - from, view.height * 0.6);
      cloudyShow(
        this,
        rect: Rect.fromLTWH(0, above ? to - page : from, size.width, page),
        duration: CloudyMotion.toEnd,
        curve: CloudyMotion.easeOut,
      );
      return true;
    }
    for (final MapEntry(key: context, value: spans) in _inner.entries) {
      final position = context.mounted && !spans.whole
          ? Scrollable.maybeOf(context)?.position
          : null;
      if (position == null) continue;
      final (from, _, above: _) = spans.gap((
        position.pixels,
        position.pixels + position.viewportDimension,
      ))!;
      unawaited(
        position.animateTo(
          from
              .clamp(
                position.pixels - position.viewportDimension,
                position.pixels + position.viewportDimension,
              )
              .clamp(position.minScrollExtent, position.maxScrollExtent),
          duration: CloudyMotion.toEnd,
          curve: CloudyMotion.easeOut,
        ),
      );
      return true;
    }
    return false;
  }

  // A touch anywhere on it is on it, so what lies over it can be told.
  @override
  bool hitTestSelf(Offset position) => true;
}

/// Builds a control whose press a [CloudySeenScope] holds back: one of the seen
/// family's three pieces, with a [CloudySeenTarget] round what the press
/// decides about.
///
/// `press` is what the control runs, whatever state it shows: too early it
/// only starts the wait over, and while something has not been seen it scrolls
/// there. A finger has to come down after the gate was ready; one that waited
/// on the button does not count. A key and a screen reader wait as a finger
/// does.
///
/// The control has to be one that calls `press` itself: a native one that
/// reports its presses later can report one that came too early.
class CloudySeenGate extends StatefulWidget {
  /// Builds [builder] on the state of the scope above.
  const CloudySeenGate({
    required this.onPressed,
    required this.builder,
    super.key,
    this.sight = true,
  });

  /// Runs on a press that goes through; null for a control that is off.
  final VoidCallback? onPressed;

  /// Whether it waits until all has been seen. False waits only until it has
  /// stood still itself: for a control whose place can change under a finger
  /// but that harms nobody, as Deny.
  final bool sight;

  /// Builds the control.
  final Widget Function(
    BuildContext context,
    CloudySeen seen,
    VoidCallback? press,
  )
  builder;

  @override
  State<CloudySeenGate> createState() => _CloudySeenGateState();
}

class _CloudySeenGateState extends State<CloudySeenGate> {
  _CloudySeenScopeState? _scope;
  Rect? _place;
  // What of it is seen there, and how strongly it is drawn.
  Rect _sight = Rect.zero;
  double _light = 0;
  // The fingers on it, each until its tap has come or can come no more.
  final Map<int, _Finger> _fingers = {};
  Timer? _late;
  Timer? _own;
  bool _ownStill = false;

  // A press held until the frame that draws what the app has just handed in.
  bool _held = false;

  @override
  void initState() {
    super.initState();
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
  }

  // Heard for the whole screen: a control takes a finger that lands beside it.
  void _onPointer(PointerEvent event) {
    if (event is PointerDownEvent) {
      _late?.cancel();
      // Since the last look it may have moved or what lay there have gone.
      final open = _open && _stands(_scope!._window());
      final place = _place?.inflate(CloudyControls.hit);
      if (!(place?.contains(event.position) ?? true)) return;
      _fingers[event.pointer] = _Finger(
        event.position,
        early: !open || _freed.keys.any((it) => _aimedAt(it, event.position)),
      );
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      _late?.cancel();
      if (_fingers.isEmpty) return;
      _late = Timer(_latest, _forgetLifted);
      final finger = _fingers[event.pointer];
      if (finger == null) return;
      finger.lifted = true;
      // One that slid or was taken away gives no tap.
      if (event is PointerCancelEvent ||
          (event.position - finger.at).distance > kTouchSlop) {
        _fingers.remove(event.pointer);
      }
      // Until the presses that came in this event have been judged.
      _lifts = finger;
      scheduleMicrotask(() => scheduleMicrotask(() => _lifts = null));
    }
  }

  // The finger that goes in the event being handled.
  _Finger? _lifts;

  // Something round the card that waits for a double tap holds the tap back
  // until this long after the last finger has gone, on the button or near it.
  static final Duration _latest = kDoubleTapTimeout + kDoubleTapMinTime;

  void _forgetLifted() => _fingers.removeWhere((_, finger) => finger.lifted);

  // What it waits for has changed under the fingers on it.
  void _outrun() {
    if (!widget.sight) return;
    for (final finger in _fingers.values) {
      finger.early = true;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = _SeenScope.of(context);
    assert(scope != null, 'A CloudySeenGate stands in a CloudySeenScope.');
    if (identical(scope, _scope)) return;
    _scope?._gates.remove(this);
    _scope = scope?.._gates.add(this);
  }

  @override
  void activate() {
    super.activate();
    _scope?._gates.add(this);
  }

  @override
  void deactivate() {
    _scope?._gates.remove(this);
    super.deactivate();
  }

  @override
  void dispose() {
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    _own?.cancel();
    _late?.cancel();
    _asked?.cancel();
    _freed.forEach((_, wait) => wait.cancel());
    super.dispose();
  }

  // The places at which something else takes a finger, and those that came free
  // less than a wait ago: whoever aims there does not aim at this control.
  Set<Rect> _covers = {};
  final Map<Rect, Timer> _freed = {};

  // Whether a finger at [at] may have come for what lay at [place]. One beside
  // it did not while something takes fingers there still, as round a part that
  // moves inside what lies over the control.
  bool _aimedAt(Rect place, Offset at) =>
      place.contains(at) ||
      place.inflate(kTouchSlop).contains(at) && _spots(place).any(_free);

  bool _free(Offset at) => CloudyTapGuardWords.reaches(
    context.findRenderObject()!,
    at,
    View.of(context).viewId,
  );

  // Runs after a look that found nothing over it, so that the whole page is not
  // asked in every picture in which the scope still waits.
  Timer? _asked;

  // Whether something else takes every finger on [sight], what shows of [box].
  // One that takes no touch there itself says nothing.
  bool _under(RenderBox box, Rect sight) {
    bool covered(Offset at) =>
        !_free(at) &&
        box.hitTest(BoxHitTestResult(), position: box.globalToLocal(at));
    final under = covered(sight.center);
    if (!under && _ownStill && (_asked?.isActive ?? false)) return false;
    // What lies on a part of it may be as small as it likes, so the places to
    // ask at are those of the boxes there, over it or under it.
    final now = <Rect>{};
    void visit(RenderObject up, Matrix4 way) => up.visitChildren((child) {
      if (identical(child, box) || !up.paintsChild(child)) return;
      final to = way.clone();
      if (up is! RenderView) up.applyPaintTransform(child, to);
      if (child is RenderBox && child.hasSize) {
        final all = MatrixUtils.transformRect(to, Offset.zero & child.size);
        final part = all.intersect(sight);
        final some = part.width > 0.5 && part.height > 0.5;
        // One with a single child may draw it beside itself.
        if (!some && child is! RenderObjectWithChildMixin) return;
        if (some && !_RenderSeenTarget._near(part, sight, 0.5)) now.add(part);
      }
      visit(child, to);
    });
    visit(box.owner!.rootNode!, Matrix4.identity());
    now.removeWhere((part) => !_spots(part).any(covered));
    if (under && !now.any((at) => at.contains(sight.center))) now.add(sight);
    for (final part in _covers.difference(now)) {
      _freed[part]?.cancel();
      _freed[part] = Timer(_scope!.widget.after, () => _freed.remove(part));
    }
    _covers = now;
    // It may stop taking touches with no frame that tells.
    if (now.isNotEmpty) _scope!._lookSoon(0);
    _asked?.cancel();
    _asked = now.isEmpty
        ? Timer(const Duration(milliseconds: 90), () {})
        : null;
    return under && !_spots(sight).any(_free);
  }

  // Its middle and its corners, so far inwards that a round one has them.
  static List<Offset> _spots(Rect place) {
    final r = place.deflate(place.shortestSide / 5);
    return [r.center, r.topLeft, r.topRight, r.bottomLeft, r.bottomRight];
  }

  // Whether it is where it was, read after a frame. One that nobody sees keeps
  // no other waiting; its own wait begins once it is seen.
  bool _stands(Rect view) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return false;
    final place = MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
    final (sight, light) = _RenderSeenTarget._sightOf(context, view);
    // Compared with where it began to stand, not with the last frame: a slow
    // creep is a move as well. What harms nobody may still be on its last hair.
    // With a short wait it may still glide its last way, less than half a row.
    final after = _scope!.widget.after;
    final by = widget.sight ? 0.5 : (after < CloudyMotion.steady ? 16.0 : 2.0);
    final stands =
        _RenderSeenTarget._near(_place ?? place, place, by) &&
        _RenderSeenTarget._near(_sight, sight, by) &&
        // A fade in is a move until it has stood once.
        (_ownStill || by > 2 || light < _light + 0.01);
    // Nothing asks what lies over one that was in sight and moves; as no frame
    // need follow, a look does.
    if (sight.isEmpty || (stands || _sight.isEmpty) && _under(box, sight)) {
      _hide();
      return true;
    }
    if (!stands) {
      _place = place;
      _sight = sight;
      _light = light;
      _moved();
      _scope!._lookSoon(0);
    }
    if (!_ownStill) {
      _own ??= Timer(after, () {
        _own = null;
        _ownStill = true;
      });
    }
    return stands;
  }

  void _hide() {
    _sight = Rect.zero;
    _moved();
  }

  void _moved() {
    _own?.cancel();
    _own = null;
    _ownStill = false;
  }

  bool get _open =>
      _ownStill && (!widget.sight || _scope?._now == CloudySeen.ready);

  // Whether a build still to come can change what this press decides about.
  bool get _pendingBuild {
    final scope = _scope;
    if (scope == null) return false;
    return scope._pendingBuild() || cloudyBuildPends(context);
  }

  // Holds a press until the frame it fell into has drawn, then judges it
  // against what the app says by then. A pending build has a frame on its way.
  void _hold() {
    if (_held) return;
    _held = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _held = false;
      if (!mounted) return;
      final scope = _scope;
      if (scope == null || !scope.mounted) return;
      final press = widget.onPressed;
      if (press == null) return;
      if (scope._lets() && _ownStill) press();
    });
  }

  void _press() {
    if (!_fingers.values.any((finger) => finger.early)) {
      return _judge(early: false);
    }
    // Whose press it is shows once the event is over: a tap fires before or
    // after this gate hears of its finger's end. One that comes with no end is
    // a key's, or an early finger's that was held back.
    scheduleMicrotask(() {
      if (!mounted) return;
      final early = _lifts?.early ?? true;
      _forgetLifted();
      _judge(early: early);
    });
  }

  void _judge({required bool early}) {
    final scope = _scope;
    if (scope == null) return;
    if (widget.sight) {
      if (scope._now == CloudySeen.unseen) return scope._showRest();
      if (early) {
        scope._restart();
        return SchedulerBinding.instance.scheduleFrame();
      }
      if (scope._now == CloudySeen.ready && _pendingBuild) return _hold();
      if (scope._lets() && _ownStill) widget.onPressed?.call();
      return;
    }
    if (early || !_stands(scope._window()) || !_ownStill) return;
    widget.onPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final press = widget.onPressed == null ? null : _press;
    // One that waits for no reading looks the same all the while.
    if (!widget.sight) return widget.builder(context, CloudySeen.ready, press);
    return ValueListenableBuilder<CloudySeen>(
      valueListenable: _scope!._seen,
      builder: (context, seen, _) {
        // A page that gives under a finger on its way back moves all of it. No
        // press goes through meanwhile, and none can come: only the look stays,
        // so the button does not go dull in a hand that may put the page back.
        final held =
            _scope!._onlyMoved ||
            (Navigator.maybeOf(context)?.userGestureInProgress ?? false);
        if (!held || seen != CloudySeen.settling) _shown = seen;
        return widget.builder(context, _shown, press);
      },
    );
  }

  // What the control was last built to look like.
  CloudySeen _shown = CloudySeen.settling;
}

/// A finger on a gate.
class _Finger {
  _Finger(this.at, {required this.early});

  /// Where it landed.
  final Offset at;

  /// Whether a press could not go through yet when it did.
  bool early;

  /// Whether it has gone.
  bool lifted = false;
}
