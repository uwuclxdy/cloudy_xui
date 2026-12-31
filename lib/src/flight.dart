// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyFlight: something leaves one place of a page and lands in another.
// What flies is the thing itself as it stands in the place it is going to: the
// place keeps its room and its boxes, and the air over the page paints them on
// their way. So nothing is built or laid out twice, and nothing changes in the
// frame it lands. What it wore where it came from (the bare words in the box, a
// file's cross) goes with it for the first moment and fades. Only the words of
// a message that is narrower than the box are set once more, at both widths,
// see flight_lines.dart, and a message that goes back into the typing box flies
// as a picture, because it is no longer there to be painted.
//
// The way is one curve on one clock: fast at first, with a long soft arrival,
// and sideways ahead of the way up by a fixed bend, so neither ever goes back.
// It closes the distance to the place, wherever that goes meanwhile: a chat
// that rises, sinks with the keyboard or is dragged takes what flies along, so
// it never passes over what stands before its place. A page that opens under a
// message is the clock itself: it takes the message up as its place comes by.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;
import 'dart:ui' as ui show Image;

import 'package:cloudy_xui/src/exact_signs.dart' show cloudyUndrawn;
import 'package:cloudy_xui/src/fade.dart';
import 'package:cloudy_xui/src/flight_back.dart';
import 'package:cloudy_xui/src/flight_lines.dart';
import 'package:cloudy_xui/src/foundations.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/opening.dart'
    show CloudyOpening, cloudyOpeningOf;
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// The air over a page: what is sent flies through it from the typing box to
/// its place in the chat, and a refused message flies back.
///
/// The two sides agree on an id and nothing else. Wrap the page, wrap whatever
/// can fly in a [CloudyFlightPlace], and hand the id to
/// `CloudyComposerController.take`:
///
/// ```dart
/// CloudyFlight(
///   child: CloudyScreen(
///     body: (context, padding) => ListView(
///       children: [
///         for (final m in messages)
///           CloudyFlightPlace(id: m.id, child: CloudyMessage(text: m.text)),
///       ],
///     ),
///     foot: CloudyComposer(
///       controller: box,
///       onSend: () => send(box.take(id: nextId)),
///     ),
///   ),
/// )
/// ```
///
/// Leave it out and a message just comes, as it does under reduced motion. To
/// let one fly into a page that opens at the same moment, put this over the
/// `Navigator`.
class CloudyFlight extends StatefulWidget {
  /// The air over [child].
  const CloudyFlight({required this.child, super.key});

  /// The page.
  final Widget child;

  /// Lets the thing [id], drawn by the widget at [from] now, take off: it lands
  /// in the next [CloudyFlightPlace] of that id to join the page. Answers
  /// whether it did. For a sender that is no `CloudyComposer`.
  static bool launch(BuildContext from, Object id) {
    final box = from.findRenderObject();
    final air = CloudyFlightState.around(from);
    if (air == null || box is! RenderBox || !box.hasSize) return false;
    return air.leave(
      id,
      MatrixUtils.transformRect(
        box.getTransformTo(null),
        Offset.zero & box.size,
      ),
    );
  }

  @override
  State<CloudyFlight> createState() => CloudyFlightState();
}

/// One thing on its way.
class _Flyer {
  _Flyer(
    this.id,
    TickerProvider vsync, {
    required this.start,
    this.home = false,
    this.speed,
  }) : up = CloudyGlide(
         vsync: vsync,
         // The chat closes over what leaves it on this one: with a slower one
         // it would run over what goes home.
         spring: home ? CloudyMotion.travel : CloudyMotion.follows,
       ),
       _turns = home
           ? CloudyGlide(vsync: vsync, spring: CloudyMotion.follows)
           : null;

  final Object id;

  /// Whether it goes back into the typing box.
  final bool home;

  /// How fast it sets out, in whole ways a second. One that is turned round
  /// goes on for a moment, which is less than 0. Null for one that stood.
  final double? speed;

  /// Where it was drawn, on the screen: its words' first line with [words],
  /// else its face.
  final Rect start;

  /// The words as the typing box showed them, and which part of them it showed.
  /// They are drawn while there is no place yet, and until the message's own
  /// ground has come up round them.
  TextPainter? bare;
  Rect bareWindow = Rect.zero;

  /// What they lay on there. They take it along round them for as long, or they
  /// would lie over whatever the box uncovers as it goes on without them.
  Color? bareGround;

  /// How wide the longest line of them is, once it was asked.
  double? bareWide;

  /// The typing box it leaves or goes home to.
  RenderBox? get box => switch (_box) {
    final box? when box.attached && box.hasSize => box,
    _ => null,
  };
  RenderBox? _box;

  // Where the lower edge of that stood on the screen, and whether this has set
  // out since.
  double? _boxFoot;
  bool _isOut = false;

  static double _footOf(RenderBox box) => MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  ).bottom;

  /// How far a keyboard has carried that box on since.
  double get carried => switch ((box, _boxFoot)) {
    (final box?, final was?) => _footOf(box) - was,
    _ => 0,
  };

  /// The same, before this sets out.
  double get ridden => _isOut ? 0 : carried;

  /// Notes that [box].
  void leaves(RenderBox? box) {
    _box = box;
    _boxFoot = box == null ? null : _footOf(box);
  }

  /// It sets out, from where it is [off] its place.
  Offset setsOut(Offset off) {
    _isOut = true;
    // The box showed a later part of a long text: that begins far over it.
    if (bareWindow.top > (bare?.preferredLineHeight ?? 0) / 2) {
      chat?.setsOutOver();
      _byEnd = chat == null ? null : lines;
    }
    return this.off = off - Offset(0, evens / math.max(0.02, 1 - gone));
  }

  // The lines of a long text, of which its last ones are what is seen.
  CloudyLinesAnew? _byEnd;

  /// How far up those last lines go for what the text loses in height as its
  /// lines break anew, or down for what it gets: they have one even way.
  double get evens => switch (_byEnd) {
    final lines? => lines.more(0).dy * (1 - gone) - lines.more(share).dy,
    null => 0,
  };

  /// How far it was from its place when it set out for it; null before that.
  Offset? off;

  /// Where it was drawn last, in the air.
  Offset? last;

  /// How far it is on its way: by its own glide, or by [taken] with a page that
  /// opens under it and takes it up as its place comes by.
  double get gone => taken ?? (up.value - late) / (1 - late);
  double? taken;

  /// How far its glide had come while a chat between people still brought its
  /// place up from below the typing box: until then it lies in that.
  double late = 0;

  /// The chat it goes to, over the box it leaves; null for any other place. A
  /// page that opens under it has a box of its own.
  CloudyFlightChat? get chat {
    final to = this.to;
    return to == null || (to.page()?.flying ?? false) ? null : to.chat;
  }

  /// Whether it goes to such a chat between people.
  bool get landsOnBox => chat?.landsOnBox ?? false;

  /// Whether it waits for that.
  bool get waits => landsOnBox && !to!.stands;

  /// Runs in every frame of that.
  VoidCallback? onWaits;

  /// How high it goes then.
  double way = 0;

  /// Whether that page closes again under it.
  bool left = false;

  /// How far it is sideways. That leads and has no clock of its own: one way
  /// has one curve, however fast it is gone.
  double get across => 1 - math.pow(math.max(0, 1 - gone), _bend).toDouble();
  static const double _bend = 1.8;

  /// What it says, where words fly: they keep their place from the first frame
  /// on, whatever is drawn round them.
  String? words;

  /// Its words on their way from the lines they had to the ones they get; null
  /// where those break alike.
  CloudyLinesAnew? lines;

  /// Whether it was asked how they break.
  bool read = false;

  /// How far they are on that way: it begins once the words are the message's
  /// own, and is over before the last soft bit up.
  double get share => ((gone - 0.22) / 0.73).clamp(0.0, 1.0);

  /// What left with it, itself with them: files that stood side by side and go
  /// to places over each other, or the other way round.
  List<_Flyer> mates = const [];

  /// How far it stood over what follows the chat when it left for home.
  double? over;

  /// How far it was on its way home when the box was closed again.
  double? shutAt;

  /// How far, once it was, a message has given way to the words of the box:
  /// those stand between the buttons of the one row and are cut there.
  double get givesWay {
    final shut = shutAt;
    if (shut == null || back == null) return 0;
    final from = math.max(shut, 0.6);
    return ((up.value - from) / (0.98 - from)).clamp(0.0, 1.0);
  }

  /// The place it left, which draws nothing from then on.
  RenderCloudyFlightPlace? from;

  /// The place it goes to.
  RenderCloudyFlightPlace? to;

  /// How strong a file stood where it came from.
  double stood = 1;

  /// A message that goes home, whose own words are not there any more.
  CloudyWordsBack? back;

  /// The same for one that is an app's own widget: what it looked like, and
  /// where in it the words began.
  ui.Image? picture;
  Offset pictureStart = Offset.zero;
  double pictureScale = 1;

  /// Whether it comes to the message [id]: as the words of that, or as a file
  /// of one that has no words.
  bool isOf(Object? id) {
    if (this.id == id) return true;
    final message = to?.around;
    return message != null && message._flyer == null && message.id == id;
  }

  /// How much of the page it flies to shows: it goes with a page that is
  /// closed under it, or it would stay in the air over the one below.
  double shows = 1;

  /// How many more frames it waits for a place.
  int patience = 6;

  final CloudyGlide up;

  /// How far a message that goes home has turned into the words of the box: as
  /// slowly as the box opens for them.
  CloudyGlide get turns => _turns ?? up;
  final CloudyGlide? _turns;

  /// Whether nothing of it moves any more that shows.
  bool get landed =>
      !up.moving &&
      turns.value >= CloudyWordsBack.turned &&
      (taken ?? 1) > 0.999;

  void dispose() {
    up.dispose();
    _turns?.dispose();
    picture?.dispose();
    back?.dispose();
    bare?.dispose();
    lines?.dispose();
  }
}

