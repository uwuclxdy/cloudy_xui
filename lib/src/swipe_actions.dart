// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A row that uncovers what can be done with it when it is pushed aside.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/block.dart';
import 'package:cloudy_xui/src/edge_strip.dart';
import 'package:cloudy_xui/src/finger.dart' show cloudyOnceAnswered;
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/glide_sliver.dart' show CloudyGlideRow;
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/sideways.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// One thing to do with a row, uncovered by pushing the row aside.
@immutable
class CloudySwipeAction {
  /// Does [onPressed].
  const CloudySwipeAction({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.tone = CloudyTone.plain,
    this.farPush = false,
  });

  /// Only the first start or last end action can take a far push. Its tile
  /// turns to its full colour when letting go would run it: 16 past the
  /// uncovered actions, or at a quarter of the row (up to 160) if that is
  /// further and this is the only action on its side. From a row that stands
  /// open it takes at least 48 more. Pull on to cover the row. A
  /// `CloudyGlideList` folds it away if the app removes it at once.
  final bool farPush;

  /// Its drawing.
  final CloudyIcons icon;

  /// Its name, under the drawing and for a screen reader.
  final String label;

  /// Runs on a tap; the row closes by itself, or goes out from where it stands
  /// when this takes it from its `CloudyGlideList`.
  final VoidCallback onPressed;

  /// What it says: [CloudyTone.stopped] for what cannot be undone.
  final CloudyTone tone;
}

/// Lets a row be pushed aside to uncover actions beside it.
///
/// ```dart
/// CloudySwipeActions(
///   end: [
///     CloudySwipeAction(
///       icon: CloudyIcons.trash,
///       label: 'Delete',
///       tone: CloudyTone.stopped,
///       onPressed: () => delete(mail),
///     ),
///   ],
///   child: MailRow(mail),
/// )
/// ```
///
/// Only a drag that uncovers something is taken: with nothing at the [start],
/// a drag from there goes on to the page, whose own sideways drag (a side
/// menu, tabs) keeps working over the row. So does the phone's back gesture
/// at the edges of the screen.
///
/// The row stands at the finger and opens or closes at the speed the finger
/// lets go with. A tap anywhere else closes it, and so does a scroll. Only
/// [CloudySwipeAction.farPush] runs an action on release. A screen reader
/// finds the actions on the row, and
/// from the focused row an arrow key opens them; offer them on the thing's own
/// page too, because nobody sees that a row can be pushed.
class CloudySwipeActions extends StatefulWidget {
  /// Uncovers [start] and [end] beside [child].
  const CloudySwipeActions({
    required this.child,
    super.key,
    this.start = const [],
    this.end = const [],
  });

  /// The row.
  final Widget child;

  /// What a push towards the end uncovers, from the start of the row on.
  final List<CloudySwipeAction> start;

  /// What a push towards the start uncovers, the last one at the row's end.
  final List<CloudySwipeAction> end;

  @override
  State<CloudySwipeActions> createState() => _CloudySwipeActionsState();
}

