// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// Two walks through one page. The first uses it as a person does and notes how
// it stands after every step. The second does the same steps, and after each of
// them has the package's parts mounted anew on what the app knows then: where
// the page of the first stands otherwise, something was left over from its use.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cloudy_xui/src/chat_scroll.dart';
import 'package:cloudy_xui/src/kept.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'drawn_things.dart';
import 'gallery_walk.dart';
import 'page_watch.dart';

/// How long the page is watched after it came to rest, in pictures: the second
/// walk mounts it anew in that time.
const int _after = 90;

/// The longest a step takes, in pictures. An answer that goes on for longer is
/// waited for in a step of its own.
const int _long = 150;
const int _wholeAnswer = 1500;

/// One thing a person does.
sealed class Doing {
  const Doing(this.says);

  /// What it is, in words.
  final String says;
}

/// Opens the page from the gallery.
class _Open extends Doing {
  const _Open() : super('opened');
}

class _Press extends Doing {
  _Press(this.press) : super('pressed "${press.label}"');

  final WalkPress press;
}

class _Write extends Doing {
  const _Write(this.place) : super('wrote');

  final int place;
}

class _Scroll extends Doing {
  const _Scroll(this.place, this.by, [super.says = 'scrolled']);

  final int place;
  final double by;
}

class _Back extends Doing {
  const _Back() : super('went back');
}

class _Beside extends Doing {
  const _Beside(this.at) : super('pressed beside it');

  final Offset at;
}

class _PutAway extends Doing {
  const _PutAway() : super('put the keyboard away');
}

class _Wait extends Doing {
  const _Wait() : super('waited for the end');
}

/// How one thing stands on the page.
class Stand {
  Stand._(Drawn thing, this.who, {required this.apps, required this.meant})
    : says = thing.says,
      rect = thing.rect,
      seen = thing.seen,
      colour = thing.colour;

  /// What it is.
  final String who;

  /// What it says.
  final String says;

  /// Where it stands.
  final Rect rect;

  /// What of it is not cut off.
  final Rect seen;

  /// The colour it is drawn in; null where it has no single one.
  final Color? colour;

  /// Whether the app draws it itself.
  final bool apps;

  /// Whether it is meant to stand elsewhere once the page was used.
  final bool meant;

  Object get _key => says.isEmpty ? who : GalleryWalk.figures(says);
}

/// A list on the page and where the reader is in it.
typedef Reading = ({
  Rect window,
  Axis axis,
  double pixels,
  double after,
  bool chat,

  /// Whether the reader is at the end of a chat.
  bool end,

  /// What can be read whole in it.
  List<Stand> lines,
});

/// How the page stands after a step.
class Rest {
  Rest._({
    required this.step,
    required this.doing,
    required this.pictures,
    required this.quiet,
    required this.news,
    required this.waits,
    required this.stands,
    required this.lists,
    required this.states,
    required this.typed,
    required this.routes,
    required this.seen,
    required this.focus,
    required this.covered,
    required this.open,
    required this.holds,
    required this.image,
  });

  /// Which step it was.
  final int step;

  /// What was done.
  final Doing doing;

  /// How long it took.
  final int pictures;

  /// Whether nothing moved any more at its end.
  final bool quiet;

  /// Whether the app had something new to show.
  final bool news;

  /// Whether a message just sent still has the room for its answer.
  final bool waits;

  /// All there is to see.
  final List<Stand> stands;
  final List<Reading> lists;

  /// What the app's own parts say, by their place.
  final Map<String, String> states;

  /// What stands in each field.
  final List<TextEditingValue> typed;
  final int routes;

  /// How many of them there were when the lowest one that can be seen came.
  final int seen;

  /// Which field has the focus.
  final int? focus;

  /// How much of the screen the keyboard covers.
  final double covered;

  /// How many menus and panels are open.
  final int open;

  /// Whether the step changed what a part holds by itself: a fold or a menu
  /// that is open.
  final bool holds;

  /// The page then, where pictures are kept.
  final ui.Image? image;
}