/// The air. Internal: the typing box starts its flights here.
class CloudyFlightState extends State<CloudyFlight>
    with TickerProviderStateMixin {
  final GlobalKey _air = GlobalKey(debugLabel: 'CloudyFlight air');
  final List<_Flyer> _flyers = [];
  final Map<Object, Set<RenderCloudyFlightPlace>> _places = {};

  // What rides under something that flies.
  final Set<_RenderTail> _tails = {};

  void _ride() {
    for (final tail in _tails) {
      tail.markNeedsPaint();
    }
  }

  /// The air around [context], where things may fly; null under reduced motion
  /// and with no [CloudyFlight] above.
  static CloudyFlightState? around(BuildContext context) {
    final air = context.findAncestorStateOfType<CloudyFlightState>();
    return air == null || cloudyReduceMotion(context) ? null : air;
  }

  _RenderAir? get _box =>
      _air.currentContext?.findRenderObject() as _RenderAir?;

  /// The thing [id] leaves [start] on the screen, or its [words] do, whose
  /// first line stood there. [bare] draws them as they looked, of which
  /// [window] was in sight, on a [ground]; the air frees it. [box] is the
  /// typing box it leaves, which hears by [onWaits] that they lie in it yet.
  bool leave(
    Object id,
    Rect start, {
    String? words,
    TextPainter? bare,
    Rect window = Rect.zero,
    Color? ground,
    RenderBox? box,
    VoidCallback? onWaits,
  }) {
    if (_box == null) {
      bare?.dispose();
      return false;
    }
    _add(
      _Flyer(id, this, start: start)
        ..words = words
        ..bare = bare
        ..bareWindow = window
        ..bareGround = ground
        ..onWaits = onWaits
        ..leaves(box),
    );
    return true;
  }

  /// What the places under [node] show leaves them together: the files of the
  /// typing [box] or of a message.
  void leavePlaces(RenderObject? node, {RenderBox? box}) =>
      _leavePlaces(node, typing: box);

  void _leavePlaces(
    RenderObject? node, {
    RenderBox? typing,
    bool home = false,
    double? speed,
  }) {
    final mates = <_Flyer>[];
    cloudyVisitPlaces(node, (place) {
      final box = _box;
      if (box == null || !place.attached || !place.hasSize) return;
      final coming = place._flyer;
      final start = coming == null
          ? place.toScreen(place.face)
          : box.faceOnScreen(coming);
      final flyer =
          _Flyer(place.id, this, start: start, home: home, speed: speed)
            ..from = place
            ..leaves(typing)
            ..mates = mates
            ..stood = coming == null
                ? place.strengthAround
                : box.strengthOf(coming);
      mates.add(flyer);
      _add(flyer);
      place.markNeedsPaint();
    });
  }

  /// The message [id], which said [words], leaves the page for the field of the
  /// [typing] box, [into], which lies on [ground]. Answers whether it was there
  /// to be seen.
  bool goBack(
    Object id,
    String words, {
    required RenderCloudyFlightPlace into,
    required Color ground,
    required RenderBox? typing,
  }) {
    final box = _box;
    final place = _places[id]?.where((p) => p.painted).firstOrNull;
    if (box == null || place == null) return false;
    // Refused before it had landed, it turns round where it is.
    final coming = place._flyer;
    final line = place.lineOf(words) ?? Offset.zero & place.size;
    final start = coming == null
        ? place.toScreen(line)
        : line.shift(box.onScreen(coming).topLeft);
    final speed = coming == null ? null : box.turned(coming, start, into);
    // Its files go by themselves.
    _leavePlaces(place.child, typing: typing, home: true, speed: speed);
    if (words.isEmpty) return true;
    final flyer = _Flyer(id, this, start: start, home: true, speed: speed)
      ..words = words
      ..from = place
      ..leaves(typing);
    if (place.look case final look?) {
      flyer.back = CloudyWordsBack(
        look,
        palette: CloudyTokens.of(context).palette,
        box: ground,
        strength: place.strength,
        dressed: coming == null ? 1 : box.wornBy(coming),
        anew: coming?.lines == null ? 1 : coming!.share,
      );
    } else {
      final ratio = math.min(
        MediaQuery.devicePixelRatioOf(context),
        _mostPixels / place.size.longestSide,
      );
      flyer
        ..picture = place.photograph(ratio)
        ..pictureScale = 1 / ratio
        ..pictureStart = line.topLeft;
    }
    _add(flyer);
    place.markNeedsPaint();
    return true;
  }

  // The longest edge every device can hold a picture of.
  static const double _mostPixels = 4096;

  void _add(_Flyer flyer) {
    // The same thing again before it landed: the newer flight counts.
    _flyers.where((f) => f.id == flyer.id).toList().forEach(_end);
    _flyers.add(flyer);
    flyer.up.addListener(_moved);
    flyer._turns?.addListener(_moved);
    // It is drawn here from this frame on, with or without a place to go to.
    _box?.markNeedsPaint();
    _wait();
  }

  bool _waiting = false;

  // A message may join the page a few frames after it was sent; one that does
  // not come is forgotten.
  void _wait() {
    if (_waiting) return;
    _waiting = true;
    SchedulerBinding.instance
      ..scheduleFrame()
      ..addPostFrameCallback((_) {
        _waiting = false;
        if (!mounted) return;
        for (final flyer in _flyers.where((f) => f.to == null).toList()) {
          if (flyer.patience-- == 0) _end(flyer);
        }
        if (_flyers.any((f) => f.to == null)) _wait();
        // The page that took one up can take longer than its glide.
        if (_flyers.any((f) => f.to != null && !f.up.moving)) _moved();
      });
  }

  void _join(RenderCloudyFlightPlace place) {
    (_places[place.id] ??= {}).add(place);
    for (final flyer in _flyers) {
      if (flyer.id != place.id || identical(flyer.from, place)) continue;
      if (flyer.to != null) continue;
      // A row built anew on the way takes over from where it was drawn last.
      if (flyer.off == null) {
        flyer
          ..up.go(
            context,
            1,
            speed:
                flyer.speed ?? (flyer.home ? null : CloudyMotion.followsSpeed),
          )
          .._turns?.go(context, 1);
      } else {
        flyer.off = null;
      }
      flyer.to = place;
      place
        .._flyer = flyer
        .._tell()
        ..markNeedsPaint();
    }
  }

  void _leave(RenderCloudyFlightPlace place, Object id) {
    final places = _places[id];
    places?.remove(place);
    if (places?.isEmpty ?? false) _places.remove(id);
    final flyer = place._flyer;
    place._flyer = null;
    if (flyer == null) return;
    // A row that is built anew under its thing's id takes over; without one
    // the flight ends in the next frame.
    flyer
      ..to = null
      ..patience = 1;
    _wait();
  }

  void _moved() {
    _box?.markNeedsPaint();
    _ride();
    for (final flyer in _flyers.toList()) {
      if (flyer.picture != null || flyer.shutAt != null) {
        flyer.to?.markNeedsPaint();
      }
      if (flyer.lines != null || flyer.landsOnBox) flyer.to?._setAnew();
      final to = flyer.to;
      if (to == null) continue;
      if (flyer.waits && flyer.up.moving) {
        flyer
          ..late = math.min(flyer.up.value, _latest)
          ..onWaits?.call();
      }
      // Somebody writes in the box already: the words are theirs again.
      final taken = flyer.home && flyer.words != null && !to.says(flyer.words!);
      if (taken || flyer.landed) {
        _end(flyer);
      } else if (!flyer.up.moving && !flyer.turns.moving) {
        _wait();
      }
    }
  }

  // What sets out later than this has hardly any glide left to land on.
  static const double _latest = 0.97;

  void _end(_Flyer flyer) {
    if (!_flyers.remove(flyer)) return;
    if (identical(flyer.to?._flyer, flyer)) {
      flyer.to!
        .._flyer = null
        .._tell()
        .._setAnew()
        ..markNeedsPaint();
    }
    if (flyer.to == null) {
      // The place it had is gone, and the message round that is not known.
      for (final place in [for (final same in _places.values) ...same]) {
        place._tell();
      }
    }
    if (flyer.from case final from? when from.attached) from.markNeedsPaint();
    _ride();
    _box?.markNeedsPaint();
    // Its glides may be telling this very listener.
    SchedulerBinding.instance.addPostFrameCallback((_) => flyer.dispose());
  }

  /// Whether [place] has given what it shows to the air.
  bool _gave(RenderCloudyFlightPlace place) =>
      _flyers.any((f) => identical(f.from, place));

  @override
  void dispose() {
    for (final flyer in _flyers) {
      flyer.dispose();
    }
    _flyers.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Air(
    key: _air,
    state: this,
    child: RepaintBoundary(
      child: _AirScope(state: this, child: widget.child),
    ),
  );
}

class _AirScope extends InheritedWidget {
  const _AirScope({required this.state, required super.child});

  final CloudyFlightState state;

  @override
  bool updateShouldNotify(_AirScope oldWidget) =>
      !identical(state, oldWidget.state);
}

class _Air extends SingleChildRenderObjectWidget {
  const _Air({required this.state, required super.child, super.key});

  final CloudyFlightState state;

  @override
  _RenderAir createRenderObject(BuildContext context) =>
      _RenderAir(state, Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, _RenderAir renderObject) =>
      renderObject.direction = Directionality.of(context);
}

class _RenderAir extends RenderProxyBox {
  _RenderAir(this._state, this.direction);

  final CloudyFlightState _state;

  /// Which side words begin at; read in a flight's frames only.
  TextDirection direction;

  @override
  bool get isRepaintBoundary => true;

  Offset _corner(Rect rect) =>
      direction == TextDirection.ltr ? rect.topLeft : rect.topRight;

  // Over the last of its way the picture of a message that goes back gives way
  // to the words in the box: they come up under it, and then its ground goes.
  // Several lines break elsewhere in the box than they did in the message:
  // those go first.
  static const double _parting = 14;

  /// How much of a picture is left, and how much of the words under it is
  /// there.
  ({double picture, double words}) shares(_Flyer flyer) {
    final to = flyer.to!;
    final (:way, :goal, corner: _, scale: _) = _pose(flyer, to);
    final far = (way - goal).distance;
    final parting = math.max(1, math.min(_parting, flyer.off!.distance / 2));
    final goes = far / parting;
    final several = switch (to._textOf(flyer.words!)) {
      RenderEditable(:final preferredLineHeight) =>
        flyer.start.height > 1.5 * preferredLineHeight,
      _ => false,
    };
    return (
      picture: (several ? goes - 1 : goes).clamp(0.0, 1.0),
      words: (several ? 1 - goes : 2 - goes).clamp(0.0, 1.0),
    );
  }

  // Where what flies to [to] begins there, where that stands in the air, where
  // it is now and how large.
  ({Offset corner, Offset goal, Offset way, double scale}) _pose(
    _Flyer flyer,
    RenderCloudyFlightPlace to,
  ) {
    final (:corner, :goal, :way, :scale) = _alone(flyer, to);
    return (
      corner: corner,
      goal: goal,
      way: flyer.home
          // Never past its place: there is room for it there.
          ? Offset(
              way.dx,
              math.max(way.dy, math.min(way.dy + _pushed, goal.dy)),
            )
          : way,
      scale: scale,
    );
  }

  // How far down the chat pushes what goes home ahead of it: that closes over
  // the room of what has left it, sometimes sooner than that is out of there.
  double get _pushed {
    RenderBox? tail;
    for (final one in _state._tails) {
      if (one.attached && one.hasSize) tail = one;
    }
    if (tail == null) return 0;
    final edge = globalToLocal(tail.localToGlobal(Offset.zero)).dy;
    var push = 0.0;
    for (final flyer in _state._flyers) {
      final to = flyer.to;
      if (!flyer.home || to == null || !to.stands) continue;
      final at = _alone(flyer, to).way.dy;
      final top = flyer.words == null ? at : at - CloudySpace.inset;
      final over = flyer.over ??= edge - top;
      final left = 1 - (flyer.up.value / _outOfChat).clamp(0.0, 1.0);
      push = math.max(push, edge - over * left * left - top);
    }
    return push;
  }

  // The share of its way over which what goes home leaves the chat.
  static const double _outOfChat = 0.5;

  ({Offset corner, Offset goal, Offset way, double scale}) _alone(
    _Flyer flyer,
    RenderCloudyFlightPlace to,
  ) {
    final words = flyer.words;
    if (!flyer.read) {
      flyer.read = true;
      if (words != null && !flyer.home) {
        flyer.lines = to.linesAnew(flyer.start.width);
      }
    }
    final line = words == null ? null : to.lineOf(words);
    final face = line ?? to.face;
    final corner = _corner(face);
    final goal = _goalOf(flyer, to, corner);
    if (!flyer.home) _takeUp(flyer, to, corner, goal);
    // The words of a message that gets narrower or wider go with its edge.
    final across = switch (flyer.back) {
      final back? =>
        back.aside(flyer.turns.value, to.field(words!)) ?? 1 - flyer.across,
      null => 1 - (flyer.lines?.edge(flyer.share) ?? flyer.across),
    };
    final up = 1 - flyer.gone;
    final near = goal + _parted(flyer, goal);
    final off =
        flyer.off ??
        flyer.setsOut(switch (flyer.last) {
          null => globalToLocal(_corner(flyer.start)) - goal,
          final last => Offset(
            across.abs() < 0.02 ? 0 : (last.dx - near.dx) / across,
            up.abs() < 0.02 ? 0 : (last.dy + _ridden(flyer) - near.dy) / up,
          ),
        });
    // Words keep their size; a file grows from the size it left with.
    final from = words != null || face.height == 0
        ? 1.0
        : flyer.start.height / face.height;
    return (
      scale: 1 - (1 - from) * up.clamp(0.0, 1.0),
      corner: corner,
      goal: goal,
      way: _overBox(
        flyer,
        goal,
        near + Offset(off.dx * across, off.dy * up + flyer.evens),
      ),
    );
  }

  // On its way up to its place at the top of a chat it is not lower than it
  // would lie in the typing box by now, however fast a keyboard takes that up.
  Offset _overBox(_Flyer flyer, Offset goal, Offset at) {
    if (flyer.chat == null || flyer.landsOnBox) return at;
    final carried = flyer.carried;
    if (carried > -0.5) return at;
    final there = globalToLocal(_corner(flyer.start)).dy + carried;
    return Offset(at.dx, math.min(at.dy, math.max(there, goal.dy)));
  }

  // How far [flyer] has gone with the typing box before it sets out for the
  // chat on that box: on a keyboard that moves, all three stay one, and it is
  // seen neither under the box nor over the message before it. To the top of a
  // chat it does not go down with the box first.
  double _ridden(_Flyer flyer) => switch (flyer) {
    _Flyer(chat: null) => 0,
    _Flyer(landsOnBox: true, :final ridden) => ridden,
    _Flyer(:final ridden) => math.min(0, ridden),
  };

  // How much lower its place will be once that box has got lower by the lines
  // and the files that left it: it heads for there, or it would go down first.
  double _lowers(_Flyer flyer, RenderCloudyFlightPlace to) =>
      switch ((flyer.box, to.chat)) {
        (CloudyFlightBox(:final sinks), CloudyFlightChat(:final lowers))
            when flyer.landsOnBox =>
          lowers(sinks),
        _ => 0,
      };

  // A page that opens under a message rises from below it: it waits where it is
  // until its place has come by, and goes up with that. So the head of the page
  // is past it at once, and it never goes down first.
  void _takeUp(
    _Flyer flyer,
    RenderCloudyFlightPlace to,
    Offset corner,
    Offset goal,
  ) {
    final before = flyer.taken;
    final yet =
        MatrixUtils.transformPoint(to.getTransformTo(this), corner).dy -
        goal.dy;
    if (flyer.off == null && before == null) {
      final way = globalToLocal(_corner(flyer.start)).dy - goal.dy;
      if (yet < 1 || way < _soft) return;
      flyer
        ..taken = 0
        ..way = way;
      return;
    }
    if (before == null || flyer.left) return;
    final way = flyer.way;
    final share = (0.5 + 0.5 * (way - yet) / _soft).clamp(0.0, 1.0);
    final left = way + (yet - way) * share - _soft * share * (1 - share);
    // A page that is closed again, or that a finger holds, takes it nowhere
    // back.
    flyer.taken = math.max(before, (1 - left / way).clamp(0.0, 1.0));
  }

  // Over this much of the way the page takes hold of it. With less than that to
  // go it does not wait.
  static const double _soft = 60;

  // Where [corner] of [to] is to stand, once the page it lies in is open. The
  // typing box opens for what goes home to it and moves its parts aside
  // meanwhile: what flies heads for where they will be, or it would swing out
  // after them.
  Offset _goalOf(_Flyer flyer, RenderCloudyFlightPlace to, Offset corner) {
    Offset place() =>
        MatrixUtils.transformPoint(to.getTransformTo(this), corner);
    final page = to.page();
    final leaves = page != null && !page.route.isActive;
    if (leaves && !flyer.left) {
      // From where it is it goes along with a page that closes.
      flyer
        ..left = true
        ..off = null;
    }
    final goal = page == null || leaves ? place() : page.atRest(place);
    if (!flyer.home) return goal + Offset(0, _lowers(flyer, to));
    var yet = Offset.zero;
    var opens = true;
    RenderObject node = to;
    var at = corner;
    while (node.parent != null && !identical(node.parent, this)) {
      final parent = node.parent!;
      if (parent case final CloudyFlightHaven haven) {
        yet += haven.offOf(node, at);
        opens = opens && haven.opens;
      }
      final step = Matrix4.identity();
      parent.applyPaintTransform(node, step);
      at = MatrixUtils.transformPoint(step, at);
      node = parent;
    }
    // Closed again meanwhile, they come back toward it.
    final way = flyer.up.value;
    if (!opens) flyer.shutAt ??= math.min(way, 0.9);
    if (flyer.shutAt case final shut?) {
      yet *= ((1 - way) / (1 - shut)).clamp(0.0, 1.0);
    }
    return goal - yet;
  }

  // How much farther off [flyer], which goes to [goal], is for the ones it left
  // with. They go as one, and among them first the way along which they come to
  // stand apart, then the one along which they no longer do: files side by side
  // that end up over each other never lie on each other between.
  Offset _parted(_Flyer flyer, Offset goal) {
    final lead = flyer.mates.lastOrNull;
    if (lead == null || identical(lead, flyer)) return Offset.zero;
    final to = lead.to;
    if (to == null || !to.stands) return Offset.zero;
    final end = goal - _goalOf(lead, to, _corner(to.face));
    final start = _corner(flyer.start) - _corner(lead.start);
    final up = flyer.gone;
    final first = 1 - flyer.across;
    final then = math.max(
      1 - Curves.easeInOut.transform(((up - 0.5) / 0.5).clamp(0, 1)),
      1 - _clear(flyer),
    );
    double part(double start, double end, double now) =>
        (start - end) * ((end.abs() > start.abs() ? first : then) - now);
    return Offset(
      part(start.dx, end.dx, first),
      part(start.dy, end.dy, 1 - up),
    );
  }

  // How far files that go home into a row stand clear of each other sideways:
  // the box spreads them out of a pile, however far they are.
  double _clear(_Flyer flyer) {
    if (!flyer.home) return 1;
    var clear = 1.0;
    final mates = flyer.mates;
    for (var i = 1; i < mates.length; i++) {
      final (one, next) = (mates[i - 1], mates[i]);
      final (from, to) = (one.to, next.to);
      if (from == null || to == null || !from.stands || !to.stands) return 0;
      final end =
          (_goalOf(next, to, _corner(to.face)) -
                  _goalOf(one, from, _corner(from.face)))
              .dx;
      final start = _corner(next.start).dx - _corner(one.start).dx;
      final now = start + (end - start) * one.across;
      final apart = direction == TextDirection.ltr ? now : -now;
      clear = math.min(
        clear,
        ((apart - from.face.width) / CloudySpace.nested).clamp(0.0, 1.0),
      );
    }
    return clear;
  }

  /// How fast a thing that is on its way to the chat as [coming] and turns
  /// round at [start] sets out for [into]: it goes on for a moment first.
  double turned(_Flyer coming, Rect start, RenderCloudyFlightPlace into) {
    final came = coming.off;
    if (came == null || coming.taken != null) return 0;
    final off =
        (_corner(start) - into.localToGlobal(_corner(Offset.zero & into.size)))
            .dy;
    return off.abs() < _near
        ? 0
        : (came.dy * coming.up.speed / off).clamp(-_mostSpeed, _mostSpeed);
  }

  // Closer than this a speed says nothing, and faster than this one would shoot
  // out of the page.
  static const double _near = 24;
  static const double _mostSpeed = 6;

  /// How much of what it wears in its place [flyer] has put on.
  double wornBy(_Flyer flyer) {
    final dressed = flyer.lines == null ? _dressed : _dressedForLines;
    return (flyer.across / dressed).clamp(0.0, 1.0);
  }

  /// How strong a file stands on its way: one that leaves a faded message goes
  /// over into what it is where it lands.
  double strengthOf(_Flyer flyer) {
    if (flyer.words != null) return 1;
    final to = flyer.to;
    final stands = to == null ? flyer.stood : to.strengthAround;
    final way = (flyer.gone / _pales).clamp(0.0, 1.0);
    return flyer.stood + (stands - flyer.stood) * way;
  }

  static const double _pales = 0.6;

  // Where the lines of [field] will end, whose first one goes to [goal].
  double _footOf(_Flyer flyer, Offset goal, RenderEditable? field) =>
      field == null || flyer.shutAt != null
      ? double.infinity
      : goal.dy + field.offset.pixels + field.size.height;

  /// Where [flyer] is drawn now, all of it, on the screen.
  Rect drawnAt(_Flyer flyer) {
    final to = flyer.to;
    if (to == null || !to.stands) return flyer.start;
    final pose = _pose(flyer, to);
    final corner = localToGlobal(pose.way);
    if (flyer.back case final back?) {
      final field = to.field(flyer.words!);
      return back.groundAt(
        corner,
        flyer.turns.value,
        field,
        foot: _footOf(flyer, pose.goal, field) + corner.dy - pose.way.dy,
      );
    }
    if (flyer.picture case final picture?) {
      return corner - _pictureCorner(flyer) &
          Size(picture.width * 1.0, picture.height * 1.0) * flyer.pictureScale;
    }
    return onScreen(flyer);
  }

  /// How far [flyer] is from its place now.
  Offset offWay(_Flyer flyer) {
    final to = flyer.to!;
    final (:corner, goal: _, :way, scale: _) = _pose(flyer, to);
    return way - MatrixUtils.transformPoint(to.getTransformTo(this), corner);
  }

  /// The rectangle [flyer] is drawn in now, on the screen.
  Rect onScreen(_Flyer flyer) {
    final to = flyer.to!;
    final (:corner, goal: _, :way, :scale) = _pose(flyer, to);
    return localToGlobal(way - corner * scale) & to.size * scale;
  }

  /// [onScreen], of its face alone.
  Rect faceOnScreen(_Flyer flyer) {
    final to = flyer.to!;
    final whole = onScreen(flyer);
    final scale = to.size.width == 0 ? 1.0 : whole.width / to.size.width;
    return whole.topLeft + to.face.topLeft * scale & to.face.size * scale;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    for (final flyer in _state._flyers) {
      final shows = flyer.shows = flyer.to?.pageShows() ?? flyer.shows;
      if (shows == 0) continue;
      void draw(PaintingContext context, Offset offset) => shows == 1
          ? _paintFlyer(context, offset, flyer)
          : context.pushOpacity(
              offset,
              (shows * 255).round(),
              (context, offset) => _paintFlyer(context, offset, flyer),
            );
      final arrow = _arrowOver(flyer);
      if (arrow == null) {
        draw(context, offset);
      } else {
        context.pushClipPath(
          true,
          offset,
          Offset.zero & size,
          Path()
            ..fillType = PathFillType.evenOdd
            ..addRect(Offset.zero & size)
            ..addRRect(CloudyRadii.allNested.toRRect(arrow)),
          draw,
        );
      }
    }
  }

  // The arrow of a typing box that has it beside its words: what leaves them or
  // comes back to them goes by behind it, and never cuts it.
  Rect? _arrowOver(_Flyer flyer) {
    final box = flyer.box;
    final arrow = switch (box) {
      CloudyFlightBox(:final arrow) => arrow,
      _ => null,
    };
    return arrow == null
        ? null
        : MatrixUtils.transformRect(box!.getTransformTo(this), arrow);
  }

  void _paintFlyer(PaintingContext context, Offset offset, _Flyer flyer) {
    final to = flyer.to;
    final back = flyer.back;
    if (to == null || !to.stands) {
      // Its place is a frame or two away: it stays where it is.
      final from = flyer.last ??= globalToLocal(_corner(flyer.start));
      final at = from + Offset(0, _ridden(flyer));
      _paintBare(context, offset, flyer, at);
      _paintLeft(context, offset, flyer, at, flyer.start.height, flyer.stood);
      back?.paint(context, offset + at, 0, null);
      return;
    }
    final (:corner, :goal, :way, :scale) = _pose(flyer, to);
    flyer.last = way;
    if (back != null) {
      final field = to.field(flyer.words!);
      final shows = 1 - 2 * flyer.givesWay;
      if (field == null || shows <= 0) return;
      void words(PaintingContext context, Offset offset) => back.paint(
        context,
        offset + way,
        flyer.turns.value,
        field,
        gone: flyer.up.value,
        foot: offset.dy + _footOf(flyer, goal, field),
      );
      if (shows == 1) return words(context, offset);
      context.pushOpacity(offset, (shows * 255).round(), words);
      return;
    }
    final picture = flyer.picture;
    if (picture != null) {
      final at = way - _pictureCorner(flyer) + offset;
      context.canvas.drawImageRect(
        picture,
        Offset.zero & Size(picture.width.toDouble(), picture.height.toDouble()),
        at &
            Size(
              picture.width * flyer.pictureScale,
              picture.height * flyer.pictureScale,
            ),
        Paint()
          ..filterQuality = FilterQuality.medium
          ..color = Color.fromRGBO(0, 0, 0, shares(flyer).picture),
      );
      return;
    }
    // It puts on what it wears here in the first moment of its way.
    final worn = wornBy(flyer);
    final comes = flyer.bare != null && worn < 1;
    if (comes) {
      // Where it is paler than what was typed, the words go over from the one
      // to the other.
      final shows = (1 - worn) / (1 - to.strength * worn);
      if (shows > 0.996) {
        _paintBare(context, offset, flyer, way);
      } else {
        context.pushOpacity(
          offset,
          (shows * 255).round(),
          (context, offset) => _paintBare(context, offset, flyer, way),
        );
      }
    }
    void content(PaintingContext context, Offset offset) =>
        _carried(context, offset, to, corner, way, scale);
    if (flyer.words == null) {
      final strong = strengthOf(flyer);
      void file(PaintingContext context, Offset offset) {
        // What it wears in the box comes over it.
        if (flyer.home && worn < 1) {
          _carried(context, offset, to, corner, way, scale, face: true);
          context.pushOpacity(offset, (worn * 255).round(), content);
        } else {
          content(context, offset);
        }
        if (worn == 1 || flyer.from == null) return;
        final tall = to.face.height * scale;
        _paintLeft(context, offset, flyer, way, tall, 1 - worn);
      }

      if (strong > 0.996) return file(context, offset);
      context.pushOpacity(offset, (strong * 255).round(), file);
      return;
    }
    if (comes) {
      context.pushOpacity(offset, (worn * 255).round(), content);
    } else {
      content(context, offset);
    }
  }

  // How much of the way sideways that takes; with lines that break anew it is
  // over before the first word goes.
  static const double _dressed = 0.85;
  static const double _dressedForLines = 0.6;

  // Draws what stands in [place], or its [face] alone, with its [corner] at
  // [way].
  void _carried(
    PaintingContext context,
    Offset offset,
    RenderCloudyFlightPlace place,
    Offset corner,
    Offset way,
    double scale, {
    bool face = false,
  }) {
    final paint = face ? place.paintFace : place.paintContent;
    if (scale == 1) return paint(context, offset + way - corner);
    context.pushTransform(
      true,
      offset,
      Matrix4.translationValues(way.dx, way.dy, 0)
        ..scaleByDouble(scale, scale, 1, 1)
        ..translateByDouble(-corner.dx, -corner.dy, 0, 1),
      paint,
    );
  }

  // The words as they stood in the box, beginning at [at].
  void _paintBare(
    PaintingContext context,
    Offset offset,
    _Flyer flyer,
    Offset at,
  ) {
    final bare = flyer.bare;
    if (bare == null) return;
    final corner =
        offset +
        (direction == TextDirection.ltr
            ? at
            : at - Offset(flyer.start.width, 0));
    final window = flyer.bareWindow;
    if (flyer.bareGround case final ground?) {
      // As far as it reached in the box before the buttons began.
      const around = EdgeInsets.symmetric(
        horizontal: CloudySpace.inset,
        vertical: CloudySpace.nested,
      );
      final wide = flyer.bareWide ??= bare.computeLineMetrics().fold<double>(
        0,
        (most, line) => math.max(most, line.width),
      );
      final words = Rect.fromLTWH(
        direction == TextDirection.ltr ? 0 : bare.width - wide,
        window.top,
        wide,
        window.height,
      ).intersect(window);
      context.canvas.drawRRect(
        RRect.fromRectAndRadius(
          around.inflateRect(words.shift(corner)),
          const Radius.circular(CloudyRadii.message),
        ),
        Paint()..color = ground,
      );
    }
    final cut =
        window.height < bare.height ||
        window.left > 0 ||
        window.right < bare.width;
    if (cut) {
      context.canvas
        ..save()
        ..clipRect(window.shift(corner));
    }
    bare.paint(context.canvas, corner);
    if (cut) context.canvas.restore();
  }

  // What a file wore in the place it left, [tall] now, by [share].
  void _paintLeft(
    PaintingContext context,
    Offset offset,
    _Flyer flyer,
    Offset at,
    double tall,
    double share,
  ) {
    final from = flyer.from;
    if (from == null || !from.attached || !from.hasSize) return;
    if (flyer.picture != null || from.face.height == 0) return;
    void content(PaintingContext context, Offset offset) => _carried(
      context,
      offset,
      from,
      _corner(from.face),
      at,
      tall / from.face.height,
    );
    if (share > 0.996) return content(context, offset);
    context.pushOpacity(offset, (share * 255).round(), content);
  }

  Offset _pictureCorner(_Flyer flyer) => direction == TextDirection.ltr
      ? flyer.pictureStart
      : flyer.pictureStart + Offset(flyer.start.width, 0);
}

/// What still moves its parts about while something flies to one of them.
/// Internal.
abstract interface class CloudyFlightHaven {
  /// Whether it opens, or stands open.
  bool get opens;

  /// How far off [point] of [child] stands from where it does once this is
  /// open.
  Offset offOf(RenderObject child, Offset point);
}

/// A chat that things fly into. Internal.
abstract interface class CloudyFlightChat {
  /// Whether what is sent lands right over the typing box and goes along with
  /// that.
  bool get landsOnBox;

  /// How much lower the last message will stand once the typing box is lower by
  /// [by].
  double lowers(double by);

  /// What was just sent sets out from over its place, as a long text does: it
  /// would go down first where the chat did not go up as fast as it flies.
  void setsOutOver();

  /// How far the cut above and below the row of [node] has opened by a pull
  /// past an end.
  (double, double) openedAt(RenderObject node);
}

/// The typing box that things fly out of. Internal.
abstract interface class CloudyFlightBox {
  /// How much lower it still gets now that they have left.
  double get sinks;

  /// Where in it the arrow stands beside the words; null while that stands
  /// under them.
  Rect? get arrow;
}

/// A place something can fly out of and into: a message in a chat, a file in
/// the typing box and the same file on the message.
///
/// It keeps its room while the thing is still on its way, and draws it itself
/// from the frame it has landed in.
class CloudyFlightPlace extends StatelessWidget {
  /// The place of the thing [id].
  const CloudyFlightPlace({required this.id, required this.child, super.key});

  /// The id of the thing itself, the same wherever it is shown.
  final Object id;

  /// The thing as it looks here.
  final Widget child;

  @override
  Widget build(BuildContext context) => _Place(
    id: id,
    air: context.dependOnInheritedWidgetOfExactType<_AirScope>()?.state,
    pageShows: () {
      final page = ModalRoute.of(context);
      if (page == null || page.isActive) return 1;
      return cloudyOpeningOf(context)?.pageShows ?? page.animation?.value ?? 0;
    },
    page: () => cloudyOpeningOf(context),
    child: child,
  );
}

class _Place extends SingleChildRenderObjectWidget {
  const _Place({
    required this.id,
    required this.air,
    required this.pageShows,
    required this.page,
    required super.child,
  });

  final Object id;
  final CloudyFlightState? air;
  final double Function() pageShows;
  final CloudyOpening? Function() page;

  @override
  RenderCloudyFlightPlace createRenderObject(BuildContext context) =>
      RenderCloudyFlightPlace(id, air, pageShows, page);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCloudyFlightPlace renderObject,
  ) => renderObject
    ..pageShows = pageShows
    ..page = page
    ..take(id, air);
}