class _CloudySwipeActionsState extends State<CloudySwipeActions>
    with TickerProviderStateMixin {
  late final CloudyGlide _aside = CloudyGlide(vsync: this);
  late final _tint = AnimationController(
    vsync: this,
    animationBehavior: AnimationBehavior.preserve,
  )..addListener(_paintTint);
  double _pull = 0;
  // How far aside the row stood as the finger took it.
  double _stood = 0;
  double _ahead = 0;
  double _fadePerPixel = 0;
  double _mix = 0;
  double _height = 1;
  bool _still = false;
  bool _ready = false;
  bool _judging = false;
  double? _released;
  bool Function()? _valid;

  // A touch on an open row may slip that far and still runs nothing.
  static const double _slip = 48;

  // How far the finger pushes the row until letting go runs the action.
  double get _mark => math.max(_render!.mark, _stood + _slip);

  void _paintTint() {
    if (_side == 0 || _out) return;
    final box = _render;
    if (box == null || !box.uncovers(_side)) return;
    final e = _aside.value.abs();
    final d = _mark;
    setState(() {
      _mix = _still
          ? _tint.value
          : math.max(
              _ramp(_tint.value, 0.05, 0.88) * _ramp(e / d, 0.72, 1),
              _ramp(e, d, box.size.width),
            );
    });
  }

  void _arm(bool ready) {
    if (ready == _ready) return;
    _ready = ready;
    if (ready) cloudySelectionTick(context);
    final goal = ready ? 1.0 : 0.0;
    if (_still) {
      _tint.animateTo(goal, duration: CloudyMotion.tint);
    } else {
      _tint.animateWith(
        CloudySpringRun(CloudyMotion.fingerDown, _tint.value, goal, 0),
      );
    }
  }

  final GlobalKey _box = GlobalKey(debugLabel: 'CloudySwipeActions');
  late final _SideDrag _drag = _SideDrag(
    debugOwner: this,
    takes: ({required toRight}) =>
        _aside.value != 0 || _on(right: toRight).isNotEmpty,
    leaves: _atScreenEdge,
    list: (place) => cloudyListAt(context, place),
  );
  final FocusNode _first = FocusNode(debugLabel: 'CloudySwipeActions first');
  FocusNode? _from;
  ScrollPosition? _scroll;
  // Which side is uncovered: 1 for the left one, -1 for the right one.
  int _side = 0;
  // Whether this opening's action has run already.
  bool _spent = false;
  // Whether the row was sent off with it.
  bool _out = false;
  // Whether a drag holds the row now.
  bool _dragging = false;

  bool get _ltr => Directionality.of(context) == TextDirection.ltr;

  /// What a push to the [right] uncovers.
  List<CloudySwipeAction> _on({required bool right}) =>
      right == _ltr ? widget.start : widget.end;

  _RenderAside? get _render =>
      _box.currentContext?.findRenderObject() as _RenderAside?;

  @override
  void initState() {
    super.initState();
    _aside.addListener(_onMove);
    _drag
      ..dragStartBehavior = DragStartBehavior.down
      ..onlyAcceptDragOnThreshold = true
      ..onStart = ((_) {
        _dragging = true;
        _valid = _drag.valid;
        _pull = _aside.value;
        _stood = _pull.abs();
        _spent = false;
        CloudyGlideRow.swiping(context);
        _aside.hold(_aside.value);
      })
      ..onUpdate = _move
      ..onEnd = ((details) {
        if (!_dragging || _drag.cancelled) return _cancel();
        _dragging = false;
        _letGo(details.primaryVelocity ?? 0);
      })
      ..onCancel = _cancel;
  }

  VoidCallback? _unlisten;

  void _swipe(
    PointerDownEvent event,
    Offset at,
    int? direction,
    bool Function()? valid,
  ) {
    if (_dragging || _out) return;
    final box = _render;
    if (box == null || !box.attached || !box.hasSize) return;
    if (!(Offset.zero & box.size).contains(box.globalToLocal(at))) return;
    if (direction != null && _far(direction.toDouble()) == null) return;
    _drag
      ..repeat = direction
      ..valid = valid
      ..addPointer(event);
  }

  @override
  void deactivate() {
    _unlisten?.call();
    _unlisten = null;
    _height = 1;
    _scroll?.isScrollingNotifier.removeListener(_onScroll);
    _scroll = null;
    super.deactivate();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _unlisten ??= CloudyGlideRow.listen(context, _swipe);
    _still = cloudyReduceMotion(context);
    _drag.gestureSettings = MediaQuery.maybeGestureSettingsOf(context);
    final scroll = Scrollable.maybeOf(context)?.position;
    if (identical(scroll, _scroll)) return;
    _scroll?.isScrollingNotifier.removeListener(_onScroll);
    _scroll = scroll?..isScrollingNotifier.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(CloudySwipeActions oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Under a new parent this comes before didChangeDependencies.
    _unlisten ??= CloudyGlideRow.listen(context, _swipe);
    // Nothing is left to uncover, or the list has the row again while it went:
    // it goes back to its place.
    if (_side == 0) return;
    final old = (_side > 0) == _ltr
        ? oldWidget.start.firstOrNull
        : oldWidget.end.lastOrNull;
    final lost = (old?.farPush ?? false) && _far(_aside.value) == null;
    final back = _out && _unlisten != null && !_goesOut;
    if (back || lost || _on(right: _side > 0).isEmpty) {
      _dragging = false;
      _released = null;
      _return();
    }
  }

  @override
  void dispose() {
    _drag.dispose();
    _aside.dispose();
    _tint.dispose();
    _first.dispose();
    super.dispose();
  }

  void _onMove() {
    final side = _aside.value.sign.toInt();
    // On its way out of its place nothing of it has moved yet.
    if (side == 0 && _aside.goal != 0) return;
    if (side != _side) {
      setState(() {
        _side = side;
        _mix = 0;
        _ahead = 0;
      });
    } else if (!_out && (_ready || _mix > 0 || _ahead > 0)) {
      if (_aside.goal == 0) _ahead = _fadePerPixel * _aside.value.abs();
      _paintTint();
    }
  }

  void _onScroll() {
    // Shrinking the list can start a scroll correction during layout. It
    // must not pull a row out from under a finger that won the drag.
    if (!_dragging && _scroll!.isScrollingNotifier.value) _close();
  }

  void _close() {
    if (_dragging || _out || _released != null || _goesOut) return;
    _arm(false);
    if (_aside.value != 0) _fadePerPixel = _ahead / _aside.value.abs();
    if (_aside.goal != 0 || _aside.value != 0) _aside.go(context, 0);
  }

  bool _atScreenEdge(PointerDownEvent event) =>
      _out || cloudyBackEdge(context, event);

  CloudySwipeAction? _far(double at) {
    if (at == 0) return null;
    final action = (at > 0) == _ltr
        ? widget.start.firstOrNull
        : widget.end.lastOrNull;
    return action != null && action.farPush ? action : null;
  }

  // Past its actions a row gives less and less.
  static const double _give = 0.25;

  void _move(DragUpdateDetails details) {
    if (!_dragging) return;
    final by = details.primaryDelta!;
    final travel = details.globalPosition - _drag.down;
    if (travel.dy.abs() > travel.dx.abs() && _far(_pull) != null) {
      return _cancel();
    }
    final at = _pull;
    final room = _render?.roomFor(at == 0 ? by.sign.toInt() : at.sign.toInt());
    if (room == null) return;
    final over = at.abs() > room;
    final further = by.sign == at.sign || at == 0;
    var to = at + (over && further && _far(at) == null ? by * _give : by);
    // One side at a time: the row stops at its place unless something lies on
    // the other side too.
    if (to != 0 && (_on(right: to > 0).isEmpty || !_drag.allows(to))) {
      to = 0;
    }
    _pull = to;
    _follow();
  }

  void _follow() {
    final box = _render!;
    final side = _pull.sign.toInt();
    final far = _far(_pull) != null;
    if (far && !box.uncovers(side)) {
      // Intrinsic widths are known only after the first layout on this side.
      if (!_judging) {
        _judging = true;
        cloudyOnceAnswered(this, () {
          _judging = false;
          final speed = _released;
          _released = null;
          if (!_dragging && speed == null) return;
          _follow();
          if (speed != null) _letGo(speed);
        });
      }
    }
    final x = _pull.abs();
    final w = box.size.width;
    // Once a tap has run an action under this finger, letting go runs none.
    final d = far && !_spent && box.uncovers(side) ? _mark : double.infinity;
    _arm(x >= d);
    final t = !_ready || _still ? 0.0 : _ramp(x, d, math.min(w, d + 0.24 * w));
    _ahead = (1 - math.cos(math.pi * t)) / 2;
    _aside.hold(side * (x + (w - x) * _ahead));
  }

  // The mark moves with what lies on the side and with the width of the row,
  // under a finger that stands still too. A row that is ready and still past it
  // stays as it is.
  void _onMark() {
    if (!_dragging) return;
    cloudyOnceAnswered(this, () {
      if (!_dragging || _ready && _pull.abs() >= _mark) return;
      _follow();
    });
  }

  void _letGo(double speed) {
    final at = _aside.value;
    if (at == 0) return;
    if (_spent) {
      CloudyGlideRow.acts(context, down: _drag.down);
      return cloudyOnceAnswered(this, _settle);
    }
    final action = _far(at);
    if (action != null && !_render!.uncovers(_side)) {
      _released = speed;
      return;
    }
    if (_valid?.call() == false) return _close();
    if (action != null && _ready && _pull.abs() >= _mark) {
      _run(action, speed: speed);
      return;
    }
    _arm(false);
    final side = at.sign.toInt();
    // A flick decides by its direction, a rest by the half.
    final opens = speed.abs() > 300
        ? speed.sign == side
        : at.abs() > (_render?.roomFor(side) ?? 0) / 2;
    if (opens) {
      _uncover(side, speed);
    } else {
      _aside.go(context, 0, speed: speed);
    }
  }

  // Goes to where all of [side] is uncovered. A flick can be over before a
  // frame has built what it uncovers; that frame then knows how wide it is.
  void _uncover(int side, [double? speed]) {
    _spent = false;
    final render = _render;
    if (render == null) return;
    _aside.go(context, side * render.roomFor(side), speed: speed);
    if (render.uncovers(side)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _aside.goal.sign == side) _uncover(side);
    });
  }

  void _cancel() {
    if (!_dragging) return;
    _dragging = false;
    _close();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final left = key == LogicalKeyboardKey.arrowLeft;
    final right = key == LogicalKeyboardKey.arrowRight;
    if (_side != 0) {
      final back =
          key == LogicalKeyboardKey.escape || (_side > 0 ? left : right);
      if (!back) return KeyEventResult.ignored;
      _from?.requestFocus();
      _close();
      return KeyEventResult.handled;
    }
    if (!left && !right || _on(right: right).isEmpty) {
      return KeyEventResult.ignored;
    }
    _from = FocusManager.instance.primaryFocus;
    final side = right ? 1 : -1;
    // Uncovered by a hair, so that there is something to focus.
    setState(() => _side = side);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _uncover(side);
      _first.requestFocus();
    });
    return KeyEventResult.handled;
  }

  void _run(CloudySwipeAction action, {double? speed}) {
    if (_goesOut || _out) return;
    // An uncovered action runs once: it is spent until the row opens again.
    final open =
        _side != 0 && _on(right: _side > 0).any((a) => identical(a, action));
    if (open) {
      if (_spent) return;
      _spent = true;
    }
    // Another finger's tap on the action that shows ready lets go of the row.
    final taken = _dragging && _ready && identical(action, _far(_aside.value));
    if (taken) _dragging = false;
    final far = taken || speed != null;
    final start = _aside.value.abs();
    final mix = _mix;
    final ahead = _ahead;
    final box = _render!;
    final duration =
        CloudyMotion.outNear.inMilliseconds.toDouble() *
        math.max(1 - _ramp(start, _mark, box.size.width), (1 - mix) / 2);
    void cover(double? time, double height) {
      if (!mounted) return;
      if (time == null || !_out) {
        setState(() => _height = height);
        return;
      }
      final t = math.sin(time * math.pi / 2);
      setState(() {
        _aside.hold(_side * (start + (box.size.width - start) * t));
        _mix = mix + (1 - mix) * t;
        _ahead = ahead + (1 - ahead) * t;
        _height = height;
      });
    }

    if (far) {
      _tint.stop();
      setState(() => _out = true);
    }
    CloudyGlideRow.acts(
      context,
      direction: far ? _side : null,
      down: _drag.down,
      cover: duration,
      paint: cover,
    );
    action.onPressed();
    if (!open) return;
    cloudyOnceAnswered(this, () {
      if (far && !_goesOut && _unlisten == null && !_still && _out) {
        // Outside a glide list there is no list clock to finish the cover.
        void finish() => cover(_tint.value, 1);
        final span = Duration(microseconds: (duration * 1000).round());
        _tint
          ..value = 0
          ..addListener(finish)
          ..animateTo(1, duration: span).whenCompleteOrCancel(() {
            if (!mounted) return;
            _tint.removeListener(finish);
            if (_out) _return();
          });
      } else {
        _settle();
      }
    });
  }

  // Where the row goes once its action has run: out with its place in the
  // list, or home. A finger keeps it until it lets go, but not a row that
  // still shows ready: nothing more would come of that.
  void _settle() {
    if (_goesOut) {
      if (_out) return;
      setState(() => _out = true);
      _aside.go(context, _side * (_render?.size.width ?? 0));
    } else if (!_dragging || _ready) {
      _dragging = false;
      _return();
    }
  }

  void _return() {
    setState(() {
      if (_ready && !_still) _tint.value = 0.05 + _mix * 0.83;
      _out = false;
    });
    _close();
  }

  // Whether the row leaves its list: it stays aside then, whatever else would
  // bring it back.
  bool get _goesOut => _spent && CloudyGlideRow.leaves(context);

  @override
  Widget build(BuildContext context) {
    assert(
      !widget.start.skip(1).any((a) => a.farPush),
      'Only the first start action can take a far push.',
    );
    assert(
      !widget.end.reversed.skip(1).any((a) => a.farPush),
      'Only the last end action can take a far push.',
    );
    final actions = _side == 0 ? <CloudySwipeAction>[] : _on(right: _side > 0);
    // Left to right, as they are drawn.
    final drawn = _ltr ? actions : actions.reversed.toList();
    final p = CloudyTokens.of(context).palette;
    // They end as the row ends: straight where the block goes on over or under
    // it, round where the block does.
    final slot = CloudySlot.maybeOf(context);
    final round = slot?.nested ?? CloudyGround.maybeOf(context) != null
        ? CloudyRadii.allNested
        : CloudyRadii.allBlock;
    final corners = BorderRadius.vertical(
      top: slot?.first ?? true ? round.topLeft : Radius.zero,
      bottom: slot?.last ?? true ? round.bottomLeft : Radius.zero,
    );
    final tiles = [
      for (final action in drawn)
        _Tile(
          action: action,
          mix: action.farPush ? _mix : 0,
          palette: p,
          focusNode: identical(action, actions.first) ? _first : null,
          open: () => _render?.each ?? 0,
          onPressed: () => _run(action),
        ),
    ];
    return TapRegion(
      onTapOutside: (_) => _close(),
      child: Focus(
        canRequestFocus: false,
        descendantsAreFocusable: !_out,
        skipTraversal: true,
        onKeyEvent: _onKey,
        child: Listener(
          onPointerDown: _drag.addPointer,
          child: _Aside(
            key: _box,
            aside: _aside,
            side: _side,
            pose: (mix: _mix, ahead: _ahead, height: _height),
            onTapRow: _close,
            onMark: _onMark,
            tile: CloudyControls.swipeAction,
            corners: corners,
            fills: [for (final tile in tiles) tile.fill],
            actions: {
              for (final action in [...widget.start, ...widget.end])
                CustomSemanticsAction(label: action.label): () => _run(action),
            },
            children: [widget.child, ...tiles],
          ),
        ),
      ),
    );
  }
}

