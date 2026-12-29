// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// One finger for the whole of a menu: down on the control, along to a row, up.
// A finger that rests on the control for a moment opens its panel, and so does
// one that sets out from it toward where the panel will be; from then on the
// rows answer to that finger. In a list that scrolls only the rest opens it,
// or no list could be scrolled by its buttons. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';

import 'package:cloudy_xui/src/code_head.dart' show RenderCloudyHeadWords;
import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/hit_area.dart' show RenderCloudyHitArea;
import 'package:cloudy_xui/src/sheet.dart' show CloudySheetScope;
import 'package:cloudy_xui/src/swipe_actions.dart' show CloudySwipeActions;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Marks a panel that a quick drag pulls away: a finger that rests on a row of
/// a list in it slides over the rows. Internal.
class CloudyPulledPanel extends InheritedWidget {
  /// Marks [child].
  const CloudyPulledPanel({required super.child, super.key});

  /// Whether [context] lies in one.
  static bool holds(BuildContext context) =>
      context.getInheritedWidgetOfExactType<CloudyPulledPanel>() != null;

  @override
  bool updateShouldNotify(CloudyPulledPanel oldWidget) => false;
}

/// A finger in an open list. Inside its scroll view, so the two recognizers
/// compete for the same gesture. Internal.
class CloudySlideList extends StatelessWidget {
  /// Only rows in [child] take part.
  const CloudySlideList({
    required this.rows,
    required this.child,
    super.key,
    this.list,
  });

  /// Answers something else once another action could have taken the place of
  /// the one touched.
  final ValueGetter<Object> rows;

  /// Whose rows take part, where another list may lie in [child]: those with
  /// the same [RenderCloudySlideRow.list].
  final Object? list;

  /// The rows, including any dividers.
  final Widget child;

  /// Whether something an app has put round the row at [row], inside its list,
  /// is dragged sideways too.
  static bool swiped(BuildContext row) {
    var swiped = false;
    // A listener that only hears a finger come down hands it to a recognizer
    // nobody can name. It counts as one that drags, unless what built it, met
    // before the next listener, is known to do something else.
    var hands = false;
    row.visitAncestorElements((element) {
      switch (element.widget) {
        case RawGestureDetector(:final gestures):
          hands = false;
          if (gestures.containsKey(_Across)) return false;
          swiped = !gestures.keys.every(_notSideways.contains);
        case Listener(onPointerDown: _?, onPointerUp: null):
          swiped = hands;
          hands = true;
        case LongPressDraggable() || RawTooltip():
          hands = false;
        // A list hands its detector the recognizer later, past its widget.
        case Scrollable(axis: Axis.horizontal) || CloudySwipeActions():
          swiped = true;
      }
      return !swiped;
    });
    return swiped;
  }

  static const Set<Type> _notSideways = {
    _SlideGesture,
    TapGestureRecognizer,
    DoubleTapGestureRecognizer,
    LongPressGestureRecognizer,
    DelayedMultiDragGestureRecognizer,
    VerticalDragGestureRecognizer,
  };

  @override
  Widget build(BuildContext context) => RawGestureDetector(
    excludeFromSemantics: true,
    gestures: {
      _Across: GestureRecognizerFactoryWithHandlers<_Across>(
        () => _Across(context),
        (gesture) => gesture
          ..gestureSettings = MediaQuery.maybeGestureSettingsOf(context)
          ..list = list
          ..rows = rows,
      ),
    },
    child: child,
  );
}

class _Across extends OneSequenceGestureRecognizer {
  _Across(this.context)
    : super(
        supportedDevices: const {
          PointerDeviceKind.touch,
          PointerDeviceKind.stylus,
          PointerDeviceKind.invertedStylus,
        },
      );

  final BuildContext context;
  late final CloudySlide _slide = CloudySlide(_rowAt);
  int? _pointer;
  Timer? _wait;
  bool _won = false;
  late Offset _at;
  late Offset _from;
  // The row it went down on.
  RenderCloudySlideRow? _down;
  // The row it rests on, and where.
  RenderCloudySlideRow? _restsOn;
  Offset _restsAt = Offset.zero;
  Timer? _resting;
  // The menu that has opened under it.
  CloudySlide? _menu;
  // Whether it has set out from where it went down, or from where the menu
  // opened under it. One that has only slipped stays with its row.
  bool _gone = false;
  // Whether what it went down on may take it. It claims nothing then before it
  // goes up or down, and leaves a tap to whatever is there.
  bool _shared = false;
  Object? _started;
  Object? list;
  late ValueGetter<Object> rows;

