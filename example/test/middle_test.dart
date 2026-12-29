// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// Whatever stands alone in a button, a pill or a tab stands in the middle of
// it. Every page the gallery lists is opened, what is on it is pressed, written
// in and scrolled until nothing is new, and after each step what is on the
// screen is measured in a picture of it, with the package's own fonts. Letters
// a phone shows larger than they are set stand elsewhere than they do at their
// own size, so all of it runs at both: that is what takes the time.
//
// What is to stand in the middle is asked of what holds it, never of a name: a
// pressable or a pill whose content is centred, or that is cut to its content.
// A row, which lays its words out from its start, holds nothing in its middle.
// One that was seen and could never be measured is named too.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cloudy_xui/cloudy_xui.dart' hide CloudyPressable;
// ignore: implementation_imports
import 'package:cloudy_xui/src/glass.dart';
// ignore: implementation_imports
import 'package:cloudy_xui/src/grown.dart' show CloudyGrownPanel;
import 'package:cloudy_xui/src/pressable.dart' show CloudyPressable;
// ignore: implementation_imports
import 'package:cloudy_xui/src/scroll_fade.dart' show cloudyScrollFadeLength;
import 'package:cloudy_xui_example/gallery.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// How far beside the middle something may stand, in logical pixels.
const double _most = 0.6;

/// Pixels of the picture for each of the page's, as a phone has them.
const double _ratio = 3;

/// More steps than any page has: one that needs them goes round in a circle.
const int _enough = 600;

void main() {
  setUpAll(() async {
    for (final (family, file) in const [
      ('packages/cloudy_xui/Onest', 'Onest-wght.ttf'),
      ('packages/cloudy_xui/JetBrainsMono', 'JetBrainsMono-wght.ttf'),
    ]) {
      final font = rootBundle.load('packages/cloudy_xui/fonts/$file');
      await (FontLoader(family)..addFont(font)).load();
    }
  });

  for (final (scale, size) in const [
    (1.0, Size(393, 852)),
    (1.3, Size(360, 740)),
  ]) {
    testWidgets('at $scale every word and drawing alone in a button, a pill or '
        'a tab stands in its middle', (tester) async {
      tester.view
        ..devicePixelRatio = _ratio
        ..physicalSize = size * _ratio;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await tester.pumpWidget(const GalleryApp());
      await _settle(tester);
      final pages = [for (final row in tester.widgetList(_rows)) row.key!];
      expect(pages, isNotEmpty);

      final off = <String>[];
      final all = <String, int>{};
      for (final page in [null, ...pages]) {
        final sweep = _Sweep(tester, page);
        await sweep.run();
        off
          ..addAll(sweep.off)
          ..addAll(sweep.missed);
        if (page != null && sweep.steps < 2) {
          off.add('${sweep.name}: nothing could be pressed');
        }
        debugPrint('${sweep.name}: ${sweep.steps} steps, ${sweep.held}');
        sweep.held.forEach((kind, n) => all[kind] = (all[kind] ?? 0) + n);
      }
      // What a page began may still wait for its answer.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 30));
      debugPrint('at $scale measured $all on ${pages.length} pages');
      expect(off, isEmpty, reason: off.join('\n'));
      expect(
        all.keys,
        containsAll(<String>['button', 'pill', 'tab', 'pick', 'colour']),
      );
    });
  }
}

final Finder _rows = find.byWidgetPredicate(
  (w) => switch (w.key) {
    ValueKey<(String, String)>(value: (final list, _)) => list.startsWith(
      'gallery',
    ),
    _ => false,
  },
  skipOffstage: false,
);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// One page of the gallery, with all its steps.
class _Sweep {
  _Sweep(this.tester, this.page);

  final WidgetTester tester;

  /// The page's row on the first page; null for the first page itself.
  final Key? page;

  /// What stands beside its middle: page, step, word and distance.
  final List<String> off = [];

  /// How many of each kind were measured, each once however often it was seen.
  final Map<String, int> held = {};

  // What was seen on the screen and could not be measured there, with the step
  // that was first in, and what was measured.
  final Map<String, String> _seen = {};
  final Set<String> _known = {};
  final Set<String> _told = {};
  int steps = 0;