/// A sideways drag that is taken only where it uncovers something, and never
/// from the edge of the screen.
class _SideDrag extends HorizontalDragGestureRecognizer with CloudySideways {
  _SideDrag({
    required this.takes,
    required this.leaves,
    required this.list,
    super.debugOwner,
  });

  final bool Function({required bool toRight}) takes;
  final bool Function(PointerDownEvent event) leaves;
  final ScrollPosition? Function(Offset place) list;
  int? repeat;
  bool Function()? valid;

  bool allows(double dx) => repeat == null || repeat == dx.sign;

  @override
  void didStopTrackingLastPointer(int pointer) {
    super.didStopTrackingLastPointer(pointer);
    repeat = null;
    valid = null;
  }

  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (!leaves(event)) super.addAllowedPointer(event);
  }

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) => begins(
    pointerDeviceKind,
    takes:
        super.hasSufficientGlobalDistanceToAccept(
          pointerDeviceKind,
          deviceTouchSlop,
        ) &&
        sideways &&
        allows(globalDistanceMoved) &&
        takes(toRight: globalDistanceMoved > 0),
  );

  @override
  ScrollPosition? listAt(Offset place) => list(place);
}

/// One uncovered action: a drawing over its name, on its tone.
class _Tile extends StatelessWidget {
  const _Tile({
    required this.action,
    required this.mix,
    required this.palette,
    required this.focusNode,
    required this.open,
    required this.onPressed,
  });