/// What both walks do.
mixin _Walks on GalleryWalk {
  Watch get watch;
  Phone get phone;
  Makers get makers => watch.makers;

  // Whether the app had something new to show since this was put back.
  bool _app = false;
  final Expando<bool> _built = Expando();

  /// Hears that [element] is built.
  void built(Element element) {
    final again = _built[element] ?? false;
    _built[element] = true;
    if (_app || !again || !element.dirty) return;
    _app = switch (element.widget) {
      ListenableBuilder() ||
      ValueListenableBuilder() ||
      StatefulBuilder() ||
      StreamBuilder() ||
      FutureBuilder() => makers.writtenInApp(element),
      _ => makers.of(element) == Maker.app,
    };
  }

  /// Which fields there are to write in.
  List<EditableText> get _fields => [
    for (final element in find.byType(EditableText).evaluate())
      element.widget as EditableText,
  ];

  int? get _focus {
    final at = _fields.indexWhere((field) => field.focusNode.hasFocus);
    return at < 0 ? null : at;
  }

  /// Does [doing]; false when there is nothing here to do it with.
  Future<bool> perform(Doing doing) async {
    switch (doing) {
      case _Open():
        await super.enter();
      case _Press(:final press):
        final here = [
          for (final one in presses())
            if (one.label == press.label &&
                one.row == press.row &&
                (one.width - press.width).abs() < 1.5)
              one,
        ];
        if (here.isEmpty) return false;
        here.sort(
          (a, b) =>
              (a.at - press.at).distance.compareTo((b.at - press.at).distance),
        );
        await tester.tapAt(here.first.at);
      case _Write(:final place):
        final fields = _written();
        if (place >= fields.length) return false;
        // It is built anew as the focus comes.
        fields[place].focusNode.requestFocus();
        await phone.next();
        tester.testTextInput.enterText('Water at 8');
      case _Scroll(:final place, :final by):
        final lists = scrollers();
        if (place >= lists.length) return false;
        final list = lists[place];
        list.jumpTo(
          (list.pixels + by).clamp(list.minScrollExtent, list.maxScrollExtent),
        );
      case _Back():
        final navigator = over();
        if (navigator == null) return false;
        navigator.pop();
      case _Beside(:final at):
        await tester.tapAt(at);
      case _PutAway():
        phone.putAway = true;
      case _Wait():
    }
    return true;
  }

  List<EditableText> _written() => [
    for (final element in find.byType(EditableText).hitTestable().evaluate())
      element.widget as EditableText,
  ];

  @override
  bool reaches(Offset at) =>
      at.dy <
      tester.view.physicalSize.height / tester.view.devicePixelRatio -
          phone.covered;

  @override
  Future<void> settle() async {
    for (var i = 0; i < 60; i++) {
      await phone.next();
    }
  }

  /// What the app's own parts on the pages say, by class and place.
  Map<String, String> _states() {
    final states = <String, String>{};
    final buffers = <StringBuffer>[];
    final times = <String, int>{};
    void look(Element at, String near) {
      final widget = at.widget;
      var key = near;
      if (widget.key case ValueKey<Object?>(:final value)) key = '$value';
      final own = at is StatefulElement && makers.of(at) == Maker.app;
      if (own) buffers.add(StringBuffer());
      final said = switch (widget) {
        RichText(:final text) => text.toPlainText(),
        EditableText(:final controller) => controller.text,
        Semantics(:final properties) =>
          '${properties.toggled} ${properties.checked} ${properties.selected} '
              '${properties.expanded} ${properties.value}',
        _ => null,
      };
      if (said != null) {
        for (final buffer in buffers) {
          buffer.writeln(GalleryWalk.figures(said));
        }
      }
      at.debugVisitOnstageChildren((child) => look(child, key));
      if (!own) return;
      final name = '${Makers.nameOf(widget)} $key';
      final time = times[name] = (times[name] ?? 0) + 1;
      states['$name $time'] = '${buffers.removeLast()}';
    }

    look(tester.binding.rootElement!, '');
    return states;
  }

  /// How many menus and panels are open.
  int get _open => find
      .byWidgetPredicate(
        (widget) => widget is OverlayPortal && widget.controller.isShowing,
      )
      .evaluate()
      .length;

  int get _routes => _scopes.length;

  // What lies over a page as a sheet does lets it be seen.
  int get _seen =>
      1 +
      _scopes.toList().lastIndexWhere(
        (scope) => (scope.widget as dynamic).route is PageRoute<Object?>,
      );

  Iterable<Element> get _scopes => find
      .byWidgetPredicate(
        (widget) => '${widget.runtimeType}'.startsWith('_ModalScope<'),
        skipOffstage: false,
      )
      .evaluate();

  List<Reading> _lists(List<Stand> stands) => [
    for (final position in scrollers())
      if (position.context.storageContext.findRenderObject()
          case final RenderBox box when position.hasContentDimensions)
        _reader(position, box, stands),
  ];

  Reading _reader(ScrollPosition position, RenderBox box, List<Stand> stands) {
    final window = MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
    // Lines that are read whole, the one in the middle first.
    double far(Stand stand) => (stand.rect.center - window.center).distance;
    final lines = [
      for (final stand in stands)
        if (stand.says.isNotEmpty &&
            !stand.meant &&
            window.expandToInclude(stand.rect) == window &&
            (stand.seen.height - stand.rect.height).abs() < 0.5)
          stand,
    ]..sort((a, b) => far(a).compareTo(far(b)));
    return (
      window: window,
      axis: position.axis,
      pixels: position.pixels,
      after: position.extentAfter,
      chat: position is CloudyChatPosition,
      end: _chatIn(box)?.atEnd ?? false,
      lines: lines,
    );
  }

  static RenderCloudyChat? _chatIn(RenderObject box) {
    if (box is RenderCloudyChat) return box;
    RenderCloudyChat? found;
    box.visitChildren((child) => found ??= _chatIn(child));
    return found;
  }

  List<Stand> _stands(Screen screen, {Set<RenderObject> meant = const {}}) => [
    for (final thing in watch.onScreen(screen))
      Stand._(
        thing,
        watch.whoIs(thing.object),
        apps: watch.isApps(thing.object),
        meant:
            meant.contains(watch.chatOf(thing.object)) ||
            watch.isPersons(thing.object),
      ),
  ];
}

/// What a walk through a page as a person uses it has found.
class UsedWalk extends GalleryWalk with _Walks {
  /// Walks through [page].
  UsedWalk(
    super.tester,
    super.page, {
    required this.watch,
    required this.phone,
    required this.keepsPictures,
    required this.onStep,
  });

