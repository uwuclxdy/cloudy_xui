// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// The look of a toast: a small block as wide as its words. When it is to say
// something else it turns into that where it stands: the old words go, the
// ground takes the new tone and its width glides, and the new words come up in
// the place they keep. Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/letters.dart';
import 'package:cloudy_xui/src/moving.dart' show cloudyPaintFaded;
import 'package:cloudy_xui/src/oklab.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/spinner.dart';
import 'package:cloudy_xui/src/swap.dart' show cloudyWords;
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The tones of a toast: its ground, its button at rest and under a finger, and
/// the colour of its sign.
typedef CloudyToastTone = ({Color ground, Color button, Color up, Color sign});

/// What a toast says.
@immutable
class CloudyToastWords {
  /// Constructs the words.
  const CloudyToastWords({
    required this.title,
    required this.tone,
    this.message,
    this.sign,
    this.running = false,
    this.action,
  });

  /// What has happened.
  final String title;

  /// More on it, on lines of its own.
  final String? message;

  /// The drawing before the words.
  final Widget? sign;

  /// Whether the dots of something under way stand in the place of [sign].
  final bool running;

  /// What the button says; null for none.
  final String? action;

  /// Its tones.
  final CloudyToastTone tone;

  /// Whether [other] says the same: a theme can change its tones all the same,
  /// and an app may build its sign anew.
  bool same(CloudyToastWords other) =>
      title == other.title && message == other.message && !_crosses(other);

  /// Whether [other] is another thing to say, not only another figure in it.
  bool differs(CloudyToastWords other) =>
      cloudyWords(title) != cloudyWords(other.title) ||
      cloudyWords(message ?? '') != cloudyWords(other.message ?? '') ||
      _crosses(other);

  bool _crosses(CloudyToastWords other) =>
      action != other.action || running != other.running;
}

/// How much of what a toast says shows. Whoever paints the toast sets it.
class CloudyToastShow {
  /// Of all of it, from 0 to 1.
  double words = 1;

  /// How far the toast's lower edge is over the block it comes out from, in its
  /// own px; less than 0 while that covers a part of it. A line shows once it
  /// is clear of the block, so that no letter is seen cut.
  double clear = double.infinity;
}

/// The capsule.
class CloudyToastCapsule extends StatefulWidget {
  /// Constructs the capsule.
  const CloudyToastCapsule({
    required this.words,
    required this.onAction,
    super.key,
    this.show,
    this.mostLines,
  });

  /// What it says.
  final CloudyToastWords words;

  /// Runs when its button is pressed.
  final VoidCallback? onAction;

  /// How much of the words shows; null for all.
  final CloudyToastShow? show;

  /// The most lines its title and its message each take; null for no limit.
  final int? mostLines;

  /// 48, the height of one line.
  static const double height = CloudyControls.row;

  /// What lies over and under the words.
  static const double pad = (height - 22) / 2;

  @override
  State<CloudyToastCapsule> createState() => _CloudyToastCapsuleState();
}