/// The box behind [CloudyFlightPlace]. Internal.
class RenderCloudyFlightPlace extends RenderProxyBox {
  /// Constructs the place.
  RenderCloudyFlightPlace(this._id, this._airAround, this.pageShows, this.page);

  /// How its page opens and closes; null for one that does neither.
  CloudyOpening? Function() page;

  /// How much of its page still shows once that has been closed; 1 before.
  double Function() pageShows;

  /// See [CloudyFlightPlace.id].
  Object get id => _id;
  Object _id;
  CloudyFlightState? _airAround;

  /// What is on its way here.
  _Flyer? _flyer;

  /// Takes the widget's values.
  void take(Object id, CloudyFlightState? air) {
    if (id == _id && identical(air, _airAround)) return;
    if (attached) _airAround?._leave(this, _id);
    _id = id;
    _airAround = air;
    if (attached) _airAround?._join(this);
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _airAround?._join(this);
  }

  @override
  void detach() {
    _airAround?._leave(this, _id);
    super.detach();
  }

  // What comes up or leaves here repaints nothing around it.
  @override
  bool get isRepaintBoundary => _airAround != null;

  /// Whether it has been drawn, so there is something to see.
  bool get painted =>
      attached && hasSize && !size.isEmpty && (layer != null || _flyer != null);