  @override
  final Watch watch;
  @override
  final Phone phone;

  /// Whether each picture is kept, to be looked at.
  final bool keepsPictures;

  /// Hears of each step with its pictures; those are thrown away after it.
  final Future<void> Function(Rest rest, List<Moment> moments) onStep;

  /// How the page stood after each step.
  final List<Rest> rests = [];

  /// What went wrong on the way.
  final List<String> failures = [];

  List<Moment> _moments = [];

  // The rooms under messages that wait for their answer.
  final Map<RenderCloudyChat, (Object, bool)> _rooms = {};

  @override
  void failed(String what) => failures.add(what);

  @override
  Future<void> run() async {
    phone.onDrawn = _see;
    try {
      await super.run();
    } finally {
      phone.onDrawn = null;
      if (!_taken) _image?.dispose();
    }
  }

  late Screen _screen;
  ui.Image? _image;

  // Whether a moment has the picture now, and lets go of it.
  bool _taken = true;

  void _see() {
    if (keepsPictures) {
      if (!_taken) _image?.dispose();
      _image = pictureOf(tester);
      _taken = false;
    }
    _screen = Screen.of(tester);
    _fill(_screen);
    watch.learn(_screen);
  }

  Moment _look({bool keyboard = false}) {
    _taken = true;
    final moment = Moment(
      _screen,
      app: _app,
      keyboard: keyboard,
      image: _image,
    );
    _app = false;
    return moment;
  }

  // The room under a sent message is used up once what stands under it has
  // been as high as the window.
  void _fill(Screen screen) {
    for (final element in find.byType(CloudyChatColumn).evaluate()) {
      final chat = element.renderObject! as RenderCloudyChat;
      final sent = chat.sent;
      if (sent == null || !chat.hasSize) {
        _rooms.remove(chat);
        continue;
      }
      final known = _rooms[chat];
      if (known != null && known.$1 == sent && known.$2) continue;
      Rect? row;
      double? end;
      void find(Element at) {
        if (at.widget.key case PageStorageKey<Object>(:final value)) {
          final box = at.renderObject! as RenderBox;
          if (value == sent) row = Drawn.placeOf(box);
          return;
        }
        at.visitChildren(find);
      }

      element.visitChildren(find);
      for (final thing in screen.things.values) {
        if (!identical(watch.chatOf(thing.object), chat)) continue;
        end = math.max(end ?? thing.rect.bottom, thing.rect.bottom);
      }
      final padding = (element.widget as CloudyChatColumn).padding;
      final (from, to) = (row?.top, end);
      // One that is so far up that it is not built any more has more than a
      // window under it.
      final filled = from == null
          ? known != null && known.$1 == sent
          : to != null && to - from >= chat.size.height - padding.vertical - 1;
      _rooms[chat] = (sent, filled);
    }
  }

  Future<Moment> _next() async {
    final keyboard = phone.moves;
    await phone.next();
    return _look(keyboard: keyboard || phone.moves);
  }

  Future<void> _do(Doing doing) async {
    final (routes, open) = (_routes, _open);
    if (this.rests.isEmpty) {
      // The gallery stands still, and nothing of it was drawn yet.
      tester.binding.scheduleForcedFrame();
      await phone.next();
    }
    _app = false;
    _moments = [_look()];
    if (!await perform(doing)) {
      failed('$name, step $steps: could not have ${doing.says}');
      return;
    }
    // The way into the page is not watched, only what goes on behind it.
    if (doing is _Open) _moments = [_look()];
    final said = doing is _Press;
    var still = 0;
    var app = false;
    final most = doing is _Wait ? _wholeAnswer : _long;
    var pictures = 0;
    void add(Moment moment) {
      still = watch.moved(_moments.last.screen, moment.screen) ? 0 : still + 1;
      app = app || moment.app;
      _moments.add(moment);
      pictures++;
    }

    // A part may do its work a while after the press.
    final rests = doing is _Wait ? restful * 6 : restful * 3;
    while (pictures < most && still < rests) {
      add(await _next());
    }
    final step = pictures;
    final news = app;
    app = false;
    for (var i = 0; i < _after; i++) {
      add(await _next());
    }
    if (doing is! _Open) steps++;
    final screen = _moments.last.screen;
    final waiting = {
      for (final MapEntry(key: chat, value: (_, filled)) in _rooms.entries)
        if (!filled && chat.attached) chat,
    };
    final stands = _stands(screen, meant: waiting);
    final rest = Rest._(
      step: steps,
      doing: doing,
      pictures: step,
      quiet: still >= restful && !app,
      news: news,
      waits: waiting.isNotEmpty,
      stands: stands,
      lists: _lists(stands),
      states: _states(),
      typed: [for (final field in _fields) field.controller.value],
      routes: _routes,
      seen: _seen,
      focus: _focus,
      covered: phone.covered,
      open: _open,
      holds: said && (_open > open || !news && _routes == routes),
      image: _moments.last.image,
    );
    this.rests.add(rest);
    await onStep(rest, _moments);
  }

  @override
  Future<void> enter() => _do(const _Open());

  @override
  Future<void> look(String step) async {}