  /// What was seen and never measured.
  Iterable<String> get missed => [
    for (final MapEntry(key: one, value: step) in _seen.entries)
      if (!_known.contains(one)) '$name, $step, $one: seen, never measured',
  ];

  String get name => switch (page) {
    ValueKey<(String, String)>(value: (_, final id)) => id,
    _ => 'the first page',
  };

  late Route<Object?> _route;

  Future<void> _enter() async {
    if (page case final page?) {
      await tester.ensureVisible(find.byKey(page, skipOffstage: false));
      await _settle(tester);
      await tester.tap(find.byKey(page));
      await _settle(tester);
    }
    _root.popUntil((route) {
      _route = route;
      return true;
    });
  }

  NavigatorState get _root => tester.state(find.byType(Navigator).first);

  /// Leaves the last page that was opened over the one the gallery lists.
  bool _leave() {
    final navigators = tester
        .stateList<NavigatorState>(find.byType(Navigator))
        .toList();
    for (final navigator in navigators.reversed) {
      final over = identical(navigator, navigators.first)
          ? !_route.isCurrent
          : navigator.canPop();
      if (!over) continue;
      navigator.pop();
      return true;
    }
    return false;
  }

  void _visit(void Function(Element element) visit) {
    void on(Element element) {
      if (element.widget is CloudyPressable) visit(element);
      element.debugVisitOnstageChildren(on);
    }

    tester.binding.rootElement!.debugVisitOnstageChildren(on);
  }

  Future<void> run() async {
    await _enter();
    await _look('opened');
    // What was pressed or written in, and what the screen said then.
    final done = <Object>{};
    final said = <Object>{};
    final times = <Object, int>{};
    while (true) {
      if (steps == _enough) {
        off.add('$name: still something new after $_enough steps');
        break;
      }
      // The rows of the first page lead to the pages, which come by themselves.
      final field = page == null ? null : _field(done);
      final press = page == null || field != null ? null : _press(done);
      if (field case (final key, final words)) {
        done.add(key);
        // It is built anew as the focus comes.
        words.focusNode.requestFocus();
        await tester.pump();
        tester.testTextInput.enterText('Water at 8');
        await _after('wrote');
      } else if (press != null) {
        final (key, label, at) = press;
        await tester.tapAt(at);
        await _after('pressed "$label"');
        // One that leads on to something new, as the next question does, is
        // pressed again.
        final often = times[key] = (times[key] ?? 0) + 1;
        if (!said.add((key, _words())) || often > 5) done.add(key);
        if (!_route.isActive) {
          done.add(key);
          await _enter();
        }
      } else if (_scroll()) {
        await _after('scrolled');
      } else if (_leave()) {
        await _after('went back');
      } else {
        break;
      }
      // The rest of the page is measured all the same.
      if (tester.takeException() case final error?) {
        off.add('$name, step $steps: ${'$error'.split('\n').first}');
      }
    }
    if (_route.isActive) {
      _root.popUntil((route) => route.isFirst);
      await _settle(tester);
    }
  }

  Future<void> _after(String step) async {
    steps++;
    await _settle(tester);
    await _look(step);
  }

  /// All that can be read on the screen, figures left out: a clock runs on.
  String _words() {
    final words = StringBuffer();
    void on(Element element) {
      if (element.widget case final RichText text) {
        words.writeln(text.text.toPlainText().replaceAll(RegExp('[0-9]'), ''));
      }
      element.debugVisitOnstageChildren(on);
    }

    tester.binding.rootElement!.debugVisitOnstageChildren(on);
    return '$words';
  }

  /// The first field in sight that has not been written in yet.
  (Object, EditableText)? _field(Set<Object> done) {
    final fields = find.byType(EditableText).hitTestable().evaluate();
    for (final (i, element) in fields.indexed) {
      final key = ('field', identical(ModalRoute.of(element), _route), i);
      final field = element.widget as EditableText;
      if (!field.readOnly && !done.contains(key)) return (key, field);
    }
    return null;
  }