  // Whether a list inside this one, or round it, may scroll under the row.
  bool _scrolls(RenderObject row) {
    if (CloudyPulledPanel.holds(context)) return true;
    final position = Scrollable.maybeOf(context, axis: Axis.vertical)?.position;
    if (position != null &&
        position.hasContentDimensions &&
        position.maxScrollExtent > position.minScrollExtent) {
      return true;
    }
    final box = context.findRenderObject();
    RenderObject? above = row;
    while (above != null && above != box) {
      if (above is RenderAbstractViewport) return true;
      above = above.parent;
    }
    return false;
  }

  // Whether it takes the finger: what listens, a platform's own view, and what
  // a screen reader can press.
  static bool _hears(HitTestTarget box) =>
      box is RenderPointerListener ||
      box is RenderCloudyHitArea ||
      box is PlatformViewRenderBox ||
      box is RenderDarwinPlatformView ||
      box is RenderSemanticsAnnotations && box.properties.onTap != null;

  // Whether it may take the finger. A box can listen by itself, as a slider
  // does, and one that only draws, an SVG, answers a finger the same way:
  // nothing in Flutter tells them apart.
  static bool _mayHear(HitTestEntry entry) => switch (entry) {
    BoxHitTestEntry(
      target: RenderParagraph() ||
          RenderImage() ||
          TextureBox() ||
          RenderCustomPaint() ||
          RenderDecoratedBox() ||
          RenderProxyBoxWithHitTestBehavior() ||
          RenderCloudyHeadWords(),
    ) =>
      false,
    BoxHitTestEntry(:final target, :final localPosition) =>
      // Only the box itself knows whether it answers or something in it.
      // ignore: invalid_use_of_protected_member
      target.hitTestSelf(localPosition),
    _ => false,
  };