  @override
  Future<void> write(EditableText words, int place) async {
    await _do(_Write(place));
    _sinceWritten = 0;
  }

  @override
  Future<void> press(WalkPress press) async {
    final kind = (_routes, press.width.round());
    await _do(_Press(press));
    _sinceWritten++;
    if (_routes <= kind.$1) return;
    final parts = {for (final stand in rests.last.stands) stand.who}.toList();
    (_led[kind] ??= {})[press.label] = '${parts..sort()}';
  }

  // The parts of the pages that presses on the rows of a list led to, by the
  // pages under it, the row's width and what the row is called.
  final Map<(int, int), Map<String, String>> _led = {};

  // Two rows after each other that led to the same page with other words speak
  // for the rest of their list.
  @override
  bool isKnown(WalkPress press) {
    final led = _led[(_routes, press.width.round())];
    if (press.width < 200 || led == null || led.length < 2) return false;
    final pages = [...led.values];
    return !led.containsKey(press.label) &&
        pages.last == pages[pages.length - 2];
  }

  @override
  Future<void> scroll(ScrollPosition position, double to, int place) =>
      _do(_Scroll(place, to - position.pixels));

  @override
  Future<void> goBack(NavigatorState navigator) async {
    // What lies over a page goes with a press beside it.
    final top = _topRoute(navigator);
    if (top is PopupRoute && top.barrierDismissible) {
      final size = tester.view.physicalSize / tester.view.devicePixelRatio;
      await _do(_Beside(Offset(size.width / 2, 44)));
      if (!top.isActive) return;
    }
    await _do(const _Back());
  }

  static Route<Object?>? _topRoute(NavigatorState navigator) {
    Route<Object?>? top;
    navigator.popUntil((route) {
      top = route;
      return true;
    });
    return top;
  }

  int _sinceWritten = 2;
  int _waits = 0;
  bool _readBack = false;

  @override
  Future<bool> ownStep() async {
    if (page == null || rests.isEmpty) return false;
    final last = rests.last;
    if (!last.quiet && last.doing is! _Wait && _waits < 8) {
      // Once somebody reads further up while the answer goes on.
      final chat = last.lists.indexWhere((list) => list.chat);
      if (chat >= 0 && !_readBack) {
        _readBack = true;
        final up = _chatUp(chat);
        await _do(_Scroll(chat, up, 'scrolled up while it went on'));
        return true;
      }
      _waits++;
      await _do(const _Wait());
      return true;
    }
    if (_sinceWritten == 1 && phone.covered > 0) {
      _sinceWritten = 2;
      await _do(const _PutAway());
      return true;
    }
    return _answer();
  }

  final Set<String> _answered = {};
  bool _allows = true;

  // The first look at a card answers it, before a narrower button puts it
  // away. Every other request is allowed, and the walk refuses the rest.
  Future<bool> _answer() async {
    for (final press in presses().where((press) => press.asks)) {
      final allows = press.label == 'Allow';
      if (!allows && press.width < 250) continue;
      if (!_answered.add('${press.row} ${allows ? '' : press.label}')) continue;
      if (allows && !(_allows = !_allows)) continue;
      await this.press(press);
      return true;
    }
    return false;
  }

  final Set<String> _tabs = {};

  // Back to each tab once: what lies on it was there while others were open.
  @override
  Future<bool> lastStep() async {
    for (final tab in presses().where((press) => press.tab)) {
      if (!_tabs.add(tab.label)) continue;
      await press(tab);
      return true;
    }
    return false;
  }

  double _chatUp(int place) {
    final list = scrollers()[place];
    final by = math.min(300, list.extentBefore).toDouble();
    return axisDirectionIsReversed(list.axisDirection)
        ? math.min(300, list.extentAfter).toDouble()
        : -by;
  }
}

/// The same steps on a page whose parts are mounted anew after each.
class AnewWalk extends GalleryWalk with _Walks {
  /// Follows [used].
  AnewWalk(
    super.tester,
    super.page, {
    required this.watch,
    required this.phone,
    required this.used,
    required this.open,
    this.mounts = true,
  });

  @override
  final Watch watch;
  @override
  final Phone phone;

  /// How the page stood after each step.
  final List<Rest> used;

  /// Starts the app over.
  final Future<void> Function() open;

  /// Whether the parts are mounted anew; without it both walks are the same,
  /// and nothing may differ.
  final bool mounts;

  /// What stayed out of the comparison, in words.
  final List<String> left = [];

  /// Why the page could not be followed to its end; empty where it was.
  final List<String> broken = [];

  /// Where the page mounted anew took the next step another way than the one
  /// that was used, and why.
  final List<String> parted = [];

  /// How often the two pages were compared.
  int compared = 0;

  /// How often the second page had to be used again from its start, because it
  /// had gone another way than the first.
  int restarts = 0;

  // Classes of the app that know something nobody else does: the parts round
  // them are mounted anew only as far as they live on.
  final Set<String> _kept = {};

  @override
  void failed(String what) => left.add(what);

  @override
  Future<void> look(String step) async {}

  // Null, or why the two pages part here.
  Future<String?> _follow(Rest rest) async {
    _app = false;
    if (!await perform(rest.doing)) return 'there is nothing to do it with';
    await _pictures(rest.pictures);
    tester.takeException();
    // A press that did nothing on one of the pages parts them for good.
    if (rest.doing is _Open || _app == rest.news) return null;
    return 'the app had ${rest.news ? 'nothing' : 'something'} new to show';
  }