  /// The narrowest pressable in sight that has not been pressed yet: buttons
  /// come before the rows of a list, which lead to other pages.
  (Object, String, Offset)? _press(Set<Object> done) {
    (Object, String, Offset)? next;
    var least = double.infinity;
    final size = tester.view.physicalSize / _ratio;
    _visit((element) {
      final widget = element.widget as CloudyPressable;
      final box = element.renderObject;
      if (widget.onPressed == null && widget.menu == null) return;
      if (box is! RenderBox || !box.hasSize) return;
      final at = box.localToGlobal(box.size.center(Offset.zero));
      if (box.size.width >= least || !(Offset.zero & size).contains(at)) return;
      // Its name; what follows says how it stands.
      final label = _figures((widget.semanticLabel ?? '').split(',').first);
      // A page opened anew is another route, with nothing new on it. Two of one
      // name on a page are of different sizes.
      final key = (
        identical(ModalRoute.of(element), _route),
        label,
        box.size.width.round(),
      );
      if (done.contains(key) || !_hits(at, box)) return;
      least = box.size.width;
      next = (key, label, at);
    });
    return next;
  }

  static String _figures(String words) =>
      words.replaceAll(RegExp('[0-9]+'), '#');

  bool _hits(Offset at, RenderBox box) => tester
      .hitTestOnBinding(at)
      .path
      .any((entry) => identical(box, entry.target));

  /// Whether nothing lies over [holder] at [at]: a finger there reaches it or
  /// the tab it stands in, or what it meets first is in it, or round it where
  /// it lets a finger through.
  bool _clear(Offset at, _Holder holder) {
    final _Holder(:box, :inside) = holder;
    if (_hits(at, box) || inside != null && _hits(at, inside.box)) return true;
    // A text puts its words before itself.
    final first = tester
        .hitTestOnBinding(at)
        .path
        .map((entry) => entry.target)
        .whereType<RenderObject>()
        .first;
    List<RenderObject> way(RenderObject from) =>
        [for (RenderObject? node = from; node != null; node = node.parent) node]
            .reversed
            .toList();
    final (mine, its) = (way(box), way(first));
    var fork = 0;
    while (fork < mine.length &&
        fork < its.length &&
        identical(mine[fork], its[fork])) {
      fork++;
    }
    if (fork == mine.length || fork == its.length) return true;
    if (holder.element.widget is CloudyPressable) return false;
    // A pill that is only read lets a finger through to what lies under it.
    final order = <RenderObject>[];
    mine[fork - 1].visitChildren(order.add);
    return order.indexOf(its[fork]) < order.indexOf(mine[fork]);
  }

  // Where each scroller has stood.
  final Map<ScrollPosition, List<double>> _stood = {};

  /// Shows a part of the page that was not seen yet, further on or back, or one
  /// of a row in it that goes on past the screen's side.
  bool _scroll() {
    for (final element in find.byType(Scrollable).hitTestable().evaluate()) {
      final position =
          ((element as StatefulElement).state as ScrollableState).position;
      final part = position.viewportDimension * 0.7;
      if (position.viewportDimension < 200) continue;
      final stood = _stood.putIfAbsent(position, () => [])
        ..add(position.pixels);
      for (final by in [part, -part]) {
        final to = (position.pixels + by).clamp(
          position.minScrollExtent,
          position.maxScrollExtent,
        );
        // At an end every step but a small one shows something new.
        final near = math.min(part / 2, (to - position.pixels).abs() / 2);
        if (near < 1 || stood.any((at) => (at - to).abs() <= near)) continue;
        stood.add(to);
        position.jumpTo(to);
        return true;
      }
    }
    return false;
  }

