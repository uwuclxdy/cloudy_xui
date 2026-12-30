// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The body of the typing box: one box that knows where everything in it stands
// when it is closed, when it is open, while somebody speaks and when it is
// locked, and every place between. Its numbers move it: a frame of a move lays
// out this box and the tools, whose widths change, and nothing else in it.
// Internal.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;
import 'dart:ui' as ui show Gradient, lerpDouble;

import 'package:cloudy_xui/src/composer_paint.dart';
import 'package:cloudy_xui/src/composer_tool.dart';
import 'package:cloudy_xui/src/composer_tray.dart';
import 'package:cloudy_xui/src/composer_way.dart';
import 'package:cloudy_xui/src/flight.dart'
    show CloudyFlightBox, CloudyFlightHaven;
import 'package:cloudy_xui/src/foot.dart' show CloudyFootPart;
import 'package:cloudy_xui/src/foundations.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/moving.dart' show cloudyPaintFaded;
import 'package:cloudy_xui/src/opening.dart' show CloudyOpener;
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

double _mix(double a, double b, double t) => ui.lerpDouble(a, b, t)!;

/// How high a box of one row is whose words stand in lines this high. Internal.
double cloudySlimHigh(double line) =>
    math.max(CloudyControls.button, line) + 2 * CloudySpace.nested;

/// What stands in the box.
enum CloudyBoxSeat {
  /// The line on top.
  line,

  /// The files.
  files,

  /// The words.
  field,

  /// What stands in their place while there are none.
  hint,

  /// The button at the start.
  leading,

  /// The tools after it.
  tools,

  /// The button before the arrow.
  trailing,

  /// The arrow and the square.
  send,

  /// What somebody says, in the place of the words.
  dictation,

  /// The line of their voice, in the place of the tools.
  voice,

  /// The sentence in place of it all.
  locked,
}

/// The numbers the box moves by.
class CloudyBoxPose {
  /// Constructs the numbers.
  CloudyBoxPose(
    TickerProvider vsync, {
    required bool open,
    required bool used,
    required bool slim,
    required bool voice,
    required bool locked,
  }) : opens = open,
       uses = used,
       way = CloudyBoxWay(vsync: vsync, open: open),
       seen = CloudyBoxWay(vsync: vsync, open: open),
       used = CloudyBoxWay(vsync: vsync, open: used),
       slim = CloudyGlide(vsync: vsync, value: slim ? 1 : 0),
       voice = CloudyGlide(vsync: vsync, value: voice ? 1 : 0),
       voiceSeen = CloudyGlide(vsync: vsync, value: voice ? 1 : 0),
       locked = CloudyGlide(vsync: vsync, value: locked ? 1 : 0),
       lockedSeen = CloudyGlide(vsync: vsync, value: locked ? 1 : 0),
       shelf = CloudyGlide(vsync: vsync),
       shelfSeen = CloudyGlide(vsync: vsync);

  /// Whether the box is open or on its way there.
  bool opens;

  /// How far the box is open, and how much of that shows. The two part only
  /// under reduced motion, where nothing travels and things still fade.
  final CloudyBoxWay way;

  /// See [way].
  final CloudyBoxWay seen;

  /// Whether somebody writes in the box or has it open: one that stays slim is
  /// used without opening.
  bool uses;

  /// How much of that shows, on the page behind the box.
  final CloudyBoxWay used;

  /// How far the box is one with nothing for a second row. Its words stand
  /// beside its buttons however many lines they have, its files over them, and
  /// it opens for a voice alone.
  final CloudyGlide slim;

  /// Whether the words stand beside the buttons now, or are on their way there.
  bool get beside => slim.goal == 1 && !opens;

  /// How far a dictation has taken the place of the words.
  final CloudyGlide voice;

  /// See [voice].
  final CloudyGlide voiceSeen;

  /// How far a sentence has taken the place of everything.
  final CloudyGlide locked;

  /// See [locked].
  final CloudyGlide lockedSeen;

  /// How far the list on top is out.
  final CloudyGlide shelf;

  /// See [shelf].
  final CloudyGlide shelfSeen;

  /// How far the tools are open, and how much of that shows: a voice sends them
  /// back into the closed row, and out of it.
  late final ValueListenable<double> tools = _Row(way, voice, (way) => way);

  /// See [tools].
  late final ValueListenable<double> toolsSeen = _Row(
    seen,
    voiceSeen,
    CloudyBoxWay.row,
  );

  /// What the layout of the box follows.
  late final Listenable places = Listenable.merge([way, slim, voice, locked]);

  /// What only its paint follows.
  Listenable get looks => seen;

  /// Frees its tickers.
  void dispose() {
    way.dispose();
    seen.dispose();
    used.dispose();
    for (final glide in [
      slim,
      voice,
      voiceSeen,
      locked,
      lockedSeen,
      shelf,
      shelfSeen,
    ]) {
      glide.dispose();
    }
  }
}

/// How far something in the second row is on the box's [_way], by its [_share]
/// of that, less what [_off] has taken of it. It comes no further once a voice
/// is on its way: a box that opens for that one shows no tool in passing.
class _Row implements ValueListenable<double> {
  _Row(this._way, this._off, this._share);

  final CloudyBoxWay _way;
  final CloudyGlide _off;
  final double Function(double way) _share;
  late final Listenable _both = Listenable.merge([_way, _off]);

  double _most = 1;

  @override
  double get value {
    final way = _way.value;
    _most = _off.goal == 1 ? math.min(_most, way) : 1;
    return _share(math.min(way, _most)) * (1 - _off.value.clamp(0.0, 1.0));
  }

  @override
  void addListener(VoidCallback listener) => _both.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => _both.removeListener(listener);
}