  /// Whether it stands where it is drawn. A page that is pushed is laid out a
  /// frame before it is seen, and somewhere else.
  bool get stands => attached && hasSize && layer != null;

  /// [rect] of this box on the screen.
  Rect toScreen(Rect rect) =>
      MatrixUtils.transformRect(getTransformTo(null), rect);

  /// The part of it that is the thing itself: what lies beside a
  /// [CloudyFlightFace] stays out of the measure.
  Rect get face {
    final found = _faceIn(child);
    return found == null || !found.hasSize
        ? Offset.zero & size
        : MatrixUtils.transformRect(
            found.getTransformTo(this),
            Offset.zero & found.size,
          );
  }

  static _RenderFlightFace? _faceIn(RenderObject? node) {
    if (node == null || node is _RenderFlightFace) {
      return node as _RenderFlightFace?;
    }
    // A place inside this one has a face of its own.
    if (node is RenderCloudyFlightPlace) return null;
    _RenderFlightFace? found;
    node.visitChildren((child) => found ??= _faceIn(child));
    return found;
  }

  /// What stands here, at [ratio] pixels a unit. It is painted for this, since
  /// one that is still on its way is drawn nowhere by itself; what it holds
  /// has to be painted again after it.
  ui.Image photograph(double ratio) {
    final layer = OffsetLayer();
    final held = LayerHandle<OffsetLayer>(layer);
    final camera = _Camera(layer, Offset.zero & size);
    paintContent(camera, Offset.zero);
    camera.stopRecordingIfNeeded();
    final picture = layer.toImageSync(Offset.zero & size, pixelRatio: ratio);
    held.layer = null;
    return picture;
  }