  /// Measures what is on the screen. What stands beside its middle may be on
  /// its way there, so it is looked at again later; what is cut by the end of
  /// its list is brought out of that and looked at there.
  Future<void> _look(String step) async {
    Future<void> measure() async {
      if (!await _measured(step, tells: false)) return;
      await _settle(tester);
      await _measured(step, tells: true);
    }

    await measure();
    for (var holder = _cut(); holder != null; holder = _cut()) {
      for (final (window, position) in holder.windows) {
        final rect = holder.rect;
        // No further than it takes: what a button says can hang on how much of
        // its page is in sight.
        final by = axisDirectionToAxis(position.axisDirection) == Axis.vertical
            ? math.max<double>(0, rect.bottom - window.bottom) -
                  math.max<double>(0, window.top - rect.top)
            : math.max<double>(0, rect.right - window.right) -
                  math.max<double>(0, window.left - rect.left);
        if (by == 0) continue;
        final step = by + by.sign;
        final back = axisDirectionIsReversed(position.axisDirection);
        position.jumpTo(
          (position.pixels + (back ? -step : step)).clamp(
            position.minScrollExtent,
            position.maxScrollExtent,
          ),
        );
      }
      await _settle(tester);
      await measure();
    }
  }

  // How often each was brought into sight.
  final Map<String, int> _brought = {};

  /// The first thing in a list that was seen and not measured yet. A list can
  /// get longer as it is scrolled, so one is brought into sight a few times.
  _Holder? _cut() {
    for (final holder in _holders()) {
      if (holder.windows.isEmpty || !holder.painted || !holder.meant) continue;
      final one = _oneOf(holder);
      if (_known.contains(one)) continue;
      final times = _brought[one] = (_brought[one] ?? 0) + 1;
      if (times <= 3) return holder;
    }
    return null;
  }

  String _oneOf(_Holder holder) =>
      '${holder.kind} "${_figures(holder.says)}" '
      '${holder.rect.height.round()} high';

  /// Whether something stands beside its middle that was not told yet; [tells]
  /// tells it.
  Future<bool> _measured(String step, {required bool tells}) async {
    var beside = false;
    final holders = _holders();
    final picture = await _Picture.of(tester);
    for (final holder in holders) {
      if (!holder.painted || !holder.meant) continue;
      final one = _oneOf(holder);
      final result = holder.measure(picture, _clear);
      if (result == null) {
        _seen.putIfAbsent(one, () => 'step $steps ($step), ${holder.hidden}');
        continue;
      }
      if (_known.add(one)) held[holder.kind] = (held[holder.kind] ?? 0) + 1;
      final (:aside, :down) = result;
      for (final (way, by) in [('sideways', aside), ('down', down)]) {
        final told = '$one ${holder.rect.width.round()} $way';
        if (by == null || by.abs() <= _most || _told.contains(told)) continue;
        beside = true;
        if (!tells) continue;
        _told.add(told);
        off.add(
          '$name, step $steps ($step), ${holder.kind} "${holder.says}": '
          '${by.toStringAsFixed(2)} px $way',
        );
      }
    }
    return beside;
  }

  /// What holds something in its middle on the screen now.
  List<_Holder> _holders() {
    final holders = <_Holder>[];
    void on(
      Element element,
      _Holder? inside,
      String? among,
      List<(Rect, ScrollPosition)> windows,
    ) {
      final widget = element.widget;
      var around = inside;
      var kind = among;
      var through = windows;
      if (widget is CloudyTabBar || widget is CloudyTabs) kind = 'tab';
      if (widget is CloudySegmented) kind = 'pick';
      if (widget is CloudyButton) kind = 'button';
      if (widget is CloudyTag) kind = 'pill';
      // The menu of a button hangs on it in the tree and stands by itself.
      if (widget is CloudyGrownPanel) around = kind = null;
      if (element case StatefulElement(:final ScrollableState state)) {
        through = [...windows, ?_window(element, state.position)];
      }
      // What can be pressed as one thing is one, whatever lies round it.
      final pill = widget is CloudyTag || widget is CloudySwatch;
      final capsule =
          widget is CloudyGlassPane &&
          widget.shape == const CloudyGlassShape.capsule();
      final button =
          widget is CloudyPressable &&
          inside?.kind != 'pill' &&
          inside?.kind != 'colour';
      if (pill || capsule || button) {
        final box = element.renderObject! as RenderBox;
        inside?.pieces.add(box);
        around = _Holder(
          element,
          box,
          widget is CloudySwatch
              ? 'colour'
              : capsule
              ? 'pill'
              : kind ?? 'button',
          inside: inside,
          sure: kind != null || widget is CloudySwatch,
          windows: through,
          name: switch (widget) {
            CloudyPressable(:final semanticLabel) => semanticLabel,
            CloudySwatch(:final semanticLabel) => semanticLabel,
            _ => null,
          },
          less: widget is! CloudyPressable
              ? EdgeInsets.zero
              : widget.groundInset
                    .add(widget.touchBand)
                    .resolve(Directionality.of(element)),
        );
        holders.add(around);
      } else if (inside != null && element is RenderObjectElement) {
        inside.meets(element.renderObject);
      }
      if (widget is CloudyIcon && inside != null) {
        inside.pieces.add(element.renderObject! as RenderBox);
        return;
      }
      element.debugVisitOnstageChildren(
        (child) => on(child, around, kind, through),
      );
    }

    tester.binding.rootElement!.debugVisitOnstageChildren(
      (child) => on(child, null, null, const []),
    );
    return holders;
  }