  // From the start to the step [to], as the page was used.
  Future<bool> _again(int to) async {
    restarts++;
    await open();
    for (final rest in used.take(to + 1)) {
      if (await _follow(rest) case final why?) {
        broken.add(
          '$name, steps ${rest.step} to ${used.last.step} are not compared: '
          'at "${rest.doing.says}" $why, on a page used the same way',
        );
        return false;
      }
      if (rest != used[to]) await _pictures(_after);
    }
    return true;
  }

  Future<void> _pictures(int count) async {
    for (var i = 0; i < count; i++) {
      await phone.next();
    }
  }

  /// Follows every step and tells [onLeft] what differs.
  Future<void> follow(
    Future<void> Function(Rest rest, List<Found> found, ui.Image? anew)
    onLeft, {
    bool keepsPictures = false,
  }) async {
    await open();
    for (final (i, rest) in used.indexed) {
      if (await _follow(rest) case final why?) {
        parted.add('$name, step ${rest.step} (${rest.doing.says}): $why');
        if (!await _again(i)) return;
      }
      // What did not come back once does not do so the next time.
      final held = _held(rest);
      // With room left for an answer the reader stands where a page opened anew
      // does not take them.
      final gone = held.any(_shut.contains) || _dumb && rest.covered > 0;
      if (!rest.quiet || rest.waits || gone) {
        if (rest.quiet && !rest.waits) shut.add(rest.step);
        await _pictures(_after);
        continue;
      }
      var stands = await _anew(rest);
      if (stands == null) {
        if (!await _again(i)) return;
        if (held.isNotEmpty) {
          for (final one in held) {
            (_cameWith(one).isEmpty ? _vain : _shut).add(one);
          }
          shut.add(rest.step);
          await _pictures(_after);
          continue;
        }
        stands = await _anew(rest, reopens: false);
      }
      for (var tries = 0; stands != null && tries < 4; tries++) {
        final lost = _lost(rest);
        if (lost.isEmpty) break;
        _kept.addAll(lost);
        if (!await _again(i)) return;
        stands = await _anew(rest, reopens: false);
      }
      final lost = _lost(rest);
      if (stands == null || lost.isNotEmpty) {
        left.add(
          '$name, step ${rest.step} (${rest.doing.says}) is not compared: '
          '${stands == null ? 'what a person had open there is shut' : '${lost.join(', ')} says something else'}',
        );
        if (!await _again(i)) return;
        await _pictures(_after);
        continue;
      }
      compared++;
      final found = _compare(rest, stands).found;
      if (found.isEmpty) continue;
      await onLeft(
        rest,
        found,
        keepsPictures ? await phone.drawn(() => pictureOf(tester)) : null,
      );
    }
  }

  Future<List<Stand>> _now() async =>
      _stands(await phone.drawn(() => Screen.of(tester)));

  /// Mounts the page anew and brings the reader back; null where what a person
  /// had opened there, or the field that was written in, does not come back.
  Future<List<Stand>?> _anew(Rest rest, {bool reopens = true}) async {
    if (!mounts) {
      await _pictures(_after);
      return _now();
    }
    phone.held = true;
    // What a row of a chat keeps while it is out of sight goes with the chat.
    final kept = {
      for (final row in _rows())
        row.widget.key!: [for (final value in _values) value.of(row)],
    };
    await _mount();
    if (kept.values.expand((all) => all).nonNulls.isNotEmpty) {
      for (final row in _rows()) {
        for (final (i, value) in _values.indexed) {
          value.put(row, kept[row.widget.key!]?[i]);
        }
      }
      await _mount(rows: true);
    }
    if (rest.focus case final focus? when focus < _fields.length) {
      _fields[focus].focusNode.requestFocus();
    }
    // A box keeps its words itself where the app gave it nothing to keep them.
    final boxes = tester
        .stateList<EditableTextState>(find.byType(EditableText))
        .toList();
    for (final (i, box) in boxes.indexed) {
      // With fewer of them built, or more, none is known by its place.
      if (boxes.length != rest.typed.length) break;
      if (box.textEditingValue.text == rest.typed[i].text) continue;
      box.userUpdateTextEditingValue(
        rest.typed[i],
        SelectionChangedCause.keyboard,
      );
    }
    await _pictures(4);
    phone.held = false;
    await _pictures(35);
    if (tester.takeException() case final error?) {
      left.add(
        '$name, step ${rest.step} (${rest.doing.says}): mounted anew it says '
        '${'$error'.split('\n').take(3).join(' ')}',
      );
    }
    if ((phone.covered - rest.covered).abs() > 1) {
      _dumb = true;
      return null;
    }
    await _bringBack(rest);
    await _pictures(45);
    var stands = await _now();
    var apart = _compare(rest, stands).apart;
    // What a person opened in a part that keeps it to itself is opened again.
    final held = _held(rest);
    for (final opened in held) {
      if (apart == 0) break;
      if (!await _reopen(opened.doing, rest)) continue;
      final now = await _now();
      final then = _compare(rest, now).apart;
      if (then >= apart) return null;
      (stands, apart) = (now, then);
    }
    if (apart == 0) return stands;
    if (held.isNotEmpty) return null;
    // The last press may have opened something while the app was at work too.
    // Only where it brings everything back was it that.
    if (reopens && rest.doing is _Press) {
      if (!await _reopen(rest.doing, rest)) return stands;
      final now = await _now();
      if (_compare(rest, now).apart > 0) return null;
      _opened.add(rest);
      return now;
    }
    return stands;
  }