  final CloudySwipeAction action;
  final double mix;
  final CloudyPalette palette;
  final FocusNode? focusNode;
  final double Function() open;
  final VoidCallback onPressed;

  Color get fill => cloudyOklabLerp(
    CloudyToneFills.of(action.tone, palette, nested: false).rest,
    switch (action.tone) {
      CloudyTone.needsYou => palette.warning,
      CloudyTone.stopped => palette.danger,
      _ => palette.accent,
    },
    mix,
    palette.declared,
  );

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final full = action.tone == CloudyTone.stopped ? p.onDanger : p.onAccent;
    Color ink(Color rest) {
      if (mix == 0) return rest;
      final ground = fill.computeLuminance() + 0.05;
      double contrast(Color color) {
        final ratio = (color.computeLuminance() + 0.05) / ground;
        return math.max(ratio, 1 / ratio);
      }

      return contrast(full) > contrast(rest) ? full : rest;
    }

    final tile = CloudyBlockRow.pressable(
      onPressed: onPressed,
      semanticLabel: action.label,
      focusNode: focusNode,
      minHeight: 0,
      padding: const EdgeInsets.symmetric(horizontal: CloudySpace.nested),
      child: Center(
        child: _Face(
          open: open,
          mix: mix,
          children: [
            IconTheme(
              data: IconThemeData(
                size: 18 + 6 * mix,
                color: ink(switch (action.tone) {
                  CloudyTone.needsYou => p.warning,
                  CloudyTone.stopped => p.danger,
                  _ => p.text3,
                }),
              ),
              child: CloudyIcon(action.icon),
            ),
            Text(
              action.label,
              maxLines: 1,
              softWrap: false,
              style: CloudyType.word.copyWith(color: ink(p.text)),
            ),
          ],
        ),
      ),
    );
    if (action.farPush) {
      // The moving ground belongs to the entire share, not this fixed button.
      return CloudySlot.none(
        first: false,
        last: false,
        child: CloudyGround(tone: action.tone, child: tile),
      );
    }
    return CloudySlot(
      tone: action.tone,
      nested: false,
      first: false,
      last: false,
      child: tile,
    );
  }
}