  /// The part of a scroller in which nothing fades: at a side with more behind
  /// it, what scrolls goes out over the last of the way.
  static (Rect, ScrollPosition)? _window(
    Element element,
    ScrollPosition position,
  ) {
    final box = element.renderObject! as RenderBox;
    if (!position.hasContentDimensions || !box.hasSize) return null;
    var fades = CloudySpace.edge;
    element.visitAncestorElements((above) {
      final widget = above.widget;
      if (widget is CloudyScrollFade && widget.axis == position.axis) {
        fades = cloudyScrollFadeLength;
      }
      return widget is! Scrollable && widget is! CloudyScrollFade;
    });
    final before = position.extentBefore > 1 ? fades : 0.0;
    final after = position.extentAfter > 1 ? fades : 0.0;
    final soft = switch (position.axisDirection) {
      AxisDirection.down => EdgeInsets.only(top: before, bottom: after),
      AxisDirection.up => EdgeInsets.only(top: after, bottom: before),
      AxisDirection.right => EdgeInsets.only(left: before, right: after),
      AxisDirection.left => EdgeInsets.only(left: after, right: before),
    };
    return (soft.deflateRect(_Holder._rectOf(box)), position);
  }
}

/// How a piece stands in what holds it: what keeps it in the middle, seen from
/// the outside, null for a row, which begins at its start; whether it stands
/// over or under something else, and the place it has there; and whether each of
/// those is in the middle by itself.
typedef _Stand = ({
  RenderBox piece,
  Object? keeper,
  bool over,
  bool alone,
  RenderBox? place,
});

/// A button, a pill or a tab, and what is drawn in it.
class _Holder {
  _Holder(
    this.element,
    this.box,
    this.kind, {
    required this.inside,
    required this.sure,
    required this.name,
    required this.less,
    required this.windows,
  });

  final Element element;
  final RenderBox box;
  final String kind;

  /// The one it stands in itself, as a number in a tab does.
  final _Holder? inside;

  /// Whether it is a button, a pill or a tab of the package, which hold what is
  /// in them in their middle however they are built. Any other pressable is
  /// asked how it lays out what it holds.
  final bool sure;

  /// What a screen reader calls it.
  final String? name;

  /// What a finger reaches beside its ground.
  final EdgeInsets less;

  /// What of the scrollers round it shows all that is in them.
  final List<(Rect, ScrollPosition)> windows;

  /// Where it is when [measure] cannot measure it.
  String hidden = '';

  final List<RenderBox> pieces = [];

  // Whether something is drawn over the whole of it, as a sign that one painter
  // draws with the room round it.
  bool _whole = false;

  Rect get rect => less.deflateRect(_rectOf(box));

  /// Whether it is there to be seen; a number that waits behind the drawing of
  /// its tab is not.
  bool get painted {
    for (RenderObject node = box; node.parent != null; node = node.parent!) {
      if (!node.parent!.paintsChild(node)) return false;
    }
    return true;
  }