class _CloudyToastCapsuleState extends State<CloudyToastCapsule>
    with SingleTickerProviderStateMixin {
  // From what it said, 0, to what it says, 1.
  late final CloudyGlide _turn = CloudyGlide(vsync: this, value: 1)
    ..addListener(_onTurn);
  final GlobalKey _box = GlobalKey();

  // What it said, on its way out. Each keeps its key, so what comes in goes out
  // again as the same thing when a third one comes.
  CloudyToastWords? _old;
  int _now = 0;

  void _onTurn() {
    if (_old != null && _turn.value >= _RenderCapsule.outBy) {
      cloudyOutOfBuild(() {
        if (mounted) setState(() => _old = null);
      });
    }
  }

  @override
  void didUpdateWidget(CloudyToastCapsule oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.words.same(oldWidget.words)) return;
    final box = _box.currentContext?.findRenderObject();
    if (box is! _RenderCapsule || !box.hasSize) return;
    final crosses = widget.words.differs(oldWidget.words);
    // Another figure in words that are on their way anyhow.
    if (!crosses && box.turns) return;
    // A third one that comes before the second was seen takes its place.
    if (crosses && !box.nowUnseen) {
      _old = oldWidget.words;
      _now++;
    }
    box.leaveFrom(crosses: crosses);
    _turn
      ..hold(0)
      ..go(context, 1, moves: false);
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final old = _old;
    return _Capsule(
      key: _box,
      turn: _turn,
      still: cloudyReduceMotion(context),
      ground: widget.words.tone.ground,
      declared: CloudyTokens.of(context).palette.declared,
      show: widget.show,
      children: [
        if (old != null)
          IgnorePointer(
            key: ValueKey(_now - 1),
            child: ExcludeSemantics(
              child: ExcludeFocus(
                child: _Said(old, mostLines: widget.mostLines, onAction: null),
              ),
            ),
          ),
        IgnorePointer(
          key: ValueKey(_now),
          ignoring: false,
          child: ExcludeSemantics(
            excluding: false,
            child: ExcludeFocus(
              excluding: false,
              child: _Said(
                widget.words,
                mostLines: widget.mostLines,
                onAction: widget.onAction,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Capsule extends MultiChildRenderObjectWidget {
  const _Capsule({
    required this.turn,
    required this.still,
    required this.ground,
    required this.declared,
    required this.show,
    required super.children,
    super.key,
  });

  final CloudyGlide turn;
  final bool still;
  final Color ground;
  final Map<int, CloudyChannels> declared;
  final CloudyToastShow? show;

  @override
  _RenderCapsule createRenderObject(BuildContext context) =>
      _RenderCapsule(turn)
        ..still = still
        ..ground = ground
        ..declared = declared
        ..show = show;

  @override
  void updateRenderObject(BuildContext context, _RenderCapsule renderObject) =>
      renderObject
        ..still = still
        ..ground = ground
        ..declared = declared
        ..show = show;
}

class _CapsuleData extends ContainerBoxParentData<RenderBox>;

typedef _Shape = ({Size size, double corner, Color ground});

class _RenderCapsule extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _CapsuleData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _CapsuleData> {
  _RenderCapsule(this._turn);

  final CloudyGlide _turn;

  /// By here the old words are gone, and the new ones begin to come.
  static const double outBy = 0.35;

  // How far words come up into their place, and go up out of it.
  static const double _rise = 8;

  CloudyToastShow? show;
  bool still = false;
  Map<int, CloudyChannels> declared = const {};

  Color get ground => _ground;
  Color _ground = const Color(0x00000000);
  set ground(Color value) {
    if (value == _ground) return;
    _ground = value;
    markNeedsPaint();
  }

  // What it looked like when it began to turn, and how much of the words now on
  // their way out showed then; null at rest.
  _Shape? _from;
  double _oldShown = 1;

  /// Whether it is on its way from one thing to the next.
  bool get turns => _from != null;

  /// Whether nothing of what it says was seen yet.
  bool get nowUnseen => _from != null && _nowShows <= 0;

  /// Lets it turn from what it looks like now. When only a figure changes the
  /// words do not cross.
  void leaveFrom({required bool crosses}) {
    final unseen = nowUnseen;
    final shape = (size: size, corner: _corner, ground: _groundNow);
    if (crosses) {
      _oldShown = unseen ? _oldShows : _nowShows;
    }
    _crosses = crosses;
    _from = shape;
    markNeedsLayout();
  }

  bool _crosses = true;

  double get _at => _from == null ? 1 : _turn.value.clamp(0.0, 1.0);

  static double _ramp(double at, double from, double to) =>
      ((at - from) / (to - from)).clamp(0.0, 1.0);

  // How far the ground is on its way. Where nothing travels it is there as soon
  // as the old words are gone. One that grows makes room for the new words from
  // the start, one that shrinks waits for the old ones to go.
  double get _way {
    final from = _from;
    if (from == null) return 1;
    if (still) return _at < outBy ? 0 : 1;
    if (!_crosses) return _at;
    final grows = lastChild!.size.width > from.size.width;
    return grows ? 1 - (1 - _at) * (1 - _at) : _ramp(_at, outBy / 2, 1);
  }

  double get _oldShows => _crosses
      ? _oldShown * math.min(1 - _ramp(_at, 0, outBy), _clear(firstChild!))
      : 0;

  double get _nowShows => !_crosses || _from == null
      ? 1
      : math.min(_ramp(_at, outBy, 0.8), _clear(lastChild!));

  // A letter near the edge of a ground too narrow for [said] would be cut: none
  // is seen until the edge is clear of it.
  double _clear(RenderBox said) {
    final spare = _Said.side - math.max(0, said.size.width - size.width) / 2;
    return _ramp(spare, 0, _Said.side / 2);
  }

  Color get _groundNow => switch (_from) {
    null => _ground,
    final from => cloudyOklabLerp(
      from.ground,
      _ground,
      _ramp(_at, 0, 0.8),
      declared,
    ),
  };

  // One line has round ends, more have a block's corners.
  static double _cornerOf(RenderBox said) =>
      RenderCloudyToastSaid.under(said).row
      ? said.size.height / 2
      : CloudyRadii.block;

  double _corner = 0;

  void _onTurn() {
    if (_from == null) return;
    if (_turn.value >= 1) _from = null;
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _turn.addListener(_onTurn);
  }

  @override
  void detach() {
    _turn.removeListener(_onTurn);
    super.detach();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _CapsuleData) child.parentData = _CapsuleData();
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      lastChild!.getMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      lastChild!.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) =>
      lastChild!.getMinIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      lastChild!.getMaxIntrinsicHeight(width);

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(lastChild!.getDryLayout(constraints.loosen()));

  @override
  void performLayout() {
    final loose = constraints.loosen();
    var child = firstChild;
    while (child != null) {
      child.layout(loose, parentUsesSize: true);
      child = childAfter(child);
    }
    final to = lastChild!;
    final from = _from;
    final way = _way;
    size = constraints.constrain(
      from == null ? to.size : Size.lerp(from.size, to.size, way)!,
    );
    _corner = math.min(
      from == null
          ? _cornerOf(to)
          : lerpDouble(from.corner, _cornerOf(to), way)!,
      size.height / 2,
    );
    // Its lower edge stands, and its middle: so do the words in it.
    child = firstChild;
    while (child != null) {
      (child.parentData! as _CapsuleData).offset = Offset(
        (size.width - child.size.width) / 2,
        size.height - child.size.height,
      );
      child = childAfter(child);
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final shape = RRect.fromRectAndRadius(
      offset & size,
      Radius.circular(_corner),
    );
    context.canvas.drawRRect(shape, Paint()..color = _groundNow);
    final shows = show?.words ?? 1;
    final now = lastChild!;
    if (_from == null) {
      _paintSaid(context, offset, now, shows, 0);
      return;
    }
    context.pushClipRRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      shape.shift(-offset),
      (context, offset) {
        final rise = still || !_crosses ? 0.0 : _rise;
        final old = firstChild!;
        if (!identical(old, now)) {
          final gone = 1 - _oldShows;
          _paintSaid(context, offset, old, shows * _oldShows, -rise * gone);
        }
        final came = _nowShows;
        _paintSaid(context, offset, now, shows * came, rise * (1 - came));
      },
    );
  }

  void _paintSaid(
    PaintingContext context,
    Offset offset,
    RenderBox said,
    double shows,
    double lower,
  ) {
    RenderCloudyToastSaid.under(said)
      ..shows = shows
      ..clear = show?.clear ?? double.infinity;
    final at = (said.parentData! as _CapsuleData).offset + Offset(0, lower);
    context.paintChild(said, offset + at);
  }

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final now = lastChild!;
    return result.addWithPaintOffset(
      offset: (now.parentData! as _CapsuleData).offset,
      position: position,
      hitTest: (result, at) => now.hitTest(result, position: at),
    );
  }
}

/// One thing it says: the sign, the words and the button. The button stands at
/// the end on the line of the words, and under them when they need more room
/// than is there.
class _Said extends StatelessWidget {
  const _Said(this.words, {required this.mostLines, required this.onAction});

  final CloudyToastWords words;
  final int? mostLines;
  final VoidCallback? onAction;

  /// From the edge to the sign.
  static const double side = 16;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final CloudyToastWords(:title, :message, :sign, :running, :action, :tone) =
        words;
    const style = CloudyType.reading;
    Widget line(String words, Color color) => Text(
      words,
      style: style.copyWith(color: color),
      maxLines: mostLines,
      overflow: TextOverflow.ellipsis,
      // As wide as its longest line, so that no line leaves the end empty.
      textWidthBasis: TextWidthBasis.longestLine,
    );
    // What moves by itself repaints alone.
    return _Places(
      line:
          MediaQuery.textScalerOf(context).scale(style.fontSize!) *
          style.height!,
      oneLine: message == null && !title.contains('\n'),
      direction: Directionality.of(context),
      sign: !running && sign == null
          ? null
          : RepaintBoundary(
              child: ExcludeSemantics(
                child: SizedBox.square(
                  dimension: CloudyControls.glyph,
                  child: IconTheme(
                    data: IconThemeData(
                      color: tone.sign,
                      size: CloudyControls.glyph,
                    ),
                    child: Center(
                      child: running
                          ? CloudySpinner(
                              variant: CloudySpinnerVariant.button,
                              color: tone.sign,
                            )
                          : sign,
                    ),
                  ),
                ),
              ),
            ),
      words: message == null
          ? line(title, p.text)
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [line(title, p.text), line(message, p.text2)],
            ),
      action: action == null
          ? null
          : RepaintBoundary(
              child: CloudyPressable(
                onPressed: onAction ?? () {},
                semanticLabel: action,
                fill: tone.button,
                pressedFill: tone.up,
                corners: CloudyRadii.allPill,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: CloudyControls.inRow,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: CloudySpace.nested,
                    ),
                    child: Center(
                      widthFactor: 1,
                      heightFactor: 1,
                      child: CloudyLetters(
                        style: CloudyType.row,
                        child: Text(
                          action,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: CloudyType.row.copyWith(color: p.text),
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

enum _Part { sign, words, action }

class _Places extends SlottedMultiChildRenderObjectWidget<_Part, RenderBox> {
  const _Places({
    required this.line,
    required this.oneLine,
    required this.direction,
    required this.sign,
    required this.words,
    required this.action,
  });

  /// The height of a line of words.
  final double line;

  /// Whether the words are one line when there is room for it.
  final bool oneLine;
  final TextDirection direction;
  final Widget? sign;
  final Widget words;
  final Widget? action;

  @override
  Iterable<_Part> get slots => _Part.values;

  @override
  Widget? childForSlot(_Part slot) => switch (slot) {
    _Part.sign => sign,
    _Part.words => words,
    _Part.action => action,
  };

  @override
  RenderCloudyToastSaid createRenderObject(BuildContext context) =>
      RenderCloudyToastSaid().._take(this);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyToastSaid renderObject,
  ) => renderObject._take(this);
}

/// The box of one thing a toast says.
class RenderCloudyToastSaid extends RenderBox
    with SlottedContainerRenderObjectMixin<_Part, RenderBox> {
  double _line = 0;
  bool _oneLine = true;
  TextDirection _direction = TextDirection.ltr;

  void _take(_Places places) {
    final _Places(:line, :oneLine, :direction) = places;
    if (line == _line && oneLine == _oneLine && direction == _direction) return;
    _line = line;
    _oneLine = oneLine;
    _direction = direction;
    markNeedsLayout();
  }

  /// Whether all of it stands on one line.
  bool row = true;

  /// The one a capsule's child wraps.
  static RenderCloudyToastSaid under(RenderBox box) {
    RenderObject at = box;
    while (at is! RenderCloudyToastSaid) {
      late RenderObject only;
      at.visitChildren((child) => only = child);
      at = only;
    }
    return at;
  }

  RenderBox? get _sign => childForSlot(_Part.sign);
  RenderBox get _words => childForSlot(_Part.words)!;
  RenderBox? get _action => childForSlot(_Part.action);

  // The order a screen reader takes.
  @override
  Iterable<RenderBox> get children => [
    for (final part in _Part.values) ?childForSlot(part),
  ];

  // Words that begin at a round end stand further in than a sign does.
  double get _start => _sign == null
      ? CloudySpace.text
      : _Said.side + CloudyControls.glyph + CloudySpace.beside;

  static const double _end = CloudySpace.text;
  static const double _near = CloudySpace.nested;

  Size _measure(
    BoxConstraints constraints,
    Size Function(RenderBox child, BoxConstraints inner) sizeOf, {
    bool place = false,
  }) {
    final most = constraints.maxWidth;
    final sign = _sign;
    final action = _action;
    final button = action == null
        ? Size.zero
        : sizeOf(
            action,
            BoxConstraints(maxWidth: math.max(0, most - 2 * _near)),
          );
    if (sign != null) {
      sizeOf(sign, const BoxConstraints.tightFor(width: CloudyControls.glyph));
    }
    // One word alone never stands under the others for want of a hair.
    final asOne = _words.getMaxIntrinsicWidth(double.infinity).ceilToDouble();
    final end = action == null
        ? _end
        : CloudySpace.beside + button.width + _near;
    final isRow = _oneLine && _start + asOne + end <= most;
    final words = sizeOf(
      _words,
      BoxConstraints(
        maxWidth: math.max(0, most - _start - (isRow ? end : _end)),
      ),
    );
    final Size box;
    if (isRow) {
      box = Size(
        _start + words.width + end,
        math.max(
          CloudyToastCapsule.height,
          math.max(
            words.height + 2 * CloudyToastCapsule.pad,
            action == null ? 0 : button.height + 2 * _near,
          ),
        ),
      );
    } else {
      box = Size(
        math.max(
          _start + words.width + _end,
          action == null ? 0 : button.width + 2 * _near,
        ),
        CloudyToastCapsule.pad +
            words.height +
            (action == null
                ? CloudyToastCapsule.pad
                : CloudySpace.nested + button.height + _near),
      );
    }
    if (place) {
      row = isRow;
      void put(RenderBox child, double start, double top) {
        final left = _direction == TextDirection.ltr
            ? start
            : box.width - start - child.size.width;
        (child.parentData! as BoxParentData).offset = Offset(left, top);
      }

      final top = isRow
          ? (box.height - words.height) / 2
          : CloudyToastCapsule.pad;
      put(_words, _start, top);
      if (sign != null) {
        put(sign, _Said.side, top + (_line - CloudyControls.glyph) / 2);
      }
      if (action != null) {
        put(
          action,
          box.width - _near - button.width,
          isRow
              ? (box.height - button.height) / 2
              : box.height - _near - button.height,
        );
      }
    }
    return box;
  }

  @override
  double computeMinIntrinsicWidth(double height) => math.max(
    _start + _words.getMinIntrinsicWidth(height) + _end,
    (_action?.getMinIntrinsicWidth(height) ?? 0) + 2 * _near,
  );

  @override
  double computeMaxIntrinsicWidth(double height) =>
      getDryLayout(const BoxConstraints()).width;

  @override
  double computeMinIntrinsicHeight(double width) =>
      computeMaxIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      getDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(
    _measure(constraints, (child, inner) => child.getDryLayout(inner)),
  );

  @override
  void performLayout() => size = constraints.constrain(
    _measure(constraints, (child, inner) {
      child.layout(inner, parentUsesSize: true);
      return child.size;
    }, place: true),
  );

  @override
  void paint(PaintingContext context, Offset offset) {
    void put(RenderBox child, double shows) => cloudyPaintFaded(
      context,
      offset + (child.parentData! as BoxParentData).offset,
      child,
      shows,
      (context, offset) => context.paintChild(child, offset),
    );

    final words = _words;
    final at = (words.parentData! as BoxParentData).offset;
    final lines = math.max(1, (words.size.height / _line).round());
    final tall = words.size.height / lines;
    final first = _shown(at.dy + tall);
    if (_sign case final sign?) put(sign, first);
    if (_action case final action?) {
      final foot = (action.parentData! as BoxParentData).offset.dy;
      put(action, _shown(foot + (action.size.height + _line) / 2));
    }
    final last = _shown(at.dy + words.size.height);
    if (last == first) return put(words, first);
    for (var i = 0; i < lines; i++) {
      context.pushClipRect(
        false,
        offset,
        Rect.fromLTWH(0, at.dy + i * tall, size.width, tall),
        (context, offset) => cloudyPaintFaded(
          context,
          offset + at,
          words,
          _shown(at.dy + (i + 1) * tall),
          (context, offset) => context.paintChild(words, offset),
        ),
      );
    }
  }

  /// How much shows of all of it; whoever paints it sets this.
  double shows = 1;

  /// See [CloudyToastShow.clear].
  double clear = double.infinity;

  // How much of a line shows that ends at [foot]: the lowest ink of its letters
  // lies 3 over that.
  double _shown(double foot) =>
      shows * ((clear + size.height - foot + 3) / 10).clamp(0.0, 1.0);

  /// How strongly its first line was painted last.
  @visibleForTesting
  double get seen =>
      _shown((_words.parentData! as BoxParentData).offset.dy + _line);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in children.toList().reversed) {
      final hit = result.addWithPaintOffset(
        offset: (child.parentData! as BoxParentData).offset,
        position: position,
        hitTest: (result, at) => child.hitTest(result, position: at),
      );
      if (hit) return true;
    }
    return false;
  }
}