  /// The first line of the text in it that says [words]: where words that fly
  /// here begin, wherever a field is scrolled to. Null when it shows no such
  /// text.
  Rect? lineOf(String words) => switch (_textOf(words)) {
    null => null,
    final text => MatrixUtils.transformRect(
      text.getTransformTo(this),
      text is RenderEditable
          ? Offset(0, -text.offset.pixels) &
                Size(cloudyLinesOf(text), text.size.height)
          : Offset.zero & text.size,
    ),
  };

  /// Whether it shows a text that says [words].
  bool says(String words) => _textOf(words) != null;

  /// The field in it that holds [words].
  RenderEditable? field(String words) => switch (_textOf(words)) {
    final RenderEditable field => field,
    _ => null,
  };

  RenderBox? _textOf(String words) {
    final sought = words.trim();
    if (sought.isEmpty) return null;
    RenderBox? found;
    void look(RenderObject node) {
      if (found != null) return;
      final text = switch (node) {
        RenderParagraph() => node.text.toPlainText(),
        RenderEditable() => node.plainText,
        _ => null,
      };
      // A command may be drawn with more signs than it has.
      final same =
          text != null &&
          (text.trim() == sought || cloudyUndrawn(text).trim() == sought);
      if (same && node is RenderBox) {
        found = node;
        return;
      }
      node.visitChildren(look);
    }

    if (child case final child?) look(child);
    return found;
  }

