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

import 'package:cloudy_xui/src/haptics.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/sheet.dart' show CloudySheetScope;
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
  const CloudySlideList({required this.rows, required this.child, super.key});

  /// Changes when another action could take the place of the one touched.
  final Object rows;

  /// The rows, including any dividers.
  final Widget child;

  @override
  Widget build(BuildContext context) => RawGestureDetector(
    excludeFromSemantics: true,
    gestures: {
      _Across: GestureRecognizerFactoryWithHandlers<_Across>(
        () => _Across(context),
        (gesture) => gesture
          ..gestureSettings = MediaQuery.maybeGestureSettingsOf(context)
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
  // The row it went down on.
  RenderCloudySlideRow? _down;
  Object? _started;
  late Object rows;

  RenderCloudySlideRow? _rowAt(Offset at) {
    if (!context.mounted || _started != rows) return null;
    final result = HitTestResult();
    GestureBinding.instance.hitTestInView(result, at, View.of(context).viewId);
    final box = context.findRenderObject();
    RenderCloudySlideRow? row;
    for (final entry in result.path) {
      final target = entry.target;
      if (target is RenderCloudySlideRow && target.onPick != null) row = target;
      if (target == box) return row;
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
    _started = rows;
    _down = _rowAt(event.position);
    if (_down == null) return;
    super.addAllowedPointer(event);
    _pointer = event.pointer;
    _at = event.position;
    final position = Scrollable.maybeOf(context, axis: Axis.vertical)?.position;
    if (CloudyPulledPanel.holds(context) ||
        position != null &&
            position.hasContentDimensions &&
            position.maxScrollExtent > position.minScrollExtent) {
      // A quick drag wins before the press settles. Once either wins the
      // other cannot turn the same stream into a pick or a scroll later.
      _wait = Timer(kPressTimeout, () {
        _claim();
        if (_won && _at != event.position) _slide.to(_at);
      });
    } else {
      _claim();
    }
  }

  void _claim() => resolve(GestureDisposition.accepted);

  @override
  void acceptGesture(int pointer) {
    if (pointer != _pointer) return;
    _won = true;
    // A tap is for the row it went down on, wherever that has gone since.
    if (_down case final down? when _started == rows) _slide.land(down);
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
      if (_won) _slide.to(_at);
    } else if (event is PointerUpEvent) {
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
    _pointer = _down = null;
    _wait?.cancel();
    _won = false;
    stopTrackingPointer(pointer);
    _slide.end(taken: taken);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {}

  @override
  void dispose() {
    _wait?.cancel();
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
  });

  /// Told where the finger goes.
  final CloudySlide slide;

  /// Opens the panel; null while it is open or cannot be.
  final VoidCallback? onOpen;

  /// The control.
  final Widget child;

  @override
  State<CloudySlideOpener> createState() => _CloudySlideOpenerState();
}

class _CloudySlideOpenerState extends State<CloudySlideOpener> {
  // A control that is off or busy opens nothing, and one of several targets
  // (tabs) keeps its finger.
  bool get _live {
    if (widget.onOpen == null) return false;
    final found = <CloudyPressable>[];
    void look(Element element) {
      if (element.widget case final CloudyPressable press) {
        found.add(press);
      } else {
        element.visitChildren(look);
      }
    }

    context.visitChildElements(look);
    return found.length == 1 &&
        found.single.onPressed != null &&
        !found.single.busy;
  }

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

  void _open() {
    cloudySelectionTick(context);
    widget.onOpen?.call();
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
          ..live = (() => _live)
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
    _rest = Timer(_rests, () => resolve(GestureDisposition.accepted));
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
      RenderCloudySlideRow(onOver: onOver, lit: lit, onPick: onPick);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudySlideRow renderObject,
  ) => renderObject
    ..onOver = onOver
    ..lit = lit
    ..onPick = onPick;
}

/// The box behind a [CloudySlideRow]. Internal.
class RenderCloudySlideRow extends RenderProxyBox {
  /// Constructs the box.
  RenderCloudySlideRow({
    required this.onOver,
    required this.lit,
    required this.onPick,
  });

  /// See [CloudySlideRow.onOver].
  void Function({required bool over, required bool felt}) onOver;

  /// See [CloudySlideRow.lit].
  ValueGetter<bool> lit;

  /// See [CloudySlideRow.onPick].
  void Function({required bool felt})? onPick;
}