class _FaceData extends ContainerBoxParentData<RenderBox>;

/// A drawing over its name. While its action is too narrow for the name the
/// drawing stands alone in the middle; it goes up as the name comes in.
class _Face extends MultiChildRenderObjectWidget {
  const _Face({required this.open, required this.mix, required super.children});

  final double Function() open;
  final double mix;

  @override
  _RenderFace createRenderObject(BuildContext context) => _RenderFace(this);

  @override
  void updateRenderObject(BuildContext context, _RenderFace renderObject) =>
      renderObject
        ..face = this
        ..markNeedsPaint();
}

class _RenderFace extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _FaceData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _FaceData> {
  _RenderFace(this.face);

  _Face face;

  static const double _air = 3;

  RenderBox get _icon => firstChild!;
  RenderBox get _name => lastChild!;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _FaceData) child.parentData = _FaceData();
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      computeMaxIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) => math.max(
    _icon.getMaxIntrinsicWidth(double.infinity),
    _name.getMaxIntrinsicWidth(double.infinity),
  );

  @override
  double computeMinIntrinsicHeight(double width) =>
      computeMaxIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _icon.getMaxIntrinsicHeight(width) +
      _air +
      _name.getMaxIntrinsicHeight(width);

  @override
  Size computeDryLayout(BoxConstraints constraints) => _sizeOf(
    constraints,
    _icon.getDryLayout(constraints.loosen()),
    _name.getDryLayout(constraints.loosen()),
  );

  Size _sizeOf(BoxConstraints constraints, Size icon, Size name) =>
      constraints.constrain(
        Size(
          math.max(icon.width, name.width),
          icon.height + _air + name.height,
        ),
      );

  @override
  void performLayout() {
    final loose = constraints.loosen();
    _icon.layout(loose, parentUsesSize: true);
    _name.layout(loose, parentUsesSize: true);
    size = _sizeOf(constraints, _icon.size, _name.size);
    // The two end at the line the letters stand on, and begin where the drawing
    // does in its box, an eighth of that down.
    final high = _name.size.height;
    final line = _name.getDistanceToBaseline(TextBaseline.alphabetic) ?? high;
    _low = (high - line - _icon.size.height / 8) / 2;
    (_icon.parentData! as _FaceData).offset = Offset(
      (size.width - _icon.size.width) / 2,
      _low,
    );
    (_name.parentData! as _FaceData).offset = Offset(
      (size.width - _name.size.width) / 2,
      _low + _icon.size.height + _air,
    );
  }

  // How far the two go down to stand in the middle by what is seen of them.
  double _low = 0;

  @override
  void paint(PaintingContext context, Offset offset) {
    final open = face.open();
    final named =
        _ramp(open, _name.size.width, _name.size.width + 12) *
        (1 - _ramp(face.mix, 0, 0.64));
    final drawn = _ramp(open, _icon.size.width, _icon.size.width + 12);
    final middle = (size.height - _icon.size.height) / 2;
    _paintFaded(
      context,
      _icon,
      offset + Offset(0, (middle - _low) * (1 - named)),
      drawn,
    );
    _paintFaded(context, _name, offset, named);
  }

  void _paintFaded(
    PaintingContext context,
    RenderBox child,
    Offset offset,
    double seen,
  ) {
    if (seen == 0) return;
    final at = offset + (child.parentData! as _FaceData).offset;
    if (seen == 1) return context.paintChild(child, at);
    context.canvas.saveLayer(
      at & child.size,
      Paint()..color = Color.fromRGBO(0, 0, 0, seen),
    );
    context.paintChild(child, at);
    context.canvas.restore();
  }
}