/// The box round its seats.
class CloudyBox
    extends SlottedMultiChildRenderObjectWidget<CloudyBoxSeat, RenderBox> {
  /// Constructs the box.
  const CloudyBox({
    required this.pose,
    required this.ground,
    required this.corners,
    required this.lineHeight,
    required this.direction,
    required this.opener,
    required this.part,
    required this.seats,
    super.key,
  });

  /// The numbers it moves by.
  final CloudyBoxPose pose;

  /// Its tone.
  final Color ground;

  /// Its corners; null where the block it stands on draws the ground and rounds
  /// it off.
  final BorderRadius? corners;

  /// A line of the words.
  final double lineHeight;

  /// Which side the row begins at.
  final TextDirection direction;

  /// What a page grows out of; null for none.
  final CloudyOpener? opener;

  /// The foot it is a part of, which makes room for it as it grows and folds
  /// it; null for none.
  final CloudyFootPart? part;

  /// What stands in it.
  final Map<CloudyBoxSeat, Widget> seats;

  @override
  Iterable<CloudyBoxSeat> get slots => CloudyBoxSeat.values;

  @override
  Widget? childForSlot(CloudyBoxSeat slot) => seats[slot];

  @override
  RenderCloudyBox createRenderObject(BuildContext context) =>
      RenderCloudyBox(pose)..take(this);

  @override
  void updateRenderObject(BuildContext context, RenderCloudyBox renderObject) =>
      renderObject.take(this);
}