  // With [lands] a finger goes down there: a button or a link that lies in the
  // row is pressed by itself.
  RenderCloudySlideRow? _rowAt(Offset at, {bool lands = false}) {
    if (!context.mounted || _started != rows()) return null;
    final result = HitTestResult();
    GestureBinding.instance.hitTestInView(result, at, View.of(context).viewId);
    final box = context.findRenderObject();
    final hearing = <RenderObject>[];
    final perhaps = <RenderObject>[];
    var link = false;
    RenderCloudySlideRow? row;
    for (final entry in result.path) {
      final target = entry.target;
      if (_hears(target)) hearing.add(target as RenderObject);
      if (lands && _mayHear(entry)) perhaps.add(target as RenderObject);
      link |= target is TextSpan && target.recognizer != null;
      if (target is RenderCloudySlideRow &&
          target.list == list &&
          target.onPick != null) {
        row = target;
      }
      if (target == box) {
        final own = row != null && (link || hearing.any(row.holds));
        if (lands) _shared = row != null && perhaps.any(row.holds);
        // A push that stays in its row may have been the control's.
        final not = lands ? own : _shared && identical(row, _down);
        return not ? null : row;
      }
    }
    return null;
  }

  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (event.buttons != kPrimaryButton) return;
    if (_pointer != null) {
      // Neither a second tap nor its scroll may pick a row.
      GestureBinding.instance.gestureArena
          .add(event.pointer, this)
          .resolve(GestureDisposition.accepted);
      return;
    }
    _started = rows();
    final down = _down = _rowAt(event.position, lands: true);
    if (down == null) return;
    // Where a rest tells a slide from a scroll or a swipe, that is not enough
    // to take it from a control.
    final settles = _scrolls(down) || down.swiped;
    if (_shared && settles) return;
    super.addAllowedPointer(event);
    _pointer = event.pointer;
    _at = event.position;
    _from = event.position;
    _gone = false;
    if (_shared) return;
    if (settles) {
      // A quick drag wins before the press settles. Once either wins the
      // other cannot turn the same stream into a pick or a scroll later.
      _wait = Timer(kPressTimeout, _settle);
    } else {
      _claim();
    }
  }

  // One that goes sideways may be a slow swipe still; one that rests trembles
  // by less than this.
  static const double _trembles = 4;

  void _settle() {
    final way = _at - _from;
    if ((_down?.swiped ?? false) &&
        way.dx.abs() > _trembles &&
        way.dx.abs() > way.dy.abs()) {
      _wait = Timer(kPressTimeout, _settle);
      return;
    }
    _claim();
    _rest(already: kPressTimeout);
  }

  void _claim() {
    resolve(GestureDisposition.accepted);
    if (_won && _gone) _slide.to(_at);
  }

  @override
  void acceptGesture(int pointer) {
    if (pointer != _pointer) return;
    _won = true;
    // A tap is for the row it went down on, wherever that has gone since.
    if (_shared) {
      if (_gone) _slide.to(_at);
    } else if (_down case final down? when _started == rows()) {
      _slide.land(down);
    }
    if (_wait == null) _rest();
  }

  // A row with a menu opens it under a finger that rests on it, wherever that
  // finger came down, and the finger goes on into the menu.
  void _rest({Duration already = Duration.zero}) {
    if (!_won) return;
    final over = _slide.over;
    if (identical(over, _restsOn) && !_far(_restsAt)) return;
    _restsOn = over;
    _restsAt = _at;
    _resting?.cancel();
    _resting = over?.onRest == null
        ? null
        : Timer(_SlideGesture._rests - already, _open);
  }

  bool _far(Offset from) =>
      (_at - from).distance >
      computeHitSlop(PointerDeviceKind.touch, gestureSettings);

  void _open() {
    final over = _slide.over;
    if (over == null || !over.attached || !over.lit()) return;
    final open = over.onRest;
    if (open == null) return;
    _slide.end(taken: true);
    _gone = false;
    _from = _at;
    _menu = open();
  }

  @override
  void rejectGesture(int pointer) {
    if (pointer == _pointer) _finish(taken: true);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event.pointer != _pointer) return;
    if (event is PointerMoveEvent) {
      _at = event.position;
      _gone |= _far(_from);
      if (_menu case final menu?) {
        if (_gone) menu.to(_at);
      } else if (_won) {
        if (_gone) _slide.to(_at);
        _rest();
      } else if (_shared && _gone) {
        final way = _at - _from;
        if (way.dy.abs() > way.dx.abs()) _claim();
      }
    } else if (event is PointerUpEvent) {
      if (_shared && !_won) return resolve(GestureDisposition.rejected);
      if (!_won) _claim();
      if (_pointer == null) return;
      _finish(taken: !_won);
    } else if (event is PointerCancelEvent) {
      resolve(GestureDisposition.rejected);
      _finish(taken: true);
    }
  }

  void _finish({required bool taken}) {
    final pointer = _pointer;
    if (pointer == null) return;
    final slide = _menu ?? _slide;
    _pointer = _down = _restsOn = _menu = null;
    _stop();
    _won = false;
    stopTrackingPointer(pointer);
    slide.end(taken: taken);
  }

  void _stop() {
    _wait?.cancel();
    _resting?.cancel();
    _wait = _resting = null;
  }

  @override
  void didStopTrackingLastPointer(int pointer) {}

  @override
  void dispose() {
    _stop();
    _pointer = null;
    super.dispose();
  }

  @override
  String get debugDescription => 'slide in a list';
}

/// Where a finger is, and the row under it. Internal.
class CloudySlide {
  /// Finds rows by the function given here.
  CloudySlide(this._rowAt);

  final RenderCloudySlideRow? Function(Offset global) _rowAt;
  Offset? _finger;
  RenderCloudySlideRow? _over;

  // The last row it was on, past what lies between two, and whether it was
  // felt to come there.
  RenderCloudySlideRow? _last;
  bool _felt = false;

  /// Whether the finger that opened the panel is still down.
  bool held = false;

  /// The row it is on.
  RenderCloudySlideRow? get over => _over;

  /// The finger goes down on [row], which is not felt.
  void land(RenderCloudySlideRow row) => _light(row, slid: false);

  /// Follows the finger to [global].
  void to(Offset global) {
    _finger = global;
    look();
  }

  /// Looks again what lies under a finger that rests: the panel has moved.
  void look() {
    final finger = _finger;
    if (finger == null) return;
    final over = _rowAt(finger);
    // Rows that were changed under the finger have put the light out.
    if (identical(over, _over) && (over == null || over.lit())) return;
    _light(over, slid: true);
  }