  Future<bool> _reopen(Doing doing, Rest rest) async {
    if (!await perform(doing)) return false;
    await _pictures(60);
    await _bringBack(rest);
    await _pictures(45);
    return true;
  }

  /// The rows of the chats that are built.
  List<Element> _rows() {
    final rows = <Element>[];
    void look(Element at) => at.widget.key is PageStorageKey<Object>
        ? rows.add(at)
        : at.visitChildren(look);

    for (final chat in find.byType(CloudyChatColumn).evaluate()) {
      chat.visitChildren(look);
    }
    return rows;
  }

  static const List<_Value<Object>> _values = [
    _Value<Set<Object>>('steps'),
    _Value<bool>('written'),
  ];

  final Set<Rest> _opened = {};
  final Set<Rest> _shut = {};

  // Presses that showed nothing new and brought nothing back.
  final Set<Rest> _vain = {};

  // Whether a field of this page does not take the keyboard back.
  bool _dumb = false;

  /// The steps after which something was open that a person had opened in a part
  /// that keeps it to itself, and that did not come back by the same presses.
  /// They are not compared.
  final List<int> shut = [];

  /// The presses that opened something the app knows nothing of, on the pages
  /// that are still there.
  List<Rest> _held(Rest rest) {
    final held = <Rest>[];
    for (final one in used) {
      held.removeWhere(
        (other) => other.routes > one.routes || other.open > one.open,
      );
      if (one.doing is _Open) held.clear();
      final holds = one.holds || _opened.contains(one);
      if (holds && !_vain.contains(one)) held.add(one);
      if (identical(one, rest)) break;
    }
    // Pages under another one cannot be seen, and what has gone again since is
    // shut.
    final words = {for (final stand in rest.stands) stand.says};
    bool lives(Rest one) {
      final came = _cameWith(one);
      return one.routes >= rest.seen &&
          (came.isEmpty || came.any(words.contains));
    }

    return [...held.reversed.where(lives).take(4)];
  }

  // The words that were not there before the step.
  Set<String> _cameWith(Rest one) {
    final before = used[used.indexOf(one) - 1];
    final had = {for (final stand in before.stands) stand.says};
    return {
      for (final stand in one.stands)
        if (stand.says.isNotEmpty && !had.contains(stand.says)) stand.says,
    };
  }

  Set<String> _lost(Rest rest) {
    final states = _states();
    return {
      for (final MapEntry(key: name, value: says) in rest.states.entries)
        if (states[name] case final now? when now != says)
          name.split(' ').first,
    }.intersection(_thrown).difference(_kept);
  }

  // The app's parts that went with those of the package round them.
  final Set<String> _thrown = {};

  /// Puts each list where the reader had it: a line that was read stands where
  /// it stood, as far as the list reaches.
  Future<void> _bringBack(Rest rest) async {
    final lists = scrollers();
    for (final (i, was) in rest.lists.indexed) {
      if (i >= lists.length) return;
      final list = lists[i];
      if (list.axis != was.axis || !list.hasContentDimensions) continue;
      if (!was.chat) {
        // A list learns how long it is only as its rows are built.
        for (var tries = 0; tries < 6; tries++) {
          final to = was.pixels.clamp(
            list.minScrollExtent,
            list.maxScrollExtent,
          );
          if ((to - list.pixels).abs() < 0.1) break;
          list.jumpTo(to);
          await phone.next();
        }
        continue;
      }
      // Whoever is at the end of a chat is at its end.
      if (was.end) {
        for (var tries = 0; tries < 60; tries++) {
          if (list.pixels - list.minScrollExtent < 0.1) break;
          list.jumpTo(
            math.max(
              list.minScrollExtent,
              list.pixels - list.viewportDimension,
            ),
          );
          await phone.next();
        }
        continue;
      }
      final line = was.lines.firstOrNull;
      if (line == null) continue;
      // Whether the list ended before the line stood right: the chat says the
      // same once more further up, or the used one reaches past its end.
      var past = false;
      var ups = 0;
      for (var tries = 0; tries < 60; tries++) {
        final here = await _now();
        // Two lines may say the same. It is the one with the most of the others
        // round it, and of two alike the nearer one.
        int round(Stand one) => was.lines
            .where(
              (other) => here.any(
                (stand) =>
                    stand.says == other.says &&
                    (stand.rect.top -
                                one.rect.top -
                                other.rect.top +
                                line.rect.top)
                            .abs() <
                        3,
              ),
            )
            .length;
        double far(Stand one) => (one.rect.top - line.rect.top).abs();
        final alike =
            [
              for (final one in here)
                if (one.says == line.says &&
                    (!past || one.rect.top <= line.rect.top + 1))
                  one,
            ]..sort((a, b) {
              final by = round(b).compareTo(round(a));
              return by != 0 ? by : far(a).compareTo(far(b));
            });
        // One alone among others stands elsewhere in the list.
        final now = alike.isEmpty || was.lines.length > 2 && round(alike[0]) < 2
            ? null
            : alike.first;
        if (past && now == null && ++ups > 4) {
          final back = axisDirectionIsReversed(list.axisDirection);
          list.jumpTo(back ? list.minScrollExtent : list.maxScrollExtent);
          await phone.next();
          break;
        }
        // Further up, where a reader goes from the end.
        final by = now == null
            ? list.viewportDimension * 0.6
            : line.rect.top - now.rect.top;
        final signed = axisDirectionIsReversed(list.axisDirection) ? by : -by;
        final to = (list.pixels + signed).clamp(
          list.minScrollExtent,
          list.maxScrollExtent,
        );
        if ((list.pixels + signed - to).abs() > 1 && !past) {
          past = true;
          final up = list.viewportDimension * 0.6;
          list.jumpTo(
            (list.pixels +
                    (axisDirectionIsReversed(list.axisDirection) ? up : -up))
                .clamp(list.minScrollExtent, list.maxScrollExtent),
          );
          await phone.next();
          continue;
        }
        if ((to - list.pixels).abs() < 0.1) break;
        list.jumpTo(to);
        await phone.next();
        if (now != null && tries > 12) break;
      }
    }
  }