  final Set<_RenderPart> _parts = {};

  // Whether it, or a file in it, is on its way here.
  bool get _comes {
    if (_flyer case final flyer?) return !flyer.home;
    var comes = false;
    cloudyVisitPlaces(child, (place) => comes = comes || place._comes);
    return comes;
  }

  void _tell() {
    for (final part in _parts.whereType<_RenderFlightNews>().toList()) {
      part._look();
    }
    around?._tell();
  }

  void _setAnew() {
    for (final part in _parts) {
      part.markNeedsPaint();
    }
  }

  /// How strongly the words in it are drawn here.
  double get strength {
    var all = 1.0;
    RenderObject? node = _parts.whereType<_RenderFlightWords>().firstOrNull;
    while (node != null && !identical(node, this)) {
      if (node case RenderCloudyFade(:final opacity)) all *= opacity;
      node = node.parent;
    }
    return all;
  }

  /// The place it lies in: that of the message, for a file of one.
  RenderCloudyFlightPlace? get around {
    var node = parent;
    while (node != null && node is! RenderCloudyFlightPlace) {
      node = node.parent;
    }
    return node as RenderCloudyFlightPlace?;
  }

  /// The chat it lies in; null for none.
  CloudyFlightChat? get chat {
    for (var node = parent; node != null; node = node.parent) {
      if (node case final CloudyFlightChat chat) return chat;
    }
    return null;
  }