  /// The finger is up, or [taken] away: the row it has lit is picked by the
  /// first, even if that has moved from under it since.
  void end({required bool taken}) {
    final over = _over;
    final felt = _felt;
    final picks = !taken && over != null && over.attached && over.lit();
    _finger = _last = null;
    held = false;
    _leave();
    if (picks) over.onPick?.call(felt: felt);
  }

  void _light(RenderCloudySlideRow? row, {required bool slid}) {
    _leave();
    _over = row;
    if (row == null) return;
    final another = !identical(row, _last);
    _last = row;
    if (another) _felt = slid;
    row.onOver(over: true, felt: slid && another);
  }

  void _leave() {
    final over = _over;
    _over = null;
    if (over != null && over.attached) over.onOver(over: false, felt: false);
  }
}

/// Opens a panel by a finger that rests on [child] or sets out from it, and
/// leads that finger over the panel's rows. Internal.
class CloudySlideOpener extends StatefulWidget {
  /// Watches the one control in [child].
  const CloudySlideOpener({
    required this.slide,
    required this.onOpen,
    required this.child,
    super.key,
    this.mayOpen,
  });

  /// Told where the finger goes.
  final CloudySlide slide;

  /// Opens the panel; null while it is open or cannot be.
  final VoidCallback? onOpen;

  /// Whether it may, asked as the finger comes down and again before it opens:
  /// another panel may be open by then.
  final ValueGetter<bool>? mayOpen;

  /// The control.
  final Widget child;

  /// Opens the panel of the control [part] lies in under a finger that another
  /// list leads, and answers what leads it from there on; null while a finger
  /// does not open one.
  static ValueGetter<CloudySlide>? of(BuildContext part) {
    final opener = part.findAncestorStateOfType<_CloudySlideOpenerState>();
    return opener == null || opener.widget.onOpen == null || !opener._may
        ? null
        : opener._open;
  }

  @override
  State<CloudySlideOpener> createState() => _CloudySlideOpenerState();
}

class _CloudySlideOpenerState extends State<CloudySlideOpener> {
  bool get _may => widget.mayOpen?.call() ?? true;

  // Whether something round it goes up and down with a finger.
  bool get _carried {
    if (context.getInheritedWidgetOfExactType<CloudySheetScope>() != null) {
      return true;
    }
    var carried = false;
    context.visitAncestorElements((element) {
      if (element case StatefulElement(:final ScrollableState state)) {
        carried =
            axisDirectionToAxis(state.axisDirection) == Axis.vertical &&
            state.position.hasContentDimensions &&
            state.position.maxScrollExtent > state.position.minScrollExtent;
      }
      return !carried;
    });
    return carried;
  }

  // Down from a control in the upper half, up from one in the lower.
  bool _towardPanel(Offset way) {
    if (way.dy.abs() <= way.dx.abs()) return false;
    final box = context.findRenderObject()! as RenderBox;
    final low =
        box.localToGlobal(box.size.center(Offset.zero)).dy >
        MediaQuery.sizeOf(context).height / 2;
    return low == way.dy < 0;
  }

  CloudySlide _open() {
    final slide = widget.slide;
    if (!_may) return slide;
    cloudySelectionTick(context);
    slide.held = true;
    widget.onOpen?.call();
    return slide;
  }