/// The box behind [CloudyBox].
class RenderCloudyBox extends RenderBox
    with SlottedContainerRenderObjectMixin<CloudyBoxSeat, RenderBox>
    implements CloudyFlightHaven, CloudyFlightBox {
  /// Constructs the box.
  RenderCloudyBox(this._pose);

  @override
  Rect? get arrow {
    final send = _at(CloudyBoxSeat.send);
    return send == null || !_pose.beside ? null : _placeOf(send) & send.size;
  }

  @override
  double get sinks {
    final field = _at(CloudyBoxSeat.field)!;
    final lines = _linesIn(field)?.size.height ?? field.size.height;
    final files = _at(CloudyBoxSeat.files);
    final leaves = _trayIn(files)?.leaves ?? false;
    return math.max<double>(0, field.size.height - lines) +
        (leaves ? files!.size.height * _spread : 0);
  }

  @override
  bool get opens => _pose.opens || _pose.beside;

  // It grows upward: what is in it is measured from its foot.
  @override
  Offset offOf(RenderObject child, Offset point) {
    final field = _at(CloudyBoxSeat.field)!;
    // The field still grows to the height of its lines, and shows the last of
    // them until it has.
    final lines = _linesIn(field);
    final tall = lines?.size.height ?? field.size.height;
    final (:from, :over, :under) = _pose.beside
        ? (from: _besideAt, over: _besideOver, under: _besideOver)
        : (from: CloudySpace.inset, over: _over, under: _rowRoom);
    final words = size.height - (tall + under);
    if (identical(child, field)) {
      final start = _direction == TextDirection.ltr
          ? from
          : size.width - from - field.size.width;
      final hidden = lines == null ? 0.0 : -point.dy - lines.offset.pixels;
      return _placeOf(field) - Offset(start, words + hidden);
    }
    final files = _at(CloudyBoxSeat.files);
    final tray = _trayIn(files);
    if (tray == null || !identical(child, files)) return Offset.zero;
    return _placeOf(files!) - Offset(0, words - over - tray.whole);
  }

  // Where words beside the buttons begin, and what they keep free above and
  // under them.
  double _besideAt = 0;
  double _besideOver = 0;

  static RenderEditable? _linesIn(RenderObject node) {
    if (node is RenderEditable) return node;
    RenderEditable? found;
    node.visitChildren((child) => found ??= _linesIn(child));
    return found;
  }

  // What the row takes at the foot.
  double _rowRoom = 0;

  // What the words keep free above them.
  static const double _over = CloudySpace.inset;

  final CloudyBoxPose _pose;
  Color _ground = const Color(0x00000000);
  BorderRadius? _corners;
  double _line = 0;
  TextDirection _direction = TextDirection.ltr;
  CloudyOpener? _opener;
  CloudyFootPart? _part;

  // How far the foot has folded it into the one slim row, and how much of what
  // stands before its words is there then, from the box's start.
  double _folded = 0;
  double _before = 0;

  /// How wide it is in the open foot, which one that folds or gives lays all of
  /// it out for. What an app puts round it may take room of its own.
  double get wide => _wide;
  double _wide = double.infinity;

  /// Takes the widget's values.
  void take(CloudyBox box) {
    _part = box.part;
    if (_line != box.lineHeight || _direction != box.direction) {
      _line = box.lineHeight;
      _direction = box.direction;
      markNeedsLayout();
    }
    if (_ground != box.ground ||
        _corners != box.corners ||
        !identical(_opener, box.opener)) {
      _ground = box.ground;
      _corners = box.corners;
      _opener = box.opener;
      markNeedsPaint();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _pose.places.addListener(markNeedsLayout);
    _pose.looks.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _pose.places.removeListener(markNeedsLayout);
    _pose.looks.removeListener(markNeedsPaint);
    super.detach();
  }

  static const double _pad = CloudySpace.nested;
  static const double _gap = CloudySpace.between;

  // The box's round end to its words.
  static const double _roundWords = CloudySpace.text - CloudySpace.loose;

  // What a field keeps of its width for a cursor behind the last letter, 2 wide
  // and 1 apart. It gets that on top, so its lines break where a dictation in
  // the same place breaks them.
  static const double _caret = 3;

  // A pile stands in the room of one tool.
  static const double _pileInset =
      (CloudyControls.button - CloudyControls.pile) / 2;

  /// The most lines of a draft before it scrolls.
  static const int mostLines = 10;

  // How far the tools slip behind the first button.
  static const double _behind = 14;

  // Over how many pixels the words may run on under the buttons once they rise
  // clear of them.
  static const double _clearing = 8;

  // The least that stay in sight on a small screen with a keyboard.
  static const int _leastLines = 2;

  RenderBox? _at(CloudyBoxSeat seat) => childForSlot(seat);

  static Offset _placeOf(RenderBox child) =>
      (child.parentData! as BoxParentData).offset;

  void _put(CloudyBoxSeat seat, double fromStart, double top) {
    final child = _at(seat);
    if (child == null) return;
    (child.parentData! as BoxParentData).offset = Offset(
      _direction == TextDirection.ltr
          ? fromStart
          : size.width - fromStart - child.size.width,
      top,
    );
  }

  // Where the words show: over the row everything, beside its buttons only what
  // lies before them. Lines under the first one never show beside the buttons.
  double _wordsEnd = 0;
  double _wordsFoot = 0;
  double _clear = 0;

  // How much of the words, which stand in [words], is gone while files that
  // spread out of their pile cross them: a tile lies over no letter. Asked
  // while painting.
  double _under(Rect words) {
    final files = _at(CloudyBoxSeat.files);
    final spread = _trayIn(files)?.spread?.shift(_placeOf(files!));
    if (spread == null || _line == 0) return 0;
    final beside = _direction == TextDirection.ltr
        ? spread.right - words.left
        : words.right - spread.left;
    final down = (spread.bottom - words.top) / _line;
    final crossed = down.clamp(0.0, 1.0) * (beside / _clearing).clamp(0.0, 1.0);
    return math.min(1, 1.5 * crossed);
  }

  // Whether a dictation has the words' place to itself.
  bool _spoken = false;

  double _layOut(CloudyBoxSeat seat, BoxConstraints constraints) {
    final child = _at(seat)?..layout(constraints, parentUsesSize: true);
    return child?.size.height ?? 0;
  }

  double _widthOf(CloudyBoxSeat seat) => _at(seat)?.size.width ?? 0;

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    // All of it keeps the width it has in the open foot, so neither a fold nor
    // the give before it breaks a line anew: that is no less than now, and no
    // more than its part has given on top.
    final folded = _folded = _part?.folded ?? 0;
    final taken = _part?.given ?? 0;
    const slack = precisionErrorTolerance;
    final wide = _wide = clampDouble(
      taken == 0 ? width : _wide,
      width + math.min(0, taken) - slack,
      width + math.max(0, taken) + slack,
    );
    final across = BoxConstraints(minWidth: wide, maxWidth: wide);
    final loose = BoxConstraints(maxWidth: wide);
    final open = _pose.way.value;
    final slim = _pose.slim.value.clamp(0.0, 1.0);
    final voice = _pose.voice.value.clamp(0.0, 1.0);
    final locked = _pose.locked.value.clamp(0.0, 1.0);

    final lineTall = _layOut(CloudyBoxSeat.line, across);
    _layOut(CloudyBoxSeat.files, across);
    final tray = _at(CloudyBoxSeat.files);
    final files = _trayIn(tray);
    // A slim box shows its files in their row all the time.
    final spread = _spread = open + (1 - open) * slim;
    final filesWhole = (tray?.size.height ?? 0) * (1 - locked);
    final filesTall = filesWhole * spread;
    final piled = (files?.presence ?? 0) * (1 - slim);

    // The row: the ends first, the tools between them.
    final leadingTall = _layOut(CloudyBoxSeat.leading, loose);
    final trailingTall = _layOut(CloudyBoxSeat.trailing, loose);
    final sendTall = _layOut(CloudyBoxSeat.send, loose);
    final leadingWide = _widthOf(CloudyBoxSeat.leading);
    final toolsAt = _pad + (leadingWide == 0 ? 0 : leadingWide + _gap);
    // Where the two at its end begin in the open foot.
    final sendOpen = wide - _pad - _widthOf(CloudyBoxSeat.send);
    final trailingWide = _widthOf(CloudyBoxSeat.trailing);
    final trailingOpen = sendOpen - _gap - trailingWide;
    final pileWide = files == null || files.pileWidth == 0
        ? 0.0
        : (files.pileWidth + (_gap + _pileInset) * files.presence) * (1 - slim);
    final tools = _at(CloudyBoxSeat.tools);
    final toolsTall = _layOut(
      CloudyBoxSeat.tools,
      BoxConstraints(
        maxWidth: math.max(
          0,
          (trailingWide == 0 ? sendOpen : trailingOpen) - _gap - toolsAt,
        ),
      ),
    );
    final row = [
      CloudyControls.button,
      leadingTall,
      trailingTall,
      sendTall,
      toolsTall,
    ].reduce(math.max);

    // The words, at one width whether the box is open or not, so opening it
    // breaks no line anew. In a slim one that is the room between its buttons.
    final rest = math.max(row + 2 * _pad, _line + 2 * _pad);
    _rowRoom = _pad + row + _pad;
    _besideOver = (rest - _line) / 2;
    _besideAt = math.max(toolsAt, CloudySpace.inset);
    // At its round end the box keeps as much room beside the arrow as over it.
    final round = folded * ((rest - CloudyControls.button) / 2 - _pad);
    final aheadBy = wide - width + round;
    final sendAt = sendOpen - aheadBy;
    // One that has just left fades where it stood.
    final trailingAt = trailingOpen - aheadBy;
    // A bare button has its own room round its drawing, the arrow's tile none.
    final rowEnd = trailingWide == 0 ? sendAt - _gap : trailingAt;
    final beside = _pose.beside;
    final around =
        lineTall + filesTall + (beside ? 2 * _besideOver : _over + _rowRoom);
    final field = _at(CloudyBoxSeat.field)!;
    final words = cloudyWordsWidth(wide);
    final fieldWide = beside
        ? math.max<double>(0, rowEnd + aheadBy - _besideAt)
        : words + _caret;
    final most = _wordsRoom(constraints.maxHeight, around);
    // What somebody says stands where the words do. Behind it the field keeps
    // its height, so the words that were spoken find their room.
    final spoken = _layOut(
      CloudyBoxSeat.dictation,
      BoxConstraints(minWidth: words, maxWidth: words),
    );
    _spoken = _pose.voice.goal == 1 ? voice > 0.98 : _spoken && voice > 0.3;
    field.layout(
      BoxConstraints(
        minWidth: fieldWide,
        maxWidth: fieldWide,
        minHeight: _spoken ? spoken.clamp(0.0, most) : 0,
        maxHeight: most,
      ),
      parentUsesSize: true,
    );
    double tall(double words) => _over + words + _rowRoom;

    final sentence = _layOut(CloudyBoxSeat.locked, across);
    // What a slim box is higher by than its row, whoever writes in it or not.
    final lines = math.max<double>(0, field.size.height - _line) * slim;
    var body = _mix(rest + lines, tall(field.size.height), open);
    if (_at(CloudyBoxSeat.dictation) != null) {
      body = _mix(body, tall(spoken), voice);
    }
    if (_at(CloudyBoxSeat.locked) != null) {
      body = _mix(body, sentence, locked);
    }
    size = constraints.constrain(Size(width, lineTall + filesTall + body));
    _part?.isBox(this, (
      size: size,
      grown: math.max(
        0,
        size.height - lineTall - rest - lines - filesWhole * slim,
      ),
      more: math.max(0, size.height - cloudySlimHigh(_line)),
    ));
    shelfFollows?.call();

    // Everything in the row hangs on the lower edge.
    final floor = size.height - round * (1 - open);
    double inRow(CloudyBoxSeat seat) =>
        floor - _pad - row + (row - (_at(seat)?.size.height ?? 0)) / 2;
    _put(CloudyBoxSeat.line, 0, 0);
    _put(CloudyBoxSeat.files, 0, lineTall);
    _put(CloudyBoxSeat.leading, _pad, inRow(CloudyBoxSeat.leading));
    _put(CloudyBoxSeat.trailing, trailingAt, inRow(CloudyBoxSeat.trailing));
    _put(CloudyBoxSeat.send, sendAt, inRow(CloudyBoxSeat.send));
    // The words go aside as the row sinks away from beside them, so they cross
    // nothing that stands in it.
    final aside = CloudyBoxWay.aside(open, files: piled);
    // The tools go behind the button they came out from as a voice takes their
    // place, which its line is drawn into from the other end.
    final toolsStart = toolsAt + pileWide * (1 - aside) - _behind * voice;
    const lineAt = _pad + CloudyControls.button + _gap;
    _at(CloudyBoxSeat.voice)?.layout(
      BoxConstraints.tightFor(
        width: math.max(0, trailingAt - _gap - lineAt),
        height: row,
      ),
      parentUsesSize: true,
    );
    _put(CloudyBoxSeat.voice, lineAt, inRow(CloudyBoxSeat.voice));
    _put(CloudyBoxSeat.tools, toolsStart, inRow(CloudyBoxSeat.tools));
    files?.pose(
      open: CloudyBoxWay.rise(spread),
      aside: CloudyBoxWay.spread(spread),
      pileAt: Offset(
        toolsAt + _pileInset,
        floor - _pad - row + (row - CloudyControls.pile) / 2 - lineTall,
      ),
    );
    // The words hang on the upper edge of their part of the box all the way.
    final wordsTop = lineTall + filesTall + _mix(_besideOver, _over, open);
    final below = wordsTop + _line;
    var toolsWide = 0.0;
    if (tools is RenderCloudyTools) {
      tools.wordsFoot = below - _placeOf(tools).dy;
      toolsWide = tools.arrange(files: piled);
    }
    final closedAt = math.max(
      toolsAt + pileWide + toolsWide,
      CloudySpace.inset,
    );
    final wordsAt = _mix(
      _mix(closedAt, CloudySpace.inset, aside),
      _roundWords,
      folded,
    );
    // The room of what stands before them closes, and cuts that from its end.
    _before = _mix(_mix(closedAt - _gap, width, open), _pad, folded);
    for (final seat in const [CloudyBoxSeat.field, CloudyBoxSeat.dictation]) {
      _put(seat, wordsAt, wordsTop);
    }
    _put(CloudyBoxSeat.locked, 0, floor - sentence);
    final rowTop = floor - _pad - row;
    _wordsFoot = math.max(below, rowTop);
    _clear = 1 - ((below - rowTop) / _clearing).clamp(0.0, 1.0);
    _wordsEnd = _mix(rowEnd, width, _clear);
    // Beside the buttons of a slim box every line shows, and none reaches them.
    final column = slim * (1 - open);
    if (column > 0) {
      _wordsFoot = _mix(_wordsFoot, floor, column);
      _wordsEnd = _mix(_wordsEnd, rowEnd, column);
      _clear = _mix(_clear, 1, column);
    }
    // Words of somebody's own run on under the buttons; the hint, which is read
    // and not written, ends before them and says so: where the box stands, not
    // where it gives, which would take a letter after the other from it.
    final given = folded == 0 ? wide - width : 0;
    final hintEnd = _wordsEnd + given;
    _at(CloudyBoxSeat.hint)?.layout(
      BoxConstraints.tightFor(
        width: math.max(0, math.min(field.size.width, hintEnd - wordsAt)),
      ),
      parentUsesSize: true,
    );
    _put(CloudyBoxSeat.hint, wordsAt, wordsTop);
  }

  // How far the files lie in their row.
  double _spread = 0;

  // How tall the words may get: whole lines, so a keyboard on its way changes
  // it a few times and not in every frame.
  double _wordsRoom(double most, double around) {
    if (_line == 0) return double.infinity;
    var lines = mostLines;
    if (most.isFinite) {
      final room = math.min(most - around, most / 2);
      lines = (room / _line).floor().clamp(_leastLines, mostLines);
    }
    return lines * _line + precisionErrorTolerance;
  }

  static RenderCloudyTray? _trayIn(RenderObject? node) {
    if (node == null || node is RenderCloudyTray) {
      return node as RenderCloudyTray?;
    }
    RenderCloudyTray? found;
    node.visitChildren((child) => found ??= _trayIn(child));
    return found;
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final width = constraints.maxWidth;
    Size sizeOf(CloudyBoxSeat seat, [double? wide]) =>
        _at(seat)?.getDryLayout(BoxConstraints(maxWidth: wide ?? width)) ??
        Size.zero;
    double tall(CloudyBoxSeat seat, [double? wide]) =>
        sizeOf(seat, wide).height;
    final row = [
      CloudyControls.button,
      for (final seat in const [
        CloudyBoxSeat.leading,
        CloudyBoxSeat.trailing,
        CloudyBoxSeat.send,
        CloudyBoxSeat.tools,
      ])
        tall(seat),
    ].reduce(math.max);
    final open = _pose.way.value;
    final slim = _pose.slim.value.clamp(0.0, 1.0);
    var fieldWide = cloudyWordsWidth(width) + _caret;
    if (_pose.beside) {
      final leading = sizeOf(CloudyBoxSeat.leading).width;
      final from = _pad + (leading == 0 ? 0 : leading + _gap);
      final end =
          width -
          _pad -
          sizeOf(CloudyBoxSeat.send).width -
          _gap -
          sizeOf(CloudyBoxSeat.trailing).width;
      fieldWide = math.max(0, end - math.max(from, CloudySpace.inset));
    }
    final field = tall(CloudyBoxSeat.field, fieldWide);
    var body = _mix(
      math.max(row, _line) + 2 * _pad + math.max(0, field - _line) * slim,
      CloudySpace.inset + field + row + 2 * _pad,
      open,
    );
    if (_at(CloudyBoxSeat.dictation) != null) {
      body = _mix(
        body,
        CloudySpace.inset +
            tall(CloudyBoxSeat.dictation, cloudyWordsWidth(width)) +
            row +
            2 * _pad,
        _pose.voice.value,
      );
    }
    if (_at(CloudyBoxSeat.locked) != null) {
      body = _mix(body, tall(CloudyBoxSeat.locked), _pose.locked.value);
    }
    return constraints.constrain(
      Size(
        width,
        tall(CloudyBoxSeat.line) +
            tall(CloudyBoxSeat.files) * (open + (1 - open) * slim) +
            body,
      ),
    );
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      6 * (CloudyControls.button + _gap);

  @override
  double computeMaxIntrinsicWidth(double height) => CloudyLayout.column;

  @override
  double computeMinIntrinsicHeight(double width) =>
      getDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  /// Whether its row begins at the right.
  bool get mirrored => _direction == TextDirection.rtl;

  /// How tall the list on top is, whole; said by the list.
  double shelfTall = 0;

  /// Tells the list on top that the box has another size: the two are drawn as
  /// one.
  VoidCallback? shelfFollows;

  final LayerHandle<ClipRRectLayer> _clip = LayerHandle<ClipRRectLayer>();
  final LayerHandle<ClipRectLayer> _wordsClip = LayerHandle<ClipRectLayer>();

  @override
  void dispose() {
    _clip.layer = null;
    _wordsClip.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    // While a page that grew out of it stands open, the page is this box.
    if (_opener case final opener? when CloudyOpener.standIn(opener) != null) {
      return;
    }
    if (_corners case final corners?) {
      context.canvas.drawRRect(
        corners.toRRect(offset & size),
        Paint()..color = _ground,
      );
    }
    paintContent(context, offset);
  }

  /// Draws what lies on its ground, here or in the page that grew out of it.
  void paintContent(PaintingContext context, Offset offset) {
    // On its way something taller than the box is cut at its corners.
    _clip.layer = context.pushClipRRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      (_corners ?? BorderRadius.zero).toRRect(Offset.zero & size),
      _paintSeats,
      oldLayer: _clip.layer,
    );
  }

  // What stands before the words, cut off where its room ends.
  void _paintBefore(
    PaintingContext context,
    Offset offset,
    CloudyBoxSeat seat,
  ) {
    final child = _at(seat);
    if (child == null) return;
    void whole(PaintingContext context, Offset offset) =>
        context.paintChild(child, offset + _placeOf(child));
    if (_folded == 0) return whole(context, offset);
    final room = _direction == TextDirection.ltr
        ? Rect.fromLTRB(0, 0, _before, size.height)
        : Rect.fromLTRB(size.width - _before, 0, size.width, size.height);
    context.pushClipRect(needsCompositing, offset, room, whole);
  }

  // Its tile runs along the end of the box: as round as that is now, less the
  // room between them.
  void _paintSend(PaintingContext context, Offset offset) {
    final send = _at(CloudyBoxSeat.send)!;
    final at = _placeOf(send);
    final room = math.min(at.dx, size.width - at.dx - send.size.width);
    final corners = BorderRadius.circular(_part!.corner - room);
    final tile = corners.toRRect(at & send.size);
    void draw(PaintingContext context, Offset offset) =>
        context.paintChild(send, offset + at);
    context.pushClipRRect(needsCompositing, offset, tile.outerRect, tile, draw);
  }

  void _paintSeats(PaintingContext context, Offset offset) {
    _paintBefore(context, offset, CloudyBoxSeat.tools);
    _paintWords(context, offset);
    if (_at(CloudyBoxSeat.hint) case final hint?) {
      final at = _placeOf(hint);
      cloudyPaintFaded(
        context,
        offset + at,
        hint,
        1 - _under(at & hint.size),
        (context, offset) => context.paintChild(hint, offset),
      );
    }
    for (final seat in const [
      CloudyBoxSeat.line,
      CloudyBoxSeat.files,
      CloudyBoxSeat.voice,
      CloudyBoxSeat.leading,
      CloudyBoxSeat.trailing,
      CloudyBoxSeat.send,
      CloudyBoxSeat.locked,
    ]) {
      if (seat == CloudyBoxSeat.leading) {
        _paintBefore(context, offset, seat);
      } else if (seat == CloudyBoxSeat.send && _folded > 0) {
        _paintSend(context, offset);
      } else if (_at(seat) case final child?) {
        context.paintChild(child, offset + _placeOf(child));
      }
    }
  }

  /// What of the words is in sight, in this box.
  Rect get wordsShown {
    final ltr = _direction == TextDirection.ltr;
    return Rect.fromLTRB(
      ltr ? 0 : size.width - _wordsEnd,
      0,
      ltr ? _wordsEnd : size.width,
      _wordsFoot,
    );
  }

  void _paintWords(PaintingContext context, Offset offset) {
    final field = _at(CloudyBoxSeat.field)!;
    // What was said stands on the draft it is written into.
    final spoken = _at(CloudyBoxSeat.dictation);
    final place =
        _placeOf(field) &
        Size(
          field.size.width,
          math.max(field.size.height, spoken?.size.height ?? 0),
        );
    final shown = wordsShown;
    final runsOn = place.bottom > shown.bottom + precisionErrorTolerance;
    void whole(PaintingContext context, Offset offset) {
      context.paintChild(field, offset + place.topLeft);
      if (spoken != null) context.paintChild(spoken, offset + _placeOf(spoken));
    }

    final alpha = ((1 - _under(place)) * 255).round();
    void words(PaintingContext context, Offset offset) {
      if (alpha == 255) return whole(context, offset);
      if (alpha > 0) context.pushOpacity(offset, alpha, whole);
    }

    // On their way to the start they still reach over the box's end.
    final over = _direction == TextDirection.ltr
        ? place.right - _caret - (size.width - CloudySpace.inset)
        : CloudySpace.inset - place.left - _caret;
    if (_clear >= 1 && !runsOn && over <= 0) {
      _wordsClip.layer = null;
      return words(context, offset);
    }
    _wordsClip.layer = context.pushClipRect(
      needsCompositing || alpha < 255,
      offset,
      shown,
      words,
      oldLayer: _wordsClip.layer,
    );
    // The ground comes up over the words where they run on under the buttons,
    // at their end and below the first line.
    void fade(Rect over, Offset from, Offset to, double share) {
      if (share <= 0 || over.isEmpty) return;
      context.canvas.drawRect(
        over.shift(offset),
        Paint()
          ..shader = ui.Gradient.linear(from + offset, to + offset, [
            _ground.withValues(alpha: 0),
            _ground.withValues(alpha: _ground.a * share),
          ]),
      );
    }

    final foot = math.min(place.bottom, shown.bottom);
    final ltr = _direction == TextDirection.ltr;
    final edge = ltr ? shown.right : shown.left;
    final inner = ltr ? edge - CloudySpace.fade : edge + CloudySpace.fade;
    fade(
      Rect.fromLTRB(
        math.min(edge, inner),
        place.top,
        math.max(edge, inner),
        foot,
      ),
      Offset(inner, 0),
      Offset(edge, 0),
      math.max(1 - _clear, (over / CloudySpace.fade).clamp(0.0, 1.0)),
    );
    if (!runsOn) return;
    final from = math.max(place.top + _line, foot - CloudySpace.inset);
    fade(
      Rect.fromLTRB(shown.left, from, shown.right, foot),
      Offset(0, from),
      Offset(0, foot),
      1,
    );
  }

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final seat in const [
      CloudyBoxSeat.locked,
      CloudyBoxSeat.dictation,
      CloudyBoxSeat.send,
      CloudyBoxSeat.trailing,
      CloudyBoxSeat.leading,
      CloudyBoxSeat.tools,
      CloudyBoxSeat.files,
      CloudyBoxSeat.line,
    ]) {
      final child = _at(seat);
      if (child == null) continue;
      // The row of files keeps its height in the closed box, where it lies over
      // the words and only its pile shows: a finger there wants to write.
      if (seat == CloudyBoxSeat.files && _spread < 0.5) continue;
      final hit = result.addWithPaintOffset(
        offset: _placeOf(child),
        position: position,
        hitTest: (result, at) => child.hitTest(result, position: at),
      );
      if (hit) return true;
    }
    return _hitWords(result, position);
  }

  // Whatever is no button belongs to the words: a finger on the free part of
  // the box lands on the letter nearest to it.
  bool _hitWords(BoxHitTestResult result, Offset position) {
    final field = _at(CloudyBoxSeat.field)!;
    final place = _placeOf(field) & field.size;
    final near = Offset(
      clampDouble(position.dx, place.left, place.right - 1),
      clampDouble(position.dy, place.top, place.bottom - 1),
    );
    return result.addWithRawTransform(
      transform: Matrix4.translationValues(
        near.dx - position.dx - place.left,
        near.dy - position.dy - place.top,
        0,
      ),
      position: position,
      hitTest: (result, at) => field.hitTest(result, position: at),
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final at = _placeOf(child);
    transform.translateByDouble(at.dx, at.dy, 0, 1);
  }

  @override
  Rect? describeApproximatePaintClip(RenderObject child) => Offset.zero & size;
}

