// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudySendButton: the button at the end of a typing box. An arrow while
// there is something to send, a square while something runs that can be
// stopped, and both side by side when both apply. Each is a tile of its own
// that is on the screen once, whatever happens: one takes the other's place as
// the arrow leaves through the top and the square comes in from below; the
// square's tile comes out beside the arrow's and goes back, over it when the
// square is the one that stays and under it when it is not. The two share one
// box the size of what is shown, which grows toward the start.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/src/control_paint.dart';
import 'package:cloudy_xui/src/fade.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:cloudy_xui/src/unavailable.dart' show CloudyUnavailableScope;
import 'package:flutter/foundation.dart' show ValueListenable, listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Sends what is written, and stops what runs.
///
/// ```dart
/// CloudySendButton(
///   onSend: text.isEmpty ? null : send,
///   onEmpty: focusNode.requestFocus,
///   onStop: running ? stop : null,
///   sending: sending,
/// )
/// ```
///
/// | [onSend] | [onStop] | what shows |
/// |---|---|---|
/// | null | null | a quiet arrow; a press runs [onEmpty] |
/// | set | null | the arrow on the main colour |
/// | null | set | the square |
/// | set | set | the square, and the arrow after it |
///
/// A press leaves the field its cursor and the keyboard up.
///
/// The button never fires what a finger did not press: a press that began on
/// the arrow does not stop, and for 0.3 s after one has taken the other's place
/// neither takes a press, so a double tap on send does not stop what it
/// started.
class CloudySendButton extends StatefulWidget {
  /// Constructs the button.
  const CloudySendButton({
    required this.onSend,
    super.key,
    this.onStop,
    this.onEmpty,
    this.sending = false,
    this.stopping = false,
    this.sendLabel = 'Send', // PLACEHOLDER(copy)
    this.stopLabel = 'Stop', // PLACEHOLDER(copy)
    this.id,
  });

  /// Sends; null while there is nothing to send.
  final VoidCallback? onSend;

  /// Stops what runs; null while nothing does.
  final VoidCallback? onStop;

  /// Runs on a press of the quiet arrow, such as putting the cursor in the
  /// field. Null switches the quiet arrow off.
  final VoidCallback? onEmpty;

  /// Whether a send waits for its answer: the busy mark stands for the arrow,
  /// which takes no press.
  final bool sending;

  /// Whether a stop waits for its answer, as [sending].
  final bool stopping;

  /// What a screen reader calls the arrow.
  final String sendLabel;

  /// What a screen reader calls the square.
  final String stopLabel;

  /// See [CloudyPressable.id], for the tile at the end.
  final Object? id;

  @override
  State<CloudySendButton> createState() => _CloudySendButtonState();
}

/// What a tile does.
enum _Deed { send, stop }