  /// How strongly the message it lies in draws it.
  double get strengthAround {
    final message = around;
    var all = 1.0;
    if (message == null) return all;
    for (
      var node = parent;
      node != null && !identical(node, message);
      node = node.parent
    ) {
      if (node case RenderCloudyFade(:final opacity)) all *= opacity;
    }
    return all;
  }

  /// What a message in it looks like; null for what is none.
  CloudyMessageLook? get look {
    final words = _parts.whereType<_RenderFlightWords>().firstOrNull?._text;
    final ground = _parts.whereType<_RenderFlightGround>().firstOrNull;
    if (words == null || !words.hasSize || ground == null) return null;
    Rect at(RenderBox box) => MatrixUtils.transformRect(
      box.getTransformTo(this),
      Offset.zero & box.size,
    );
    return (
      words: words,
      place: at(words),
      ground: ground._decoration,
      groundPlace: at(ground),
    );
  }

  /// The words in it on their way from a text [wide]; null where they break no
  /// line anew, or stand in nothing that lets them.
  CloudyLinesAnew? linesAnew(double wide) {
    final words = _parts.whereType<_RenderFlightWords>().firstOrNull?._text;
    if (words == null || !words.hasSize) return null;
    return CloudyLinesAnew.between(
      words.text,
      from: wide,
      to: words.constraints.maxWidth,
      direction: words.textDirection,
      scaler: words.textScaler,
      strut: words.strutStyle,
    );
  }

  /// Draws what stands here somewhere else.
  void paintContent(PaintingContext context, Offset offset) =>
      super.paint(context, offset);

  /// Draws the thing itself somewhere else, without what it shows round it.
  void paintFace(PaintingContext context, Offset offset) {
    final face = _faceIn(child);
    if (face == null) return paintContent(context, offset);
    face.paint(
      context,
      offset +
          MatrixUtils.transformPoint(face.getTransformTo(this), Offset.zero),
    );
  }

  // Whatever changes in it while the air draws it asks the air to paint.
  @override
  void markNeedsPaint() {
    super.markNeedsPaint();
    if (attached && _flyer != null) _airAround?._box?.markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final flyer = _flyer;
    if (flyer == null) {
      if (_airAround?._gave(this) ?? false) return;
      return super.paint(context, offset);
    }
    if (flyer.back != null) {
      final shows = says(flyer.words!) ? 2 * flyer.givesWay - 1 : 1.0;
      if (shows <= 0) return;
      if (shows == 1) return super.paint(context, offset);
      context.pushOpacity(offset, (shows * 255).round(), super.paint);
      return;
    }
    if (flyer.picture == null) return;
    // The words in the box come up as the picture over them goes, both at one
    // place: the last of the way they go together.
    final share = _airAround?._box?.shares(flyer).words ?? 1;
    final alpha = (share * 255).round();
    if (alpha == 0) return;
    final at = offset + (_airAround?._box?.offWay(flyer) ?? Offset.zero);
    if (alpha == 255) return super.paint(context, at);
    context.pushOpacity(at, alpha, super.paint);
  }
}

/// The thing itself in a [CloudyFlightPlace] that shows something round it as
/// well: a file without its cross. Internal.
class CloudyFlightFace extends SingleChildRenderObjectWidget {
  /// [child] is the thing.
  const CloudyFlightFace({required super.child, super.key});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderFlightFace();
}

class _RenderFlightFace extends RenderProxyBox;

/// The face of [root], when something in it is a [CloudyFlightFace]: what a
/// pile shows of a tile, without the cross over it. Internal.
RenderBox? cloudyFaceOf(RenderObject root) =>
    RenderCloudyFlightPlace._faceIn(root);

/// A part of a message that changes while its words break their lines anew.
abstract class _RenderPart extends RenderProxyBox {
  RenderCloudyFlightPlace? _place;

  /// The words on that way, and how far they are; null at rest.
  (CloudyLinesAnew, double)? get _way {
    final flyer = _place?._flyer;
    final lines = flyer?.lines;
    return lines == null || flyer!.share == 1 ? null : (lines, flyer.share);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    var node = parent;
    while (node != null && node is! RenderCloudyFlightPlace) {
      node = node.parent;
    }
    _place = node as RenderCloudyFlightPlace?;
    _place?._parts.add(this);
  }

  @override
  void detach() {
    _place?._parts.remove(this);
    _place = null;
    super.detach();
  }
}

/// Hears whether the message it lies in, or a file of that, is on its way to
/// its place in the chat: before the first picture of the way, and as it lands.
/// Internal.
class CloudyFlightNews extends SingleChildRenderObjectWidget {
  /// Tells [comes].
  const CloudyFlightNews({
    required this.comes,
    required super.child,
    super.key,
  });

  /// Hears it. It may be called while the tree is built.
  final ValueChanged<bool> comes;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFlightNews(comes);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderFlightNews)._news = comes;
}

class _RenderFlightNews extends _RenderPart {
  _RenderFlightNews(this._news);

  ValueChanged<bool> _news;
  bool _told = false;

  void _look() {
    final comes = _place?._comes ?? false;
    if (comes == _told) return;
    _told = comes;
    _news(comes);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _look();
  }
}

/// The words of a message, over its plain [ground]: they break their lines anew
/// on their way from a typing box of another width. Internal.
class CloudyFlightWords extends SingleChildRenderObjectWidget {
  /// [child] is the text.
  const CloudyFlightWords({
    required this.ground,
    required Text super.child,
    super.key,
  });

  /// What they lie on.
  final Color ground;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFlightWords(ground);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderFlightWords).ground = ground;
}

class _RenderFlightWords extends _RenderPart {
  _RenderFlightWords(this._ground);

  Color _ground;
  // Written by the widget alone, which never reads it back.
  // ignore: avoid_setters_without_getters
  set ground(Color value) {
    if (value == _ground) return;
    _ground = value;
    markNeedsPaint();
  }

  RenderParagraph? get _text {
    RenderObject? node = child;
    while (node != null && node is! RenderParagraph) {
      RenderObject? next;
      node.visitChildren((inner) => next ??= inner);
      node = next;
    }
    return node as RenderParagraph?;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_way case (final lines, final share)) {
      return lines.paint(context.canvas, offset, share, _ground);
    }
    super.paint(context, offset);
  }
}

/// The ground of a message, which is as wide and as high as its words are on
/// their way. Internal.
class CloudyFlightGround extends SingleChildRenderObjectWidget {
  /// Draws [decoration] behind [child].
  const CloudyFlightGround({
    required this.decoration,
    required super.child,
    super.key,
    this.cut,
  });

  /// The ground.
  final BoxDecoration decoration;

  /// Rounds its corners by how far a pull has opened the cuts beside it.
  final BorderRadius Function(BorderRadius, double, double)? cut;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFlightGround(decoration, Directionality.of(context), cut);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderFlightGround).take(
        decoration,
        Directionality.of(context),
        cut,
      );
}

/// What stands at the corner of a message where its words end: it goes along
/// with that. Internal.
class CloudyFlightCorner extends SingleChildRenderObjectWidget {
  /// [child] stands at that corner.
  const CloudyFlightCorner({required super.child, super.key});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFlightCorner(Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderFlightCorner).direction = Directionality.of(
        context,
      );
}

/// A line over or under a message: a name, a time. It was never in the typing
/// box, so between people, where the message flies low over that, it comes up
/// once the message is there. Internal.
class CloudyFlightBeside extends SingleChildRenderObjectWidget {
  /// [child] is the line.
  const CloudyFlightBeside({required super.child, super.key});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFlightBeside();
}

class _RenderFlightBeside extends _RenderPart {
  // The last of the way, over which it comes.
  static const double _comes = 0.25;

  @override
  void paint(PaintingContext context, Offset offset) {
    final flyer = _place?._flyer;
    final flies = flyer != null && !flyer.home && flyer.landsOnBox;
    final shows = flies
        ? ((flyer.gone - 1 + _comes) / _comes).clamp(0.0, 1.0)
        : 1.0;
    if (shows == 0) return;
    if (shows == 1) return super.paint(context, offset);
    context.pushOpacity(offset, (shows * 255).round(), super.paint);
  }
}