class _AsideData extends ContainerBoxParentData<RenderBox> {
  final LayerHandle<ClipRRectLayer> clip = LayerHandle<ClipRRectLayer>();
}

double _ramp(double at, double from, double to) {
  if (at <= from) return 0;
  return at >= to ? 1 : (at - from) / (to - from);
}

typedef _Pose = ({double mix, double ahead, double height});

/// The row, and beside it what it has uncovered.
class _Aside extends MultiChildRenderObjectWidget {
  const _Aside({
    required this.aside,
    required this.side,
    required this.pose,
    required this.onTapRow,
    required this.onMark,
    required this.tile,
    required this.corners,
    required this.fills,
    required this.actions,
    required super.children,
    super.key,
  });

  final CloudyGlide aside;
  final int side;
  final _Pose pose;
  final VoidCallback onTapRow;

  /// Told in a layout that has moved the mark.
  final VoidCallback onMark;

  /// The least width of an action.
  final double tile;

  /// The corners of the actions as one, and the ground of each.
  final BorderRadius corners;
  final List<Color> fills;
  final Map<CustomSemanticsAction, VoidCallback> actions;

  @override
  _RenderAside createRenderObject(BuildContext context) =>
      _RenderAside(aside, onTapRow, onMark)..take(this);

  @override
  void updateRenderObject(BuildContext context, _RenderAside renderObject) =>
      renderObject.take(this);
}

class _RenderAside extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _AsideData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _AsideData> {
  _RenderAside(this._aside, VoidCallback onTapRow, this._onMark) {
    _tap = TapGestureRecognizer(debugOwner: this)..onTap = onTapRow;
  }