  @override
  void dispose() {
    widget.slide.end(taken: true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RawGestureDetector(
    excludeFromSemantics: true,
    gestures: {
      _SlideGesture: GestureRecognizerFactoryWithHandlers<_SlideGesture>(
        () => _SlideGesture(debugOwner: this),
        (gesture) => gesture
          ..gestureSettings = MediaQuery.maybeGestureSettingsOf(context)
          ..live = (() => widget.onOpen != null && _may)
          ..carried = (() => _carried)
          ..toward = _towardPanel
          ..onOpen = _open
          ..onMove = widget.slide.to
          ..onEnd = (({required taken}) => widget.slide.end(taken: taken)),
      ),
    },
    child: widget.child,
  );
}

class _SlideGesture extends OneSequenceGestureRecognizer {
  _SlideGesture({super.debugOwner})
    : super(
        supportedDevices: const {
          PointerDeviceKind.touch,
          PointerDeviceKind.stylus,
          PointerDeviceKind.invertedStylus,
        },
      );

  late ValueGetter<bool> live;
  late ValueGetter<bool> carried;
  late bool Function(Offset way) toward;
  late VoidCallback onOpen;
  late ValueChanged<Offset> onMove;
  late void Function({required bool taken}) onEnd;

  Timer? _rest;
  Offset _down = Offset.zero;
  Offset _at = Offset.zero;
  bool _open = false;
  // Whether it has left where it went down. One that has only rested there
  // picks nothing, though a row lies under it by now.
  bool _gone = false;

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      _rest == null && !_open && super.isPointerAllowed(event) && live();

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _down = _at = event.position;
    _gone = false;
    _rest = Timer(
      _rests,
      () => resolve(
        live() ? GestureDisposition.accepted : GestureDisposition.rejected,
      ),
    );
  }

  // Longer than a tap, shorter than a long press.
  static const Duration _rests = Duration(milliseconds: 250);

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent) {
      _at = event.position;
      final way = _at - _down;
      _gone |= way.distance > computeHitSlop(event.kind, gestureSettings);
      if (_open) {
        if (_gone) onMove(_at);
      } else if (_gone) {
        resolve(
          !carried() && toward(way)
              ? GestureDisposition.accepted
              : GestureDisposition.rejected,
        );
      }
    }
    if (event is PointerUpEvent || event is PointerCancelEvent) {
      if (_open) {
        _open = false;
        onEnd(taken: event is PointerCancelEvent);
      } else {
        resolve(GestureDisposition.rejected);
      }
      stopTrackingPointer(event.pointer);
    }
  }

  @override
  void acceptGesture(int pointer) {
    super.acceptGesture(pointer);
    if (_open || _rest == null) return;
    _open = true;
    onOpen();
    if (_gone) onMove(_at);
  }

  @override
  void rejectGesture(int pointer) {
    super.rejectGesture(pointer);
    _stop();
    stopTrackingPointer(pointer);
  }

  void _stop() {
    _rest?.cancel();
    _rest = null;
  }

  @override
  void didStopTrackingLastPointer(int pointer) => _stop();

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  String get debugDescription => 'slide to a row';
}

/// A row that the finger which opened its panel can pick. Internal.
class CloudySlideRow extends SingleChildRenderObjectWidget {
  /// Marks [child].
  const CloudySlideRow({
    required this.onOver,
    required this.lit,
    required this.onPick,
    required super.child,
    super.key,
  });

  /// Told whether the finger is on it, and whether its coming is to be felt.
  final void Function({required bool over, required bool felt}) onOver;

  /// Whether the light of its list lies on it for the finger.
  final ValueGetter<bool> lit;

  /// Runs as the finger lets go on it, told whether its coming was felt; null
  /// for a row that cannot be picked now.
  final void Function({required bool felt})? onPick;

  @override
  RenderCloudySlideRow createRenderObject(BuildContext context) =>
      _RenderSlideRow(this);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudySlideRow renderObject,
  ) => (renderObject as _RenderSlideRow)._row = this;
}

/// The box of a row a finger slides over. Internal.
abstract class RenderCloudySlideRow extends RenderProxyBox {
  /// The [CloudySlideList.list] it is one of.
  Object? get list => null;

  /// See [CloudySlideRow.onOver].
  void onOver({required bool over, required bool felt});

  /// See [CloudySlideRow.lit].
  bool lit();

  /// See [CloudySlideRow.onPick].
  void Function({required bool felt})? get onPick;

  /// Opens the row's menu under a finger that rests on it, and answers what
  /// leads that finger from there on; null for a row that opens none.
  ValueGetter<CloudySlide>? get onRest => null;

  /// Whether something an app has put round it is dragged sideways too.
  bool get swiped => false;

  /// Whether [part] lies in what an app has written in it.
  bool holds(RenderObject part) => false;
}

class _RenderSlideRow extends RenderCloudySlideRow {
  _RenderSlideRow(this._row);

  CloudySlideRow _row;

  @override
  void onOver({required bool over, required bool felt}) =>
      _row.onOver(over: over, felt: felt);

  @override
  bool lit() => _row.lit();

  @override
  void Function({required bool felt})? get onPick => _row.onPick;
}
