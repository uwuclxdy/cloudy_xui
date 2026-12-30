// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The lists whose ends are tested: a long one with groups in it and two tall
// rows, a short one, one of tall blocks, a chat, and one that is refreshed. And
// a finger that is moved by hand, frame by frame.
//
// ignore_for_file: unnecessary_type_name_in_constructor
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A picture of a 60 Hz screen.
const Duration frame = Duration(milliseconds: 16);

/// The phone.
const Size phone = Size(393, 852);

/// Which list the page shows.
enum EndList {
  /// 40 rows, some in groups, two of them tall.
  long,

  /// Five rows.
  short,

  /// Words, a picture and two blocks of code, one taller than the screen.
  tall,

  /// A chat of 24 messages.
  chat,

  /// The long one under a refresh.
  refresh,
}

/// How far the content comes away for a finger's [way] in a list [view] long,
/// written down here from the rule: the mean of two curves.
double awayFor(double way, double view) {
  final slow = 0.52 * view * way / (view + 0.52 * way);
  final stiff = 36 * way / (36 + way);
  return (slow + stiff) / 2;
}

/// The gap beside the edge at [away].
double gapAt(double away) {
  final t = math.min<double>(1, away / 60);
  return 0.088 * t * t * (3 - 2 * t) * away;
}

/// How far a row [deep] rows further in stays behind the content at [away] in a
/// list of [many]: the gaps still further in, each 0.6 of the one before.
double behindAt(double away, int deep, int many) {
  var all = 0.0;
  var gap = gapAt(away);
  for (var i = 0; i < many - 1; i++) {
    if (i >= deep) all += gap;
    gap *= 0.6;
  }
  return all;
}

const _names = [
  'Fix the login loop',
  'Rename the old flags',
  'Test the refund flow',
  'Check the price tags',
  'Merge the search fix',
  'Watch the memory line',
  'Sort the upload folder',
  'Fix the broken link',
  'Move the docs build',
];

/// Where the rows of the list on the screen stand now, by their place in it.
Map<int, Rect> itemsOf(WidgetTester tester) => {
  for (final at in find.byType(EndItem).evaluate())
    (at.widget as EndItem).index: tester.getRect(find.byWidget(at.widget)),
};

/// Whatever a list shows as its row [index].
class EndItem extends SingleChildRenderObjectWidget {
  /// Shows [child], and tells [work] of every layout.
  const EndItem(this.index, {required this.work, super.child, super.key});

  /// Its place in the list as it was at first.
  final int index;

  /// Hears of its layouts.
  final List<String> work;

  @override
  RenderProxyBox createRenderObject(BuildContext context) => _RenderItem(this);
}

class _RenderItem extends RenderProxyBox {
  _RenderItem(this.item);

  final EndItem item;

  @override
  void performLayout() {
    item.work.add('laid out ${item.index}');
    super.performLayout();
  }
}

/// One row of the long list.
class EndRow extends StatelessWidget {
  /// The row [index].
  const EndRow(this.index, {super.key, this.onPressed});

  /// Its place in the list as it was at first.
  final int index;

  /// Hears a tap.
  final ValueChanged<int>? onPressed;

  /// The tone of the group it stands in.
  static CloudyTone? toneOf(int index) => switch (index % 14) {
    0 || 1 => CloudyTone.stopped,
    2 || 3 || 4 => CloudyTone.needsYou,
    9 || 10 => CloudyTone.plain,
    _ => null,
  };

  @override
  Widget build(BuildContext context) => CloudyListRow(
    title: '${_names[index % _names.length]} $index',
    time: '${3 * index} min',
    mark: CloudyStateMark(
      CloudyMarkState.values[switch (toneOf(index)) {
        CloudyTone.needsYou => 0,
        CloudyTone.stopped => 4,
        _ => 2 + index % 2,
      }],
    ),
    // Two are taller than the rest.
    note: index == 6 || index == 30
        ? List.filled(4, 'The build stopped on a missing icon font.').join(' ')
        : toneOf(index) == null
        ? null
        : 'Done. 3 files changed',
    noteLines: 4,
    meta: const CloudyMetaLine(owner: 'work', place: 'web-shop').parts,
    onPressed: () => onPressed?.call(index),
  );
}