  final CloudyGlide _aside;
  final VoidCallback _onMark;
  late final TapGestureRecognizer _tap;
  int _side = 0;
  double _least = 0;
  BorderRadius _corners = BorderRadius.zero;
  List<Color> _fills = const [];
  Map<CustomSemanticsAction, VoidCallback> _actions = const {};

  _Pose _pose = (mix: 0, ahead: 0, height: 1);

  double get mark => math.max(
    roomFor(_side) + 16,
    childCount == 2 ? math.min(160, size.width / 4) : 0.0,
  );
  double _marked = 0;

  void take(_Aside aside) {
    if (_side != 0 || _pose != aside.pose) markNeedsPaint();
    if ((_pose.height < 1) != (aside.pose.height < 1)) {
      markNeedsCompositingBitsUpdate();
    }
    _pose = aside.pose;
    if (_corners != aside.corners || !listEquals(_fills, aside.fills)) {
      _corners = aside.corners;
      _fills = aside.fills;
      markNeedsPaint();
    }
    _actions = aside.actions;
    if (_side != aside.side || _least != aside.tile) {
      _side = aside.side;
      _least = aside.tile;
      markNeedsLayout();
    }
    markNeedsSemanticsUpdate();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _AsideData) child.parentData = _AsideData();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _aside.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _aside.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void dispose() {
    _tap.dispose();
    super.dispose();
  }

  @override
  void dropChild(RenderObject child) {
    (child.parentData! as _AsideData).clip.layer = null;
    super.dropChild(child);
  }

  // The space from the row to its actions, and between two of them.
  static const double _off = CloudySpace.between;
  static const double _cut = CloudySpace.cut;

  List<RenderBox> get _tiles => getChildrenAsList().skip(1).toList();
  double _tile = 0;

  /// Whether what lies on [side] is built.
  bool uncovers(int side) => side == _side && childCount > 1;

  /// How far the row goes to uncover all that lies on [side].
  double roomFor(int side) {
    final count = side == _side ? _tiles.length : 0;
    // Before the first frame of a side nothing of it is built yet; the least
    // it will be keeps the finger free until then.
    if (count == 0) return _least;
    return _off + count * _tile + (count - 1) * _cut;
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      firstChild!.getDryLayout(constraints);

  @override
  double computeMinIntrinsicHeight(double width) =>
      firstChild!.getMinIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      firstChild!.getMaxIntrinsicHeight(width);

  @override
  double computeMinIntrinsicWidth(double height) =>
      firstChild!.getMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      firstChild!.getMaxIntrinsicWidth(height);

  @override
  void performLayout() {
    final row = firstChild!..layout(constraints, parentUsesSize: true);
    size = constraints.constrain(row.size);
    final tiles = _tiles;
    if (tiles.isEmpty) return;
    var width = _least;
    for (final tile in tiles) {
      width = math.max(width, tile.getMaxIntrinsicWidth(size.height));
    }
    _tile = math.min(width, size.width * 0.8 / tiles.length);
    for (final tile in tiles) {
      tile.layout(BoxConstraints.tight(Size(_tile, size.height)));
    }
    if (mark == _marked) return;
    _marked = mark;
    _onMark();
  }

  /// How wide each action stands open now: together they always fill what the
  /// row has uncovered.
  double get each {
    final count = childCount - 1;
    if (count < 1) return 0;
    return math.max(
      0,
      (_aside.value.abs() - _off - (count - 1) * _cut) / count,
    );
  }

  List<Rect> _shares(int count) {
    final each = this.each;
    final width = count * each + (count - 1) * _cut;
    final left = _side > 0 ? 0.0 : size.width - width;
    final height = size.height * _pose.height;
    final shares = [
      for (var i = 0; i < count; i++)
        Rect.fromLTWH(left + i * (each + _cut), 0, each, height),
    ];
    if (_pose.mix == 0 || count == 0) return shares;
    final outer = _side > 0 ? 0 : count - 1;
    final edge = math.min(_aside.value.abs(), size.width);
    final span = each + (edge - each) * _pose.mix;
    shares[outer] = Rect.fromLTWH(
      _side > 0 ? 0 : size.width - span,
      0,
      span,
      height,
    );
    return shares;
  }

  // The outer action grows over its neighbours, on either side: it lies on
  // top, at [depth] 0.
  int _tileAt(int depth, int count) => _side > 0 ? depth : count - 1 - depth;

  Offset _placeIn(Rect share) =>
      share.center - Offset(_tile / 2, size.height / 2);

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (identical(child, firstChild)) {
      transform.translateByDouble(_aside.value, 0, 0, 1);
      return;
    }
    final tiles = _tiles;
    final at = _placeIn(_shares(tiles.length)[tiles.indexOf(child)]);
    transform.translateByDouble(at.dx, at.dy, 0, 1);
  }

