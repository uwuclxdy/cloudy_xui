// The top bar's give-way, step by step (cloudy's pick 2026-11-25): when its
// controls do not fit, (1) a labelled action shows only its icon, its label
// still its name and tooltip; (2) the trailing actions past the room fold
// into one overflow menu button, in their order, the last ones first; (3)
// only then does the title cut to `…` on one line, the subtitle before the
// title; (4) at large text the bar grows taller to hold its lines, and the
// page padding follows its real height. A folded action is reachable only
// as a row of the menu; a live resize animates every step it changes. The
// widths each case is judged by are measured off controls laid out alone
// (`helpers/top_bar_fit.dart`); the heights are the type ladder's, worked by
// hand.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/top_bar.dart' show debugCloudyTopBarActionNodes;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/bar_samples.dart';
import 'helpers/top_bar_fit.dart';

final FitItem _search = iconItem('Search', CloudyIcons.search);

final List<FitItem> _six = [
  _search,
  iconItem('Alerts', CloudyIcons.bell),
  iconItem('Files', CloudyIcons.folder),
  iconItem('Grid', CloudyIcons.grid),
  iconItem('Settings', CloudyIcons.settings),
  iconItem('Delete', CloudyIcons.trash),
];

FitShape _sixIcons({bool drawer = true, bool back = false}) => FitShape(
  'six icons',
  drawer: drawer,
  back: back,
  title: 'Inbox',
  actions: _six,
);

Future<List<String>> _pump(
  WidgetTester tester,
  FitShape shape, {
  double width = 320,
  double scale = 1,
  TargetPlatform platform = TargetPlatform.android,
  TextDirection direction = TextDirection.ltr,
  bool reduceMotion = false,
}) async {
  final taps = <String>[];
  sizeWindow(tester, width: width);
  await tester.pumpWidget(
    _app(shape, taps, scale, platform, direction, reduceMotion),
  );
  await tester.pumpAndSettle();
  return taps;
}

Widget _app(
  FitShape shape,
  List<String> taps,
  double scale,
  TargetPlatform platform,
  TextDirection direction,
  bool reduceMotion,
) => barApp(
  Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
      child: Directionality(
        textDirection: direction,
        child: fitPage(shape, taps),
      ),
    ),
  ),
  platform: platform,
  scaler: TextScaler.linear(scale),
);

/// The room the bar's controls and title share in a [width] window.
double _room(double width) => width - 2 * 16;

/// The labels of the actions the bar shows, in reading order.
List<String> _shownActions(WidgetTester tester, {bool rtl = false}) {
  final items = drawnItems(tester);
  return [
    for (final i in rtl ? items.reversed : items)
      if (i.kind == FitKind.action) i.name,
  ];
}

/// The overflow menu's rows, opened: label, icon and callback.
Future<List<CloudyMenuItem>> _openRows(WidgetTester tester) async {
  await tester.tap(overflowButton);
  await tester.pumpAndSettle();
  return tester
      .widgetList<CloudyMenuItem>(find.byType(CloudyMenuItem))
      .toList();
}

/// The opacity [finder]'s paint passes through, every opacity above it in
/// the bar multiplied.
double _opacity(WidgetTester tester, Finder finder) {
  var alpha = 1.0;
  RenderObject? node = tester.renderObject(finder);
  while (node != null) {
    if (node is RenderOpacity) alpha *= node.opacity;
    if (node is RenderAnimatedOpacity) alpha *= node.opacity.value;
    node = node.parent;
  }
  return alpha;
}

/// Whether two rects agree to a layout rounding.
bool _sameRect(Rect a, Rect b) =>
    (a.left - b.left).abs() < 0.01 &&
    (a.top - b.top).abs() < 0.01 &&
    (a.width - b.width).abs() < 0.01 &&
    (a.height - b.height).abs() < 0.01;

/// The name of the bar button holding primary focus, or null: its label, else
/// its tip's message for an icon-only control named by its tooltip.
String? _focused() {
  final context = FocusManager.instance.primaryFocus?.context;
  final button = context?.findAncestorWidgetOfExactType<CloudyButton>();
  if (button == null) return null;
  final label = button.semanticLabel;
  if (label != null && label.isNotEmpty) return label;
  return button.label ??
      context?.findAncestorWidgetOfExactType<CloudyTooltip>()?.message;
}

/// Short of a layout rounding, wide of any real misfit.
const double _fitEps = 0.01;

/// What a fresh bar at one width draws: every live control's body by kind,
/// name and whether it is labelled, and each middle line's rect and form.
typedef FreshDraw = ({
  Map<(FitKind, String, bool), Rect> items,
  Map<String, Rect> lines,
  Map<String, bool> cuts,
});

/// [page]'s bar mounted afresh at [width]: the frame a live change of the
/// same bar is judged against, and one the fixtures' own premises read.
Future<FreshDraw> freshDraw(
  WidgetTester tester,
  Widget page, {
  required double width,
}) async {
  sizeWindow(tester, width: width);
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(page);
  await tester.pumpAndSettle();
  bool has(String which) =>
      find.byKey(ValueKey('$which line')).evaluate().isNotEmpty;
  return (
    items: {
      for (final i in drawnItems(tester)) (i.kind, i.name, i.labelled): i.box,
    },
    lines: {
      for (final which in ['title', 'subtitle'])
        if (has(which)) which: liveLineRect(tester, which),
    },
    cuts: {
      for (final which in ['title', 'subtitle'])
        if (has(which)) which: liveCut(tester, which),
    },
  );
}

/// The bar's inline padding at the window's own width: `.mobile-topbar`'s 16
/// at 768px and under, `.navbar`'s 24 over it.
double _inlinePad(WidgetTester tester) =>
    tester.view.physicalSize.width / tester.view.devicePixelRatio <= 768
    ? 16
    : 24;

/// Every problem the frame on screen shows for [shape]'s bar after a live
/// change, the bar keeping [stay] and its whole lines [whole]: a kept
/// control off its own room or out of the content box the bar's edge cuts,
/// two rooms over each other, a line over a room, a control or line away
/// from where a fresh bar draws it, or a report. With [verticalSettled]
/// false the bar's height is still moving, so only the places along the bar
/// are compared with the fresh one.
List<String> frameProblems(
  WidgetTester tester,
  FitShape shape,
  Set<(FitKind, String, bool)> stay,
  Set<String> whole,
  FreshDraw fresh, {
  bool verticalSettled = true,
}) {
  final problems = <String>[];
  for (Object? e; (e = tester.takeException()) != null;) {
    problems.add('reports ${'$e'.split('\n').first}');
  }
  final bar = tester.getRect(find.byType(CloudyTopBar));
  final pad = _inlinePad(tester);
  final content = Rect.fromLTRB(
    bar.left + pad,
    bar.top + osTop,
    bar.right - pad,
    bar.bottom - 1,
  );
  // The rooms the plan keeps, read off the controls a fresh bar draws too.
  // A control the step took off the bar holds no room: only its ghost draws,
  // and its fade is judged on its own.
  final rooms = <Rect>[];
  final obstacles = <Rect>[];
  for (final item in drawnItems(tester)) {
    final key = (item.kind, item.name, item.labelled);
    if (!fresh.items.containsKey(key)) continue;
    // The drawer's menu keeps no room of its own; it stands in the start row
    // and the bar's box still has to hold it.
    final room = fitCell(shape, item);
    if (room != null) {
      if (room.evaluate().isEmpty) continue;
      final box = tester.getRect(room);
      if (box.left < content.left - _fitEps ||
          box.right > content.right + _fitEps) {
        problems.add('${item.name} room $box leaves $content');
      }
      // A room a frame takes all the width of paints nothing.
      if (box.width > _fitEps) rooms.add(box);
      obstacles.add(box);
      // A control a step keeps draws whole: its box inside its own room.
      if (stay.contains(key) &&
          (item.box.left < box.left - _fitEps ||
              item.box.right > box.right + _fitEps)) {
        problems.add('${item.name} ${item.box} is clipped by $box');
      }
    } else {
      obstacles.add(item.box);
    }
    if (item.box.left < content.left - _fitEps ||
        item.box.right > content.right + _fitEps ||
        item.box.top < content.top - _fitEps ||
        item.box.bottom > content.bottom + _fitEps) {
      problems.add('${item.name} ${item.box} leaves $content');
    }
  }
  final sorted = [...rooms]..sort((a, b) => a.left.compareTo(b.left));
  for (var i = 1; i < sorted.length; i++) {
    if (sorted[i].left < sorted[i - 1].right - _fitEps) {
      problems.add('rooms ${sorted[i - 1]} and ${sorted[i]} overlap');
    }
  }
  // A step moves no cell after the frame it changes: every live control
  // draws where a fresh bar at this state draws it, from the first frame on.
  // A bar whose height is still moving draws its rows on its own box, so
  // only their places along it are compared.
  bool across(Rect a, Rect b) =>
      _sameRect(a, b) ||
      (!verticalSettled &&
          (a.left - b.left).abs() < _fitEps &&
          (a.right - b.right).abs() < _fitEps);
  for (final item in drawnItems(tester)) {
    final rect = fresh.items[(item.kind, item.name, item.labelled)];
    if (rect == null) continue; // a ghost of the wider plan
    if (!across(item.box, rect)) {
      problems.add('${item.name} draws ${item.box}, a fresh bar $rect');
    }
  }
  // The middle lines take the plan's room and form at once, and every line
  // the plan cuts still sits inside the room the plan gives it, so no room
  // lies under any line; a line whole at both settles is never cut on the
  // way. The form a change leaves paints beside the live one, so the live
  // form is the one judged and read.
  for (final MapEntry(key: which, value: rect) in fresh.lines.entries) {
    final now = liveLineRect(tester, which);
    if (!across(now, rect)) {
      problems.add('the $which draws $now, a fresh bar $rect');
    }
    // A line begins inside the content box and the bar's bottom edge cuts it:
    // never over the OS inset.
    if (now.top < content.top - _fitEps) {
      problems.add("the $which draws $now above the bar's content $content");
    }
    final text = which == 'title' ? shape.title! : shape.subtitle!;
    if (whole.contains(text) && liveCut(tester, which)) {
      problems.add('"$text" is cut');
    }
    if (now.width <= 0) continue;
    for (final obstacle in obstacles) {
      if (now.left < obstacle.right - _fitEps &&
          obstacle.left < now.right - _fitEps) {
        problems.add('"$text" $now lies over $obstacle');
      }
    }
  }
  return problems;
}