  static Rect _rectOf(RenderBox box) => MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  );

  void meets(RenderObject object) {
    switch (object) {
      case RenderParagraph():
        if (object.text.toPlainText().trim().isNotEmpty) pieces.add(object);
      case RenderCustomPaint(painter: != null):
        _draws(object);
      case RenderDecoratedBox(decoration: BoxDecoration(color: != null)):
        _draws(object);
      case RenderBox():
        var leaf = true;
        object.visitChildren((_) => leaf = false);
        if (leaf) _draws(object);
      default:
    }
  }

  // As large as the whole it is a ground, or a sign with its room.
  void _draws(RenderBox drawing) {
    final wide = drawing.size.width;
    if (wide > 0 && wide < box.size.width - less.horizontal - 1) {
      pieces.add(drawing);
    } else if (drawing is RenderCustomPaint && drawing.child == null) {
      _whole = true;
    }
  }

  late final List<_Stand> _stands = [
    for (final piece in pieces) ?_wayTo(piece),
  ];

  /// What it says.
  late final String says = () {
    final words = [
      for (final stand in _stands)
        if (stand.piece case final RenderParagraph text)
          text.text.toPlainText(),
    ];
    return words.isEmpty ? 'the drawing of $name' : words.join(' ');
  }();

  /// Whether what it holds is meant to stand in its middle: everything in it
  /// lies in one thing that is centred, or it is a row.
  late final bool meant = _stands.isEmpty
      ? _whole
      : _stands.first.keeper != null &&
            _stands.every((one) => identical(one.keeper, _stands.first.keeper));

  /// How far beside its middle its content stands; null where nothing of it is
  /// to be seen, or not all.
  ({double? aside, double? down})? measure(
    _Picture picture,
    bool Function(Offset at, _Holder holder) clear,
  ) {
    final rect = this.rect;
    hidden = 'past the edge of the screen';
    if (!picture.holds(rect)) return null;
    hidden = 'where its list ends';
    for (final (window, _) in windows) {
      if (window.expandToInclude(rect) != window) return null;
    }
    hidden = 'under something else';
    for (final at in [
      rect.center,
      rect.topCenter + const Offset(0, 2),
      rect.bottomCenter - const Offset(0, 2),
    ]) {
      if (!clear(at, this)) return null;
    }
    hidden = 'with nothing drawn in it';
    final Offset(dx: mid, dy: half) = rect.center;
    if (_stands.isEmpty) {
      // Inside of its corners, whatever they are.
      final sign = picture.inkIn(rect.deflate(rect.shortestSide * 0.15));
      if (sign == null) return null;
      return (aside: sign.center.dx - mid, down: sign.center.dy - half);
    }
    // A drawing beside a word ends with its box, or with what is drawn in it.
    Rect? all;
    Rect? drawn;
    double? aside;
    double? down;
    (double, double)? pile;
    for (final (:piece, keeper: _, :over, :alone, :place) in _stands) {
      final at = _rectOf(piece);
      final ink = picture.inkIn(at);
      if (ink == null) continue;
      final takes = piece is RenderParagraph ? _wordsOf(piece, at) : at;
      final seen = piece is RenderParagraph ? takes : ink;
      drawn = drawn?.expandToInclude(seen) ?? seen;
      all = all?.expandToInclude(takes) ?? takes;
      if (alone) aside = _further(aside, takes.center.dx - mid);
      // Over a word a drawing begins an eighth down in its box, as most do; a
      // number that takes its place is larger than that.
      final box = place == null ? at : at.intersect(_rectOf(place));
      final air = place == null ? 0.0 : box.height / 8;
      final (top, bottom) = piece is RenderParagraph
          ? _letters(piece, at, picture) ?? (null, null)
          : (box.top + air, box.bottom - air);
      if (top == null || bottom == null) {
        // A sign that is no letter has no line of its own to stand on.
        final words = (piece as RenderParagraph).text.toPlainText();
        if (!words.contains(_flat) && !words.contains(_round)) continue;
        hidden = 'with letters that cannot be told from their ground';
        return null;
      }
      if (over) {
        final (high, low) = pile ?? (top, bottom);
        pile = (math.min(high, top), math.max(low, bottom));
      } else {
        down = _further(down, (top + bottom) / 2 - half);
      }
    }
    if (all == null || drawn == null) return null;
    if (pile case (final top, final bottom)) {
      down = _further(down, (top + bottom) / 2 - half);
    }
    return (
      // A disc and its name make no pair with one middle: the ring round a
      // picked one reaches past it, and nothing does on the side of the name.
      aside: kind == 'colour' && _stands.length > 1
          ? null
          : _further(
              aside,
              _stands.length == 1
                  ? all.center.dx - mid
                  : _less(all, drawn, mid),
            ),
      down: down,
    );
  }

  /// The room the letters of [text] take in it: the text itself can be wider
  /// than they are. One that was cut fills it.
  static Rect _wordsOf(RenderParagraph text, Rect at) {
    if (text.didExceedMaxLines) return at;
    final words = text.text.toPlainText(includeSemanticsLabels: false);
    final boxes = text.getBoxesForSelection(
      TextSelection(
        baseOffset: words.length - words.trimLeft().length,
        extentOffset: words.trimRight().length,
      ),
    );
    return boxes
        .map((box) => box.toRect())
        .fold<Rect?>(null, (all, box) => all?.expandToInclude(box) ?? box)!
        .shift(at.topLeft);
  }

  static double _less(Rect box, Rect ink, double mid) {
    final byBox = box.center.dx - mid;
    final byInk = ink.center.dx - mid;
    return byBox.abs() < byInk.abs() ? byBox : byInk;
  }

  /// Null for what is not painted.
  _Stand? _wayTo(RenderBox piece) {
    RenderObject? keeper;
    var over = false;
    var alone = true;
    var row = false;
    RenderObject? below;
    RenderBox? place;
    for (
      RenderObject node = piece;
      !identical(node, box);
      below = node, node = node.parent!
    ) {
      if (!node.parent!.paintsChild(node)) return null;
      switch (node) {
        case RenderPositionedBox(:final alignment):
          final centres =
              alignment.resolve(TextDirection.ltr) == Alignment.center;
          keeper = centres ? node : null;
        case RenderFlex(:final direction, :final crossAxisAlignment):
          // A part that takes all the room there is leaves none to stand in
          // the middle of.
          node.visitChildren((child) {
            final data = child.parentData! as FlexParentData;
            row = row || (data.flex ?? 0) > 0 && data.fit != FlexFit.loose;
          });
          // One that is stretched begins at its start all the same.
          final cut =
              node.mainAxisSize == MainAxisSize.min &&
              node.constraints.minWidth < node.size.width;
          final centres =
              cut || node.mainAxisAlignment == MainAxisAlignment.center;
          keeper = centres ? node : null;
          if (node.childCount < 2) continue;
          if (direction == Axis.vertical) {
            over = true;
            if (below case final RenderBox child) place ??= child;
            alone = alone && crossAxisAlignment == CrossAxisAlignment.center;
          } else {
            alone = false;
          }
      }
    }
    if (row) keeper = null;
    return (
      piece: piece,
      keeper: sure ? box : keeper,
      over: over,
      alone: over && alone,
      place: place,
    );
  }

  static double? _further(double? a, double? b) =>
      a == null || b != null && b.abs() > a.abs() ? b : a;

  // Letters that stand flat on their line, and those that reach a little under
  // it.
  static final RegExp _flat = RegExp('[AEFHIKLMNPRTVWXYZ1247fhiklmnrxz]');
  static final RegExp _round = RegExp('[BCDGOSU035689abcdestuvwo]');

  // How high a capital is, in the size of its letters.
  static const double _sans = 0.707;
  static const double _code = 0.73;

  /// From the top of a capital in the first line to the line the letters of the
  /// last one stand on. A word of small letters alone is held to it too, or two
  /// pills beside each other would have two lines.
  static (double, double)? _letters(
    RenderParagraph text,
    Rect at,
    _Picture picture,
  ) {
    // As it is drawn: what is read out has other places.
    final words = text.text.toPlainText(includeSemanticsLabels: false);
    final letters = [
      for (final kind in [_flat, _round])
        for (final letter in kind.allMatches(words))
          for (final box in text.getBoxesForSelection(
            TextSelection(baseOffset: letter.start, extentOffset: letter.end),
          ))
            // A part that only leaves room is set in letters of no size.
            if (!box.toRect().isEmpty) (at: letter.start, box: box.toRect()),
    ];
    if (letters.isEmpty) return null;
    final lines = [for (final (at: _, :box) in letters) box.bottom];
    final (top, bottom) = (lines.reduce(math.min), lines.reduce(math.max));
    double? standsOn(double line) => picture
        .inkIn(
          letters
              .firstWhere((letter) => (letter.box.bottom - line).abs() < 2)
              .box
              .shift(at.topLeft),
        )
        ?.bottom;
    final (first, last) = (standsOn(top), standsOn(bottom));
    if (first == null || last == null) return null;
    final begins = letters.firstWhere(
      (letter) => (letter.box.bottom - top).abs() < 2,
    );
    final style = _styleAt(begins.at, text.text);
    final size = style?.fontSize;
    if (size == null) return null;
    final mono = style!.fontFamily?.endsWith('JetBrainsMono') ?? false;
    return (first - (mono ? _code : _sans) * text.textScaler.scale(size), last);
  }

  /// The style a letter of [span] is drawn in, with all it takes from the
  /// spans round its own.
  static TextStyle? _styleAt(int letter, InlineSpan span) {
    var left = letter;
    TextStyle? found;
    bool look(InlineSpan span, TextStyle? round) {
      final style = round?.merge(span.style) ?? span.style;
      final long = span is TextSpan ? span.text?.length ?? 0 : 1;
      if (left < long) {
        found = style;
        return true;
      }
      left -= long;
      return span is TextSpan &&
          (span.children ?? const []).any((child) => look(child, style));
    }

    look(span, null);
    return found;
  }
}

