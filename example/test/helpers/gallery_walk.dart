// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// A way through a page of the gallery that finds by itself what there is to do
// on it: it writes in every field, presses whatever can be pressed and scrolls,
// until nothing is new.
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart'
    show CloudyPermissionCard, CloudyQuestionCard;
import 'package:cloudy_xui/src/pressable.dart' show CloudyPressable;
import 'package:cloudy_xui/src/tab_bar.dart' show CloudyTabBar;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Draws letters with the package's own fonts, as a phone does.
Future<void> loadPackageFonts() async {
  for (final (family, file) in const [
    ('packages/cloudy_xui/Onest', 'Onest-wght.ttf'),
    ('packages/cloudy_xui/JetBrainsMono', 'JetBrainsMono-wght.ttf'),
  ]) {
    final font = rootBundle.load('packages/cloudy_xui/fonts/$file');
    await (FontLoader(family)..addFont(font)).load();
  }
}

/// The rows of the gallery's first page, each of which leads to a page.
final Finder galleryRows = find.byWidgetPredicate(
  (w) => switch (w.key) {
    ValueKey<(String, String)>(value: (final list, _)) => list.startsWith(
      'gallery',
    ),
    _ => false,
  },
  skipOffstage: false,
);

/// What a finger can press now.
typedef WalkPress = ({
  /// What tells it from everything else that can be pressed on the page.
  Object key,

  /// What it is called, figures left out.
  String label,

  /// The row it stands in, by the key of that.
  String row,

  /// Whether it is a tab of the app.
  bool tab,

  /// Whether it answers a question or a request.
  bool asks,
  double width,
  Offset at,
});

/// One page of the gallery, with all its steps.
abstract class GalleryWalk {
  /// Walks through [page].
  GalleryWalk(this.tester, this.page);

  /// Drives the app.
  final WidgetTester tester;

  /// The page's row on the first page; null for the first page itself.
  final Key? page;

  /// More steps than any page has: one that needs them goes round in a circle.
  static const int enough = 600;

  /// How many steps were made.
  int steps = 0;

  /// The page's own route.
  late Route<Object?> route;

  /// The page's name in the gallery.
  String get name => switch (page) {
    ValueKey<(String, String)>(value: (_, final id)) => id,
    _ => 'the first page',
  };

  /// Waits until what a step began is over.
  Future<void> settle();

  /// Looks at what [step] has left on the screen.
  Future<void> look(String step);

  /// What went wrong, in words.
  void failed(String what);

  /// Whether a finger can reach [at]: a keyboard covers what lies under it.
  bool reaches(Offset at) => true;

  /// A step of the walk's own that comes before the next one; false when there
  /// is none.
  Future<bool> ownStep() async => false;

  /// A step that may bring something new where nothing else does; false when
  /// there is none.
  Future<bool> lastStep() async => false;

  /// Writes in the field [words].
  Future<void> write(EditableText words, int place) async {
    // It is built anew as the focus comes.
    words.focusNode.requestFocus();
    await tester.pump();
    tester.testTextInput.enterText('Water at 8');
    await after('wrote');
  }

  /// Presses [press].
  Future<void> press(WalkPress press) async {
    await tester.tapAt(press.at);
    await after('pressed "${press.label}"');
  }

  /// Takes the scroller [place] of the page to [to].
  Future<void> scroll(ScrollPosition position, double to, int place) async {
    position.jumpTo(to);
    await after('scrolled');
  }

  /// Leaves the last page that was opened over this one.
  Future<void> goBack(NavigatorState navigator) async {
    navigator.pop();
    await after('went back');
  }

  /// Ends a step.
  Future<void> after(String step) async {
    steps++;
    await settle();
    await look(step);
  }

  /// Opens the page.
  Future<void> enter() async {
    if (page case final page?) {
      await tester.ensureVisible(find.byKey(page, skipOffstage: false));
      await settle();
      await tester.tap(find.byKey(page));
      await settle();
    }
    root.popUntil((top) {
      route = top;
      return true;
    });
  }

  /// The gallery's navigator.
  NavigatorState get root => tester.state(find.byType(Navigator).first);

  /// The navigator with a page over this one; null when this one is on top.
  NavigatorState? over() {
    final navigators = tester
        .stateList<NavigatorState>(find.byType(Navigator))
        .toList();
    for (final navigator in navigators.reversed) {
      final covered = identical(navigator, navigators.first)
          ? !route.isCurrent
          : navigator.canPop();
      if (covered) return navigator;
    }
    return null;
  }