abstract class _RenderEdge extends _RenderPart {
  _RenderEdge(this._direction);

  TextDirection _direction;
  // Written by the widget alone, which never reads it back.
  // ignore: avoid_setters_without_getters
  set direction(TextDirection value) {
    if (value == _direction) return;
    _direction = value;
    markNeedsPaint();
  }

  /// How far the edges are out where the words end, on their way.
  Offset get _out => switch (_way) {
    (final lines, final share) => lines.more(share),
    null => Offset.zero,
  };
}

class _RenderFlightGround extends _RenderEdge {
  _RenderFlightGround(this._decoration, super._direction, this._cut);

  BoxDecoration _decoration;
  BoxPainter? _painter;
  BorderRadius Function(BorderRadius, double, double)? _cut;

  void take(
    BoxDecoration decoration,
    TextDirection direction,
    BorderRadius Function(BorderRadius, double, double)? cut,
  ) {
    this.direction = direction;
    if (cut != _cut) markNeedsPaint();
    _cut = cut;
    if (decoration == _decoration) return;
    _decoration = decoration;
    _painter?.dispose();
    _painter = null;
    markNeedsPaint();
  }

  @override
  void dispose() {
    _painter?.dispose();
    super.dispose();
  }

  @override
  bool hitTestSelf(Offset position) =>
      _decoration.hitTest(size, position, textDirection: _direction);

  // The ground with the corners at an opened cut rounded by as much as it
  // opens.
  BoxDecoration _opened() {
    final cut = _cut;
    final base = _decoration.borderRadius?.resolve(_direction);
    if (cut == null || base == null) return _decoration;
    CloudyFlightChat? chat;
    for (var node = parent; node != null && chat == null; node = node.parent) {
      if (node case final CloudyFlightChat it) chat = it;
    }
    if (chat == null) return _decoration;
    final (above, below) = chat.openedAt(this);
    if (above <= 0 && below <= 0) return _decoration;
    return _decoration.copyWith(borderRadius: cut(base, above, below));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final Offset(:dx, :dy) = _out;
    final ltr = _direction == TextDirection.ltr;
    final room = Rect.fromLTRB(
      ltr ? 0 : -dx,
      0,
      size.width + (ltr ? dx : 0),
      size.height + dy,
    );
    final ground = _opened();
    final painter = ground == _decoration
        ? _painter ??= _decoration.createBoxPainter(markNeedsPaint)
        : ground.createBoxPainter(markNeedsPaint);
    // Disposed below only when it was made for an opened cut.
    // ignore: cascade_invocations
    painter.paint(
      context.canvas,
      offset + room.topLeft,
      ImageConfiguration(size: room.size, textDirection: _direction),
    );
    if (ground != _decoration) painter.dispose();
    if (_way == null) return super.paint(context, offset);
    context.pushClipRect(needsCompositing, offset, room, super.paint);
  }
}

class _RenderFlightCorner extends _RenderEdge {
  _RenderFlightCorner(super._direction);

  @override
  void paint(PaintingContext context, Offset offset) {
    final Offset(:dx, :dy) = _out;
    super.paint(
      context,
      offset + Offset(_direction == TextDirection.ltr ? dx : -dx, dy),
    );
  }
}

/// Paints outside a frame, for a picture.
class _Camera extends PaintingContext {
  // The framework's own name for it is private.
  // ignore: matching_super_parameters
  _Camera(super.containerLayer, super.estimatedBounds);

  @override
  void stopRecordingIfNeeded() => super.stopRecordingIfNeeded();
}

/// What stands under a thing that flies here, and rides up under it: were it in
/// its place at once, the thing would fly over it. Internal.
class CloudyFlightTail extends SingleChildRenderObjectWidget {
  /// Lets [child] ride under the thing whose id [behind] says.
  const CloudyFlightTail({
    required this.behind,
    required Widget super.child,
    super.key,
  });

  /// The id of the thing it stands under; null for none.
  final ValueListenable<Object?> behind;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderTail(
    context.dependOnInheritedWidgetOfExactType<_AirScope>()?.state,
    behind,
  );

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderTail).take(
        context.dependOnInheritedWidgetOfExactType<_AirScope>()?.state,
        behind,
      );
}

class _RenderTail extends RenderProxyBox {
  _RenderTail(this._around, this._behind);

  CloudyFlightState? _around;
  ValueListenable<Object?> _behind;

  // Where it was drawn on the screen when the thing set out.
  Offset? _left;

  // How far off its place it was drawn last: it may still ride under one thing
  // when the next sets out.
  Offset _off = Offset.zero;

  // The share of the thing's way over which it goes from there, and the one by
  // which it is back under the thing: with new words in it that come by
  // themselves, and what leads them is not to be there long before them.
  static const double _goes = 0.12;
  static const double _back = 0.45;

  void take(CloudyFlightState? around, ValueListenable<Object?> behind) {
    if (identical(around, _around) && identical(behind, _behind)) return;
    if (attached) _leave();
    _around = around;
    _behind = behind;
    if (attached) _join();
    markNeedsPaint();
  }

  void _join() {
    _around?._tails.add(this);
    _behind.addListener(_setsOut);
  }

  void _leave() {
    _around?._tails.remove(this);
    _behind.removeListener(_setsOut);
  }

  void _setsOut() {
    _left = hasSize ? localToGlobal(_off) : null;
    markNeedsPaint();
  }

  // What comes to the chat as the message it stands under: its words, or its
  // files where it has none.
  List<_Flyer> get _ahead => [
    for (final one in _around?._flyers ?? const <_Flyer>[])
      if (!one.home && one.isOf(_behind.value)) one,
  ];

  // How much of it shows beside what goes back into the typing box and has to
  // get past it.
  double _besides(_RenderAir air) {
    final rect = localToGlobal(Offset.zero) & size;
    var shows = 1.0;
    for (final one in _around!._flyers) {
      if (!one.home) continue;
      final at = air.drawnAt(one);
      final apart = math.max(rect.top - at.bottom, at.top - rect.bottom);
      shows = math.min(shows, (apart / CloudySpace.part).clamp(0.0, 1.0));
    }
    return shows;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _join();
  }

  @override
  void detach() {
    _leave();
    super.detach();
  }

  // It is drawn elsewhere in every frame of the way, and nothing round it is.
  @override
  bool get isRepaintBoundary => _around != null;

  @override
  void paint(PaintingContext context, Offset offset) {
    final ahead = _ahead;
    final air = _around?._box;
    if (ahead.isEmpty || air == null) {
      _left = null;
      _off = Offset.zero;
      final shows = air == null ? 1.0 : _besides(air);
      if (shows == 1) return super.paint(context, offset);
      if (shows == 0) return;
      context.pushOpacity(offset, (shows * 255).round(), super.paint);
      return;
    }
    final flyer = ahead.last;
    final gone = flyer.gone / _goes;
    if (_left case final left? when gone < 1) {
      _off = globalToLocal(left);
      context.pushOpacity(
        offset + _off,
        ((1 - gone) * 255).round().clamp(0, 255),
        super.paint,
      );
      return;
    }
    // A page that is pushed stands a frame later than it is laid out.
    if (!ahead.every((one) => one.to?.stands ?? false)) return;
    // Its own place still makes room for the thing in the first frames, so it
    // is held under the thing itself as well.
    final own = localToGlobal(Offset.zero).dy;
    var by = double.negativeInfinity;
    for (final one in ahead) {
      final under = air.onScreen(one).bottom + CloudySpace.part;
      by = math.max(by, math.max(air.offWay(one).dy, under - own));
    }
    _off = Offset(0, by);
    final back = ((flyer.gone - _goes) / (_back - _goes)).clamp(0.0, 1.0);
    if (back == 1) return super.paint(context, offset + _off);
    context.pushOpacity(offset + _off, (back * 255).round(), super.paint);
  }
}

/// Runs [visit] on every place under [node], the outer ones first. Internal.
void cloudyVisitPlaces(
  RenderObject? node,
  void Function(RenderCloudyFlightPlace place) visit,
) {
  if (node == null) return;
  if (node is RenderCloudyFlightPlace) visit(node);
  node.visitChildren((child) => cloudyVisitPlaces(child, visit));
}