  /// Has the package's parts on the open pages mounted anew, or only those in
  /// the [rows] of a chat. What the app knows of its page lives on above them.
  Future<void> _mount({bool rows = false}) async {
    final parents = <Element>[];
    // For one picture a part lacks what it holds, which it may well mind.
    final report = FlutterError.onError;
    FlutterError.onError = (_) {};
    try {
      await phone.without(() => parents.addAll(_cut(rows: rows)));
    } finally {
      FlutterError.onError = report;
    }
    for (final parent in parents) {
      // A list may have let go of its row in that very picture.
      if (parent.mounted) parent.markNeedsBuild();
    }
    await phone.next();
  }

  // Takes them off, and says from what.
  List<Element> _cut({required bool rows}) {
    final cuts = <(Element, Element)>[];
    bool holds(Element at) {
      var found = false;
      void look(Element child) {
        if (found) return;
        found =
            child.widget is Navigator ||
            _kept.contains(Makers.nameOf(child.widget));
        if (!found) child.visitChildren(look);
      }

      at.visitChildren(look);
      return found;
    }

    void look(Element at, Element? parent, {required bool page}) {
      var here = page;
      if ('${at.widget.runtimeType}'.startsWith('_ModalScope<')) {
        final route = (at.widget as dynamic).route as ModalRoute<Object?>;
        here = !route.isFirst || _nested(at);
      }
      final maker = makers.of(at);
      final own = maker == Maker.app && at is StatefulElement;
      if (here &&
          // What a route of the package puts round the app's parts belongs to
          // the route, which stays.
          (maker == Maker.app ||
              maker == Maker.package && makers.writtenInApp(at)) &&
          at.widget is! Navigator &&
          !_kept.contains(Makers.nameOf(at.widget)) &&
          !holds(at)) {
        if (own) {
          at.visitChildren((child) => cuts.add((at, child)));
          return;
        }
        if (parent is ComponentElement) {
          cuts.add((parent, at));
          return;
        }
      }
      at.visitChildren((child) => look(child, at, page: here));
    }

    if (rows) {
      for (final row in _rows()) {
        look(row, null, page: true);
      }
    } else {
      look(tester.binding.rootElement!, null, page: false);
      _thrown.clear();
    }
    void thrown(Element at) {
      if (at is StatefulElement && makers.of(at) == Maker.app) {
        _thrown.add(Makers.nameOf(at.widget));
      }
      at.visitChildren(thrown);
    }

    for (final (parent, child) in cuts) {
      thrown(child);
      parent
        // ignore: invalid_use_of_protected_member
        ..forgetChild(child)
        // ignore: invalid_use_of_protected_member
        ..deactivateChild(child);
    }
    return [for (final (parent, _) in cuts) parent];
  }

  // Whether it is a page of a navigator inside another page.
  static bool _nested(Element at) {
    var navigators = 0;
    at.visitAncestorElements((above) {
      if (above.widget is Navigator) navigators++;
      return true;
    });
    return navigators > 1;
  }