class _CloudySendButtonState extends State<CloudySendButton>
    with TickerProviderStateMixin {
  // How far the square's tile stands out beside the arrow's.
  late final CloudyGlide _out = CloudyGlide(vsync: this, value: _both ? 1 : 0)
    ..addListener(_moved);

  // How much of each tile shows.
  late final Map<_Deed, CloudyGlide> _shown = {
    for (final deed in _Deed.values)
      deed: CloudyGlide(vsync: this, value: 1)..addListener(_moved),
  };

  // How far each mark has left its tile, while one takes the other's place.
  late final Map<_Deed, CloudyGlide> _away = {
    for (final deed in _Deed.values) deed: CloudyGlide(vsync: this),
  };

  // The tiles in the tree, the upper one last. One that leaves stays until it
  // is out of sight, as it last looked.
  late List<_Deed> _tiles = _here;
  late final Map<_Deed, _TileLook> _looks = {
    for (final deed in _Deed.values) deed: _lookOf(deed),
  };

  bool get _both => _here.length == 2;

  static bool _has(CloudySendButton button, _Deed deed) => switch (deed) {
    _Deed.send => button.onSend != null || button.sending,
    _Deed.stop => button.onStop != null || button.stopping,
  };

  // With nothing to send and nothing to stop the arrow stands there, quiet.
  static List<_Deed> _hereOf(CloudySendButton button) => [
    if (_has(button, _Deed.stop)) _Deed.stop,
    if (_has(button, _Deed.send) || !_has(button, _Deed.stop)) _Deed.send,
  ];

  List<_Deed> get _here => _hereOf(widget);

  _TileLook _lookOf(_Deed deed) => switch (deed) {
    _Deed.send => (
      ready: widget.onSend != null || widget.sending,
      busy: widget.sending,
    ),
    _Deed.stop => (ready: false, busy: widget.stopping),
  };

  // What the tile at the end does: the arrow, unless there is only something
  // to stop.
  static _Deed _endOf(CloudySendButton button) => _hereOf(button).last;

  void _moved() {
    if (_tiles.length == 1 || _both) return;
    final gone = _tiles.firstWhere((deed) => !_here.contains(deed));
    final under = gone == _tiles.first && _out.value == 0 && _out.goal == 0;
    if (_shown[gone]!.value == 0 ||
        (under && _shown[_tiles.last]!.value == 1)) {
      setState(() => _tiles = [..._here]);
    }
  }

  // Set while a tile that has just turned takes no press, for as long as the
  // second half of a double tap can come.
  Timer? _turned;

  static const Duration _doubleTap = Duration(milliseconds: 300);

  @override
  void didUpdateWidget(CloudySendButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_endOf(oldWidget) != _endOf(widget)) {
      _turned?.cancel();
      _turned = Timer(_doubleTap, () => _turned = null);
    }
    for (final deed in _here) {
      _looks[deed] = _lookOf(deed);
    }
    final was = _hereOf(oldWidget);
    if (listEquals(was, _here)) return;
    final still = cloudyReduceMotion(context);
    if (_both) {
      _comeOut(alone: was.single, still: still);
    } else {
      _leave(_here.single, still: still);
    }
  }

  // One was here; the other comes out from under it, or stands there as it
  // moves aside.
  void _comeOut({required _Deed alone, required bool still}) {
    final comes = _other(alone);
    if (!_tiles.contains(comes)) {
      _tiles = [comes, alone];
      _shown[comes]!.hold(still ? 0 : 1);
      _away[comes]!.hold(0);
    }
    for (final deed in _Deed.values) {
      _shown[deed]!.go(context, 1, moves: false);
      _away[deed]!.go(context, 0, moves: false);
    }
    _out.go(context, 1);
  }

  // Only [stays] is left. It goes over the other one's place and covers it, or
  // the other goes back under it; where the two share the place already, the
  // other gives it up.
  void _leave(_Deed stays, {required bool still}) {
    final leaves = _other(stays);
    final beside = _out.value > 0 && !still;
    var covers = beside;
    if (!_tiles.contains(stays)) {
      _tiles = [stays, leaves];
      _shown[stays]!.hold(1);
      _away[stays]!.hold(1);
    } else if (beside && _out.value < 1 && _tiles.last == leaves) {
      // Not even out yet, it takes the other's place after all.
      covers = false;
      if (_out.value < _markHides) _away[stays]!.hold(1);
    } else if (beside) {
      _tiles = [leaves, stays];
    } else if (still) {
      _tiles = [stays, leaves];
    }
    _out.go(context, 0);
    _away[stays]!.go(context, 0, moves: false);
    _shown[stays]!.go(context, 1, moves: false);
    if (!covers) _away[leaves]!.go(context, 1, moves: false);
    if (_tiles.last == leaves) _shown[leaves]!.go(context, 0, moves: false);
  }

  // As long as the tiles lie this far over each other, the lower one's mark is
  // out of sight.
  static const double _markHides = 0.3;

  static _Deed _other(_Deed deed) =>
      deed == _Deed.send ? _Deed.stop : _Deed.send;

  @override
  void dispose() {
    _turned?.cancel();
    _out.dispose();
    for (final glide in [..._shown.values, ..._away.values]) {
      glide.dispose();
    }
    super.dispose();
  }

  VoidCallback? _callOf(_Deed deed) => switch (deed) {
    _Deed.send => widget.onSend ?? widget.onEmpty,
    _Deed.stop => widget.onStop,
  };

  // A tile on its way out may still be under the finger that pressed it.
  void _press(_Deed deed) {
    if (_turned != null || !_here.contains(deed)) return;
    _callOf(deed)?.call();
  }

  // One on its way out is a picture, no button.
  Widget _tile(_Deed deed) {
    final here = _here.contains(deed);
    return IgnorePointer(
      key: ValueKey(deed),
      ignoring: !here,
      child: ExcludeSemantics(
        excluding: !here,
        child: ExcludeFocus(
          excluding: !here,
          child: CloudyFade(
            on: _shown[deed],
            shows: () => _shown[deed]?.value ?? 0,
            child: _Tile(
              deed: deed,
              id: deed == _endOf(widget) ? widget.id : null,
              look: _looks[deed]!,
              away: _away[deed]!,
              label: switch (deed) {
                _Deed.send => widget.sendLabel,
                _Deed.stop => widget.stopLabel,
              },
              onPressed: _callOf(deed) == null ? null : () => _press(deed),
            ),
          ),
        ),
      ),
    );
  }

  // A press here is a press in the field's own surroundings: it takes neither
  // the cursor nor the keyboard from it.
  @override
  Widget build(BuildContext context) => TextFieldTapRegion(
    child: _Pair(
      out: _out,
      direction: Directionality.of(context),
      aside: _tiles.indexOf(_Deed.stop),
      children: [for (final deed in _tiles) _tile(deed)],
    ),
  );
}