void main() {
  group('1: a labelled action shows only its icon first', () {
    testWidgets('a desktop `< Back` with no room for its label shows its '
        'chevron, named and tipped Back, and no action folds', (tester) async {
      final shape = FitShape(
        'back',
        back: true,
        title: 'Deploys',
        actions: [_search, iconItem('Alerts', CloudyIcons.bell)],
      );
      const platform = TargetPlatform.macOS;
      const scale = 2.0;
      final naturals = await measureNaturals(
        tester,
        shape,
        platform: platform,
        scaler: const TextScaler.linear(scale),
      );
      final handle = tester.ensureSemantics();
      await _pump(tester, shape, platform: platform, scale: scale);
      final middle = drawnMiddle(tester, shape);
      final order = giveWayOrder(
        shape,
        backDrawn: true,
        naturals: naturals,
        middle: middle,
      );
      double need(FitConfig c) =>
          fitNeed(shape, c, naturals, backDrawn: true, middle: middle);
      // The fixture's own premise: the label does not fit, the chevron does.
      expect(need(order[0]), greaterThan(_room(320)));
      expect(need(order[1]), lessThanOrEqualTo(_room(320)));

      final back = drawnItems(tester)
          .singleWhere((i) => i.kind == FitKind.back);
      expect(back.labelled, isFalse, reason: 'the chevron alone');
      expect(back.box.width, naturals.icon);
      final chevron = tester.semantics
          .simulatedAccessibilityTraversal()
          .singleWhere((node) => node.getSemanticsData().tooltip == 'Back');
      expect(chevron.getSemanticsData().flagsCollection.isButton, isTrue);
      expect(
        chevron.getSemanticsData().label,
        isEmpty,
        reason: 'the tooltip names the chevron; a label would read Back twice',
      );
      expect(
        find.ancestor(
          of: back.finder,
          matching: find.byWidgetPredicate(
            (w) => w is CloudyTooltip && w.message == 'Back',
          ),
        ),
        findsOneWidget,
        reason: 'the label stays its tooltip',
      );
      expect(_shownActions(tester), ['Search', 'Alerts']);
      expect(overflowButton, findsNothing);
      expect(drawnCut(tester, 'Deploys'), isFalse);
      handle.dispose();
    });
  });

  group('2: then trailing actions fold into one overflow menu', () {
    testWidgets('the last ones first: the first that fit stay, the rest are '
        "the menu's rows in their order, each with its label, icon and "
        'callback', (tester) async {
      final shape = _sixIcons();
      final naturals = await measureNaturals(
        tester,
        shape,
        platform: TargetPlatform.android,
        scaler: TextScaler.noScaling,
      );
      final taps = await _pump(tester, shape);
      final middle = drawnMiddle(tester, shape);
      final order = giveWayOrder(
        shape,
        backDrawn: false,
        naturals: naturals,
        middle: middle,
      );
      double need(FitConfig c) =>
          fitNeed(shape, c, naturals, backDrawn: false, middle: middle);
      final expected = order.firstWhere(
        (c) => need(c) <= _room(320),
        orElse: () => order.last,
      );
      // The fixture folds some actions and keeps some.
      expect(expected.shown, inInclusiveRange(1, _six.length - 1));
      final labels = [for (final a in _six) a.label];
      expect(_shownActions(tester), labels.take(expected.shown).toList());
      final items = drawnItems(tester);
      final more = items.singleWhere((i) => i.kind == FitKind.overflow);
      final lastShown = items.lastWhere((i) => i.kind == FitKind.action);
      expect(more.box.left, greaterThan(lastShown.box.right));
      expect(more.box.size, Size.square(naturals.icon));
      expect(
        tester.widget<CloudyButton>(more.finder).semanticLabel,
        'More',
        reason: "Material's localized name for the overflow button",
      );
      expect(drawnCut(tester, 'Inbox'), isFalse);

      final rows = await _openRows(tester);
      expect([
        for (final r in rows) r.label,
      ], labels.skip(expected.shown).toList());
      expect(
        [for (final r in rows) r.icon],
        [for (final a in _six.skip(expected.shown)) a.icon],
      );
      await tester.tap(find.text(rows.last.label));
      await tester.pumpAndSettle();
      expect(taps, [rows.last.label]);
      expect(find.byType(CloudyMenuItem), findsNothing, reason: 'closed');
    });

    testWidgets("a folded disabled action is the menu's inert row", (
      tester,
    ) async {
      final shape = FitShape(
        'disabled',
        drawer: true,
        title: 'Inbox',
        actions: [
          ..._six.take(5),
          (label: 'Delete', icon: CloudyIcons.trash, enabled: false),
        ],
      );
      await _pump(tester, shape);
      final rows = await _openRows(tester);
      final delete = rows.singleWhere((r) => r.label == 'Delete');
      expect(delete.onPressed, isNull);
      expect(rows.where((r) => r.onPressed != null), isNotEmpty);
    });

    testWidgets('the CTA folds only after every action, as the last row', (
      tester,
    ) async {
      final shape = FitShape(
        'cta',
        drawer: true,
        title: 'Inbox',
        actions: [_search, iconItem('Alerts', CloudyIcons.bell)],
        cta: textItem('Publish'),
      );
      final seen = <String>{};
      for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
        final naturals = await measureNaturals(
          tester,
          shape,
          platform: TargetPlatform.android,
          scaler: TextScaler.linear(scale),
        );
        await _pump(tester, shape, scale: scale);
        final middle = drawnMiddle(tester, shape);
        final order = giveWayOrder(
          shape,
          backDrawn: false,
          naturals: naturals,
          middle: middle,
        );
        final expected = order.firstWhere(
          (c) =>
              fitNeed(shape, c, naturals, backDrawn: false, middle: middle) <=
              _room(320),
          orElse: () => order.last,
        );
        final items = drawnItems(tester);
        final cta = items.any((i) => i.kind == FitKind.cta);
        expect(
          (_shownActions(tester).length, cta),
          (expected.shown, expected.ctaShown),
          reason: '${scale}x',
        );
        if (!cta) {
          final rows = await _openRows(tester);
          expect(
            [for (final r in rows) r.label],
            ['Search', 'Alerts', 'Publish'],
          );
        }
        seen.add('${expected.shown} $cta');
      }
      // The fixture reaches both: the CTA alone on the bar, then folded.
      expect(seen, containsAll(['0 true', '0 false']));
    });

    testWidgets('an Arabic CTA at 3.0x in a right-to-left bar folds into the '
        'menu, never a blank pill', (tester) async {
      const cta = 'التبديل إلى حساب التطوير الرئيسي';
      final shape = FitShape(
        'arabic',
        drawer: true,
        title: 'الإعدادات',
        actions: [_search],
        cta: textItem(cta),
      );
      await _pump(tester, shape, scale: 3, direction: TextDirection.rtl);
      final items = drawnItems(tester);
      expect(items.where((i) => i.labelled), isEmpty);
      // The end of a right-to-left bar is its left edge.
      final more = items.singleWhere((i) => i.kind == FitKind.overflow);
      expect(more.box.left, 16);
      final rows = await _openRows(tester);
      expect([for (final r in rows) r.label], ['Search', cta]);
    });

    testWidgets('a bar with only a CTA folds it into the More menu', (
      tester,
    ) async {
      final shape = FitShape(
        'cta alone',
        drawer: true,
        title: 'Inbox',
        cta: textItem('Save every change'),
      );
      final taps = await _pump(tester, shape, scale: 2);
      final items = drawnItems(tester);
      expect(items.any((i) => i.kind == FitKind.cta), isFalse);
      expect(items.any((i) => i.kind == FitKind.action), isFalse);
      final rows = await _openRows(tester);
      expect([for (final r in rows) r.label], ['Save every change']);
      expect(rows.single.onPressed, isNotNull);
      taps.clear();
      await tester.tap(find.text(rows.single.label));
      await tester.pumpAndSettle();
      expect(taps, ['Save every change']);
    });

    testWidgets('the More menu closes when the bar widens and stays closed '
        'when it narrows again', (tester) async {
      final shape = _sixIcons(drawer: false);
      await _pump(tester, shape);
      expect(overflowButton, findsOneWidget);
      await tester.tap(overflowButton);
      await tester.pumpAndSettle();
      expect(find.byType(CloudyMenuItem), findsWidgets);
      sizeWindow(tester, width: 600);
      await tester.pumpAndSettle();
      expect(overflowButton, findsNothing);
      expect(find.byType(CloudyMenuItem), findsNothing, reason: 'closed');
      sizeWindow(tester, width: 320);
      await tester.pumpAndSettle();
      expect(overflowButton, findsOneWidget);
      expect(find.byType(CloudyMenuItem), findsNothing, reason: 'still closed');
    });
  });

  group('3: only then the title cuts, the subtitle before it', () {
    testWidgets('a title too long for the bar cuts once everything else has '
        'folded, read whole', (tester) async {
      const title = 'Workspace settings for the whole team';
      final shape = FitShape(
        'long title',
        title: title,
        actions: [_search],
        cta: textItem('Save'),
      );
      final handle = tester.ensureSemantics();
      await _pump(tester, shape, scale: 2);
      expect(_shownActions(tester), isEmpty);
      expect(drawnItems(tester).any((i) => i.kind == FitKind.cta), isFalse);
      expect(drawnCut(tester, title), isTrue);
      expect(tester.getSemantics(find.text(title)).label, title);
      handle.dispose();
    });

    testWidgets('a subtitle wider than the room cuts while the title fits '
        'whole', (tester) async {
      const shape = FitShape(
        'long subtitle',
        title: 'Logs',
        subtitle: 'Streaming from the deploy server in eu-west',
      );
      final handle = tester.ensureSemantics();
      await _pump(tester, shape, scale: 2);
      final title = tester
          .renderObject<RenderParagraph>(find.text('Logs'))
          .getMaxIntrinsicWidth(double.infinity);
      final subtitle = tester
          .renderObject<RenderParagraph>(find.text(shape.subtitle!))
          .getMaxIntrinsicWidth(double.infinity);
      final room = _room(320) - 2 * fitMiddleSpacing;
      expect(title, lessThan(room));
      expect(subtitle, greaterThan(room));
      expect(drawnCut(tester, shape.subtitle!), isTrue);
      expect(drawnCut(tester, 'Logs'), isFalse);
      expect(
        tester.getSemantics(find.text(shape.subtitle!)).label,
        shape.subtitle,
        reason: 'cut on screen, read whole',
      );
      handle.dispose();
    });
  });

  group('4: at large text the bar grows to hold its lines', () {
    for (final (scale, title, subtitle) in [
      (1.0, 'Library', 'Synced'),
      (1.3, 'Library', 'Synced'),
      (2.0, 'Library', 'Synced'),
      (2.25, 'Library', 'Synced'),
      (3.0, 'Library', 'Synced'),
      (3.0, 'Library', null),
    ]) {
      final slots = subtitle == null ? 'a title' : 'title and subtitle';
      testWidgets('${scale}x, $slots: no overflow, the lines inside, the page '
          "padded by the bar's real height", (tester) async {
        final probe = BodyProbe();
        sizeWindow(tester, width: 393);
        await tester.pumpWidget(
          barApp(
            CloudyScaffold(
              topBar: CloudyTopBar(title: title, subtitle: subtitle),
              body: probeBody(probe),
            ),
            scaler: TextScaler.linear(scale),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final bar = tester.getRect(find.byType(CloudyTopBar));
        expect(probe.data!.padding.top, bar.height);
        // The lines' own heights, as laid out.
        var lines = 0.0;
        for (final text in [title, ?subtitle]) {
          final rect = tester.getRect(find.text(text));
          expect(rect.top, greaterThanOrEqualTo(bar.top + osTop));
          expect(rect.bottom, lessThanOrEqualTo(bar.bottom - 1));
          lines += rect.height;
        }
        // `--topbar-h` while the lines fit its 51px content box (52 less the
        // hairline); past that just tall enough for them, within a pixel of
        // rounding per line.
        final own = bar.height - osTop;
        if (lines + 1 <= 52) {
          expect(own, 52);
        } else {
          expect(own, greaterThanOrEqualTo(lines + 1));
          expect(own, lessThanOrEqualTo(lines + 1 + 2));
        }
      });
    }
  });

  group('a live text-size change rides the fold clock', () {
    Future<void> show(
      WidgetTester tester,
      double scale,
      BodyProbe probe, {
      bool reduceMotion = false,
    }) async {
      sizeWindow(tester, width: 393);
      await tester.pumpWidget(
        barApp(
          Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(disableAnimations: reduceMotion),
              child: CloudyScaffold(
                topBar: const CloudyTopBar(
                  title: 'Library',
                  subtitle: 'Synced',
                ),
                body: probeBody(probe),
              ),
            ),
          ),
          scaler: TextScaler.linear(scale),
        ),
      );
    }

    testWidgets('the height and the page padding move together, both ways', (
      tester,
    ) async {
      final probe = BodyProbe();
      double height() => tester.getRect(find.byType(CloudyTopBar)).height;
      double padded() => probe.data!.padding.top;
      await show(tester, 1, probe);
      await tester.pumpAndSettle();
      final small = height();
      expect(small, osTop + 52);
      expect(padded(), closeTo(small, 0.01));

      await show(tester, 2, probe);
      // The first frame holds the old height, the padding with it.
      expect(height(), closeTo(small, 0.01));
      expect(padded(), closeTo(small, 0.01));
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(milliseconds: 60));
      final midUp = height();
      expect(midUp, greaterThan(small + 0.5));
      expect(padded(), closeTo(midUp, 0.01));
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      final large = height();
      expect(large, greaterThan(small + 20));
      expect(padded(), closeTo(large, 0.01));

      await show(tester, 1, probe);
      expect(height(), closeTo(large, 0.01));
      expect(padded(), closeTo(large, 0.01));
      await tester.pump(const Duration(milliseconds: 60));
      final midDown = height();
      expect(midDown, lessThan(large - 0.5));
      expect(padded(), closeTo(midDown, 0.01));
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(height(), closeTo(small, 0.01));
      expect(padded(), closeTo(small, 0.01));
    });

    testWidgets('under reduced motion the height lands at once', (
      tester,
    ) async {
      final probe = BodyProbe();
      double height() => tester.getRect(find.byType(CloudyTopBar)).height;
      await show(tester, 1, probe, reduceMotion: true);
      await tester.pumpAndSettle();
      final small = height();
      await show(tester, 2, probe, reduceMotion: true);
      await tester.pump();
      expect(height(), greaterThan(small + 20));
      expect(probe.data!.padding.top, closeTo(height(), 0.01));
      expect(tester.takeException(), isNull);
    });
  });

  group('a folded action leaves nothing behind', () {
    testWidgets('while it folds and once folded: no tap, no focus stop, no '
        'node; unfolded, it is back in its place', (tester) async {
      final shape = _sixIcons(drawer: false);
      final taps = await _pump(tester, shape, width: 393);
      final wide = _shownActions(tester);
      final handle = tester.ensureSemantics();
      sizeWindow(tester, width: 320);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      // Mid-fold a leaving action still draws while it fades, and is
      // nothing else: no node, no focus stop, no tap.
      final narrow = drawnItems(tester);
      final traversal = [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          node.label,
      ];
      final stops = <String?>[];
      for (var i = 0; i < 12; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        stops.add(_focused());
      }
      await tester.pumpAndSettle();
      final settled = _shownActions(tester);
      expect(settled.length, lessThan(wide.length));
      final folded = wide.skip(settled.length).toList();
      for (final label in folded) {
        expect(traversal, isNot(contains(label)), reason: '$label: no node');
        expect(stops, isNot(contains(label)), reason: '$label: no focus stop');
        expect(
          find.descendant(
            of: find.byType(CloudyTopBar),
            matching: find.byWidgetPredicate(
              (w) => w is CloudyButton && w.semanticLabel == label,
            ),
          ),
          findsNothing,
          reason: '$label: gone from the bar once folded',
        );
      }
      // A tap where a folded action was runs nothing.
      taps.clear();
      final rects = {for (final i in narrow) i.name: i.box};
      for (final label in folded) {
        final rect = rects[label];
        if (rect != null) await tester.tapAt(rect.center);
      }
      await tester.pumpAndSettle();
      expect(taps.where(folded.contains), isEmpty);
      if (find.byType(CloudyMenuItem).evaluate().isNotEmpty) {
        await tester.tapAt(Offset.zero);
        await tester.pumpAndSettle();
      }

      sizeWindow(tester, width: 393);
      await tester.pumpAndSettle();
      expect(_shownActions(tester), wide, reason: 'back in place');
      handle.dispose();
    });

    testWidgets('mid-fold a leaving action takes no tap of its own, the '
        'control drawn where it stood does', (tester) async {
      final shape = _sixIcons(drawer: false);
      final taps = await _pump(tester, shape, width: 393);
      final wide = _shownActions(tester);
      sizeWindow(tester, width: 320);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      final ghost = drawnItems(tester)
          .lastWhere((i) => i.kind == FitKind.action);
      expect(wide, contains(ghost.name), reason: 'the last action is folding');
      // A ghost holds no room and may paint over a control the plan keeps:
      // the tap reaches the one drawn there, never the one fading out.
      taps.clear();
      await tester.tapAt(ghost.box.center);
      await tester.pumpAndSettle();
      expect(
        taps,
        isNot(contains(ghost.name)),
        reason: 'a leaving action takes no tap',
      );
    });

    testWidgets(
      'a leaving action paints whole where it stood and holds no room while '
      'it folds',
      (tester) async {
        final shape = _sixIcons(drawer: false);
        // A fine platform draws all six at 393, and the bar keeps 20 spare
        // between the title and the four that fit at 340.
        await _pump(tester, shape, width: 393, platform: TargetPlatform.macOS);
        final before = drawnItems(tester)
            .lastWhere((i) => i.kind == FitKind.action);
        sizeWindow(tester, width: 340);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 40));
        final ghost = drawnItems(tester)
            .lastWhere((i) => i.kind == FitKind.action);
        expect(ghost.name, 'Delete', reason: 'the last action is folding');
        // Its slot is its own body, in the rect it stood in: no cell, no gap.
        final cell = tester.getRect(fitCell(shape, ghost)!);
        expect(cell.width, closeTo(ghost.box.width, 0.01));
        expect(ghost.box.width, 36, reason: 'its own width, whole');
        expect(
          _sameRect(ghost.box, before.box),
          isTrue,
          reason: 'it paints where it stood, the bar 20px narrower',
        );
      },
    );

    testWidgets('a focused action that folds hands focus to the overflow '
        'button', (tester) async {
      final shape = _sixIcons(drawer: false);
      await _pump(tester, shape, width: 768, platform: TargetPlatform.macOS);
      expect(overflowButton, findsNothing);
      for (var i = 0; i < 12 && _focused() != 'Delete'; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect(_focused(), 'Delete');
      sizeWindow(tester, width: 320);
      await tester.pumpAndSettle();
      expect(_shownActions(tester), isNot(contains('Delete')));
      expect(_focused(), 'More');
      // Wide again, nothing folds: focus goes to the first action back.
      final folded = _six.skip(_shownActions(tester).length).first.label;
      sizeWindow(tester, width: 768);
      await tester.pumpAndSettle();
      expect(overflowButton, findsNothing);
      expect(_focused(), folded);
    });

    testWidgets('a second fold step fades only an action the bar drew', (
      tester,
    ) async {
      final shape = _sixIcons(drawer: false);
      await _pump(tester, shape, width: 340, platform: TargetPlatform.macOS);
      final drawn = _shownActions(tester);
      expect(drawn.length, lessThan(_six.length), reason: 'the fixture folds');
      final folded = [
        for (final a in _six)
          if (!drawn.contains(a.label)) a.label,
      ];
      expect(folded, isNotEmpty);
      sizeWindow(tester, width: 300);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      for (final label in folded) {
        expect(
          drawnItems(tester)
              .where((i) => i.kind == FitKind.action && i.name == label),
          isEmpty,
          reason: '$label never stood on the bar, so it never fades',
        );
      }
      final leaving = drawn.last;
      expect(
        drawnItems(tester)
            .where((i) => i.kind == FitKind.action && i.name == leaving),
        hasLength(1),
        reason: '$leaving stood on the bar, so it fades out',
      );
      await tester.pumpAndSettle();
    });

    testWidgets('a focused overflow button that unfolds onto a CTA hands it '
        'focus', (tester) async {
      final shape = FitShape(
        'cta alone',
        drawer: true,
        title: 'Inbox',
        cta: textItem('Save every change'),
      );
      await _pump(tester, shape, scale: 2);
      expect(overflowButton, findsOneWidget, reason: 'the fixture: it folds');
      for (var i = 0; i < 12 && _focused() != 'More'; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect(_focused(), 'More');
      sizeWindow(tester, width: 600);
      await tester.pumpAndSettle();
      expect(
        drawnItems(tester).any((i) => i.kind == FitKind.cta),
        isTrue,
        reason: 'the fixture: the CTA comes back on the bar',
      );
      expect(_focused(), 'Save every change');
    });

    testWidgets('a focused `< Back` that gives up its label keeps focus as '
        'its chevron, and back', (tester) async {
      final shape = FitShape(
        'back',
        back: true,
        title: 'Deploys',
        actions: [_search, iconItem('Alerts', CloudyIcons.bell)],
      );
      await _pump(
        tester,
        shape,
        width: 768,
        scale: 2,
        platform: TargetPlatform.macOS,
      );
      bool? labelled() {
        final context = FocusManager.instance.primaryFocus?.context;
        final button = context?.findAncestorWidgetOfExactType<CloudyButton>();
        return button == null ? null : button.label != null;
      }

      for (var i = 0; i < 6 && _focused() != 'Back'; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect((_focused(), labelled()), ('Back', true));
      sizeWindow(tester, width: 320);
      await tester.pumpAndSettle();
      expect(
        drawnItems(tester).singleWhere((i) => i.kind == FitKind.back).labelled,
        isFalse,
      );
      expect((_focused(), labelled()), ('Back', false));
      sizeWindow(tester, width: 768);
      await tester.pumpAndSettle();
      expect((_focused(), labelled()), ('Back', true));
    });
  });

  group('a live resize animates the give-way', () {
    Future<double> fromEnd(WidgetTester tester) async {
      final bar = tester.getRect(find.byType(CloudyTopBar));
      final first = drawnItems(tester)
          .firstWhere((i) => i.kind == FitKind.action);
      return bar.right - first.box.left;
    }

    testWidgets('a fold lands the kept actions on its first frame, the room '
        'a leaving one held going to the plan, and fades that one out', (
      tester,
    ) async {
      final shape = _sixIcons(drawer: false);
      await _pump(tester, shape, width: 393);
      final start = await fromEnd(tester);
      sizeWindow(tester, width: 320);
      await tester.pump();
      final first = await fromEnd(tester);
      await tester.pump(const Duration(milliseconds: 60));
      final mid = await fromEnd(tester);
      final ghost = drawnItems(tester)
          .lastWhere((i) => i.kind == FitKind.action);
      final alpha = _opacity(tester, ghost.finder);
      await tester.pumpAndSettle();
      final end = await fromEnd(tester);
      expect(end, lessThan(start), reason: 'the fold frees room');
      expect(
        first,
        lessThan(start - 0.5),
        reason: 'the leaving room is not held for the ghost',
      );
      expect(
        mid,
        lessThanOrEqualTo(first + 0.5),
        reason: 'the kept actions never move back out',
      );
      expect(
        mid,
        greaterThanOrEqualTo(end - 0.5),
        reason: "a ghost's room only shrinks",
      );
      expect(alpha, inExclusiveRange(0, 1), reason: 'the leaving one fades');
    });

    testWidgets('under reduced motion the places land at once and the fades '
        'still run', (tester) async {
      final shape = _sixIcons(drawer: false);
      await _pump(tester, shape, width: 393, reduceMotion: true);
      sizeWindow(tester, width: 320);
      await tester.pump();
      final first = await fromEnd(tester);
      await tester.pump(const Duration(milliseconds: 60));
      // The folds take the last actions: the last one drawn is leaving.
      final ghost = drawnItems(tester)
          .lastWhere((i) => i.kind == FitKind.action);
      final alpha = _opacity(tester, ghost.finder);
      await tester.pumpAndSettle();
      expect(_shownActions(tester), isNot(contains(ghost.name)));
      expect(first, closeTo(await fromEnd(tester), 0.01));
      expect(alpha, inExclusiveRange(0, 1), reason: 'the leaving one fades');
    });

    testWidgets('a live resize fades the CTA out and the More button out, '
        'each from its own place', (tester) async {
      final shape = FitShape(
        'cta live',
        drawer: true,
        title: 'Inbox',
        actions: [_search],
        cta: textItem('Save every change'),
      );
      // The fixture's premise: the CTA shows at 393 and folds at 320.
      await _pump(tester, shape, width: 393);
      final wide = drawnItems(tester);
      expect(wide.any((i) => i.kind == FitKind.cta), isTrue);
      expect(overflowButton, findsNothing);
      final ctaBefore = wide.singleWhere((i) => i.kind == FitKind.cta);
      sizeWindow(tester, width: 320);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      final cta = drawnItems(tester).singleWhere((i) => i.kind == FitKind.cta);
      expect(_opacity(tester, cta.finder), inExclusiveRange(0, 1));
      expect(
        _sameRect(cta.box, ctaBefore.box),
        isTrue,
        reason: 'the CTA fades in the rect it stood in',
      );
      final ctaCell = tester.getRect(find.byKey(const ValueKey('cta')));
      expect(
        ctaCell.width,
        closeTo(cta.box.width, 0.01),
        reason: 'the ghost holds no room: its slot is its own body',
      );
      await tester.pumpAndSettle();
      expect(drawnItems(tester).where((i) => i.kind == FitKind.cta), isEmpty);
      // Widening unfolds the More: it fades out where it stood.
      final moreBefore = drawnItems(tester)
          .singleWhere((i) => i.kind == FitKind.overflow);
      sizeWindow(tester, width: 393);
      await tester.pump();
      final moreFirst = drawnItems(tester)
          .singleWhere((i) => i.kind == FitKind.overflow);
      expect(
        _sameRect(moreFirst.box, moreBefore.box),
        isTrue,
        reason: 'the More fades in the rect it stood in',
      );
      await tester.pump(const Duration(milliseconds: 40));
      final more = drawnItems(tester)
          .singleWhere((i) => i.kind == FitKind.overflow);
      expect(_opacity(tester, more.finder), inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      expect(overflowButton, findsNothing);
    });
  });

  group('a live width jump allocates every frame in give-way order', () {
    /// What a fresh bar at [width] draws, as [freshDraw] mounts it.
    Future<FreshDraw> freshAt(
      WidgetTester tester,
      FitShape shape, {
      required double width,
      required TargetPlatform platform,
      required TextDirection direction,
      required double scale,
    }) => freshDraw(
      tester,
      _app(shape, <String>[], scale, platform, direction, false),
      width: width,
    );

    /// Jumps [shape]'s bar from [from] to [to] and judges every frame; a
    /// [cutAt] line is the fixture's own premise, cut where the jump lands.
    Future<void> checkJump(
      WidgetTester tester,
      FitShape shape,
      List<String> failures, {
      required TargetPlatform platform,
      required TextDirection direction,
      required double from,
      required double to,
      required double scale,
      String? cutAt,
    }) async {
      final taps = <String>[];
      final where =
          '${platform.name} ${from.toInt()} -> ${to.toInt()} '
          '${scale}x ${direction.name}';
      Future<void> show(double width) async {
        sizeWindow(tester, width: width);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          _app(shape, taps, scale, platform, direction, false),
        );
        await tester.pumpAndSettle();
      }

      Set<(FitKind, String, bool)> items() => {
        for (final i in drawnItems(tester)) (i.kind, i.name, i.labelled),
      };
      Set<String> cut() => {
        for (final text in [?shape.title, ?shape.subtitle])
          if (drawnCut(tester, text)) text,
      };

      final fresh = await freshAt(
        tester,
        shape,
        width: to,
        platform: platform,
        direction: direction,
        scale: scale,
      );
      await show(from);
      final before = items();
      final cutBefore = cut();
      await show(to);
      final after = items();
      final cutAfter = cut();
      if (before.length == after.length && before.containsAll(after)) {
        failures.add('$where: the jump gives way nothing');
        return;
      }
      if (cutAt != null && !cutAfter.contains(cutAt)) {
        failures.add('$where: "$cutAt" is not cut where the jump lands');
        return;
      }
      final stay = before.intersection(after);
      final whole = {
        for (final text in [?shape.title, ?shape.subtitle])
          if (!cutBefore.contains(text) && !cutAfter.contains(text)) text,
      };

      // A fresh jump from the wide state, one frame at a time.
      await show(from);
      sizeWindow(tester, width: to);
      await tester.pump();
      final settled = before.length < after.length
          ? before.length
          : after.length;
      if (drawnItems(tester).length <= settled) {
        failures.add('$where: no ghost holds room on the first frame');
      }
      for (var frame = 0; frame < 36; frame++) {
        for (final p in frameProblems(tester, shape, stay, whole, fresh)) {
          failures.add('$where f$frame: $p');
        }
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pumpAndSettle();
      final landed = items();
      if (landed.length != after.length || !landed.containsAll(after)) {
        failures.add('$where: settles away from a fresh bar: $landed');
      }
    }

    final labels = FitShape(
      'jump labels',
      drawer: true,
      back: true,
      title: 'Library',
      subtitle: 'Synced',
      actions: [_search],
      cta: textItem('Save'),
    );
    const cut = 'Release notes for v42';
    final jumpBack = FitShape(
      'jump back',
      back: true,
      title: 'Deploys',
      actions: [_search, iconItem('Alerts', CloudyIcons.bell)],
    );
    // r5's F1 and pro 1: actions folded beside a CTA, the title cut at the
    // target; the CTA's fold clips the kept More, and the arriving More
    // shrinks on Android's spring.
    final ctaFold = FitShape(
      'jump cta fold',
      drawer: true,
      title: cut,
      actions: _six,
      cta: textItem('Save'),
    );
    final shapes =
        <
          ({
            FitShape shape,
            TargetPlatform platform,
            TextDirection direction,
            double from,
            double to,
            double scale,
            String? cutAt,
          })
        >[
          (
            shape: labels,
            platform: TargetPlatform.macOS,
            direction: TextDirection.ltr,
            from: 393,
            to: 300,
            scale: 1,
            cutAt: null,
          ),
          (
            shape: labels,
            platform: TargetPlatform.macOS,
            direction: TextDirection.rtl,
            from: 393,
            to: 300,
            scale: 1,
            cutAt: null,
          ),
          (
            shape: _sixIcons(),
            platform: TargetPlatform.android,
            direction: TextDirection.ltr,
            from: 600,
            to: 320,
            scale: 1,
            cutAt: null,
          ),
          (
            shape: _sixIcons(),
            platform: TargetPlatform.android,
            direction: TextDirection.rtl,
            from: 600,
            to: 320,
            scale: 1,
            cutAt: null,
          ),
          (
            // The plan gives way everything and still cuts the title: it must
            // keep its own room, never grow over the two ends. The wide plan
            // keeps three actions, so the jump is a step change too.
            shape: FitShape(
              'jump cut title',
              drawer: true,
              title: cut,
              actions: _six,
            ),
            platform: TargetPlatform.macOS,
            direction: TextDirection.ltr,
            from: 600,
            to: 320,
            scale: 2,
            cutAt: cut,
          ),
          (
            shape: jumpBack,
            platform: TargetPlatform.macOS,
            direction: TextDirection.ltr,
            from: 768,
            to: 320,
            scale: 2,
            cutAt: null,
          ),
          (
            shape: jumpBack,
            platform: TargetPlatform.macOS,
            direction: TextDirection.ltr,
            from: 320,
            to: 768,
            scale: 2,
            cutAt: null,
          ),
          // r5's inputs: the CTA folding beside folded actions, macOS
          // 455 -> 261 and Android 471 -> 277, the title cut at the target.
          (
            shape: ctaFold,
            platform: TargetPlatform.macOS,
            direction: TextDirection.ltr,
            from: 455,
            to: 261,
            scale: 1,
            cutAt: cut,
          ),
          (
            shape: ctaFold,
            platform: TargetPlatform.macOS,
            direction: TextDirection.rtl,
            from: 455,
            to: 261,
            scale: 1,
            cutAt: cut,
          ),
          (
            shape: ctaFold,
            platform: TargetPlatform.android,
            direction: TextDirection.ltr,
            from: 471,
            to: 277,
            scale: 1,
            cutAt: cut,
          ),
          // Six actions and a CTA on Android: the overflow button arrives.
          (
            shape: ctaFold,
            platform: TargetPlatform.android,
            direction: TextDirection.ltr,
            from: 600,
            to: 300,
            scale: 1,
            cutAt: null,
          ),
          // The cut title on Android at 2x: the arriving More on the spring.
          (
            shape: FitShape(
              'jump cut title android',
              drawer: true,
              title: cut,
              actions: _six,
            ),
            platform: TargetPlatform.android,
            direction: TextDirection.ltr,
            from: 600,
            to: 320,
            scale: 2,
            cutAt: cut,
          ),
          // A 1-px and a 2-px step across the CTA's fold threshold.
          (
            shape: ctaFold,
            platform: TargetPlatform.macOS,
            direction: TextDirection.ltr,
            from: 363,
            to: 362,
            scale: 1,
            cutAt: null,
          ),
          (
            shape: ctaFold,
            platform: TargetPlatform.macOS,
            direction: TextDirection.ltr,
            from: 364,
            to: 362,
            scale: 1,
            cutAt: null,
          ),
        ];

    testWidgets('the title never cuts for a ghost and no kept control is '
        'clipped, on every frame of the jump', (tester) async {
      final failures = <String>[];
      for (final c in shapes) {
        await checkJump(
          tester,
          c.shape,
          failures,
          platform: c.platform,
          direction: c.direction,
          from: c.from,
          to: c.to,
          scale: c.scale,
          cutAt: c.cutAt,
        );
      }
      expect(
        failures,
        isEmpty,
        reason:
            '${failures.length} problems; first:\n'
            '${failures.take(12).join('\n')}',
      );
    });
  });

  group('14: the drawn bar rides the animated height on every frame', () {
    final shape = FitShape(
      'height steps',
      drawer: true,
      title: 'Library',
      subtitle: 'Synced',
      actions: [
        _search,
        iconItem('Alerts', CloudyIcons.bell),
        iconItem('Files', CloudyIcons.folder),
      ],
      cta: textItem('Save'),
    );

    /// A step of [shape]'s bar from one width and text size to another,
    /// judged frame by frame: the bar is mounted afresh at [fromScale] and
    /// stepped while mounted, through the OS's own text scale (null under the
    /// override) or a `MediaQuery` one.
    Future<void> checkLive(
      WidgetTester tester,
      List<String> failures, {
      required TargetPlatform platform,
      required TextDirection direction,
      required double fromScale,
      required double toScale,
      required bool override,
      double fromWidth = 320,
      double toWidth = 320,
      bool reduceMotion = false,
    }) async {
      final why =
          '${platform.name} ${fromWidth.toInt()}/${fromScale}x -> '
          '${toWidth.toInt()}/${toScale}x ${direction.name} '
          '${override ? 'override' : 'os'}${reduceMotion ? ' reduced' : ''}';
      Widget page(double scale) => barApp(
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(disableAnimations: reduceMotion),
            child: Directionality(
              textDirection: direction,
              child: fitPage(shape, <String>[]),
            ),
          ),
        ),
        platform: platform,
        scaler: override ? TextScaler.linear(scale) : null,
      );
      // The OS's own setting: what `SystemTextScaler` reads at every call.
      void osScale(double scale) =>
          tester.platformDispatcher.textScaleFactorTestValue = scale;
      Future<void> show(double scale, double width) async {
        if (!override) osScale(scale);
        sizeWindow(tester, width: width);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(page(scale));
        await tester.pumpAndSettle();
      }

      Set<(FitKind, String, bool)> items() => {
        for (final i in drawnItems(tester)) (i.kind, i.name, i.labelled),
      };
      Set<String> cut() => {
        for (final text in [?shape.title, ?shape.subtitle])
          if (drawnCut(tester, text)) text,
      };
      double height() => tester.getRect(find.byType(CloudyTopBar)).height;

      // The target's own frame, then the two settled ends: the fixture moves
      // the bar's height, and each line whole at both ends stays whole.
      if (!override) osScale(toScale);
      final fresh = await freshDraw(tester, page(toScale), width: toWidth);
      await show(fromScale, fromWidth);
      final small = height();
      final before = items();
      final cutBefore = cut();
      await show(toScale, toWidth);
      final large = height();
      final after = items();
      final cutAfter = cut();
      if ((small - large).abs() < 1) {
        failures.add('$why: the height does not move ($small -> $large)');
        return;
      }
      final stay = before.intersection(after);
      final whole = {
        for (final text in [?shape.title, ?shape.subtitle])
          if (!cutBefore.contains(text) && !cutAfter.contains(text)) text,
      };

      // The step itself, one frame at a time.
      await show(fromScale, fromWidth);
      if (!override) osScale(toScale);
      sizeWindow(tester, width: toWidth);
      await tester.pumpWidget(page(toScale));
      for (var frame = 0; frame < (reduceMotion ? 4 : 40); frame++) {
        for (final p in frameProblems(
          tester,
          shape,
          stay,
          whole,
          fresh,
          verticalSettled: false,
        )) {
          failures.add('$why f$frame: $p');
        }
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pumpAndSettle();
      final landed = items();
      if (landed.length != after.length || !landed.containsAll(after)) {
        failures.add('$why: settles away from a fresh bar: $landed');
      }
    }

    testWidgets('a text-size step up and down draws every frame inside the '
        'bar, on the OS route and an override', (tester) async {
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final failures = <String>[];
      for (final platform in [TargetPlatform.android, TargetPlatform.macOS]) {
        for (final direction in TextDirection.values) {
          for (final override in [false, true]) {
            for (final (from, to) in [(1.0, 3.0), (3.0, 1.0)]) {
              await checkLive(
                tester,
                failures,
                platform: platform,
                direction: direction,
                fromScale: from,
                toScale: to,
                override: override,
              );
            }
          }
        }
      }
      expect(
        failures,
        isEmpty,
        reason:
            '${failures.length} problems; first:\n'
            '${failures.take(12).join('\n')}',
      );
    });

    testWidgets('the 768 crossing draws every frame inside the bar, both '
        'ways and both directions', (tester) async {
      final failures = <String>[];
      for (final direction in TextDirection.values) {
        for (final (from, to) in [(900.0, 700.0), (700.0, 900.0)]) {
          await checkLive(
            tester,
            failures,
            platform: TargetPlatform.macOS,
            direction: direction,
            fromWidth: from,
            toWidth: to,
            fromScale: 1,
            toScale: 1,
            override: true,
          );
        }
      }
      expect(
        failures,
        isEmpty,
        reason:
            '${failures.length} problems; first:\n'
            '${failures.take(12).join('\n')}',
      );
    });

    testWidgets('under reduced motion a text-size step still draws every '
        'frame inside the bar, on the override and the OS route', (
      tester,
    ) async {
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final failures = <String>[];
      for (final direction in TextDirection.values) {
        for (final override in [false, true]) {
          for (final (from, to) in [(1.0, 3.0), (3.0, 1.0)]) {
            await checkLive(
              tester,
              failures,
              platform: TargetPlatform.android,
              direction: direction,
              fromScale: from,
              toScale: to,
              override: override,
              reduceMotion: true,
            );
          }
        }
      }
      expect(
        failures,
        isEmpty,
        reason:
            '${failures.length} problems; first:\n'
            '${failures.take(12).join('\n')}',
      );
    });
  });

  group('15: a step runs whenever the action list changes', () {
    /// [shape]'s page with a list the app swaps under it, and the setter.
    Future<StateSetter> mount(
      WidgetTester tester,
      List<FitItem> Function() actions, {
      required double width,
      required TargetPlatform platform,
    }) async {
      late StateSetter set;
      sizeWindow(tester, width: width);
      await tester.pumpWidget(
        barApp(
          StatefulBuilder(
            builder: (context, setState) {
              set = setState;
              return fitPage(
                FitShape(
                  'changing actions',
                  drawer: true,
                  title: 'Inbox',
                  actions: actions(),
                ),
                <String>[],
              );
            },
          ),
          platform: platform,
        ),
      );
      await tester.pumpAndSettle();
      return set;
    }

    List<DrawnItem> actionsOf(WidgetTester tester) => [
      for (final i in drawnItems(tester))
        if (i.kind == FitKind.action) i,
    ];

    for (final (width, platform) in [
      (600.0, TargetPlatform.macOS),
      (320.0, TargetPlatform.android),
    ]) {
      final at = '${platform.name} ${width.toInt()}';

      testWidgets('an icon-for-icon swap fades the old action out where it '
          'stood and the new one in ($at)', (tester) async {
        var actions = [
          iconItem('Edit', CloudyIcons.edit),
          iconItem('Alerts', CloudyIcons.bell),
        ];
        final set = await mount(
          tester,
          () => actions,
          width: width,
          platform: platform,
        );
        final before = actionsOf(tester).singleWhere((i) => i.name == 'Edit');
        expect(
          actionsOf(tester).length,
          2,
          reason: 'the fixture: both actions show, nothing folds',
        );
        set(
          () => actions = [
            iconItem('Done', CloudyIcons.check),
            iconItem('Alerts', CloudyIcons.bell),
          ],
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 40));
        final gone = actionsOf(tester).where((i) => i.name == 'Edit').toList();
        final came = actionsOf(tester).where((i) => i.name == 'Done').toList();
        expect(gone, hasLength(1), reason: 'the action that left fades out');
        expect(
          _sameRect(gone.single.box, before.box),
          isTrue,
          reason: 'it fades at ${gone.single.box}, it stood in ${before.box}',
        );
        expect(
          _opacity(tester, gone.single.finder),
          inExclusiveRange(0, 1),
          reason: 'the one that left is mid-fade',
        );
        expect(came, hasLength(1), reason: 'the action that arrived draws');
        expect(
          _opacity(tester, came.single.finder),
          inExclusiveRange(0, 1),
          reason: 'the one that arrived is mid-fade in',
        );
        await tester.pumpAndSettle();
        expect(
          actionsOf(tester).where((i) => i.name == 'Edit'),
          isEmpty,
          reason: 'its own fade ends it',
        );
        expect(actionsOf(tester).where((i) => i.name == 'Done'), hasLength(1));
      });

      testWidgets('the first action removed as one is appended fades out '
          'where it stood ($at)', (tester) async {
        var actions = [
          iconItem('Edit', CloudyIcons.edit),
          iconItem('Alerts', CloudyIcons.bell),
          iconItem('Files', CloudyIcons.folder),
        ];
        final set = await mount(
          tester,
          () => actions,
          width: width,
          platform: platform,
        );
        final before = actionsOf(tester).singleWhere((i) => i.name == 'Edit');
        set(
          () => actions = [
            iconItem('Alerts', CloudyIcons.bell),
            iconItem('Files', CloudyIcons.folder),
            iconItem('Delete', CloudyIcons.trash),
          ],
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 40));
        final gone = actionsOf(tester).where((i) => i.name == 'Edit').toList();
        final came = actionsOf(tester)
            .where((i) => i.name == 'Delete')
            .toList();
        expect(gone, hasLength(1), reason: 'the action that left fades out');
        expect(
          _sameRect(gone.single.box, before.box),
          isTrue,
          reason: 'it fades at ${gone.single.box}, it stood in ${before.box}',
        );
        expect(
          _opacity(tester, gone.single.finder),
          inExclusiveRange(0, 1),
          reason: 'the one that left is mid-fade',
        );
        for (final name in ['Alerts', 'Files']) {
          expect(
            actionsOf(tester).where((i) => i.name == name),
            hasLength(1),
            reason: '$name draws once',
          );
        }
        expect(came, hasLength(1), reason: 'the appended action draws');
        expect(
          _opacity(tester, came.single.finder),
          inExclusiveRange(0, 1),
          reason: 'the appended one is mid-fade in',
        );
        await tester.pumpAndSettle();
        expect(actionsOf(tester).where((i) => i.name == 'Edit'), isEmpty);
        expect(
          actionsOf(tester).where((i) => i.name == 'Delete'),
          hasLength(1),
        );
      });

      testWidgets('a reorder draws both actions in their new order, neither '
          'fading ($at)', (tester) async {
        var actions = [
          iconItem('Edit', CloudyIcons.edit),
          iconItem('Alerts', CloudyIcons.bell),
        ];
        final set = await mount(
          tester,
          () => actions,
          width: width,
          platform: platform,
        );
        expect([for (final i in actionsOf(tester)) i.name], ['Edit', 'Alerts']);
        set(
          () => actions = [
            iconItem('Alerts', CloudyIcons.bell),
            iconItem('Edit', CloudyIcons.edit),
          ],
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 40));
        expect([for (final i in actionsOf(tester)) i.name], ['Alerts', 'Edit']);
        for (final item in actionsOf(tester)) {
          expect(
            _opacity(tester, item.finder),
            1.0,
            reason: '${item.name} never leaves the bar',
          );
        }
        await tester.pumpAndSettle();
        expect([for (final i in actionsOf(tester)) i.name], ['Alerts', 'Edit']);
      });
    }
  });

  group('16: focus follows the item, never its place in the list', () {
    Future<StateSetter> mount(
      WidgetTester tester,
      List<FitItem> Function() actions,
    ) async {
      late StateSetter set;
      sizeWindow(tester, width: 393);
      await tester.pumpWidget(
        barApp(
          StatefulBuilder(
            builder: (context, setState) {
              set = setState;
              return fitPage(
                FitShape(
                  'focus',
                  drawer: true,
                  title: 'Inbox',
                  actions: actions(),
                ),
                <String>[],
              );
            },
          ),
          platform: TargetPlatform.android,
        ),
      );
      await tester.pumpAndSettle();
      for (var i = 0; i < 12 && _focused() != 'Alerts'; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect(_focused(), 'Alerts', reason: 'the fixture: it holds focus');
      return set;
    }

    testWidgets('a focused action keeps focus when an earlier one is removed', (
      tester,
    ) async {
      var actions = [
        iconItem('Search', CloudyIcons.search),
        iconItem('Alerts', CloudyIcons.bell),
        iconItem('Files', CloudyIcons.folder),
      ];
      final set = await mount(tester, () => actions);
      set(() => actions = actions.sublist(1));
      await tester.pumpAndSettle();
      expect(
        _focused(),
        'Alerts',
        reason: 'focus follows the item through the removal before it',
      );
    });

    testWidgets('a focused action keeps focus when one is inserted before it', (
      tester,
    ) async {
      var actions = [
        iconItem('Search', CloudyIcons.search),
        iconItem('Alerts', CloudyIcons.bell),
        iconItem('Files', CloudyIcons.folder),
      ];
      final set = await mount(tester, () => actions);
      set(() => actions = [iconItem('New', CloudyIcons.plus), ...actions]);
      await tester.pumpAndSettle();
      expect(
        _focused(),
        'Alerts',
        reason: 'focus follows the item through the insert before it',
      );
    });

    testWidgets('a focused action the list drops hands the keyboard to the '
        'action that takes its place', (tester) async {
      var actions = [
        iconItem('Search', CloudyIcons.search),
        iconItem('Alerts', CloudyIcons.bell),
        iconItem('Files', CloudyIcons.folder),
      ];
      final set = await mount(tester, () => actions);
      set(
        () => actions = [
          iconItem('Search', CloudyIcons.search),
          iconItem('Files', CloudyIcons.folder),
        ],
      );
      await tester.pumpAndSettle();
      expect(
        _focused(),
        'Files',
        reason: 'the bar keeps the keyboard on the item that takes its cell',
      );
    });

    testWidgets('an action the list drops gives up its focus node', (
      tester,
    ) async {
      final before = debugCloudyTopBarActionNodes;
      var actions = [
        iconItem('Search', CloudyIcons.search),
        iconItem('Alerts', CloudyIcons.bell),
        iconItem('Files', CloudyIcons.folder),
      ];
      final set = await mount(tester, () => actions);
      expect(
        debugCloudyTopBarActionNodes - before,
        3,
        reason: 'one node per action drawn',
      );
      set(() => actions = actions.sublist(1));
      await tester.pump();
      await tester.pump();
      expect(
        debugCloudyTopBarActionNodes - before,
        2,
        reason: 'the item that left took its node with it',
      );
    });
  });

  testWidgets('a resize across the back label threshold paints one form at '
      'a time: the labelled button out, then the chevron in', (tester) async {
    final shape = FitShape(
      'back swap',
      back: true,
      title: 'Deploys',
      actions: [_search, iconItem('Alerts', CloudyIcons.bell)],
    );
    final taps = <String>[];
    final failures = <String>[];
    // Each form's paint opacity inside `< Back`, 0 while it is unmounted.
    double opacity(String form) {
      final finder = find.descendant(
        of: find.byKey(const ValueKey('back')),
        matching: find.byKey(ValueKey(form)),
      );
      if (finder.evaluate().isEmpty) return 0;
      return _opacity(tester, finder);
    }

    Future<void> jump(double from, double to) async {
      sizeWindow(tester, width: from);
      await tester.pumpWidget(
        _app(shape, taps, 2, TargetPlatform.macOS, TextDirection.ltr, false),
      );
      await tester.pumpAndSettle();
      final labelled = drawnItems(tester)
          .singleWhere((i) => i.kind == FitKind.back)
          .labelled;
      sizeWindow(tester, width: to);
      for (var frame = 0; frame < 24; frame++) {
        await tester.pump(
          frame == 0 ? Duration.zero : const Duration(milliseconds: 16),
        );
        final label = opacity('label');
        final chevron = opacity('chevron');
        if (label > 0 && chevron > 0) {
          failures.add(
            '${from.toInt()} -> ${to.toInt()} f$frame: both forms painted '
            '($label, $chevron)',
          );
        }
      }
      await tester.pumpAndSettle();
      final settled = drawnItems(tester)
          .singleWhere((i) => i.kind == FitKind.back)
          .labelled;
      if (settled == labelled) {
        failures.add('${from.toInt()} -> ${to.toInt()}: no swap');
      }
      final label = opacity('label');
      final chevron = opacity('chevron');
      if (settled && (label != 1 || chevron != 0)) {
        failures.add(
          '${from.toInt()} -> ${to.toInt()}: settled $label/$chevron',
        );
      }
      if (!settled && (label != 0 || chevron != 1)) {
        failures.add(
          '${from.toInt()} -> ${to.toInt()}: settled $label/$chevron',
        );
      }
    }

    await jump(768, 320);
    await jump(320, 768);
    expect(
      failures,
      isEmpty,
      reason:
          '${failures.length} problems; first:\n${failures.take(8).join('\n')}',
    );
  });

  testWidgets('the bar gives way by its own width, not the window: a 320 '
      'bar in a 393 window as in a 320 window', (tester) async {
    final shape = _sixIcons(drawer: false);
    final taps = <String>[];
    Future<List<(FitKind, String)>> drawn(double window) async {
      sizeWindow(tester, width: window);
      await tester.pumpWidget(
        KeyedSubtree(
          key: UniqueKey(),
          child: barApp(
            Align(
              alignment: Alignment.topLeft,
              child: SizedBox(width: 320, child: fitBar(shape, taps)),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final bar = tester.getRect(find.byType(CloudyTopBar));
      final items = drawnItems(tester);
      for (var i = 0; i < items.length; i++) {
        expect(items[i].box.left, greaterThanOrEqualTo(bar.left + 16));
        expect(items[i].box.right, lessThanOrEqualTo(bar.right - 16));
        if (i > 0) {
          expect(items[i].box.left, greaterThan(items[i - 1].box.right));
        }
      }
      return [for (final i in items) (i.kind, i.name)];
    }

    final alone = await drawn(320);
    expect(await drawn(393), alone);
    expect(alone.any((i) => i.$1 == FitKind.overflow), isTrue);
  });

  testWidgets('intrinsics and the dry pass under no width answer as the bar '
      'lays out', (tester) async {
    final shape = FitShape(
      'full',
      back: true,
      title: 'Library',
      subtitle: 'Synced',
      actions: [_search, iconItem('Alerts', CloudyIcons.bell)],
      cta: textItem('Save every change'),
    );
    Future<RenderBox> at(double width) async {
      sizeWindow(tester, width: 600);
      await tester.pumpWidget(
        barApp(
          Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: width, child: fitBar(shape, [])),
          ),
          platform: TargetPlatform.macOS,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      return tester.renderObject<RenderBox>(find.byType(CloudyTopBar));
    }

    bool gaveWay(WidgetTester tester) =>
        overflowButton.evaluate().isNotEmpty ||
        drawnItems(tester).any((i) => i.kind == FitKind.back && !i.labelled) ||
        drawnCut(tester, 'Library') ||
        drawnCut(tester, 'Synced');

    final box = await at(360);
    // The bar's own `SizedBox` pins its size under every constraint it
    // passes down, so a dry or intrinsic height leg on the bar's box cannot
    // red and neither can a dry pass under the width the `SizedBox` already
    // fixes; group 4 pins the height against the lines' own heights instead,
    // and the dry pass under no width is the one dry leg left.
    final widest = box.getMaxIntrinsicWidth(box.size.height);
    final narrowest = box.getMinIntrinsicWidth(box.size.height);
    expect(widest, greaterThan(narrowest));

    await at(widest);
    expect(gaveWay(tester), isFalse, reason: 'everything fits at $widest');
    await at(widest - 1);
    expect(gaveWay(tester), isTrue, reason: 'something gives way under it');
    await at(narrowest);
    expect(gaveWay(tester), isTrue);

    // Under its narrowest the end clips at the start's edge: `< Back` keeps
    // its taps.
    final taps = <String>[];
    await tester.pumpWidget(
      barApp(
        Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: narrowest - 20, child: fitBar(shape, taps)),
        ),
        platform: TargetPlatform.macOS,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final back = drawnItems(tester).singleWhere((i) => i.kind == FitKind.back);
    await tester.tapAt(back.box.center);
    expect(taps, ['back']);

    // With no width limit the bar takes its widest and gives nothing way.
    await tester.pumpWidget(
      barApp(
        Align(
          alignment: Alignment.topLeft,
          child: UnconstrainedBox(
            constrainedAxis: Axis.vertical,
            child: fitBar(shape, []),
          ),
        ),
        platform: TargetPlatform.macOS,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(CloudyTopBar)).width, widest);
    expect(gaveWay(tester), isFalse);
    // The dry pass under no width answers that same widest layout.
    final loose = tester.renderObject<RenderBox>(find.byType(CloudyTopBar));
    final dry = loose.getDryLayout(
      BoxConstraints(
        minHeight: loose.size.height,
        maxHeight: loose.size.height,
      ),
    );
    // Its height is the pinned `SizedBox`'s either way; only the width is
    // the dry pass's own answer.
    expect(dry.width, loose.size.width);
  });

  testWidgets('a live width, text scale and direction change keeps the start '
      'its own on every frame and settles where a fresh bar stands', (
    tester,
  ) async {
    final shape = FitShape(
      'live',
      drawer: true,
      back: true,
      title: 'Deploys',
      actions: _six,
      cta: textItem('Save every change'),
    );
    const platform = TargetPlatform.macOS;
    final taps = <String>[];
    Future<void> show(
      double width,
      double scale,
      TextDirection direction,
    ) async {
      sizeWindow(tester, width: width);
      await tester.pumpWidget(
        _app(shape, taps, scale, platform, direction, false),
      );
    }

    // A tap on `< Back` on each frame of the change reaches `< Back` alone:
    // nothing of the end lies over it.
    Future<void> everyFrame() async {
      for (var frame = 0; frame < 30; frame++) {
        expect(tester.takeException(), isNull);
        // Mid-swap both forms draw, from the same start edge: their common
        // box is the chevron's.
        final back = drawnItems(tester)
            .where((i) => i.kind == FitKind.back)
            .map((i) => i.box)
            .reduce((a, b) => a.intersect(b));
        taps.clear();
        await tester.tapAt(back.center);
        expect(taps, ['back'], reason: 'frame $frame');
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pumpAndSettle();
    }

    List<(FitKind, String, bool)> settled() => [
      for (final i in drawnItems(tester)) (i.kind, i.name, i.labelled),
    ];

    await show(900, 1, TextDirection.ltr);
    await tester.pumpAndSettle();
    final changes = [
      (320.0, 1.0, TextDirection.ltr),
      (320.0, 2.0, TextDirection.ltr),
      (320.0, 2.0, TextDirection.rtl),
      (393.0, 1.3, TextDirection.rtl),
      (900.0, 1.0, TextDirection.ltr),
    ];
    for (final (width, scale, direction) in changes) {
      await show(width, scale, direction);
      await everyFrame();
      final live = settled();
      await tester.pumpWidget(const SizedBox());
      await show(width, scale, direction);
      await tester.pumpAndSettle();
      expect(live, settled(), reason: '$width ${scale}x ${direction.name}');
    }
  });

  testWidgets("each control's node sits on its box, one per control drawn", (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      FitShape(
        'nodes',
        drawer: true,
        back: true,
        title: 'Deploys',
        actions: _six,
        cta: textItem('Save every change'),
      ),
      platform: TargetPlatform.macOS,
      scale: 1.5,
    );
    final items = drawnItems(tester);
    final buttons = [
      for (final node in tester.semantics.simulatedAccessibilityTraversal())
        if (node.getSemanticsData().flagsCollection.isButton)
          if (node.getSemanticsData().label.isNotEmpty)
            node.getSemanticsData().label
          else
            node.getSemanticsData().tooltip,
    ];
    expect(buttons, [for (final i in items) i.name]);
    for (final item in items) {
      // The chevron's name is its tip: its node carries no label of its own.
      final node = item.kind == FitKind.back && !item.labelled
          ? find.descendant(
              of: find.byType(CloudyTopBar),
              matching: find.byWidgetPredicate(
                (w) => w is CloudyTooltip && w.message == item.name,
              ),
            )
          : find.descendant(
              of: find.byType(CloudyTopBar),
              matching: find.bySemanticsLabel(item.name),
            );
      expect(tester.getRect(node.last).center, item.box.center);
    }
    handle.dispose();
  });

  group('7: a fold step takes its new rooms at once and cross-fades its '
      'content', () {
    // Actions folded beside a CTA; the title is whole at 455 and cut at 261,
    // and the CTA folds while the More stays (r5's F1 fixture).
    final ctaFold = FitShape(
      'cta fold',
      drawer: true,
      title: 'Release notes for v42',
      actions: _six,
      cta: textItem('Save'),
    );

    /// What a fresh bar at [width] draws: every live control's body by kind,
    /// name and whether it is labelled, and each middle line's rect and form.
    Future<
      ({
        Map<(FitKind, String, bool), Rect> items,
        Map<String, Rect> lines,
        Map<String, bool> cuts,
      })
    >
    freshBar(
      WidgetTester tester,
      FitShape shape, {
      required double width,
      required TargetPlatform platform,
      required double scale,
      required bool reduceMotion,
    }) async {
      final taps = <String>[];
      sizeWindow(tester, width: width);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _app(shape, taps, scale, platform, TextDirection.ltr, reduceMotion),
      );
      await tester.pumpAndSettle();
      bool has(String which) =>
          find.byKey(ValueKey('$which line')).evaluate().isNotEmpty;
      return (
        items: {
          for (final i in drawnItems(tester))
            (i.kind, i.name, i.labelled): i.box,
        },
        lines: {
          for (final which in ['title', 'subtitle'])
            if (has(which)) which: liveLineRect(tester, which),
        },
        cuts: {
          for (final which in ['title', 'subtitle'])
            if (has(which)) which: liveCut(tester, which),
        },
      );
    }

    /// Every way the frame on screen departs from the fresh bar at the new
    /// width: a live control's body anywhere else, or a line at another rect
    /// or form. The form a change leaves paints beside the live one, so only
    /// the live form is judged.
    List<String> freshProblems(
      WidgetTester tester,
      ({
        Map<(FitKind, String, bool), Rect> items,
        Map<String, Rect> lines,
        Map<String, bool> cuts,
      })
      fresh,
    ) {
      final problems = <String>[];
      for (final item in drawnItems(tester)) {
        final rect = fresh.items[(item.kind, item.name, item.labelled)];
        if (rect == null) continue; // content the new bar does not draw
        if (!_sameRect(item.box, rect)) {
          problems.add('${item.name} draws ${item.box}, a fresh bar $rect');
        }
      }
      for (final MapEntry(key: which, value: rect) in fresh.lines.entries) {
        final now = liveLineRect(tester, which);
        if (!_sameRect(now, rect)) {
          problems.add('the $which draws $now, a fresh bar $rect');
        }
        if (liveCut(tester, which) != fresh.cuts[which]) {
          problems.add('the $which is cut ${liveCut(tester, which)}');
        }
      }
      return problems;
    }

    /// Jumps [shape]'s bar from [from] to [to] and judges every frame against
    /// the fresh bar at [to].
    Future<List<String>> jumpOnce(
      WidgetTester tester,
      FitShape shape, {
      required TargetPlatform platform,
      required double from,
      required double to,
      required double scale,
      required bool reduceMotion,
      int frames = 12,
    }) async {
      final where = '${platform.name} ${from.toInt()} -> ${to.toInt()}';
      final failures = <String>[];
      final fresh = await freshBar(
        tester,
        shape,
        width: to,
        platform: platform,
        scale: scale,
        reduceMotion: reduceMotion,
      );
      final taps = <String>[];
      sizeWindow(tester, width: from);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _app(shape, taps, scale, platform, TextDirection.ltr, reduceMotion),
      );
      await tester.pumpAndSettle();
      final old = {
        for (final i in drawnItems(tester)) (i.kind, i.name, i.labelled),
      };
      sizeWindow(tester, width: to);
      await tester.pump();
      // The content the step drops still draws, as a ghost, on the first
      // frame; a jump that only brings content on has none.
      final leaves = old.difference(fresh.items.keys.toSet());
      if (leaves.isNotEmpty &&
          drawnItems(tester).length <= fresh.items.length) {
        failures.add('$where: no ghost of $leaves draws on the first frame');
      }
      for (var frame = 0; frame < frames; frame++) {
        for (final p in freshProblems(tester, fresh)) {
          failures.add('$where f$frame: $p');
        }
        await tester.pump(const Duration(milliseconds: 16));
      }
      return failures;
    }

    testWidgets('the frame a fold lands, every live control and line '
        'stands where a fresh bar draws it', (tester) async {
      final failures = [
        ...await jumpOnce(
          tester,
          ctaFold,
          platform: TargetPlatform.macOS,
          from: 455,
          to: 261,
          scale: 1,
          reduceMotion: false,
        ),
        ...await jumpOnce(
          tester,
          ctaFold,
          platform: TargetPlatform.android,
          from: 471,
          to: 277,
          scale: 1,
          reduceMotion: false,
        ),
        ...await jumpOnce(
          tester,
          ctaFold,
          platform: TargetPlatform.android,
          from: 600,
          to: 300,
          scale: 1,
          reduceMotion: false,
        ),
        ...await jumpOnce(
          tester,
          ctaFold,
          platform: TargetPlatform.macOS,
          from: 364,
          to: 362,
          scale: 1,
          reduceMotion: false,
        ),
        ...await jumpOnce(
          tester,
          ctaFold,
          platform: TargetPlatform.macOS,
          from: 261,
          to: 455,
          scale: 1,
          reduceMotion: false,
        ),
      ];
      expect(
        failures,
        isEmpty,
        reason:
            '${failures.length} problems; first:\n'
            '${failures.take(12).join('\n')}',
      );
    });

    Future<({Rect was, Rect box, double opacity})> leaveTo261(
      WidgetTester tester, {
      required bool reduceMotion,
    }) async {
      final taps = <String>[];
      sizeWindow(tester, width: 455);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _app(
          ctaFold,
          taps,
          1,
          TargetPlatform.macOS,
          TextDirection.ltr,
          reduceMotion,
        ),
      );
      await tester.pumpAndSettle();
      final cta = drawnItems(tester).singleWhere((i) => i.kind == FitKind.cta);
      sizeWindow(tester, width: 261);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final ghost = drawnItems(tester)
          .singleWhere((i) => i.kind == FitKind.cta);
      return (
        was: cta.box,
        box: ghost.box,
        opacity: _opacity(tester, ghost.finder),
      );
    }

    testWidgets('the content that leaves fades on the tint clock in the place '
        'it stood, gone by 130 ms, the fades kept under reduced motion', (
      tester,
    ) async {
      for (final reduceMotion in [false, true]) {
        final why = reduceMotion ? 'reduced motion' : 'motion';
        final ghost = await leaveTo261(tester, reduceMotion: reduceMotion);
        // Its own body, in the rect it stood in, mid-fade on the tint
        // clock's 120 ms.
        expect(ghost.was.width, greaterThan(36), reason: 'a labelled CTA');
        expect(
          _sameRect(ghost.box, ghost.was),
          isTrue,
          reason: '$why: where it stood',
        );
        expect(
          ghost.opacity,
          inExclusiveRange(0, 1),
          reason: '$why: the fade runs at 60 ms',
        );
        // Gone once the clock lands: a longer clock keeps it on stage.
        await tester.pump(const Duration(milliseconds: 70));
        await tester.pump();
        expect(
          find.descendant(
            of: find.byType(CloudyTopBar),
            matching: find.byWidgetPredicate(
              (w) => w is CloudyButton && w.variant == CloudyButtonVariant.fill,
            ),
          ),
          findsNothing,
          reason: '$why: gone by 130 ms',
        );
      }
    });

    testWidgets('a leaving control takes no tap, no focus stop and no node '
        'while it fades', (tester) async {
      final handle = tester.ensureSemantics();
      final taps = <String>[];
      sizeWindow(tester, width: 455);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _app(ctaFold, taps, 1, TargetPlatform.macOS, TextDirection.ltr, false),
      );
      await tester.pumpAndSettle();
      sizeWindow(tester, width: 261);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final ghost = drawnItems(tester)
          .singleWhere((i) => i.kind == FitKind.cta);
      expect(
        [
          for (final node in tester.semantics.simulatedAccessibilityTraversal())
            if (node.getSemanticsData().label.isNotEmpty)
              node.getSemanticsData().label,
        ],
        isNot(contains('Save')),
        reason: 'no node',
      );
      final stops = <String?>[];
      for (var i = 0; i < 12; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        stops.add(_focused());
      }
      expect(stops, isNot(contains('Save')), reason: 'no focus stop');
      taps.clear();
      await tester.tapAt(ghost.box.center);
      await tester.pumpAndSettle();
      expect(taps, isEmpty, reason: 'the ghost runs nothing');
      handle.dispose();
    });

    testWidgets('a title that starts cutting cross-fades its whole form out '
        'in place, read whole once it lands', (tester) async {
      final handle = tester.ensureSemantics();
      final taps = <String>[];
      sizeWindow(tester, width: 455);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _app(ctaFold, taps, 1, TargetPlatform.macOS, TextDirection.ltr, false),
      );
      await tester.pumpAndSettle();
      const title = 'Release notes for v42';
      expect(drawnCut(tester, title), isFalse, reason: 'whole at 455');
      sizeWindow(tester, width: 261);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final ghost = find.descendant(
        of: find.byKey(const ValueKey('title line')),
        matching: find.byKey(const ValueKey('lineGhost')),
      );
      expect(ghost, findsOneWidget, reason: 'the whole form fades out');
      expect(_opacity(tester, ghost), inExclusiveRange(0, 1));
      expect(
        liveCut(tester, 'title'),
        isTrue,
        reason: 'the cut form draws now',
      );
      // The form leaving is no node of its own: the reader hears the line
      // once, whole.
      expect(
        [
          for (final node in tester.semantics.simulatedAccessibilityTraversal())
            if (node.getSemanticsData().label == title) node,
        ],
        hasLength(1),
        reason: 'one node for the line through the fade',
      );
      await tester.pumpAndSettle();
      expect(ghost, findsNothing, reason: 'the whole form is gone');
      expect(liveCut(tester, 'title'), isTrue);
      expect(tester.getSemantics(find.text(title)).label, title);
      handle.dispose();
    });

    testWidgets('a reversal mid-fade carries on from the pose on screen', (
      tester,
    ) async {
      final taps = <String>[];
      sizeWindow(tester, width: 455);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _app(ctaFold, taps, 1, TargetPlatform.macOS, TextDirection.ltr, false),
      );
      await tester.pumpAndSettle();
      sizeWindow(tester, width: 261);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final ghost = drawnItems(tester)
          .singleWhere((i) => i.kind == FitKind.cta);
      final pose = _opacity(tester, ghost.finder);
      expect(pose, inExclusiveRange(0.1, 0.9), reason: 'mid-fade');
      sizeWindow(tester, width: 455);
      await tester.pump();
      final back = drawnItems(tester).singleWhere((i) => i.kind == FitKind.cta);
      expect(
        _opacity(tester, back.finder),
        greaterThan(pose - 0.35),
        reason: 'the returning control carries on from the pose, not from 0',
      );
      await tester.pump(const Duration(milliseconds: 130));
      await tester.pump();
      final settled = drawnItems(tester)
          .singleWhere((i) => i.kind == FitKind.cta);
      expect(_opacity(tester, settled.finder), 1);
    });

    // The arriving overflow button fades in from nothing: a build that starts
    // it at its target leaves `begin == end`, so no fade runs at all.
    testWidgets('the overflow button arriving brings its content on from '
        'nothing', (tester) async {
      final taps = <String>[];
      sizeWindow(tester, width: 600);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _app(
          _sixIcons(),
          taps,
          1,
          TargetPlatform.android,
          TextDirection.ltr,
          false,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        overflowButton,
        findsNothing,
        reason: 'the fixture: six actions fit at 600',
      );
      sizeWindow(tester, width: 300);
      await tester.pump();
      final arriving = drawnItems(tester)
          .singleWhere((i) => i.kind == FitKind.overflow);
      await tester.pump(const Duration(milliseconds: 60));
      expect(
        _opacity(tester, arriving.finder),
        inExclusiveRange(0, 1),
        reason: 'the More is part-way in at 60 ms',
      );
      await tester.pumpAndSettle();
      final settled = drawnItems(tester)
          .singleWhere((i) => i.kind == FitKind.overflow);
      expect(_opacity(tester, settled.finder), 1);
    });

    // A ghost whose old rect lies inside the bar is a hit test a regression
    // could let through: the RTL fold leaves the CTA's ghost over the bar.
    testWidgets('a ghost standing over the bar takes no tap', (tester) async {
      final taps = <String>[];
      sizeWindow(tester, width: 455);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _app(ctaFold, taps, 1, TargetPlatform.macOS, TextDirection.rtl, false),
      );
      await tester.pumpAndSettle();
      final bar = tester.getRect(find.byType(CloudyTopBar));
      expect(
        drawnItems(tester).any((i) => i.kind == FitKind.cta),
        isTrue,
        reason: 'the fixture: the CTA stands on the bar at 455',
      );
      sizeWindow(tester, width: 261);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      final ghost = drawnItems(tester)
          .singleWhere((i) => i.kind == FitKind.cta);
      expect(
        ghost.box.left,
        greaterThan(bar.left + 1),
        reason: 'the fixture: the ghost stands inside the bar, not past it',
      );
      taps.clear();
      await tester.tapAt(ghost.box.center);
      await tester.pumpAndSettle();
      expect(
        taps,
        isNot(contains(ghost.name)),
        reason: 'a leaving control takes no tap',
      );
    });

    // The action a ghost paints is the one that stood there when the step
    // took it, never the action the live list holds at that index now.
    testWidgets('an action removed mid-fold never repaints a ghost', (
      tester,
    ) async {
      var actions = _six;
      final taps = <String>[];
      late StateSetter set;
      // What a fresh bar at 320 draws with the actions the change leaves:
      // every other action on the bar is a ghost.
      final after = _six.skip(1).toList();
      sizeWindow(tester, width: 320);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _app(
          FitShape('after', drawer: true, title: 'Inbox', actions: after),
          <String>[],
          1,
          TargetPlatform.macOS,
          TextDirection.ltr,
          false,
        ),
      );
      await tester.pumpAndSettle();
      final live = {
        for (final i in drawnItems(tester)) (i.kind, i.name, i.box),
      };
      sizeWindow(tester, width: 393);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        barApp(
          StatefulBuilder(
            builder: (context, setState) {
              set = setState;
              return fitPage(
                FitShape(
                  'changing actions',
                  drawer: true,
                  title: 'Inbox',
                  actions: actions,
                ),
                taps,
              );
            },
          ),
          platform: TargetPlatform.macOS,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        _shownActions(tester),
        hasLength(_six.length),
        reason: 'the fixture: all six fit at 393',
      );
      sizeWindow(tester, width: 320);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final ghosts = {
        for (final i in drawnItems(tester))
          if (i.kind == FitKind.action &&
              !live.contains((i.kind, i.name, i.box)))
            i.name: i.box,
      };
      expect(ghosts, isNotEmpty, reason: 'the fixture: some actions fold');
      // The first action leaves: every later index now names the action
      // before it, and the ghost at the old place must keep the action that
      // stood there.
      set(() => actions = after);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      final now = [
        for (final i in drawnItems(tester))
          if (i.kind == FitKind.action &&
              !live.contains((i.kind, i.name, i.box)))
            i,
      ];
      expect(now, isNotEmpty, reason: 'ghosts still fade');
      for (final ghost in now) {
        final was = ghosts[ghost.name];
        expect(was, isNotNull, reason: '${ghost.name} paints as a ghost');
        expect(
          _sameRect(ghost.box, was!),
          isTrue,
          reason: '${ghost.name} draws at ${ghost.box}, it stood in $was',
        );
      }
    });

    // A CTA taken off the bar mid-fold and put back folded leaves no ghost
    // mounted at target 0, where no run ever ends to clear it.
    testWidgets('a CTA taken off the bar mid-fold leaves no ghost behind', (
      tester,
    ) async {
      String? cta = 'Save';
      final taps = <String>[];
      late StateSetter set;
      sizeWindow(tester, width: 455);
      await tester.pumpWidget(
        barApp(
          StatefulBuilder(
            builder: (context, setState) {
              set = setState;
              return fitPage(
                FitShape(
                  'cta gone',
                  drawer: true,
                  title: 'Release notes for v42',
                  actions: _six,
                  cta: cta == null ? null : textItem(cta!),
                ),
                taps,
              );
            },
          ),
          platform: TargetPlatform.macOS,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        drawnItems(tester).any((i) => i.kind == FitKind.cta),
        isTrue,
        reason: 'the fixture: the CTA stands on the bar at 455',
      );
      sizeWindow(tester, width: 261);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(
        drawnItems(tester).any((i) => i.kind == FitKind.cta),
        isTrue,
        reason: 'the CTA is folding',
      );
      set(() => cta = null);
      await tester.pump();
      set(() => cta = 'Save');
      await tester.pump();
      expect(
        find.descendant(
          of: find.byType(CloudyTopBar),
          matching: find.byWidgetPredicate(
            (w) => w is CloudyButton && w.variant == CloudyButtonVariant.fill,
          ),
        ),
        findsNothing,
        reason: 'a CTA put back folded mounts no ghost on its own frame',
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      expect(
        find.descendant(
          of: find.byType(CloudyTopBar),
          matching: find.byWidgetPredicate(
            (w) => w is CloudyButton && w.variant == CloudyButtonVariant.fill,
          ),
        ),
        findsNothing,
        reason: 'the CTA is folded into the menu, with no ghost left behind',
      );
    });

    // A control the list drops while it fades keeps its fade: the record must
    // outlive the list's new length, or the ghost hard-cuts.
    testWidgets('a last action removed mid-fold keeps fading to its end', (
      tester,
    ) async {
      var actions = _six;
      final taps = <String>[];
      late StateSetter set;
      sizeWindow(tester, width: 393);
      await tester.pumpWidget(
        barApp(
          StatefulBuilder(
            builder: (context, setState) {
              set = setState;
              return fitPage(
                FitShape(
                  'shrinking actions',
                  drawer: true,
                  title: 'Inbox',
                  actions: actions,
                ),
                taps,
              );
            },
          ),
          platform: TargetPlatform.macOS,
        ),
      );
      await tester.pumpAndSettle();
      sizeWindow(tester, width: 320);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final ghost = drawnItems(tester).singleWhere((i) => i.name == 'Delete');
      final box = ghost.box;
      expect(
        _opacity(tester, ghost.finder),
        inExclusiveRange(0, 1),
        reason: 'the last action is folding',
      );
      set(() => actions = _six.take(5).toList());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(
        drawnItems(tester).where((i) => _sameRect(i.box, box)),
        hasLength(1),
        reason: 'the fading ghost keeps its place though the list shrank',
      );
      await tester.pumpAndSettle();
      expect(
        drawnItems(tester).where((i) => _sameRect(i.box, box)),
        isEmpty,
        reason: 'and its own fade ends it',
      );
    });
  });

  group('9: a ghost keeps the rect its old form stood in, in the bar '
      'frame', () {
    // r5's F1 fixture: six actions folded beside a CTA; the title is whole at
    // 455 and cut at 261.
    final ctaFold = FitShape(
      'cta fold',
      drawer: true,
      title: 'Release notes for v42',
      actions: _six,
      cta: textItem('Save'),
    );

    /// The leaving form of the middle line [which], while it fades.
    Finder ghostLine(String which) => find.descendant(
      of: find.byKey(ValueKey('$which line')),
      matching: find.byKey(const ValueKey('lineGhost')),
    );

    /// The rect the middle line [which]'s leaving form paints in, or null
    /// while none fades.
    Rect? ghostLineRect(WidgetTester tester, String which) {
      final ghost = ghostLine(which);
      if (ghost.evaluate().isEmpty) return null;
      return tester.getRect(
        find.descendant(of: ghost, matching: find.byType(RichText)),
      );
    }

    /// Whether the leaving form of [which] paints cut.
    bool ghostLineCut(WidgetTester tester, String which) => tester
        .renderObject<RenderParagraph>(
          find.descendant(
            of: ghostLine(which),
            matching: find.byType(RichText),
          ),
        )
        .didExceedMaxLines;

    Future<void> show(
      WidgetTester tester,
      FitShape shape, {
      required double width,
      TargetPlatform platform = TargetPlatform.macOS,
      TextDirection direction = TextDirection.ltr,
      double scale = 1,
    }) async {
      sizeWindow(tester, width: width);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _app(shape, <String>[], scale, platform, direction, false),
      );
      await tester.pumpAndSettle();
    }

    /// Shows [shape] at [from], jumps to [to], and returns what the bar drew
    /// before the jump, by kind, name and labelled.
    Future<Map<(FitKind, String, bool), Rect>> jump(
      WidgetTester tester,
      FitShape shape,
      double from,
      double to, {
      TargetPlatform platform = TargetPlatform.macOS,
      TextDirection direction = TextDirection.ltr,
      double scale = 1,
    }) async {
      await show(
        tester,
        shape,
        width: from,
        platform: platform,
        direction: direction,
        scale: scale,
      );
      final before = {
        for (final i in drawnItems(tester)) (i.kind, i.name, i.labelled): i.box,
      };
      sizeWindow(tester, width: to);
      await tester.pump();
      return before;
    }

    for (final (name, from, to) in [
      ('whole to cut', 455.0, 261.0),
      ('cut to whole', 261.0, 455.0),
    ]) {
      for (final direction in TextDirection.values) {
        testWidgets('a title whose form changes ($name, ${direction.name}) '
            'fades its old form out where it stood, whole or cut as it was', (
          tester,
        ) async {
          await show(tester, ctaFold, width: from, direction: direction);
          final old = liveLineRect(tester, 'title');
          final wasCut = liveCut(tester, 'title');
          sizeWindow(tester, width: to);
          await tester.pump();
          final ghost = ghostLineRect(tester, 'title');
          expect(ghost, isNotNull, reason: 'the old form fades out');
          expect(
            _sameRect(ghost!, old),
            isTrue,
            reason: 'the ghost paints $ghost, the form stood in $old',
          );
          expect(
            ghostLineCut(tester, 'title'),
            wasCut,
            reason: 'the form keeps the form it was: cut $wasCut',
          );
          expect(liveCut(tester, 'title'), isNot(wasCut));
          // The two halves of the cross-fade: the old form full on the frame
          // it leaves, the new one on its way in from nothing.
          expect(
            _opacity(tester, liveLine('title')),
            0,
            reason: 'the new form starts from nothing',
          );
          await tester.pump(const Duration(milliseconds: 60));
          expect(
            _opacity(tester, ghostLine('title')),
            inExclusiveRange(0, 1),
            reason: 'it fades on the tint clock, from the pose',
          );
          expect(
            _opacity(tester, liveLine('title')),
            inExclusiveRange(0, 1),
            reason: 'the new form comes on with it',
          );
          await tester.pumpAndSettle();
          expect(ghostLine('title'), findsNothing, reason: 'gone at the end');
          expect(_opacity(tester, liveLine('title')), 1);
        });
      }
    }

    for (final direction in TextDirection.values) {
      testWidgets(
        'a subtitle whose form changes cross-fades from the rect it stood in '
        '(${direction.name})',
        (tester) async {
          const shape = FitShape(
            'long subtitle',
            title: 'Logs',
            subtitle: 'Streaming from the deploy server in eu-west',
          );
          const subtitle = 'Streaming from the deploy server in eu-west';
          final handle = tester.ensureSemantics();
          await show(tester, shape, width: 700, scale: 2, direction: direction);
          final old = liveLineRect(tester, 'subtitle');
          expect(
            liveCut(tester, 'subtitle'),
            isFalse,
            reason: 'the subtitle is whole at 700',
          );
          sizeWindow(tester, width: 320);
          await tester.pump();
          expect(
            liveCut(tester, 'subtitle'),
            isTrue,
            reason: 'the subtitle cuts at 320',
          );
          final ghost = ghostLineRect(tester, 'subtitle');
          expect(ghost, isNotNull, reason: 'the old subtitle form fades out');
          expect(
            _sameRect(ghost!, old),
            isTrue,
            reason: 'the ghost paints $ghost, the form stood in $old',
          );
          expect(
            ghostLineCut(tester, 'subtitle'),
            isFalse,
            reason: 'the whole form keeps the form it was',
          );
          expect(liveCut(tester, 'subtitle'), isTrue);
          await tester.pumpAndSettle();
          expect(
            tester.getSemantics(find.text(subtitle)).label,
            subtitle,
            reason: 'the reader hears the line whole',
          );
          handle.dispose();
        },
      );
    }

    testWidgets('a title whose form changes across 768 fades where it stood, '
        'the content inset moved', (tester) async {
      const shape = FitShape(
        'long title',
        drawer: true,
        title: 'Workspace settings for the whole team',
      );
      await show(tester, shape, width: 900);
      final old = liveLineRect(tester, 'title');
      expect(liveCut(tester, 'title'), isFalse, reason: 'whole at 900');
      sizeWindow(tester, width: 300);
      await tester.pump();
      expect(liveCut(tester, 'title'), isTrue, reason: 'cut at 300');
      final ghost = ghostLineRect(tester, 'title');
      expect(ghost, isNotNull);
      expect(
        _sameRect(ghost!, old),
        isTrue,
        reason: 'the ghost paints $ghost, the form stood in $old',
      );
      expect(
        ghost.width,
        greaterThan(liveLineRect(tester, 'title').width),
        reason: 'the whole form draws wider than the room it leaves',
      );
      await tester.pumpAndSettle();
    });

    testWidgets('a title whose form changes with the text size fades at the '
        'rect and size it stood in', (tester) async {
      const shape = FitShape(
        'scaling title',
        drawer: true,
        title: 'Release notes for v42',
      );
      await show(tester, shape, width: 393);
      final old = liveLineRect(tester, 'title');
      expect(liveCut(tester, 'title'), isFalse, reason: 'whole at 1x');
      sizeWindow(tester, width: 393);
      await tester.pumpWidget(
        _app(
          shape,
          <String>[],
          2,
          TargetPlatform.macOS,
          TextDirection.ltr,
          false,
        ),
      );
      await tester.pump();
      expect(liveCut(tester, 'title'), isTrue, reason: 'cut at 2x');
      final ghost = ghostLineRect(tester, 'title');
      expect(ghost, isNotNull);
      expect(
        _sameRect(ghost!, old),
        isTrue,
        reason: 'the ghost paints $ghost, the form stood in $old',
      );
      await tester.pumpAndSettle();
    });

    for (final direction in TextDirection.values) {
      testWidgets('every control a step drops across 768 fades from the rect '
          'it stood in (${direction.name})', (tester) async {
        // A fresh bar at 300: what the step keeps.
        sizeWindow(tester, width: 300);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          _app(ctaFold, <String>[], 1, TargetPlatform.macOS, direction, false),
        );
        await tester.pumpAndSettle();
        final fresh = {
          for (final i in drawnItems(tester)) (i.kind, i.name, i.labelled),
        };
        final before = await jump(
          tester,
          ctaFold,
          900,
          300,
          direction: direction,
        );
        final ghosts = [
          for (final i in drawnItems(tester))
            if (!fresh.contains((i.kind, i.name, i.labelled))) i,
        ];
        expect(
          ghosts,
          isNotEmpty,
          reason: 'the fixture: the step drops content',
        );
        for (final ghost in ghosts) {
          final was = before[(ghost.kind, ghost.name, ghost.labelled)];
          expect(was, isNotNull, reason: '${ghost.name} stood on the 900 bar');
          expect(
            _sameRect(ghost.box, was!),
            isTrue,
            reason: '${ghost.name} fades at ${ghost.box}, it stood in $was',
          );
        }
      });
    }

    testWidgets('a labelled action a text-size step folds fades at the rect '
        'and width it stood in', (tester) async {
      final shape = FitShape(
        'scaling labels',
        drawer: true,
        title: 'Library',
        actions: [textItem('Share link')],
        cta: textItem('Save'),
      );
      await show(tester, shape, width: 393);
      final share = drawnItems(tester)
          .singleWhere((i) => i.kind == FitKind.action);
      expect(share.labelled, isTrue, reason: 'the fixture: a labelled action');
      sizeWindow(tester, width: 393);
      await tester.pumpWidget(
        _app(
          shape,
          <String>[],
          2,
          TargetPlatform.macOS,
          TextDirection.ltr,
          false,
        ),
      );
      await tester.pump();
      final ghost = drawnItems(tester)
          .singleWhere((i) => i.kind == FitKind.action);
      expect(ghost.name, 'Share link', reason: 'the fixture: it folded');
      expect(
        _sameRect(ghost.box, share.box),
        isTrue,
        reason: 'the ghost fades at ${ghost.box}, it stood in ${share.box}',
      );
      await tester.pumpAndSettle();
    });

    for (final direction in TextDirection.values) {
      testWidgets('the label `< Back` gives up across 768 fades where it stood '
          '(${direction.name})', (tester) async {
        final shape = FitShape(
          'back swap',
          back: true,
          title: 'Deploys',
          actions: [_search, iconItem('Alerts', CloudyIcons.bell)],
        );
        await show(tester, shape, width: 768, scale: 2, direction: direction);
        final label = drawnItems(tester)
            .singleWhere((i) => i.kind == FitKind.back);
        expect(label.labelled, isTrue, reason: 'the fixture: labelled at 768');
        sizeWindow(tester, width: 320);
        await tester.pump();
        final forms = drawnItems(tester)
            .where((i) => i.kind == FitKind.back)
            .toList();
        expect(forms, hasLength(2), reason: 'both forms draw mid-swap');
        final ghost = forms.singleWhere((i) => i.labelled);
        expect(
          _sameRect(ghost.box, label.box),
          isTrue,
          reason: 'the ghost fades at ${ghost.box}, it stood in ${label.box}',
        );
        // The form on its way out runs on the clock's first half.
        await tester.pump(const Duration(milliseconds: 20));
        expect(
          _opacity(tester, ghost.finder),
          inExclusiveRange(0, 1),
          reason: 'it fades on the half clock',
        );
        await tester.pumpAndSettle();
        expect(
          drawnItems(tester)
              .singleWhere((i) => i.kind == FitKind.back)
              .labelled,
          isFalse,
        );
      });
    }
  });

  group('10: a ghost paints the form it left', () {
    // The bar's page with the OS's own text scale: no `MediaQuery` override,
    // so `platformDispatcher.scaleFontSize` reaches the bar live, as a
    // device's setting does.
    Widget osPage(FitShape shape, TargetPlatform platform) => barApp(
      Builder(
        builder: (context) => Directionality(
          textDirection: TextDirection.ltr,
          child: fitPage(shape, <String>[]),
        ),
      ),
      platform: platform,
      scaler: null,
    );

    Future<void> showOs(
      WidgetTester tester,
      FitShape shape, {
      required double width,
      required double scale,
      TargetPlatform platform = TargetPlatform.macOS,
    }) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      sizeWindow(tester, width: width);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(osPage(shape, platform));
      await tester.pumpAndSettle();
    }

    /// The text-size change a device's setting makes, under a mounted bar.
    Future<void> osScale(
      WidgetTester tester,
      FitShape shape, {
      required double width,
      required double scale,
      TargetPlatform platform = TargetPlatform.macOS,
    }) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      sizeWindow(tester, width: width);
      await tester.pumpWidget(osPage(shape, platform));
      await tester.pump();
    }

    Finder ghostLine(String which) => find.descendant(
      of: find.byKey(ValueKey('$which line')),
      matching: find.byKey(const ValueKey('lineGhost')),
    );

    Rect ghostLineRect(WidgetTester tester, String which) => tester.getRect(
      find.descendant(of: ghostLine(which), matching: find.byType(RichText)),
    );

    bool ghostLineCut(WidgetTester tester, String which) => tester
        .renderObject<RenderParagraph>(
          find.descendant(
            of: ghostLine(which),
            matching: find.byType(RichText),
          ),
        )
        .didExceedMaxLines;

    /// The size the text inside [finder] paints at its style size [size].
    double paintedSize(WidgetTester tester, Finder finder, double size) =>
        tester
            .renderObject<RenderParagraph>(
              find.descendant(of: finder, matching: find.byType(RichText)),
            )
            .textScaler
            .scale(size);

    testWidgets('the OS text-size route: a title ghost keeps its old size', (
      tester,
    ) async {
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      const shape = FitShape(
        'scaling title',
        drawer: true,
        title: 'Release notes for v42',
      );
      await showOs(tester, shape, width: 393, scale: 1);
      final old = liveLineRect(tester, 'title');
      expect(liveCut(tester, 'title'), isFalse, reason: 'whole at 1x');
      await osScale(tester, shape, width: 393, scale: 2);
      expect(liveCut(tester, 'title'), isTrue, reason: 'cut at 2x');
      expect(ghostLine('title'), findsOneWidget);
      final ghost = ghostLineRect(tester, 'title');
      expect(
        _sameRect(ghost, old),
        isTrue,
        reason: 'the ghost paints $ghost, the form stood in $old',
      );
      expect(
        ghostLineCut(tester, 'title'),
        isFalse,
        reason: 'the whole form, not the cut one',
      );
      expect(paintedSize(tester, ghostLine('title'), 16), 16);
    });

    testWidgets('the OS text-size route: a subtitle ghost keeps its old size', (
      tester,
    ) async {
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      const shape = FitShape(
        'scaling subtitle',
        title: 'Logs',
        subtitle: 'Streaming from the deploy server in eu-west',
      );
      await showOs(tester, shape, width: 393, scale: 1);
      final old = liveLineRect(tester, 'subtitle');
      expect(liveCut(tester, 'subtitle'), isFalse, reason: 'whole at 1x');
      await osScale(tester, shape, width: 393, scale: 2);
      expect(liveCut(tester, 'subtitle'), isTrue, reason: 'cut at 2x');
      expect(ghostLine('subtitle'), findsOneWidget);
      final ghost = ghostLineRect(tester, 'subtitle');
      expect(
        _sameRect(ghost, old),
        isTrue,
        reason: 'the ghost paints $ghost, the form stood in $old',
      );
      expect(
        ghostLineCut(tester, 'subtitle'),
        isFalse,
        reason: 'the whole form, not the cut one',
      );
      expect(paintedSize(tester, ghostLine('subtitle'), 12), 12);
    });

    testWidgets('the OS route: a folded action ghost keeps its size', (
      tester,
    ) async {
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final shape = FitShape(
        'scaling labels',
        drawer: true,
        title: 'Library',
        actions: [textItem('Share link')],
        cta: textItem('Save'),
      );
      await showOs(tester, shape, width: 393, scale: 1);
      final old = drawnItems(tester)
          .singleWhere((i) => i.kind == FitKind.action);
      expect(old.labelled, isTrue, reason: 'the fixture: a labelled action');
      await osScale(tester, shape, width: 393, scale: 2);
      final ghost = drawnItems(tester)
          .singleWhere((i) => i.kind == FitKind.action);
      expect(ghost.name, 'Share link', reason: 'the fixture: it folded');
      expect(
        _sameRect(ghost.box, old.box),
        isTrue,
        reason: 'the ghost paints ${ghost.box}, it stood in ${old.box}',
      );
      expect(paintedSize(tester, ghost.finder, 14), 14);
    });

    testWidgets('the OS text-size route: a folded CTA ghost keeps its size', (
      tester,
    ) async {
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final shape = FitShape(
        'scaling cta',
        drawer: true,
        title: 'Inbox',
        cta: textItem('Save every change'),
      );
      await showOs(tester, shape, width: 393, scale: 1);
      final old = drawnItems(tester).singleWhere((i) => i.kind == FitKind.cta);
      await osScale(tester, shape, width: 393, scale: 2);
      final ghost = drawnItems(tester)
          .singleWhere((i) => i.kind == FitKind.cta);
      expect(
        _sameRect(ghost.box, old.box),
        isTrue,
        reason: 'the ghost paints ${ghost.box}, it stood in ${old.box}',
      );
      expect(paintedSize(tester, ghost.finder, 14), 14);
    });

    testWidgets('the OS text-size route: the back label ghost keeps its size', (
      tester,
    ) async {
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final shape = FitShape(
        'back swap',
        back: true,
        title: 'Deploys',
        actions: [_search, iconItem('Alerts', CloudyIcons.bell)],
      );
      await showOs(tester, shape, width: 320, scale: 1);
      final old = drawnItems(tester).singleWhere((i) => i.kind == FitKind.back);
      expect(old.labelled, isTrue, reason: 'the fixture: labelled at 1x');
      await osScale(tester, shape, width: 320, scale: 2);
      final forms = drawnItems(tester)
          .where((i) => i.kind == FitKind.back)
          .toList();
      expect(forms, hasLength(2), reason: 'both forms draw mid-swap');
      final ghost = forms.singleWhere((i) => i.labelled);
      expect(
        _sameRect(ghost.box, old.box),
        isTrue,
        reason: 'the ghost paints ${ghost.box}, it stood in ${old.box}',
      );
      expect(paintedSize(tester, ghost.finder, 14), 14);
    });

    testWidgets('the OS text-size route: the More ghost keeps its old place', (
      tester,
    ) async {
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final shape = FitShape(
        'more leaving',
        drawer: true,
        title: 'Workspace settings',
        actions: [
          _search,
          iconItem('Alerts', CloudyIcons.bell),
          iconItem('Files', CloudyIcons.folder),
        ],
      );
      await showOs(tester, shape, width: 470, scale: 2);
      expect(overflowButton, findsOneWidget, reason: 'the fixture: it folds');
      final old = drawnItems(tester)
          .singleWhere((i) => i.kind == FitKind.overflow);
      await osScale(tester, shape, width: 470, scale: 1);
      expect(
        [
          for (final i in drawnItems(tester))
            if (i.kind == FitKind.action) i.name,
        ],
        ['Search', 'Alerts', 'Files'],
        reason: 'the plan unfolds at 1x',
      );
      final ghost = drawnItems(tester)
          .singleWhere((i) => i.kind == FitKind.overflow);
      expect(
        _sameRect(ghost.box, old.box),
        isTrue,
        reason: 'the ghost paints ${ghost.box}, it stood in ${old.box}',
      );
    });

    testWidgets('the OS text-size route: an action removed as the size moves '
        'keeps its old size', (tester) async {
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      var actions = [
        textItem('Share link'),
        _search,
        iconItem('Files', CloudyIcons.folder),
      ];
      final taps = <String>[];
      late StateSetter set;
      // The page with the OS's own scale, rebuilt on demand so the platform's
      // setting and the bar's list move in one frame.
      Widget page() => barApp(
        StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return Directionality(
              textDirection: TextDirection.ltr,
              child: fitPage(
                FitShape(
                  'removal and scale',
                  drawer: true,
                  title: 'Library',
                  actions: actions,
                ),
                taps,
              ),
            );
          },
        ),
        platform: TargetPlatform.macOS,
        scaler: null,
      );
      tester.platformDispatcher.textScaleFactorTestValue = 1;
      sizeWindow(tester, width: 393);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(page());
      await tester.pumpAndSettle();
      final drawn = drawnItems(tester);
      final old = drawn.singleWhere(
        (i) => i.kind == FitKind.action && i.name == 'Share link',
      );
      expect(old.labelled, isTrue, reason: 'the fixture: a labelled action');
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      set(() => actions = [_search, iconItem('Files', CloudyIcons.folder)]);
      await tester.pumpWidget(page());
      await tester.pump();
      final ghosts = drawnItems(tester)
          .where((i) => i.kind == FitKind.action && i.name == 'Share link')
          .toList();
      expect(ghosts, hasLength(1), reason: 'the removed action fades out');
      expect(
        _sameRect(ghosts.single.box, old.box),
        isTrue,
        reason: 'it fades at ${ghosts.single.box}, it stood in ${old.box}',
      );
      expect(
        paintedSize(tester, ghosts.single.finder, 14),
        14,
        reason: 'the size it was painted at, not the new one',
      );
    });

    testWidgets('an override: the subtitle ghost keeps its old size', (
      tester,
    ) async {
      const shape = FitShape(
        'scaling subtitle',
        title: 'Logs',
        subtitle: 'Streaming from the deploy server in eu-west',
      );
      await _pump(tester, shape, width: 393);
      final old = liveLineRect(tester, 'subtitle');
      await tester.pumpWidget(
        _app(
          shape,
          <String>[],
          2,
          TargetPlatform.macOS,
          TextDirection.ltr,
          false,
        ),
      );
      await tester.pump();
      expect(ghostLine('subtitle'), findsOneWidget);
      final ghost = ghostLineRect(tester, 'subtitle');
      expect(
        _sameRect(ghost, old),
        isTrue,
        reason: 'the ghost paints $ghost, the form stood in $old',
      );
      expect(paintedSize(tester, ghostLine('subtitle'), 12), 12);
    });

    testWidgets('a MediaQuery override: the folded CTA ghost keeps its size', (
      tester,
    ) async {
      final shape = FitShape(
        'scaling cta',
        drawer: true,
        title: 'Inbox',
        cta: textItem('Save every change'),
      );
      await _pump(tester, shape, width: 393);
      final old = drawnItems(tester).singleWhere((i) => i.kind == FitKind.cta);
      await tester.pumpWidget(
        _app(
          shape,
          <String>[],
          2,
          TargetPlatform.macOS,
          TextDirection.ltr,
          false,
        ),
      );
      await tester.pump();
      final ghost = drawnItems(tester)
          .singleWhere((i) => i.kind == FitKind.cta);
      expect(
        _sameRect(ghost.box, old.box),
        isTrue,
        reason: 'the ghost paints ${ghost.box}, it stood in ${old.box}',
      );
      expect(paintedSize(tester, ghost.finder, 14), 14);
    });

    testWidgets('a MediaQuery override: the back label ghost keeps its size', (
      tester,
    ) async {
      final shape = FitShape(
        'back swap',
        back: true,
        title: 'Deploys',
        actions: [_search, iconItem('Alerts', CloudyIcons.bell)],
      );
      await _pump(tester, shape, platform: TargetPlatform.macOS);
      final old = drawnItems(tester).singleWhere((i) => i.kind == FitKind.back);
      await tester.pumpWidget(
        _app(
          shape,
          <String>[],
          2,
          TargetPlatform.macOS,
          TextDirection.ltr,
          false,
        ),
      );
      await tester.pump();
      final forms = drawnItems(tester)
          .where((i) => i.kind == FitKind.back)
          .toList();
      expect(forms, hasLength(2), reason: 'both forms draw mid-swap');
      final ghost = forms.singleWhere((i) => i.labelled);
      expect(
        _sameRect(ghost.box, old.box),
        isTrue,
        reason: 'the ghost paints ${ghost.box}, it stood in ${old.box}',
      );
      expect(paintedSize(tester, ghost.finder, 14), 14);
    });

    testWidgets('a MediaQuery override: the More ghost keeps its old place', (
      tester,
    ) async {
      final shape = FitShape(
        'more leaving',
        drawer: true,
        title: 'Workspace settings',
        actions: [
          _search,
          iconItem('Alerts', CloudyIcons.bell),
          iconItem('Files', CloudyIcons.folder),
        ],
      );
      await _pump(
        tester,
        shape,
        width: 470,
        scale: 2,
        platform: TargetPlatform.macOS,
      );
      expect(overflowButton, findsOneWidget, reason: 'the fixture: it folds');
      final old = drawnItems(tester)
          .singleWhere((i) => i.kind == FitKind.overflow);
      await tester.pumpWidget(
        _app(
          shape,
          <String>[],
          1,
          TargetPlatform.macOS,
          TextDirection.ltr,
          false,
        ),
      );
      await tester.pump();
      expect(
        [
          for (final i in drawnItems(tester))
            if (i.kind == FitKind.action) i.name,
        ],
        ['Search', 'Alerts', 'Files'],
        reason: 'the plan unfolds at 1x',
      );
      final ghost = drawnItems(tester)
          .singleWhere((i) => i.kind == FitKind.overflow);
      expect(
        _sameRect(ghost.box, old.box),
        isTrue,
        reason: 'the ghost paints ${ghost.box}, it stood in ${old.box}',
      );
    });

    testWidgets('a folded action disabled mid-fade keeps the form it left', (
      tester,
    ) async {
      var actions = _six;
      final taps = <String>[];
      late StateSetter set;
      sizeWindow(tester, width: 393);
      await tester.pumpWidget(
        barApp(
          StatefulBuilder(
            builder: (context, setState) {
              set = setState;
              return fitPage(
                FitShape(
                  'disabling',
                  drawer: true,
                  title: 'Inbox',
                  actions: actions,
                ),
                taps,
              );
            },
          ),
          platform: TargetPlatform.macOS,
        ),
      );
      await tester.pumpAndSettle();
      sizeWindow(tester, width: 320);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      final ghost = drawnItems(tester)
          .lastWhere((i) => i.kind == FitKind.action);
      expect(ghost.name, 'Delete', reason: 'the fixture: it is folding');
      expect(
        tester.widget<CloudyButton>(ghost.finder).onPressed,
        isNotNull,
        reason: 'the fixture: it was enabled',
      );
      // The list disables it while its ghost fades: the same label and icon,
      // so no room moves and no step runs.
      set(
        () => actions = [
          ..._six.take(5),
          (label: 'Delete', icon: CloudyIcons.trash, enabled: false),
        ],
      );
      await tester.pump();
      final still = drawnItems(tester)
          .lastWhere((i) => i.kind == FitKind.action);
      expect(still.name, 'Delete', reason: 'the ghost still fades');
      expect(
        tester.widget<CloudyButton>(still.finder).onPressed,
        isNotNull,
        reason: 'it paints the item it left, never the live one',
      );
      await tester.pumpAndSettle();
    });

    for (final which in ['title', 'subtitle']) {
      for (final way in ['whole to cut', 'cut to whole']) {
        final short = which == 'title' ? 'Notes' : 'Last: none';
        final long = which == 'title'
            ? 'Release notes for v42 and every fix after it'
            : 'Last: Archived the release notes for v42 and the fixes after';
        final from = way == 'whole to cut' ? short : long;
        final to = way == 'whole to cut' ? long : short;
        testWidgets('a $which string change ($way) fades the old string out', (
          tester,
        ) async {
          FitShape shapeWith(String text) => which == 'title'
              ? FitShape('string title', title: text)
              : FitShape('string subtitle', title: 'Logs', subtitle: text);
          await _pump(tester, shapeWith(from));
          final old = liveLineRect(tester, which);
          final wasCut = liveCut(tester, which);
          await tester.pumpWidget(
            _app(
              shapeWith(to),
              <String>[],
              1,
              TargetPlatform.macOS,
              TextDirection.ltr,
              false,
            ),
          );
          await tester.pump();
          expect(
            liveCut(tester, which),
            isNot(wasCut),
            reason: 'the fixture: the form flips',
          );
          final ghost = ghostLine(which);
          expect(ghost, findsOneWidget);
          expect(
            find.descendant(of: ghost, matching: find.text(from)),
            findsOneWidget,
            reason: 'the ghost paints the old string',
          );
          expect(
            find.descendant(of: ghost, matching: find.text(to)),
            findsNothing,
            reason: 'never the new one',
          );
          expect(ghostLineCut(tester, which), wasCut);
          final rect = ghostLineRect(tester, which);
          expect(
            _sameRect(rect, old),
            isTrue,
            reason: 'the ghost paints $rect, the form stood in $old',
          );
          await tester.pumpAndSettle();
          expect(ghost, findsNothing, reason: 'gone at the end');
        });
      }
    }
  });

  group('11: a ghost is keyed by its item, never by its place in the list', () {
    final actions = [
      iconItem('Search', CloudyIcons.search),
      iconItem('Alerts', CloudyIcons.bell),
      iconItem('Files', CloudyIcons.folder),
    ];

    for (final (name, remove) in [('first', 0), ('middle', 1), ('last', 2)]) {
      testWidgets('removing the $name action fades that action, once', (
        tester,
      ) async {
        var shown = actions;
        late StateSetter set;
        final taps = <String>[];
        sizeWindow(tester, width: 393);
        await tester.pumpWidget(
          barApp(
            StatefulBuilder(
              builder: (context, setState) {
                set = setState;
                return fitPage(
                  FitShape(
                    'changing actions',
                    drawer: true,
                    title: 'Inbox',
                    actions: shown,
                  ),
                  taps,
                );
              },
            ),
            platform: TargetPlatform.android,
          ),
        );
        await tester.pumpAndSettle();
        final before = {
          for (final i in drawnItems(tester))
            if (i.kind == FitKind.action) i.name: i.box,
        };
        expect(before.keys, hasLength(3), reason: 'the fixture: all show');
        final gone = actions[remove].label;
        set(
          () => shown = [
            for (var i = 0; i < actions.length; i++)
              if (i != remove) actions[i],
          ],
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 16));
        final items = drawnItems(tester);
        final ghosts = items
            .where((i) => i.kind == FitKind.action && i.name == gone)
            .toList();
        expect(ghosts, hasLength(1), reason: 'the removed action fades out');
        expect(
          _sameRect(ghosts.single.box, before[gone]!),
          isTrue,
          reason:
              'it fades at ${ghosts.single.box}, it stood in ${before[gone]}',
        );
        expect(
          _opacity(tester, ghosts.single.finder),
          inExclusiveRange(0, 1),
          reason: 'mid-fade',
        );
        for (final label in before.keys.where((l) => l != gone)) {
          expect(
            items.where((i) => i.kind == FitKind.action && i.name == label),
            hasLength(1),
            reason: '$label paints once',
          );
        }
        await tester.pumpAndSettle();
        expect(
          drawnItems(tester)
              .where((i) => i.kind == FitKind.action && i.name == gone),
          isEmpty,
          reason: 'and its own fade ends it',
        );
      });
    }
  });

  group('13: a fold step that frees no room is skipped', () {
    const subtitle = 'Streaming from the deploy server in eu-west';

    testWidgets('a lone icon action stays a direct control and the line cuts', (
      tester,
    ) async {
      final shape = FitShape(
        'lone icon',
        drawer: true,
        title: 'Logs',
        subtitle: subtitle,
        actions: [_search],
      );
      await _pump(tester, shape, scale: 3);
      final items = drawnItems(tester);
      expect(
        [
          for (final i in items)
            if (i.kind == FitKind.action) i.name,
        ],
        ['Search'],
        reason: 'the action stays a direct control',
      );
      expect(
        items.where((i) => i.kind == FitKind.overflow),
        isEmpty,
        reason: 'no fold for a step that frees no room',
      );
      expect(
        drawnCut(tester, subtitle),
        isTrue,
        reason: 'the line cuts as it would',
      );
    });

    testWidgets('a labelled action that frees room still folds', (
      tester,
    ) async {
      final shape = FitShape(
        'lone label',
        drawer: true,
        title: 'Logs',
        subtitle: subtitle,
        actions: [textItem('Share link')],
      );
      await _pump(tester, shape, scale: 3);
      final items = drawnItems(tester);
      expect(items.where((i) => i.kind == FitKind.action), isEmpty);
      expect(items.where((i) => i.kind == FitKind.overflow), hasLength(1));
    });
  });
}