const _said = [
  'Looks quiet. What about the backup?',
  'Two jobs read the same disk there. I can move one to the spare drive.',
  'Go ahead.',
  'Moved. The backup now takes eleven minutes.',
];

const _code = """
import 'dart:io';

/// Reads the job's status, waiting for the rename.
class Watch {
  Watch(this.file);

  final File file;
  int misses = 0;

  Future<Map<String, String>?> read() async {
    for (var i = 0; i < 5; i++) {
      try {
        final text = await file.readAsString();
        return parse(text);
      } on PathNotFoundException {
        misses += 1;
      }
    }
    return null;
  }
}""";

/// A page with one of the lists in a window [view] high.
class EndPage extends StatefulWidget {
  /// Shows [list].
  const EndPage(
    this.list, {
    super.key,
    this.view = 610,
    this.count,
    this.platform = TargetPlatform.android,
    this.brightness = Brightness.dark,
    this.reduce = false,
    this.wrap,
  });

  /// Which one.
  final EndList list;

  /// How high its window is.
  final double view;

  /// How many rows or messages it has, where that is another number.
  final int? count;

  /// The platform of the theme.
  final TargetPlatform platform;

  /// Dark or light.
  final Brightness brightness;

  /// Whether the system reduces motion.
  final bool reduce;

  /// Puts something round the list.
  final Widget Function(Widget list)? wrap;

  @override
  State<EndPage> createState() => EndPageState();
}

/// The page's state: its rows can come and go.
class EndPageState extends State<EndPage> {
  /// Reads the scroll of all but the chat.
  final ScrollController scroll = ScrollController();

  /// The rows there are.
  late List<int> rows = [for (var i = 0; i < (widget.count ?? _many); i++) i];

  int get _many => switch (widget.list) {
    EndList.short => 5,
    EndList.chat => 24,
    _ => 40,
  };

  /// The rows that were pressed.
  final List<int> pressed = [];

  /// Which rows were built and laid out.
  final List<String> work = [];

  /// The refresh's answer.
  bool worked = true;

  /// How high the window is now.
  late double view = widget.view;

  /// How wide it is.
  double width = phone.width;

  /// Changes something.
  void change(VoidCallback how) => setState(how);

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  Widget _item(int i, Widget child) {
    work.add('built $i');
    return EndItem(i, work: work, child: child);
  }

  Widget _list(EdgeInsets padding) {
    final glides = CloudyGlideList<int>(
      items: rows,
      idOf: (i) => i,
      toneOf: EndRow.toneOf,
      controller: scroll,
      padding: padding,
      builder: (context, i) => _item(i, EndRow(i, onPressed: pressed.add)),
    );
    return switch (widget.list) {
      EndList.long || EndList.short => glides,
      EndList.refresh => CloudyPullToRefresh(
        onRefresh: () async {
          await Future<void>.delayed(const Duration(milliseconds: 600));
          return worked;
        },
        child: glides,
      ),
      EndList.tall => CloudyGlideList<int>(
        items: rows.take(4).toList(),
        idOf: (i) => i,
        toneOf: (i) => CloudyTone.plain,
        controller: scroll,
        padding: padding,
        builder: (context, i) => _item(
          i,
          CloudyBlockRow(
            child: switch (i) {
              0 => const Text('What the watcher does, and why it waits.'),
              1 => const SizedBox(height: 220, child: Placeholder()),
              2 => CloudyCodeBlock(code: List.filled(3, _code).join('\n\n')),
              _ => const CloudyCodeBlock(code: _code),
            },
          ),
        ),
      ),
      EndList.chat => CloudyChatView(
        itemCount: rows.length,
        idAt: (i) => rows[i],
        padding: padding,
        itemBuilder: (context, i) {
          final at = rows[i];
          return _item(
            at,
            CloudyMessage(
              text: _said[at % 4],
              side: at.isEven ? CloudyMessageSide.own : CloudyMessageSide.other,
              below: Text('19:${10 + at % 50}'),
            ),
          );
        },
      ),
    };
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildCloudyTheme(brightness: widget.brightness)
        .copyWith(platform: widget.platform),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: widget.reduce),
      child: child!,
    ),
    home: CloudyScreen(
      head: const CloudyTopBar(title: 'The end of a list'),
      body: (context, padding) {
        final list = _list(padding);
        return Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            height: view,
            child: widget.wrap?.call(list) ?? list,
          ),
        );
      },
    ),
  );
}