/// How a tile looks: whether the arrow is on the main colour, and whether the
/// busy mark stands for the mark.
typedef _TileLook = ({bool ready, bool busy});

class _Tile extends StatelessWidget {
  const _Tile({
    required this.deed,
    required this.id,
    required this.look,
    required this.away,
    required this.label,
    required this.onPressed,
  });

  final _Deed deed;
  final Object? id;
  final _TileLook look;
  final ValueListenable<double> away;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final fills =
        CloudyGround.maybeOf(context)?.fills(p) ??
        CloudyToneFills.of(CloudyTone.plain, p, nested: false);
    final main =
        deed == _Deed.send &&
        look.ready &&
        !CloudyUnavailableScope.holds(context);
    final fill = main ? p.eye : fills.up;
    return CloudyPressable(
      onPressed: onPressed,
      busy: look.busy,
      id: id,
      semanticLabel: label,
      fill: fill,
      pressedFill: main
          ? CloudyMix.tint(p.inkOnEye, 0.08, p.eye, p)
          : CloudyMix.tint(p.ink, 0.10, fills.up, p),
      child: CloudyToneFade(
        state: main,
        tone: (fill: fill, ink: main ? p.inkOnEye : p.textDisabled),
        corners: CloudyRadii.allNested,
        inks: false,
        child: SizedBox.square(
          dimension: CloudyControls.button,
          child: _Leaving(
            away: away,
            up: deed == _Deed.send,
            still: cloudyReduceMotion(context),
            child: CloudyBusyMark(
              busy: look.busy,
              ink: main ? p.inkOnEye : p.text4,
              child: CloudyFollow(
                to: main ? 1 : 0,
                moves: false,
                builder: (context, main) => CustomPaint(
                  size: const Size.square(CloudyControls.button),
                  painter: _MarkPainter(
                    deed: deed,
                    main: main,
                    // As quiet as the hint of the empty field beside it.
                    quiet: p.textDisabled,
                    onMain: p.inkOnEye,
                    square: p.text,
                    declared: p.declared,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shifts what a tile shows out through its top, or its bottom, as far as
/// [away] says; [still], it goes where it stands, before the other's comes.
class _Leaving extends SingleChildRenderObjectWidget {
  const _Leaving({
    required this.away,
    required this.up,
    required this.still,
    required super.child,
  });

  final ValueListenable<double> away;
  final bool up;
  final bool still;

  @override
  _RenderLeaving createRenderObject(BuildContext context) =>
      _RenderLeaving(away, up: up, still: still);

  @override
  void updateRenderObject(BuildContext context, _RenderLeaving renderObject) =>
      renderObject.take(still: still);
}

class _RenderLeaving extends RenderProxyBox {
  _RenderLeaving(this._away, {required this.up, required this._still});

  final ValueListenable<double> _away;
  final bool up;
  bool _still;

  void take({required bool still}) {
    if (still == _still) return;
    _still = still;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _away.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _away.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final away = _away.value.clamp(0.0, 1.0);
    if (away == 0) return super.paint(context, offset);
    if (_still) {
      context.canvas.saveLayer(
        offset & size,
        Paint()..color = Color.fromRGBO(0, 0, 0, math.max(0, 1 - 2 * away)),
      );
      super.paint(context, offset);
      context.canvas.restore();
      return;
    }
    final way = size.height * away;
    context.canvas
      ..save()
      ..clipRRect(CloudyRadii.allNested.toRRect(offset & size));
    super.paint(context, offset + Offset(0, up ? -way : way));
    context.canvas.restore();
  }
}

/// A tile's mark, the arrow or the square.
class _MarkPainter extends CustomPainter {
  _MarkPainter({
    required this.deed,
    required this.main,
    required this.quiet,
    required this.onMain,
    required this.square,
    required this.declared,
  }) : super(repaint: main);

  final _Deed deed;
  final ValueListenable<double> main;
  final Color quiet;
  final Color onMain;
  final Color square;
  final Map<int, CloudyChannels> declared;

  static const double _arrow = 18;
  static const double _square = 12;

  @override
  void paint(Canvas canvas, Size size) {
    switch (deed) {
      case _Deed.send:
        final paint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = cloudyIconStrokeWidth(_arrow)
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = cloudyInkBetween(
            quiet,
            onMain,
            main.value.clamp(0.0, 1.0),
            declared,
          );
        final place = Matrix4.identity()
          ..translateByDouble(
            (size.width - _arrow) / 2,
            (size.height - _arrow) / 2,
            0,
            1,
          )
          ..scaleByDouble(_arrow / 16, _arrow / 16, 1, 1);
        for (final path in cloudyIconPaths(CloudyIcons.arrowUp)) {
          canvas.drawPath(path.transform(place.storage), paint);
        }
      case _Deed.stop:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: size.center(Offset.zero),
              width: _square,
              height: _square,
            ),
            const Radius.circular(3),
          ),
          Paint()..color = square,
        );
    }
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) =>
      oldDelegate.quiet != quiet ||
      oldDelegate.onMain != onMain ||
      oldDelegate.square != square;
}

/// Stands its children on each other at the end, the last one on top, but the
/// one at [aside] beside that place, toward the start, as far as [out] says.
class _Pair extends MultiChildRenderObjectWidget {
  const _Pair({
    required this.out,
    required this.direction,
    required this.aside,
    required super.children,
  });

  final ValueListenable<double> out;
  final TextDirection direction;
  final int aside;

  @override
  _RenderPair createRenderObject(BuildContext context) =>
      _RenderPair(out, direction, aside);

  @override
  void updateRenderObject(BuildContext context, _RenderPair renderObject) =>
      renderObject.take(direction, aside);
}

class _PairParentData extends ContainerBoxParentData<RenderBox>;

class _RenderPair extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _PairParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _PairParentData> {
  _RenderPair(this._out, this._direction, this._aside);

  static const double _gap = CloudySpace.nested;

  final ValueListenable<double> _out;
  TextDirection _direction;
  int _aside;

  void take(TextDirection direction, int aside) {
    if (direction == _direction && aside == _aside) return;
    _direction = direction;
    _aside = aside;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _PairParentData) {
      child.parentData = _PairParentData();
    }
  }

  // The box is as wide as what it shows, so its width moves with it.
  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _out.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _out.removeListener(markNeedsLayout);
    super.detach();
  }

  double _width(double tile) =>
      tile + (tile + _gap) * _out.value.clamp(0.0, 1.0);

  @override
  void performLayout() {
    final loose = constraints.loosen();
    final children = getChildrenAsList();
    for (final child in children) {
      child.layout(loose, parentUsesSize: true);
    }
    final tile = children.last.size;
    size = constraints.constrain(Size(_width(tile.width), tile.height));
    for (final (i, child) in children.indexed) {
      final fromEnd = i == _aside
          ? math.max<double>(0, size.width - child.size.width)
          : 0.0;
      (child.parentData! as _PairParentData).offset = Offset(
        _direction == TextDirection.ltr
            ? size.width - fromEnd - child.size.width
            : fromEnd,
        (size.height - child.size.height) / 2,
      );
    }
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _width(firstChild!.getMinIntrinsicWidth(height));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _width(firstChild!.getMaxIntrinsicWidth(height));

  @override
  double computeMinIntrinsicHeight(double width) =>
      firstChild!.getMinIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      firstChild!.getMaxIntrinsicHeight(width);

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final tile = firstChild!.getDryLayout(constraints.loosen());
    return constraints.constrain(Size(_width(tile.width), tile.height));
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