  @override
  Rect? describeApproximatePaintClip(RenderBox child) {
    if (identical(child, firstChild)) return null;
    final tiles = _tiles;
    return _shares(tiles.length)[tiles.indexOf(child)];
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final row = firstChild!;
    if (_aside.value == 0) return row.hitTest(result, position: position);
    // A row that stands aside is not pressed: a tap on it brings it back.
    if ((Offset(_aside.value, 0) & size).contains(position)) return false;
    final tiles = _tiles;
    final shares = _shares(tiles.length);
    for (var depth = 0; depth < tiles.length; depth++) {
      final i = _tileAt(depth, tiles.length);
      if (!shares[i].contains(position)) continue;
      // All that is seen of an action takes its tap, also beside the button in
      // its middle.
      return result.addWithPaintOffset(
        offset: _placeIn(shares[i]),
        position: position,
        hitTest: (result, at) => tiles[i].hitTest(
          result,
          position: Offset(at.dx.clamp(0.5, _tile - 0.5), at.dy),
        ),
      );
    }
    return false;
  }

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  void handleEvent(PointerEvent event, BoxHitTestEntry entry) {
    if (event is! PointerDownEvent || _aside.value == 0) return;
    final row = Offset(_aside.value, 0) & size;
    if (row.contains(entry.localPosition)) _tap.addPointer(event);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final tiles = _tiles;
    final shares = _shares(tiles.length);
    for (var depth = tiles.length - 1; depth >= 0; depth--) {
      final i = _tileAt(depth, tiles.length);
      final tile = tiles[i];
      final data = tile.parentData! as _AsideData;
      final share = shares[i];
      final outer = depth == 0;
      if (share.width <= 0 || !outer && _pose.mix == 1) {
        data.clip.layer = null;
        continue;
      }
      final curve = outer ? _pose.mix : 0.0;
      final left = i == 0 ? 1.0 : curve;
      final right = i == tiles.length - 1 ? 1.0 : curve;
      Radius corner(Radius radius, double shareOf) =>
          Radius.circular(math.min(radius.x * shareOf, share.height / 2));
      final corners = BorderRadius.only(
        topLeft: corner(_corners.topLeft, left),
        bottomLeft: corner(_corners.bottomLeft, left),
        topRight: corner(_corners.topRight, right),
        bottomRight: corner(_corners.bottomRight, right),
      );
      data.clip.layer = context.pushClipRRect(
        needsCompositing,
        offset,
        share,
        corners.toRRect(share),
        (context, offset) {
          // Pulled further than it is wide, its ground goes along.
          context.canvas.drawRect(
            share.shift(offset),
            Paint()..color = _fills[i],
          );
          final at = offset + _placeIn(share);
          final seen = _ramp(
            share.height,
            math.max(26, size.height * 0.4),
            size.height * 0.85,
          );
          _paintAt(context, tile, at, _pose.height == 1 ? 1 : seen);
        },
        oldLayer: data.clip.layer,
      );
    }
    void words(PaintingContext context, Offset offset) => _paintAt(
      context,
      firstChild!,
      offset + Offset(_aside.value, 0),
      (1 - _pose.ahead) * _ramp(_pose.height, 0.8, 1),
    );
    final clip = (firstChild!.parentData! as _AsideData).clip;
    if (_pose.height == 1) {
      clip.layer = null;
      return words(context, offset);
    }
    final room = Rect.fromLTWH(
      _aside.value,
      0,
      size.width,
      size.height * _pose.height,
    );
    clip.layer = context.pushClipRRect(
      needsCompositing,
      offset,
      room,
      _corners.toRRect(room).scaleRadii(),
      words,
      oldLayer: clip.layer,
    );
  }

  void _paintAt(
    PaintingContext context,
    RenderBox box,
    Offset at,
    double alpha,
  ) {
    if (alpha == 0) return;
    if (alpha == 1) return context.paintChild(box, at);
    context.pushOpacity(at, (255 * alpha).round(), (context, at) {
      context.paintChild(box, at);
    });
  }

  @override
  bool get alwaysNeedsCompositing => _side != 0 || _pose.height < 1;

  @override
  bool paintsChild(RenderBox child) {
    return !identical(child, firstChild) || _pose.ahead < 1;
  }

  // A row with one control and nothing uncovered is one thing to a screen
  // reader, and that thing carries the actions.
  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    if (_actions.isEmpty) return;
    config
      ..isSemanticBoundary = true
      ..isMergingSemanticsOfDescendants = _side == 0 && _controls(this) <= 1
      ..customSemanticsActions = _actions;
  }

  static int _controls(RenderObject under) {
    var count = under is RenderCloudyHitArea ? 1 : 0;
    under.visitChildren((child) => count += _controls(child));
    return count;
  }
}