  /// Goes through the whole page.
  Future<void> run() async {
    await enter();
    await look('opened');
    // What was pressed or written in, and what the screen said then.
    final done = <Object>{};
    final said = <Object>{};
    final times = <Object, int>{};
    while (true) {
      if (steps == enough) {
        failed('$name: still something new after $enough steps');
        break;
      }
      if (await ownStep()) continue;
      // The rows of the first page lead to the pages, which come by themselves.
      final field = page == null ? null : _field(done);
      final next = page == null || field != null ? null : _press(done);
      if (field case (final key, final words, final place)) {
        done.add(key);
        await write(words, place);
      } else if (next != null) {
        final key = next.key;
        await press(next);
        // One that leads on to something new, as the next question does, is
        // pressed again.
        final often = times[key] = (times[key] ?? 0) + 1;
        if (!said.add((key, words())) || often > 5) done.add(key);
        if (!route.isActive) {
          done.add(key);
          await enter();
        }
      } else if (_further() case (final position, final to, final place)) {
        await scroll(position, to, place);
      } else if (over() case final navigator?) {
        await goBack(navigator);
      } else if (!await lastStep()) {
        break;
      }
      // The rest of the page is walked through all the same.
      if (tester.takeException() case final error?) {
        failed('$name, step $steps: ${'$error'.split('\n').first}');
      }
    }
    if (route.isActive) {
      root.popUntil((route) => route.isFirst);
      await settle();
    }
  }

  /// All that can be read on the screen, figures left out: a clock runs on.
  String words() {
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
  (Object, EditableText, int)? _field(Set<Object> done) {
    final fields = find.byType(EditableText).hitTestable().evaluate();
    for (final (i, element) in fields.indexed) {
      final key = ('field', identical(ModalRoute.of(element), route), i);
      final field = element.widget as EditableText;
      if (!field.readOnly && !done.contains(key)) return (key, field, i);
    }
    return null;
  }

  WalkPress? _press(Set<Object> done) {
    WalkPress? next;
    for (final press in presses(but: done)) {
      if (press.width >= (next?.width ?? double.infinity)) continue;
      if (!isKnown(press)) next = press;
    }
    return next;
  }

  /// Whether [press] would show nothing that others like it have not shown.
  bool isKnown(WalkPress press) => false;

  /// Whatever can be pressed now, without what [but] names. Buttons are
  /// narrower than the rows of a list, which lead to other pages.
  List<WalkPress> presses({Set<Object> but = const {}}) {
    final presses = <WalkPress>[];
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;
    void look(Element element, CloudyPressable widget) {
      final box = element.renderObject;
      if (widget.onPressed == null && widget.menu == null) return;
      if (box is! RenderBox || !box.hasSize) return;
      final at = box.localToGlobal(box.size.center(Offset.zero));
      if (!(Offset.zero & size).contains(at) || !reaches(at)) return;
      // Its name; what follows says how it stands.
      final label = figures((widget.semanticLabel ?? '').split(',').first);
      // A page opened anew is another route, with nothing new on it. Two of one
      // name on a page are of different sizes.
      final key = (
        identical(ModalRoute.of(element), route),
        label,
        box.size.width.round(),
      );
      if (but.contains(key) || !hits(at, box)) return;
      var row = '';
      element.visitAncestorElements((above) {
        if (above.widget.key case ValueKey<Object?>(:final value)) {
          // Without what tells one object from another of its kind.
          row = figures('$value'.replaceAll(RegExp('#[0-9a-f]{5}'), ''));
        }
        return row.isEmpty;
      });
      var (tab, asks) = (false, false);
      element.visitAncestorElements((above) {
        final widget = above.widget;
        tab = widget is CloudyTabBar;
        asks = widget is CloudyQuestionCard || widget is CloudyPermissionCard;
        return !tab && !asks;
      });
      presses.add((
        key: key,
        label: label,
        row: row,
        tab: tab,
        asks: asks,
        width: box.size.width,
        at: at,
      ));
    }

    void visit(Element element) {
      if (element.widget case final CloudyPressable widget) {
        look(element, widget);
      }
      element.debugVisitOnstageChildren(visit);
    }

    tester.binding.rootElement!.debugVisitOnstageChildren(visit);
    return presses;
  }

  /// [words] with every number alike.
  static String figures(String words) =>
      words.replaceAll(RegExp('[0-9]+'), '#');

  /// Whether a finger at [at] meets [box].
  bool hits(Offset at, RenderBox box) => tester
      .hitTestOnBinding(at)
      .path
      .any((entry) => identical(box, entry.target));

  /// The scrollers in sight, in the sequence they stand in the tree.
  List<ScrollPosition> scrollers() => [
    for (final element in find.byType(Scrollable).hitTestable().evaluate())
      ((element as StatefulElement).state as ScrollableState).position,
  ];

  // Where each scroller has stood.
  final Map<ScrollPosition, List<double>> _stood = {};

  /// Where a part of the page is that was not seen yet, further on or back, or
  /// one of a row in it that goes on past the screen's side.
  (ScrollPosition, double, int)? _further() {
    for (final (place, position) in scrollers().indexed) {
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
        return (position, to, place);
      }
    }
    return null;
  }
}