/// What is on the screen, pixel by pixel.
class _Picture {
  _Picture(this._pixels, this._wide, this._high);

  static Future<_Picture> of(WidgetTester tester) async {
    final view = tester.binding.renderViews.first;
    final layer = view.debugLayer! as OffsetLayer;
    final bounds = Offset.zero & tester.view.physicalSize;
    return (await tester.runAsync(() async {
      final image = await layer.toImage(bounds);
      final data = await image.toByteData();
      final picture = _Picture(
        data!.buffer.asUint32List(),
        image.width,
        image.height,
      );
      image.dispose();
      return picture;
    }))!;
  }

  final Uint32List _pixels;
  final int _wide;
  final int _high;

  bool holds(Rect rect) =>
      rect.left >= 0 &&
      rect.top >= 0 &&
      rect.right * _ratio <= _wide &&
      rect.bottom * _ratio <= _high;

  static int _apart(int a, int b) {
    var apart = 0;
    for (var shift = 0; shift < 24; shift += 8) {
      apart += ((a >> shift & 0xFF) - (b >> shift & 0xFF)).abs();
    }
    return apart;
  }

  /// Where in [rect] something is drawn on what most of its edge shows; null
  /// for nowhere.
  Rect? inkIn(Rect rect) {
    final left = math.max(0, (rect.left * _ratio).floor());
    final top = math.max(0, (rect.top * _ratio).floor());
    final right = math.min(_wide, (rect.right * _ratio).ceil());
    final bottom = math.min(_high, (rect.bottom * _ratio).ceil());
    if (left >= right || top >= bottom) return null;
    final ground = _pixels[top * _wide + (left + right) ~/ 2];
    var most = 0;
    for (var y = top; y < bottom; y++) {
      for (var x = left; x < right; x++) {
        most = math.max(most, _apart(_pixels[y * _wide + x], ground));
      }
    }
    if (most < 40) return null;
    var ink = Rect.zero;
    var none = true;
    for (var y = top; y < bottom; y++) {
      for (var x = left; x < right; x++) {
        if (_apart(_pixels[y * _wide + x], ground) * 5 < most * 2) continue;
        final dot = Rect.fromLTWH(
          x / _ratio,
          y / _ratio,
          1 / _ratio,
          1 / _ratio,
        );
        ink = none ? dot : ink.expandToInclude(dot);
        none = false;
      }
    }
    return ink;
  }
}