  /// What stands otherwise than in [rest], and how many things of it are not on
  /// the page mounted anew. More on that one is no other state: a list that is
  /// further down shows more of what is over it.
  ({List<Found> found, int apart}) _compare(Rest rest, List<Stand> anew) {
    final now = <Object, List<Stand>>{};
    for (final stand in anew) {
      (now[stand._key] ??= []).add(stand);
    }
    final was = <Object, List<Stand>>{};
    for (final stand in rest.stands) {
      (was[stand._key] ??= []).add(stand);
    }
    final pairs = <(Stand, Stand)>[];
    final alone = <Stand>[];
    final only = <Stand>[];
    for (final key in {...was.keys, ...now.keys}) {
      final a = [...?was[key]];
      final b = [...?now[key]];
      if (a.length == b.length) {
        int down(Stand one, Stand other) {
          final by = one.rect.top.compareTo(other.rect.top);
          return by != 0 ? by : one.rect.left.compareTo(other.rect.left);
        }

        a.sort(down);
        b.sort(down);
        for (var i = 0; i < a.length; i++) {
          pairs.add((a[i], b[i]));
        }
        continue;
      }
      while (a.isNotEmpty && b.isNotEmpty) {
        (Stand, Stand)? nearest;
        var least = double.infinity;
        for (final one in a) {
          for (final other in b) {
            final far = (one.rect.center - other.rect.center).distance;
            if (far < least) (nearest, least) = ((one, other), far);
          }
        }
        pairs.add(nearest!);
        a.remove(nearest.$1);
        b.remove(nearest.$2);
      }
      alone.addAll(a);
      only.addAll(b);
    }
    // A drawing another part draws in the same place is the same to see.
    alone.removeWhere((one) {
      final other = only
          .where(
            (other) =>
                one.says == other.says &&
                _off(one.rect, other.rect).distance <= _most &&
                _like(one.colour, other.colour),
          )
          .firstOrNull;
      return only.remove(other);
    });
    final off = <(Stand, Stand, Offset)>[
      for (final (a, b) in pairs)
        if (!a.meant)
          if (_off(a.rect, b.rect) case final by when by.distance > _most)
            (a, b, by),
    ];
    final found = <String, Found>{};
    off.sort((x, y) {
      final words = (x.$1.says.isEmpty ? 1 : 0) - (y.$1.says.isEmpty ? 1 : 0);
      return words != 0 ? words : x.$1.rect.top.compareTo(y.$1.rect.top);
    });
    // Most of what stands elsewhere went the same way, and is told by one.
    final ways = <(int, int), List<(Stand, Stand, Offset)>>{};
    for (final one in off) {
      (ways[(one.$3.dx.round(), one.$3.dy.round())] ??= []).add(one);
    }
    if (ways.isNotEmpty) {
      final most = ways.values.reduce((a, b) => b.length > a.length ? b : a);
      final (a, _, by) = most.first;
      found['place'] = Found(
        Fault.leftover,
        who: a.who,
        says: a.says,
        what:
            'stands ${by.dx.toStringAsFixed(1)} px across and '
            '${by.dy.toStringAsFixed(1)} px down from where it stands anew'
            '${ways.length == 1 ? '' : ', others elsewhere'}',
        size: by.distance,
        places: [for (final (a, _, _) in off) a.rect],
        anew: [for (final (_, b, _) in off) b.rect],
      )..others = off.length - 1;
    }
    bool counts(Stand stand) =>
        !stand.meant &&
        !stand.apps &&
        (stand.seen.height - stand.rect.height).abs() < 0.5;
    final gone = alone.where(counts).toList();
    final come = only.where(counts).toList();
    final dyed = [
      for (final (a, b) in pairs)
        if (!a.meant && !_like(a.colour, b.colour)) (a, b),
    ];
    if (off.isEmpty) {
      for (final (one, there) in [
        for (final one in gone) (one, true),
        for (final one in come) (one, false),
      ]) {
        final key = 'only $there';
        if (found[key] case final first?) {
          first.others++;
          (there ? first.places : first.anew).add(one.rect);
          continue;
        }
        found[key] = Found(
          Fault.leftover,
          who: one.who,
          says: one.says,
          what: there
              ? 'is there, and is not there anew'
              : 'is not there, and is there anew',
          size: 1000,
          places: [if (there) one.rect],
          anew: [if (!there) one.rect],
        );
      }
      if (dyed.firstOrNull case (final a, final b)) {
        String name(Color? colour) => colour!.toARGB32().toRadixString(16);
        found['colour'] = Found(
          Fault.leftover,
          who: a.who,
          says: a.says,
          what: 'has the colour ${name(a.colour)}, and anew ${name(b.colour)}',
          size: 1,
          places: [for (final (a, _) in dyed) a.rect],
          anew: [for (final (_, b) in dyed) b.rect],
        )..others = dyed.length - 1;
      }
    }
    return (found: [...found.values], apart: gone.length + dyed.length);
  }

  static const double _most = 0.6;

  static Offset _off(Rect a, Rect b) {
    double most(double one, double other) =>
        one.abs() > other.abs() ? one : other;
    return Offset(
      most(a.left - b.left, a.right - b.right),
      most(a.top - b.top, a.bottom - b.bottom),
    );
  }

  // One with a shade is compared by nothing.
  static bool _like(Color? a, Color? b) {
    if (a == null || b == null) return true;
    return [
      a.a - b.a,
      a.r - b.r,
      a.g - b.g,
      a.b - b.b,
    ].every((by) => by.abs() < 0.02);
  }
}

/// One thing a row of a chat keeps under its key.
class _Value<T extends Object> {
  const _Value(this.slot);

  final String slot;

  T? of(Element row) => CloudyKept<T>(slot).read(row);

  void put(Element row, Object? value) {
    if (value is T) CloudyKept<T>(slot).write(row, value);
  }
}

/// The screen as it was drawn last, a pixel for each of the page's.
ui.Image pictureOf(WidgetTester tester) {
  final view = tester.binding.renderViews.first;
  return (view.debugLayer! as OffsetLayer).toImageSync(
    Offset.zero & tester.view.physicalSize,
    pixelRatio: 1 / tester.view.devicePixelRatio,
  );
}
