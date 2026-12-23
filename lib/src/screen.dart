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

import 'package:cloudy_xui/src/opening.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Builds a page's body with the padding its scroller takes: [CloudySpace.edge]
/// to the sides, more in a wide window so the content keeps its column, and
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
/// While it grows out of a row its body goes with its head; one whose list
/// starts at the end (`reverse: true`, a chat) and has more than fits goes with
/// the foot.
class CloudyScreen extends StatefulWidget {
  /// A page of [head], [body] and [foot].
  const CloudyScreen({required this.body, super.key, this.head, this.foot});

  /// The page's head: at least [CloudyControls.head] tall, never scrolled. It
  /// spans the column; it pads itself.
  final Widget? head;

  /// The body, between the head and the foot.
  final CloudyScreenBody body;

  /// What stands at the page's bottom: a typing box, a search box. It lies
  /// [CloudySpace.edge] off the sides and off the safe area or the keyboard.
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
            );
          }
          return false;
        },
        child: body(context, padding),
      ),
    );
  }

  // A row's mark and name leave from the card's first line, so the page's back
  // arrow comes in under them: that far down, the status bar included.
  static const double _clear = 36;

  @override
  Widget build(BuildContext context) {
    final CloudyScreen(:head, :foot) = widget;
    final p = CloudyTokens.of(context).palette;
    final media = MediaQuery.of(context);
    final safe = media.padding;
    // The keyboard covers the safe area under it.
    final floor = math.max(safe.bottom, media.viewInsets.bottom);
    return Material(
      color: p.bg,
      textStyle: CloudyType.reading.copyWith(color: p.text),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth - safe.left - safe.right;
          final beside = math.max<double>(0, (wide - CloudyLayout.column) / 2);
          final column = EdgeInsets.only(
            left: safe.left + beside,
            right: safe.right + beside,
          );
          final edges =
              column + const EdgeInsets.symmetric(horizontal: CloudySpace.edge);
          return MediaQuery(
            data: media.copyWith(
              padding: EdgeInsets.zero,
              viewPadding: EdgeInsets.zero,
              viewInsets: EdgeInsets.zero,
            ),
            child: _Frame(
              opening: cloudyOpeningOf(context),
              under: math.max(0, _clear - safe.top),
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
              foot: RepaintBoundary(
                child: Padding(
                  padding:
                      edges +
                      EdgeInsets.only(
                        top: foot == null ? 0 : CloudySpace.edge,
                        bottom: foot == null
                            ? media.viewInsets.bottom
                            : CloudySpace.edge + floor,
                      ),
                  child: foot,
                ),
              ),
              body: RepaintBoundary(
                child: _body(
                  edges +
                      EdgeInsets.only(
                        top: CloudySpace.edge / 2,
                        bottom: foot == null
                            ? CloudySpace.edge + safe.bottom
                            : 0,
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

enum _Piece { body, head, foot }

class _Frame extends SlottedMultiChildRenderObjectWidget<_Piece, RenderBox> {
  const _Frame({
    required this.opening,
    required this.under,
    required this.head,
    required this.body,
    required this.foot,
  });

  final CloudyOpening? opening;
  final double under;
  final Widget head;
  final Widget body;
  final Widget foot;

  @override
  Iterable<_Piece> get slots => _Piece.values;

  @override
  Widget childForSlot(_Piece slot) => switch (slot) {
    _Piece.body => body,
    _Piece.head => head,
    _Piece.foot => foot,
  };

  @override
  _RenderFrame createRenderObject(BuildContext context) => _RenderFrame()
    ..opening = opening
    ..under = under;

  @override
  void updateRenderObject(BuildContext context, _RenderFrame renderObject) =>
      renderObject
        ..opening = opening
        ..under = under;
}

class _RenderFrame extends RenderBox
    with SlottedContainerRenderObjectMixin<_Piece, RenderBox> {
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

  // Whether the body's list rests at its end and has more than fits.
  bool _atEnd = false;

  /// Hears the body's list. A page already in sight keeps its way until it
  /// has arrived.
  void bodyScrolls(ScrollMetrics metrics) {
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
  RenderBox get _body => childForSlot(_Piece.body)!;
  RenderBox get _foot => childForSlot(_Piece.foot)!;

  // The order a screen reader and the paint take: the body lies under both.
  @override
  Iterable<RenderBox> get children => [
    for (final piece in const [_Piece.head, _Piece.body, _Piece.foot])
      ?childForSlot(piece),
  ];

  double _bodyTop = 0;
  double _footTop = 0;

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
    _bodyTop = _head.size.height;
    _footTop = math.max(_bodyTop, size.height - _foot.size.height);
    _body.layout(
      BoxConstraints.tightFor(width: size.width, height: _footTop - _bodyTop),
    );
  }

  CloudyOpening? get _mover {
    final opening = _opening;
    return opening != null && identical(opening.frame, this) ? opening : null;
  }

  Offset _at(RenderBox piece) {
    final mover = _mover;
    final head = mover?.headShift(under) ?? Offset.zero;
    if (identical(piece, _head)) return head;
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
      math.max(top, _at(_foot).dy),
    );
  }

  @override
  Rect? describeApproximatePaintClip(RenderBox child) =>
      identical(child, _body) ? _window : null;

  final LayerHandle<ClipRectLayer> _clip = LayerHandle<ClipRectLayer>();

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      _window,
      (context, offset) => context.paintChild(_body, offset + _at(_body)),
      oldLayer: _clip.layer,
    );
    context
      ..paintChild(_foot, offset + _at(_foot))
      ..paintChild(_head, offset + _at(_head));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final live = _mover?.bodyLive ?? true;
    for (final piece in [
      _head,
      if (live) ...[_foot, _body],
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