/// Shows [page] on the phone and gives its state.
Future<EndPageState> showEnds(WidgetTester tester, EndPage page) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = phone;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(page);
  await tester.pump(const Duration(milliseconds: 600));
  return tester.state(find.byType(EndPage));
}

/// Where the list's scroll stands.
ScrollPosition scrollOf(WidgetTester tester) => tester
    .stateList<ScrollableState>(
      find.descendant(
        of: find.byType(EndPage),
        matching: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axis == Axis.vertical,
        ),
      ),
    )
    .first
    .position;

/// Stands the list at its lower end, or else at its upper one.
Future<ScrollPosition> toEnd(WidgetTester tester, {required bool foot}) async {
  final list = scrollOf(tester);
  final far = foot == (list.axisDirection == AxisDirection.down);
  // How long it is it knows once it is there.
  for (var i = 0, there = 0; there < 3 && i < 60; i++) {
    final end = far ? list.maxScrollExtent : list.minScrollExtent;
    if (end.isFinite) there++;
    list.jumpTo(end.isFinite ? end : list.pixels + 5000);
    await pictures(tester, 2);
    await tester.pump(const Duration(seconds: 1));
  }
  return list;
}

/// How far the content of [list] has come away, less than 0 past the start of
/// its scroll.
double outOf(ScrollPosition list) => list.pixels < list.minScrollExtent
    ? list.pixels - list.minScrollExtent
    : math.max(0, list.pixels - list.maxScrollExtent);

/// A finger on [list]. What the touch slop takes of its way is not counted: it
/// has the list from the first pixel of [move] on.
class Hand {
  Hand._(this.tester, this.list, this._finger);

  /// Puts one down at [at].
  static Future<Hand> on(
    WidgetTester tester, {
    Offset at = const Offset(380, 400),
    ScrollPosition? list,
  }) async =>
      Hand._(tester, list ?? scrollOf(tester), await tester.startGesture(at));

  /// The test.
  final WidgetTester tester;

  /// What it moves.
  final ScrollPosition list;
  final TestGesture _finger;
  Duration _time = Duration.zero;
  bool _taken = false;

  Offset get _way =>
      list.axis == Axis.vertical ? const Offset(0, 1) : const Offset(1, 0);

  /// Moves [by] px, down being more, in steps of [step], a frame each. [each]
  /// runs after every one.
  Future<void> move(double by, {double step = 8, void Function()? each}) async {
    if (!_taken) {
      _taken = true;
      final stood = list.pixels;
      for (final step in [6, 6, 6.01]) {
        await _finger.moveBy(_way * (step * by.sign), timeStamp: _time);
      }
      // With nothing else under the finger the list had it at once.
      final went = (list.pixels - stood).abs();
      await _finger.moveBy(_way * (-went * by.sign), timeStamp: _time);
    }
    var left = by.abs();
    while (left > 1e-9) {
      final now = math.min(step, left);
      left -= now;
      _time += frame;
      await _finger.moveBy(_way * (now * by.sign), timeStamp: _time);
      await tester.pump(frame);
      each?.call();
    }
  }

  /// Rests where it is for [frames] pictures.
  Future<void> rest(int frames, {void Function()? each}) async {
    for (var i = 0; i < frames; i++) {
      _time += frame;
      await _finger.moveBy(Offset.zero, timeStamp: _time);
      await tester.pump(frame);
      each?.call();
    }
  }

  /// Lets go.
  Future<void> up() => _finger.up(timeStamp: _time);
}

/// Shows [frames] pictures, and runs [each] after every one.
Future<void> pictures(
  WidgetTester tester,
  int frames, {
  void Function()? each,
}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(frame);
    each?.call();
  }
}