/// The tools of the box, one after the other: in the open box each as wide as
/// its name wants and there is room for, in the closed one only the drawings of
/// those that stay. One that is new unfolds in its place, one that is gone
/// folds out of it, and the others move along.
class CloudyTools extends StatefulWidget {
  /// Constructs the row of [tools].
  const CloudyTools({
    required this.pose,
    required this.tools,
    required this.wrap,
    super.key,
  });

  /// The numbers of the box.
  final CloudyBoxPose pose;

  /// The tools, told apart by their ids.
  final List<CloudyComposerTool> tools;

  /// Lays round each what takes it away with the rest of the box.
  final Widget Function(Widget tool) wrap;

  @override
  State<CloudyTools> createState() => _CloudyToolsState();
}

/// One tool, there or on its way.
class _Lot {
  _Lot(this.id, this.tool, TickerProvider vsync, {required double there})
    : place = CloudyGlide(vsync: vsync, value: there),
      seen = CloudyGlide(vsync: vsync, value: there),
      stays = CloudyGlide(vsync: vsync, value: tool.atRest ? 1 : 0),
      warns = CloudyGlide(vsync: vsync, value: tool.warns ? 1 : 0);

  final Object id;
  CloudyComposerTool tool;

  /// How much of its room it takes, and how much of it shows there.
  final CloudyGlide place;
  final CloudyGlide seen;

  /// Whether it stays in the closed box, and there beside a pile of files too.
  final CloudyGlide stays;
  final CloudyGlide warns;

  bool get here => place.goal == 1;
  late final Listenable moves = Listenable.merge([place, stays, warns]);

  void dispose() {
    for (final glide in [place, seen, stays, warns]) {
      glide.dispose();
    }
  }
}

class _CloudyToolsState extends State<CloudyTools>
    with TickerProviderStateMixin {
  late List<_Lot> _lots = [
    for (final (i, tool) in widget.tools.indexed)
      _Lot(tool.id ?? i, tool, this, there: 1),
  ];

  @override
  void didUpdateWidget(CloudyTools oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = [..._lots];
    final now = <_Lot>[];
    for (final (i, tool) in widget.tools.indexed) {
      final id = tool.id ?? i;
      final same = old.indexWhere((lot) => lot.id == id);
      now.add(
        same < 0
            ? _Lot(id, tool, this, there: 0)
            : (old.removeAt(same)..tool = tool),
      );
    }
    void send(CloudyGlide glide, {required bool on, bool moves = true}) {
      final to = on ? 1.0 : 0.0;
      if (glide.goal != to) glide.go(context, to, moves: moves);
    }

    for (final lot in now) {
      send(lot.place, on: true);
      send(lot.seen, on: true, moves: false);
      send(lot.stays, on: lot.tool.atRest);
      send(lot.warns, on: lot.tool.warns);
    }
    // One that leaves keeps its place after the tool it stood behind.
    for (final lot in old) {
      final after = _lots
          .take(_lots.indexOf(lot))
          .map(now.indexOf)
          .fold(-1, math.max);
      now.insert(after + 1, lot);
      if (lot.here) lot.seen.addListener(_sweep);
      send(lot.place, on: false);
      send(lot.seen, on: false, moves: false);
    }
    if (!listEquals(now, _lots)) _lots = now;
  }

  void _sweep() {
    final gone = [
      for (final lot in _lots)
        if (!lot.here && !lot.seen.moving && !lot.place.moving) lot,
    ];
    if (gone.isEmpty) return;
    setState(() => _lots = [..._lots]..removeWhere(gone.contains));
    // A glide is still telling its listeners.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      for (final lot in gone) {
        lot.dispose();
      }
    });
  }

  @override
  void dispose() {
    for (final lot in _lots) {
      lot.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _ToolRow(
    pose: widget.pose,
    lots: _lots,
    direction: Directionality.of(context),
    children: [
      for (final lot in _lots)
        IgnorePointer(
          key: ValueKey<Object>(lot.id),
          ignoring: !lot.here,
          child: ExcludeFocus(
            excluding: !lot.here,
            child: CloudyFadeBy(
              glide: lot.seen,
              over: const (0.4, 1),
              child: widget.wrap(
                CloudyToolButton(
                  tool: lot.tool,
                  // One that goes with the row goes as a whole.
                  seen: lot.tool.atRest
                      ? widget.pose.toolsSeen
                      : const AlwaysStoppedAnimation(1),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

class _ToolRow extends MultiChildRenderObjectWidget {
  const _ToolRow({
    required this.pose,
    required this.lots,
    required this.direction,
    required super.children,
  });

  final CloudyBoxPose pose;
  final List<_Lot> lots;
  final TextDirection direction;

  @override
  RenderCloudyTools createRenderObject(BuildContext context) =>
      RenderCloudyTools(pose).._take(this);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyTools renderObject,
  ) => renderObject._take(this);
}

class _ToolParentData extends ContainerBoxParentData<RenderBox> {
  // The size it was laid out at, for the box, which may not ask it.
  Size size = Size.zero;

  // The room it has in the open box.
  double full = 0;

  // How much of it stays in the closed one.
  double share = 1;

  // The room it has now. It is laid out no narrower than a button, and what is
  // over is not seen.
  double room = double.infinity;
}

/// The row behind [CloudyTools].
class RenderCloudyTools extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _ToolParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _ToolParentData> {
  /// Constructs the row.
  RenderCloudyTools(this._pose);

  final CloudyBoxPose _pose;
  List<_Lot> _lots = const [];
  TextDirection _direction = TextDirection.ltr;

  void _take(_ToolRow row) {
    if (!identical(_lots, row.lots)) {
      if (attached) _ignore();
      _lots = row.lots;
      if (attached) _listen();
      markNeedsLayout();
    }
    if (_direction != row.direction) {
      _direction = row.direction;
      markNeedsLayout();
    }
  }

  void _listen() {
    for (final lot in _lots) {
      lot.moves.addListener(markNeedsLayout);
    }
  }

  void _ignore() {
    for (final lot in _lots) {
      lot.moves.removeListener(markNeedsLayout);
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _pose.tools.addListener(markNeedsLayout);
    _pose.toolsSeen.addListener(_look);
    _listen();
  }

  @override
  void detach() {
    _pose.tools.removeListener(markNeedsLayout);
    _pose.toolsSeen.removeListener(_look);
    _ignore();
    super.detach();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ToolParentData) {
      child.parentData = _ToolParentData();
    }
  }

  static const double _gap = CloudySpace.between;
  static const double _bare = CloudyControls.button;

  double _thereOf(int i) => _lots[i].place.value.clamp(0.0, 1.0);

  // The most each tool may take, so that all of them fit: the short ones keep
  // theirs and the long ones share what is left. One that is short by a little
  // keeps its own too, as long as the others can still be read: one name cut
  // says more than two.
  static List<double> _most(List<double> wide, double room) {
    final order = [for (var i = 0; i < wide.length; i++) i]
      ..sort((a, b) => wide[a].compareTo(wide[b]));
    final most = List<double>.filled(wide.length, double.infinity);
    var left = room;
    for (final (n, i) in order.indexed) {
      final rest = order.length - n - 1;
      final each = left / (rest + 1);
      if (wide[i] > each &&
          (rest == 0 || (left - wide[i]) / rest < cloudyLeastRead)) {
        for (final late in order.skip(n)) {
          most[late] = math.max(each, _bare);
        }
        return most;
      }
      left -= wide[i];
    }
    return most;
  }

  @override
  void performLayout() {
    final tools = getChildrenAsList();
    var gaps = -_gap;
    for (var i = 0; i < tools.length; i++) {
      gaps += _gap * _thereOf(i);
    }
    final wants = [
      for (final tool in tools) tool.getMaxIntrinsicWidth(double.infinity),
    ];
    // In a short row the drawings that only repeat a name leave it their room.
    var all = math.max(0, gaps).toDouble();
    for (final (i, want) in wants.indexed) {
      all += want * _thereOf(i);
    }
    final yields = [
      for (final lot in _lots)
        all > constraints.maxWidth && cloudyGivesWay(lot.tool),
    ];
    for (var i = 0; i < wants.length; i++) {
      if (yields[i]) wants[i] -= cloudyMarkRoom;
    }
    // One on its way asks for as much as it has come, and is itself no wider
    // than it will be.
    final most = _most([
      for (final (i, want) in wants.indexed) want * _thereOf(i),
    ], constraints.maxWidth - math.max(0, gaps));
    final ends = _most(
      wants,
      constraints.maxWidth - _gap * math.max(0, tools.length - 1),
    );
    final open = _pose.tools.value.clamp(0.0, 1.0);
    var tall = 0.0;
    for (final (i, tool) in tools.indexed) {
      final ceiling = _thereOf(i) < 1 ? math.min(most[i], ends[i]) : most[i];
      final full = wants[i] <= ceiling
          ? wants[i]
          : _lots[i].tool.mark == null ||
                yields[i] && ceiling >= cloudyLeastRead
          ? ceiling
          : cloudyToolWidth(ceiling);
      final stays = _lots[i].stays.value.clamp(0.0, 1.0);
      final wide = _mix(full, math.min(_bare, full), stays * (1 - open));
      tool.layout(
        BoxConstraints(
          // As wide as the first now, and its name cut for the second: only
          // where the row has no room for it, not while it becomes another.
          minWidth: wide,
          maxWidth: wants[i] <= ceiling && !yields[i]
              ? double.infinity
              : math.max(wide, full),
          maxHeight: constraints.maxHeight,
        ),
        parentUsesSize: true,
      );
      (tool.parentData! as _ToolParentData)
        ..size = tool.size
        ..full = full;
      tall = math.max(tall, tool.size.height);
    }
    size = constraints.constrain(Size(constraints.maxWidth, tall));
  }

  /// Puts the tools side by side, with [files] of a pile in the closed box, and
  /// answers how much of the closed row they take. The box calls it after every
  /// layout of its own: it moves the tools and changes none.
  double arrange({required double files}) {
    final open = _pose.tools.value;
    final rests = [
      for (final lot in _lots)
        lot.stays.value.clamp(0.0, 1.0) *
            (1 - files * (1 - lot.warns.value.clamp(0.0, 1.0))),
    ];
    // One that only the open box has comes and goes in its place there. With
    // one behind it that stays, it gives that its room as it goes, and shows no
    // more of itself than it has left: they never lie over each other.
    final last = rests.lastIndexWhere((rest) => rest > 0);
    var openAt = 0.0;
    var restAt = 0.0;
    var at = 0.0;
    for (final (i, tool) in getChildrenAsList().indexed) {
      final data = tool.parentData! as _ToolParentData;
      final rest = rests[i];
      final gives = i <= last;
      data
        ..share = rest
        ..room = gives
            ? _mix(rest * math.min(_bare, data.full), data.full, open)
            : data.size.width
        ..offset = Offset(switch (gives ? at : openAt) {
          final from when _direction == TextDirection.ltr => from,
          final from => size.width - from - data.size.width,
        }, (size.height - data.size.height) / 2);
      at += (data.room + _gap * _mix(rest, 1, open)) * _thereOf(i);
      openAt += (data.full + _gap) * _thereOf(i);
      restAt += (_bare + _gap) * rest * _thereOf(i);
    }
    _piled = files > 0;
    _look();
    return restAt;
  }

  // Whether a pile of files stands before the tools.
  bool _piled = false;

  /// Where the words over the row end, from the top of this. The box says it
  /// after every layout of its own.
  double wordsFoot = 0;

  // How far a tool has opened. One that stays in the closed box is out already,
  // and only widens.
  double _outOf(int i, RenderBox tool) => _mix(
    CloudyBoxWay.out(_pose.way.value, i),
    1,
    (tool.parentData! as _ToolParentData).share,
  );

  // The narrowest a tool shows: as round as its corners make it.
  static const double _least = 2 * CloudyRadii.nested;

  // What of the tool at [i] can be seen; null for all of it. On its way it
  // comes out from under the words, but is never cut so low that its drawing or
  // its name is.
  Rect? _partOf(int i, RenderBox tool) {
    final data = tool.parentData! as _ToolParentData;
    final Size(:width, :height) = data.size;
    final top = _pose.toolsSeen.value == 0
        ? 0.0
        : clampDouble(wordsFoot, 0, math.max(0, (height - _bare / 2) / 2));
    final whole = math.min(data.room, width);
    final wide = _mix(math.min(_least, whole), whole, _outOf(i, tool));
    if (top == 0 && width - wide < precisionErrorTolerance) return null;
    return _direction == TextDirection.ltr
        ? Rect.fromLTRB(0, top, wide, height)
        : Rect.fromLTRB(width - wide, top, width, height);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    var tall = 0.0;
    for (var tool = firstChild; tool != null; tool = childAfter(tool)) {
      tall = math.max(tall, tool.getDryLayout(const BoxConstraints()).height);
    }
    return constraints.constrain(Size(constraints.maxWidth, tall));
  }

  // How strongly a tool shows: whole in the open box, in the closed one if it
  // stays, once the room for it is there, and not beside a voice.
  double _shareOf(int i, RenderBox tool) =>
      (1 - _pose.voiceSeen.value * 1.8).clamp(0.0, 1.0) *
      _mix(
        ((tool.parentData! as _ToolParentData).share * 2 - 1).clamp(0.0, 1.0),
        1,
        math.min(_pose.toolsSeen.value, 4 * _outOf(i, tool)),
      );

  bool _live(int i) {
    final lot = _lots[i];
    return lot.here &&
        _pose.voiceSeen.goal == 0 &&
        (_pose.opens || (lot.tool.atRest && (!_piled || lot.tool.warns)));
  }

  // The tools a screen reader finds. They change only together with the mark
  // that has the tree read again.
  List<RenderBox> _spoken = const [];

  void _look() {
    markNeedsPaint();
    final live = [
      for (final (i, tool) in getChildrenAsList().indexed)
        if (_live(i)) tool,
    ];
    if (listEquals(live, _spoken)) return;
    _spoken = live;
    markNeedsSemanticsUpdate();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final (i, tool) in getChildrenAsList().indexed) {
      final at = offset + (tool.parentData! as _ToolParentData).offset;
      final alpha = (_shareOf(i, tool) * 255).round();
      final part = _partOf(i, tool);
      if (alpha == 0 || (part?.isEmpty ?? false)) continue;
      void whole(PaintingContext context, Offset offset) =>
          context.paintChild(tool, offset);
      void draw(PaintingContext context, Offset offset) {
        if (part == null) return whole(context, offset);
        context.pushClipRRect(
          true,
          offset,
          part,
          CloudyRadii.allNested.toRRect(part),
          whole,
        );
      }

      if (alpha == 255) {
        draw(context, at);
      } else {
        context.pushOpacity(at, alpha, draw);
      }
    }
  }

  @override
  bool hitTestSelf(Offset position) => false;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final (i, tool) in getChildrenAsList().indexed) {
      // On the way open the words still lie over the place of some, and a
      // second tap on them is no press on what comes there.
      if (!_live(i) || _shareOf(i, tool) < 0.5) continue;
      final at = (tool.parentData! as _ToolParentData).offset;
      if (!(_partOf(i, tool)?.contains(position - at) ?? true)) continue;
      final hit = result.addWithPaintOffset(
        offset: at,
        position: position,
        hitTest: (result, at) => tool.hitTest(result, position: at),
      );
      if (hit) return true;
    }
    return false;
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    for (final tool in getChildrenAsList()) {
      if (_spoken.contains(tool)) visitor(tool);
    }
  }
}
