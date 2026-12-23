// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// On a CloudyScaffold tab-bar page the toasts keep the bar clearance the
// first hold opened with — no move while a surface's scrim fades them out,
// every frame of the fade back in at their rest place above the bar, and a
// clearance change owed while held gliding after the fade-in ends, never
// during it; a toast that joins while held fades in at its rest place above
// the bar seen then. A hold counts only while its surface is on screen: a
// sheet or a palette left open on an offstage tab, covered or not, holds
// nothing — on the tab the user sees, toasts show, take taps and run their
// lives, and each flip fades them on the tint's clock, their lives waiting
// while the surface's tab is seen again — and a surface leaving off screen
// makes no toast wait for its exit.
import 'dart:async';
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/bar_item.dart' show cloudyBarGlyphs;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/bar_samples.dart';
import 'helpers/glass_native.dart';
import 'helpers/spring_oracle.dart';
import 'helpers/toast_hold.dart';

/// `tallWindow`'s window height.
const double _height = 1000;

/// The toast's rest bottom with no bar: 24 above the window's bottom.
double get _floorBottom => _height - CloudySpace.s6;

/// The film reads the toast at the share of the scrim not up.
double _underTop(int frame, Shot shot) => 1 - shot.top;

/// The tint's share a film frame in, counting the flip's own frame before
/// the film.
double _tintShare(int frame) => webStandard.transform(
  math.min(
    1,
    (frame + 1) * holdFrame.inMilliseconds / CloudyMotion.tint.inMilliseconds,
  ),
);

/// The toast's painted bottom: the lift's shift is a paint offset, which
/// `getRect` follows.
double _toastBottom(WidgetTester tester) => tester.getRect(toastOf('T')).bottom;

double _barTop(WidgetTester tester) =>
    tester.getRect(find.byType(CloudyTabBar)).top;

/// The toast's rest bottom on a tab-bar page: 24 above the bar's top edge.
double _restBottom(WidgetTester tester) => _barTop(tester) - CloudySpace.s6;

/// A tab-bar page recording its body's context; [bar] off removes its bar.
class _BarPage {
  BuildContext? context;
  final ValueNotifier<bool> bar = ValueNotifier(true);

  Widget build() => ValueListenableBuilder(
    valueListenable: bar,
    builder: (context, shown, _) => CloudyScaffold(
      tabBar: shown
          ? CloudyTabBar(items: tabItems, selectedIndex: 0, onSelected: (_) {})
          : null,
      body: Builder(
        builder: (context) {
          this.context = context;
          return const SizedBox.expand(key: ValueKey('page'));
        },
      ),
    ),
  );
}

/// Two tabs, each its own navigator, the strip outside them: tab A carries
/// the tab-bar page ([bar]) or a bare one, tab B none. The navigators sit in
/// an `IndexedStack`, so the tab left behind is an offstage subtree. The
/// pages' contexts and the shell's own switch are the test's handles;
/// [select] and [openPalette] are set once the shell builds.
class _Tabs {
  new({this.bar = true, this.goRouter = false, this.palette = false});

  /// Whether tab A's page carries a tab bar.
  final bool bar;

  /// Whether each tab sits in an `Offstage` and a `TickerMode` that only the
  /// shown tab enables, as go_router's indexed-stack shell builds a branch:
  /// a hidden tab's clocks stand still.
  final bool goRouter;

  /// Whether tab A's page holds a command palette, its open state the
  /// shell's.
  final bool palette;

  BuildContext? aContext;
  BuildContext? bContext;
  void Function(int tab)? select;
  void Function({required bool open})? openPalette;

  /// Whether tab A's palette is open now.
  bool paletteOpen = false;

  Widget toShell() => _TabsShell(this);
}

class _TabsShell extends StatefulWidget {
  /// Constructs the shell on [tabs].
  // ignore: unnecessary_type_name_in_constructor
  const _TabsShell(this.tabs);

  final _Tabs tabs;

  @override
  State<_TabsShell> createState() => _TabsShellState();
}

class _TabsShellState extends State<_TabsShell> {
  int index = 0;

  void _select(int tab) => setState(() => index = tab);

  void _openPalette({required bool open}) =>
      setState(() => widget.tabs.paletteOpen = open);

  Widget _branch(int tab, Widget child) => widget.tabs.goRouter
      ? Offstage(
          offstage: tab != index,
          child: TickerMode(enabled: tab == index, child: child),
        )
      : child;

  Widget _pageA(BuildContext context) {
    final tabs = widget.tabs;
    Widget body = Builder(
      builder: (context) {
        tabs.aContext = context;
        return const SizedBox.expand(key: ValueKey('page'));
      },
    );
    if (tabs.palette) {
      body = Stack(
        children: [
          body,
          CloudyCommandPalette(
            open: tabs.paletteOpen,
            onOpenChanged: (open) => _openPalette(open: open),
            query: '',
            onQueryChanged: (_) {},
            groups: [
              CloudyPaletteGroup('Go', [
                CloudyPaletteItem(label: 'Row 0', onPressed: () {}),
              ]),
            ],
          ),
        ],
      );
    }
    if (!tabs.bar) {
      return ColoredBox(
        color: CloudyTokens.of(context).palette.bg,
        child: body,
      );
    }
    return CloudyScaffold(
      tabBar: CloudyTabBar(
        items: tabItems,
        selectedIndex: 0,
        onSelected: (_) {},
      ),
      body: body,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    widget.tabs
      ..select = _select
      ..openPalette = _openPalette;
    return Column(
      children: [
        Expanded(
          child: IndexedStack(
            index: index,
            children: [
              _branch(
                0,
                Navigator(
                  onGenerateRoute: (settings) => PageRouteBuilder<void>(
                    pageBuilder: (context, _, _) => _pageA(context),
                  ),
                ),
              ),
              _branch(
                1,
                Navigator(
                  onGenerateRoute: (settings) => PageRouteBuilder<void>(
                    pageBuilder: (context, _, _) => ColoredBox(
                      color: p.surface2,
                      child: Builder(
                        builder: (context) {
                          widget.tabs.bContext = context;
                          return const SizedBox.expand();
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Row(
          key: const ValueKey('tabs'),
          children: [
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => index = 0),
                child: const Text('Tab A', style: CloudyType.base),
              ),
            ),
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => index = 1),
                child: const Text('Tab B', style: CloudyType.base),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Runs [script] in a fresh [app] with no toast, then again with 'T' at rest
/// before it starts; returns both runs' films, the toast's spots and its
/// colours there at rest.
Future<(List<List<Shot>>, List<List<Shot>>, List<Offset>, List<Color>)> _both(
  WidgetTester tester,
  Widget app,
  Future<List<List<Shot>>> Function({required bool held}) script,
) async {
  await mountApp(tester, app: app);
  final bare = await script(held: false);
  await mountApp(tester, app: app);
  showToast(tester, 'T');
  await tester.pumpAndSettle();
  final spots = toastSpots(tester, 'T');
  final shot = await captureFrame(tester);
  final rest = [for (final spot in spots) colorAt(shot, spot)];
  final held = await script(held: true);
  return (bare, held, spots, rest);
}

/// A tab switch as the user makes it, then the flip's own frame, where the
/// tint's fade starts.
Future<void> switchTab(WidgetTester tester, String tab) async {
  await tester.tap(find.text(tab));
  await tester.pump();
}

/// Expects some frame of [film] to show the toast part faded: the fade
/// played over frames, not in one.
void _expectMidFade(List<Shot> film, double Function(int, Shot) opacity) {
  final mids = [
    for (var f = 0; f < film.length; f++)
      if (opacity(f, film[f]) case final o when o > 0.05 && o < 0.95) o,
  ];
  expect(mids.length, greaterThan(2), reason: 'no frames mid-fade');
}

/// How far [actual] sits from [under] toward [ink], on the channel where
/// those two differ most: the share of a toast painted at that spot.
double _shareAt(Color actual, Color under, Color ink) {
  int level(double channel) => (channel * 255).round();
  final channels = [
    (level(actual.r), level(under.r), level(ink.r)),
    (level(actual.g), level(under.g), level(ink.g)),
    (level(actual.b), level(under.b), level(ink.b)),
  ]..sort((x, y) => (y.$3 - y.$2).abs().compareTo((x.$3 - x.$2).abs()));
  final (a, u, i) = channels.first;
  return (a - u) / (i - u);
}

/// Films the close of a hold on a tab-bar page twice, with no toast and with
/// 'T' up before the hold: [hold] opens the surfaces and changes what it
/// changes while they hold, [close] starts the change that ends the hold.
/// Returns the toast's bottom per film frame, its share there at its title
/// glyph's rest spot over what the bare film reads, and its rest bottom
/// before the hold.
Future<(List<double>, List<double>, double)> _closeFilm(
  WidgetTester tester, {
  required Widget Function() app,
  required Future<void> Function() hold,
  required Future<void> Function() close,
  int frames = 60,
}) async {
  await mountApp(tester, app: app());
  await hold();
  await close();
  final bare = await shoot(tester, frames);
  await tester.pumpAndSettle();

  await mountApp(tester, app: app());
  showToast(tester, 'T');
  await tester.pumpAndSettle();
  final rest = _toastBottom(tester);
  final spot = toastSpots(tester, 'T')[1];
  final ink = await pixelAt(tester, spot);
  await hold();
  await close();
  final bottoms = <double>[];
  final held = await shoot(
    tester,
    frames,
    check: (f, _) => bottoms.add(_toastBottom(tester)),
  );
  final shares = [
    for (var f = 0; f < frames; f++)
      _shareAt(colorAt(held[f].image, spot), colorAt(bare[f].image, spot), ink),
  ];
  await tester.pumpAndSettle();
  return (bottoms, shares, rest);
}

/// Expects the toast to hold [rest] while it fades in over frames, then,
/// only once the fade-in has ended, to glide toward the floor in steps of a
/// third of the travel or less.
void _expectFadeThenGlide(
  List<double> bottoms,
  List<double> shares,
  double rest,
) {
  final moved = bottoms.indexWhere((bottom) => (bottom - rest).abs() > 0.01);
  expect(moved, greaterThan(0), reason: 'no glide after the fade: $bottoms');
  final fade = shares.sublist(0, moved);
  expect(
    fade.where((share) => share > 0.05 && share < 0.95),
    isNotEmpty,
    reason: 'the fade-in played over frames: $fade',
  );
  expect(
    fade.last,
    greaterThan(0.97),
    reason: 'the glide started before the fade-in ended: $fade',
  );
  final travel = _floorBottom - rest;
  for (var f = moved; f < bottoms.length; f++) {
    expect(
      (bottoms[f] - bottoms[f - 1]).abs(),
      lessThanOrEqualTo(travel / 3),
      reason: 'frame $f: ${bottoms.sublist(moved - 1)}',
    );
  }
}

void main() {
  setUp(resetLeft);
  tearDown(CloudyGlassSupport.debugReset);
  setUp(() => EditableText.debugDeterministicCursor = true);
  tearDown(() => EditableText.debugDeterministicCursor = false);

  for (final surface in [HoldSurface.modal, HoldSurface.sheet]) {
    testWidgets('${surface.name} on the root, Android: on a tab-bar page '
        'the toast keeps its bar clearance through the hold — no move on the '
        'open, every frame of the fade back in at its rest place above the '
        'bar', (tester) async {
      tallWindow(tester);
      final page = _BarPage();
      var openBottoms = <double>[];
      var closeBottoms = <double>[];
      Future<List<List<Shot>>> script({required bool held}) async {
        openBottoms = [];
        closeBottoms = [];
        unawaited(openSurface(tester, surface));
        final open = await shoot(
          tester,
          24,
          check: (f, _) {
            if (held) openBottoms.add(_toastBottom(tester));
          },
        );
        await tester.pumpAndSettle();
        startClose(tester, surface);
        final close = await shoot(
          tester,
          24,
          check: (f, _) {
            if (held) closeBottoms.add(_toastBottom(tester));
          },
        );
        await tester.pumpAndSettle();
        return [open, close];
      }

      final (bare, held, spots, rest) = await _both(
        tester,
        holdApp(platform: TargetPlatform.android, home: page.build()),
        script,
      );
      final restBottom = _restBottom(tester);
      expect(
        restBottom,
        greaterThan(_floorBottom - 100),
        reason: 'the toast rests above the bar',
      );
      expectFade(held[0], bare[0], spots, rest, _underTop, 'open');
      for (var f = 0; f < openBottoms.length; f++) {
        expect(openBottoms[f], restBottom, reason: 'open frame $f moved');
      }
      expectFade(held[1], bare[1], spots, rest, _underTop, 'close');
      for (var f = 0; f < closeBottoms.length; f++) {
        expect(closeBottoms[f], restBottom, reason: 'close frame $f moved');
      }
      expect(_toastBottom(tester), restBottom);
      await drain(tester);
      expect(left, {'T': 1});
    });
  }

  testWidgets('modal on the root, iOS drawn bar: the same clearance '
      'through the hold', (tester) async {
    CloudyGlassSupport.debugOverride(available: false);
    tallWindow(tester);
    final page = _BarPage();
    var openBottoms = <double>[];
    var closeBottoms = <double>[];
    Future<List<List<Shot>>> script({required bool held}) async {
      openBottoms = [];
      closeBottoms = [];
      unawaited(openSurface(tester, HoldSurface.modal));
      final open = await shoot(
        tester,
        24,
        check: (f, _) {
          if (held) openBottoms.add(_toastBottom(tester));
        },
      );
      await tester.pumpAndSettle();
      startClose(tester, HoldSurface.modal);
      final close = await shoot(
        tester,
        24,
        check: (f, _) {
          if (held) closeBottoms.add(_toastBottom(tester));
        },
      );
      await tester.pumpAndSettle();
      return [open, close];
    }

    final (bare, held, spots, rest) = await _both(
      tester,
      holdApp(platform: TargetPlatform.iOS, home: page.build()),
      script,
    );
    final restBottom = _restBottom(tester);
    expectFade(held[0], bare[0], spots, rest, _underTop, 'open');
    for (var f = 0; f < openBottoms.length; f++) {
      expect(openBottoms[f], restBottom, reason: 'open frame $f moved');
    }
    expectFade(held[1], bare[1], spots, rest, _underTop, 'close');
    for (var f = 0; f < closeBottoms.length; f++) {
      expect(closeBottoms[f], restBottom, reason: 'close frame $f moved');
    }
    expect(_toastBottom(tester), restBottom);
    await drain(tester);
    expect(left, {'T': 1});
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets("modal on the root, iOS 26+ Apple's bar through the glass "
      'fake): the same clearance where the fake reaches the bar', (
    tester,
  ) async {
    GlassNative(tester).install();
    await tester.runAsync(
      () => cloudyBarGlyphs(tabItems.map((item) => item.icon)),
    );
    tallWindow(tester);
    final page = _BarPage();
    var openBottoms = <double>[];
    var closeBottoms = <double>[];
    Future<List<List<Shot>>> script({required bool held}) async {
      openBottoms = [];
      closeBottoms = [];
      unawaited(openSurface(tester, HoldSurface.modal));
      final open = await shoot(
        tester,
        24,
        check: (f, _) {
          if (held) openBottoms.add(_toastBottom(tester));
        },
      );
      await tester.pumpAndSettle();
      startClose(tester, HoldSurface.modal);
      final close = await shoot(
        tester,
        24,
        check: (f, _) {
          if (held) closeBottoms.add(_toastBottom(tester));
        },
      );
      await tester.pumpAndSettle();
      return [open, close];
    }

    final (bare, held, spots, rest) = await _both(
      tester,
      holdApp(platform: TargetPlatform.iOS, home: page.build()),
      script,
    );
    final restBottom = _restBottom(tester);
    expect(
      restBottom,
      greaterThan(_floorBottom - 100),
      reason: "the fake's bar reports its box",
    );
    expectFade(held[0], bare[0], spots, rest, _underTop, 'open');
    for (var f = 0; f < openBottoms.length; f++) {
      expect(openBottoms[f], restBottom, reason: 'open frame $f moved');
    }
    expectFade(held[1], bare[1], spots, rest, _underTop, 'close');
    for (var f = 0; f < closeBottoms.length; f++) {
      expect(closeBottoms[f], restBottom, reason: 'close frame $f moved');
    }
    expect(_toastBottom(tester), restBottom);
    await drain(tester);
    expect(left, {'T': 1});
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('a tab switch while held: the close fades the toast in at '
      'the clearance the hold opened with, above the bar that was, and the '
      'descent plays after the fade-in, never during it', (tester) async {
    tallWindow(tester);
    final tabs = _Tabs();
    var closeBottoms = <double>[];
    var closeTops = <double>[];
    double restBottom = 0;
    Future<List<List<Shot>>> script({required bool held}) async {
      closeBottoms = [];
      closeTops = [];
      if (held) restBottom = _restBottom(tester);
      unawaited(
        showCloudyModal<void>(
          context: tabs.aContext!,
          builder: (context) {
            surfaceContext = context;
            return CloudyModal(
              head: const Text('Delete project?'),
              body: const SizedBox(height: 40),
              actions: [
                CloudyButton(
                  label: 'Done',
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            );
          },
        ),
      );
      await tester.pumpAndSettle();
      // The shell switches its own tab, as an app may under a modal whose
      // barrier covers the strip.
      tabs.select!(1);
      await tester.pump();
      await tester.pumpAndSettle();
      if (held) {
        expect(
          takesTap(tester, 'T'),
          isFalse,
          reason: 'the surface on the root still holds',
        );
      }
      startClose(tester, HoldSurface.modal);
      final close = await shoot(
        tester,
        24,
        check: (f, shot) {
          if (!held) return;
          closeBottoms.add(_toastBottom(tester));
          closeTops.add(shot.top);
        },
      );
      await tester.pumpAndSettle();
      return [close];
    }

    final (bare, held, spots, rest) = await _both(
      tester,
      holdApp(home: tabs.toShell()),
      script,
    );

    // The fade-in runs on the scrim's fade out; the toast stands at the
    // clearance the hold opened with through every frame of it.
    expectFade(
      held[0].sublist(0, 6),
      bare[0].sublist(0, 6),
      spots,
      rest,
      _underTop,
      'close',
    );
    for (var f = 0; f < 6; f++) {
      expect(closeTops[f], greaterThan(0), reason: 'frame $f still fading in');
      expect(closeBottoms[f], restBottom, reason: 'close frame $f moved');
    }
    // The descent plays after: some later frame has left the rest place, its
    // steps over time, never one cut.
    final travel = _floorBottom - restBottom;
    expect(
      closeBottoms.sublist(6).where((bottom) => bottom > restBottom + 1),
      isNotEmpty,
      reason: 'the descent played after the fade-in',
    );
    for (var f = 7; f < closeBottoms.length; f++) {
      expect(
        (closeBottoms[f] - closeBottoms[f - 1]).abs(),
        lessThanOrEqualTo(travel / 3),
        reason: 'frame $f: ${closeBottoms.sublist(6)}',
      );
    }
    expect(_toastBottom(tester), _floorBottom);
    await drain(tester);
    expect(left, {'T': 1});
  });

  testWidgets('a sheet left open on an offstage tab holds nothing: on '
      'the tab the user sees, toasts show, take taps and run their lives; '
      "back on the sheet's tab they fade out on the tint and their lives "
      'wait; to the other tab they fade back in', (tester) async {
    tallWindow(tester);
    final tabs = _Tabs();
    // 'T' rides up a slot once 'New' joins below it, so the fade pins after
    // the join read it at its moved spots.
    var moved = const <Offset>[];
    Future<List<List<Shot>>> script({required bool held}) async {
      // The sheet's own default: the navigator nearest the page, tab A's.
      unawaited(
        showCloudySheet<void>(
          context: tabs.aContext!,
          builder: (context, scroll) {
            surfaceContext = context;
            return ListView(
              controller: scroll,
              children: const [SizedBox(height: 600)],
            );
          },
        ),
      );
      await tester.pumpAndSettle();
      final open = await shoot(tester, 2);
      if (held) {
        expect(
          takesTap(tester, 'T'),
          isFalse,
          reason: 'the sheet holds on its own tab',
        );
      }
      // To tab B: the sheet is offstage and holds nothing; the toast fades
      // in on the tint.
      await switchTab(tester, 'Tab B');
      final toB = await shoot(tester, 8);
      if (held) {
        expect(takesTap(tester, 'T'), isTrue, reason: 'on tab B');
        showToastFrom(tabs.bContext!, 'New');
        await tester.pump();
        await tester.pumpAndSettle();
        expect(toastOf('New'), findsOneWidget);
        expect(takesTap(tester, 'New'), isTrue);
        moved = toastSpots(tester, 'T');
      }
      // Back to tab A: the sheet is on screen again; the toasts fade out on
      // the tint and their lives wait.
      await switchTab(tester, 'Tab A');
      final toA = await shoot(tester, 8);
      if (held) expect(takesTap(tester, 'T'), isFalse);
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      if (held) {
        expect(toastOf('T'), findsOneWidget, reason: 'its life waited');
        expect(toastOf('New'), findsOneWidget, reason: 'its life waited');
        expect(takesTap(tester, 'T'), isFalse);
      }
      // To tab B again: the toasts fade back in on the tint.
      await switchTab(tester, 'Tab B');
      final toB2 = await shoot(tester, 8);
      if (held) {
        expect(takesTap(tester, 'T'), isTrue);
        expect(takesTap(tester, 'New'), isTrue);
      }
      Navigator.of(surfaceContext!).pop();
      await tester.pumpAndSettle();
      return [open, toB, toA, toB2];
    }

    final (bare, held, spots, rest) = await _both(
      tester,
      holdApp(home: tabs.toShell()),
      script,
    );
    // The sheet's open on tab A leaves the toast out under its scrim.
    expect(held[0].last.top, 1, reason: 'the sheet never settled');
    // The flips fade on the tint, no scrim moving.
    expect(
      held[1].every((shot) => shot.shares.isEmpty),
      isTrue,
      reason: 'no scrim on tab B',
    );
    double tintIn(int f, Shot shot) => _tintShare(f);
    double tintOut(int f, Shot shot) => 1 - _tintShare(f);
    expectFade(held[1], bare[1], spots, rest, tintIn, 'to tab B');
    _expectMidFade(held[1], tintIn);
    expect(moved, isNotEmpty, reason: 'the moved spots were taken');
    expectFade(held[2], bare[2], moved, rest, tintOut, 'to tab A');
    _expectMidFade(held[2], tintOut);
    expectFade(held[3], bare[3], moved, rest, tintIn, 'to tab B again');
    // Their lives ran out on tab B.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(left, {'T': 1, 'New': 1});
  });

  for (final surface in [HoldSurface.modal, HoldSurface.sheet]) {
    for (final ios in [false, true]) {
      final bar = ios ? 'iOS drawn bar' : 'Android';
      final platform = ios ? TargetPlatform.iOS : TargetPlatform.android;
      testWidgets('a toast shown while the ${surface.name} is up on a tab-bar '
          'page with no toast up ($bar): every frame of its fade-in sits at '
          'its rest place above the bar, and no glide follows', (tester) async {
        if (ios) CloudyGlassSupport.debugOverride(available: false);
        tallWindow(tester);
        final page = _BarPage();
        final bottoms = <double>[];
        Future<List<Shot>> run({required bool held}) async {
          await mountApp(
            tester,
            app: holdApp(platform: platform, home: page.build()),
          );
          unawaited(openSurface(tester, surface));
          await tester.pumpAndSettle();
          if (held) showToast(tester, 'T');
          await tester.pumpAndSettle();
          startClose(tester, surface);
          final film = await shoot(
            tester,
            30,
            check: (f, _) {
              if (held) bottoms.add(_toastBottom(tester));
            },
          );
          await tester.pumpAndSettle();
          return film;
        }

        final bare = await run(held: false);
        final held = await run(held: true);
        final restBottom = _restBottom(tester);
        expect(
          restBottom,
          lessThan(_floorBottom - 30),
          reason: 'the toast rests above the bar',
        );
        for (var f = 0; f < bottoms.length; f++) {
          expect(bottoms[f], restBottom, reason: 'frame $f: $bottoms');
        }
        expect(_toastBottom(tester), restBottom);
        final spots = toastSpots(tester, 'T');
        final shot = await captureFrame(tester);
        final rest = [for (final spot in spots) colorAt(shot, spot)];
        expectFade(held, bare, spots, rest, _underTop, 'close');
        await drain(tester);
        expect(left, {'T': 1});
      }, variant: TargetPlatformVariant.only(platform));
    }
  }

  testWidgets('the bar removed while a modal holds the toasts: the close '
      'fades the toast in at the clearance the hold opened with, then it '
      'glides down to the floor', (tester) async {
    tallWindow(tester);
    final page = _BarPage();
    final (bottoms, shares, rest) = await _closeFilm(
      tester,
      app: () {
        page.bar.value = true;
        return holdApp(platform: TargetPlatform.android, home: page.build());
      },
      hold: () async {
        unawaited(openSurface(tester, HoldSurface.modal));
        await tester.pumpAndSettle();
        page.bar.value = false;
        await tester.pumpAndSettle();
      },
      close: () async => startClose(tester, HoldSurface.modal),
    );
    expect(rest, lessThan(_floorBottom - 30), reason: 'it rested above a bar');
    _expectFadeThenGlide(bottoms, shares, rest);
    expect(_toastBottom(tester), _floorBottom);
    await drain(tester);
    expect(left, {'T': 1});
  });

  testWidgets('a modal action closing it and pushing a page with no bar: the '
      'toast fades in at the clearance the hold opened with, then glides '
      'down to the floor', (tester) async {
    tallWindow(tester);
    final page = _BarPage();
    final (bottoms, shares, rest) = await _closeFilm(
      tester,
      app: () => holdApp(platform: TargetPlatform.android, home: page.build()),
      hold: () async {
        unawaited(
          showCloudyModal<void>(
            context: pageOf(tester),
            builder: (context) => CloudyModal(
              body: const SizedBox(height: 40),
              actions: [
                CloudyButton(
                  label: 'Go',
                  onPressed: () {
                    Navigator.of(context)
                      ..pop()
                      ..push(coverRoute());
                  },
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
      },
      close: () => tester.tap(find.text('Go')),
    );
    _expectFadeThenGlide(bottoms, shares, rest);
    expect(_toastBottom(tester), _floorBottom);
    await drain(tester);
    expect(left, {'T': 1});
  });

  testWidgets('a page with no bar pushed over the modal, the modal removed '
      'under it: the toast fades in at the clearance the hold opened with, '
      'then glides down to the floor', (tester) async {
    tallWindow(tester);
    final page = _BarPage();
    late NavigatorState navigator;
    late Route<Object?> modal;
    final (bottoms, shares, rest) = await _closeFilm(
      tester,
      app: () => holdApp(platform: TargetPlatform.android, home: page.build()),
      hold: () async {
        unawaited(openSurface(tester, HoldSurface.modal));
        await tester.pumpAndSettle();
        navigator = Navigator.of(surfaceContext!);
        modal = ModalRoute.of(surfaceContext!)!;
        await tester.tap(find.text('Root'));
        await tester.pumpAndSettle();
      },
      // The film starts on the frame after the removal's own.
      close: () async {
        navigator.removeRoute(modal);
        await tester.pump();
      },
    );
    _expectFadeThenGlide(bottoms, shares, rest);
    expect(_toastBottom(tester), _floorBottom);
    await drain(tester);
    expect(left, {'T': 1});
  });

  for (final palette in [false, true]) {
    final what = palette
        ? 'a command palette open on tab A'
        : 'a sheet on tab A covered by a page on its own navigator';
    testWidgets('$what holds nothing while the user is on tab B: the toasts '
        'fade in on the tint, take taps and run their lives, and a new one '
        'joins and shows; back on tab A they fade out and wait', (
      tester,
    ) async {
      tallWindow(tester);
      final tabs = _Tabs(bar: false, palette: palette);
      // 'T' rides up a slot once 'New' joins below it.
      var moved = const <Offset>[];
      Future<List<List<Shot>>> script({required bool held}) async {
        if (palette) {
          tabs.openPalette!(open: true);
        } else {
          // The sheet's own default: the navigator nearest the page, tab A's.
          unawaited(
            openSurface(
              tester,
              HoldSurface.sheet,
              context: tabs.aContext,
              useRootNavigator: false,
            ),
          );
          await tester.pumpAndSettle();
          Navigator.of(surfaceContext!).push(coverRoute());
        }
        await tester.pumpAndSettle();
        if (held) {
          expect(takesTap(tester, 'T'), isFalse, reason: 'held on its own tab');
        }
        // The user taps the strip, which the surface leaves uncovered.
        await switchTab(tester, 'Tab B');
        final toB = await shoot(tester, 8);
        expect(tabs.paletteOpen, palette, reason: 'the palette stays open');
        if (held) {
          expect(takesTap(tester, 'T'), isTrue, reason: 'on tab B');
          showToastFrom(tabs.bContext!, 'New');
          await tester.pump();
          await tester.pumpAndSettle();
          expect(toastOf('New'), findsOneWidget);
          expect(takesTap(tester, 'New'), isTrue);
          moved = toastSpots(tester, 'T');
        }
        await switchTab(tester, 'Tab A');
        final toA = await shoot(tester, 8);
        await tester.pump(const Duration(seconds: 6));
        await tester.pumpAndSettle();
        if (held) {
          expect(takesTap(tester, 'T'), isFalse);
          expect(takesTap(tester, 'New'), isFalse);
          expect(left, isEmpty, reason: 'their lives waited on tab A');
        }
        await switchTab(tester, 'Tab B');
        await tester.pump(const Duration(seconds: 6));
        await tester.pumpAndSettle();
        if (held) {
          expect(left, {'T': 1, 'New': 1}, reason: 'their lives ran on tab B');
        }
        await switchTab(tester, 'Tab A');
        await tester.pumpAndSettle();
        if (palette) {
          tabs.openPalette!(open: false);
        } else {
          Navigator.of(surfaceContext!).pop();
          await tester.pumpAndSettle();
          Navigator.of(surfaceContext!).pop();
        }
        await tester.pumpAndSettle();
        return [toB, toA];
      }

      final (bare, held, spots, rest) = await _both(
        tester,
        holdApp(home: tabs.toShell()),
        script,
      );
      double tintIn(int f, Shot shot) => _tintShare(f);
      double tintOut(int f, Shot shot) => 1 - _tintShare(f);
      expectFade(held[0], bare[0], spots, rest, tintIn, 'to tab B');
      _expectMidFade(held[0], tintIn);
      expect(moved, isNotEmpty, reason: 'the moved spots were taken');
      expectFade(held[1], bare[1], moved, rest, tintOut, 'to tab A');
      _expectMidFade(held[1], tintOut);
    });
  }

  testWidgets('a command palette opened while its tab is hidden holds '
      'nothing: the toast on the tab the user sees keeps its whole paint on '
      'every frame, takes taps and runs its life', (tester) async {
    tallWindow(tester);
    final tabs = _Tabs(bar: false, palette: true);
    await mountApp(tester, app: holdApp(home: tabs.toShell()));
    tabs.select!(1);
    await tester.pumpAndSettle();
    showToastFrom(tabs.bContext!, 'T');
    await tester.pumpAndSettle();
    final spots = toastSpots(tester, 'T');
    final before = await captureFrame(tester);
    tabs.openPalette!(open: true);
    await shoot(
      tester,
      12,
      check: (f, shot) {
        for (final spot in spots) {
          expect(
            levelsApart(colorAt(shot.image, spot), colorAt(before, spot)),
            0,
            reason: 'frame $f at $spot',
          );
        }
        expect(takesTap(tester, 'T'), isTrue, reason: 'frame $f');
      },
    );
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(left, {'T': 1}, reason: 'its life ran');
    expect(tabs.paletteOpen, isTrue);
    tabs.select!(0);
    await tester.pumpAndSettle();
    tabs.openPalette!(open: false);
    await tester.pumpAndSettle();
  });

  for (final midExit in [false, true]) {
    final how = midExit
        ? 'the user taps tab B while the sheet on tab A plays its exit'
        : 'a sheet action on tab A pops the sheet and switches to tab B in '
              'one handler';
    testWidgets('a go_router-shaped shell, $how, freezing the exit on the '
        'hidden tab: a toast shown on tab B joins and shows at once, the '
        'toasts there take taps and run their lives; back on tab A a sheet '
        'closing from its own action still makes a toast wait for its exit', (
      tester,
    ) async {
      tallWindow(tester);
      final tabs = _Tabs(bar: false, goRouter: true);
      await mountApp(tester, app: holdApp(home: tabs.toShell()));
      showToast(tester, 'T');
      await tester.pumpAndSettle();
      unawaited(
        showCloudySheet<void>(
          context: tabs.aContext!,
          builder: (context, scroll) => ListView(
            controller: scroll,
            children: [
              CloudyButton(
                label: 'Go B',
                onPressed: () {
                  Navigator.pop(context);
                  tabs.select!(1);
                },
              ),
              const SizedBox(height: 600),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(takesTap(tester, 'T'), isFalse);
      if (midExit) {
        Navigator.of(tabs.aContext!).pop();
        await tester.pump();
        await tester.pump(holdFrame);
        await tester.pump(holdFrame);
        expect(scrimShares(tester), isNotEmpty, reason: 'mid-exit');
        await switchTab(tester, 'Tab B');
      } else {
        await tester.tap(find.text('Go B'));
        await tester.pump();
      }
      showToastFrom(tabs.bContext!, 'New');
      await tester.pump();
      await tester.pump(holdFrame);
      expect(toastOf('New'), findsOneWidget, reason: 'it joined at once');
      // The hidden tab's clocks stand still, so the exit does not end here.
      await tester.pumpAndSettle();
      expect(takesTap(tester, 'T'), isTrue);
      expect(takesTap(tester, 'New'), isTrue);
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(left, {'T': 1, 'New': 1}, reason: 'their lives ran on tab B');
      // Back on tab A the exit plays out.
      await switchTab(tester, 'Tab A');
      await tester.pumpAndSettle();
      expect(scrimShares(tester), isEmpty);
      unawaited(
        showCloudySheet<void>(
          context: tabs.aContext!,
          builder: (context, scroll) => ListView(
            controller: scroll,
            children: [
              CloudyButton(
                label: 'Done',
                onPressed: () {
                  Navigator.pop(context);
                  showToastFrom(tabs.aContext!, 'After');
                },
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      var frames = 0;
      while (scrimShares(tester).isNotEmpty) {
        await tester.pump(holdFrame);
        expect(++frames, lessThan(60));
        if (scrimShares(tester).isNotEmpty) {
          expect(toastOf('After'), findsNothing, reason: 'frame $frames');
        }
      }
      expect(frames, greaterThan(2), reason: 'the close played no exit');
      for (var i = 0; i < 2 && toastOf('After').evaluate().isEmpty; i++) {
        await tester.pump(holdFrame);
      }
      expect(toastOf('After'), findsOneWidget);
      await drain(tester);
      expect(left, {'T': 1, 'New': 1, 'After': 1});
    });
  }

  testWidgets('a page app code pushes on the navigator of a sheet left open '
      'on tab A while the user is on tab B: back on tab A no toast paints '
      'over the page, and once it pops the sheet still holds them, their '
      'lives waiting, until it closes', (tester) async {
    tallWindow(tester);
    final tabs = _Tabs(bar: false);
    Future<List<List<Shot>>> script({required bool held}) async {
      unawaited(
        openSurface(
          tester,
          HoldSurface.sheet,
          context: tabs.aContext,
          useRootNavigator: false,
        ),
      );
      await tester.pumpAndSettle();
      final sheet = surfaceContext!;
      await switchTab(tester, 'Tab B');
      await tester.pumpAndSettle();
      // A deep link landing on tab A's navigator, over the sheet.
      Navigator.of(sheet).push(coverRoute());
      await tester.pumpAndSettle();
      if (held) expect(takesTap(tester, 'T'), isTrue, reason: 'on tab B');
      await switchTab(tester, 'Tab A');
      await tester.pumpAndSettle();
      final covered = await shoot(tester, 2);
      if (held) expect(takesTap(tester, 'T'), isFalse, reason: 'covered');
      Navigator.of(sheet).pop();
      await tester.pumpAndSettle();
      expect(scrimShares(tester), [1.0], reason: 'the sheet is up');
      final under = await shoot(tester, 2);
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      final later = await shoot(tester, 1);
      if (held) {
        expect(takesTap(tester, 'T'), isFalse, reason: 'under the sheet');
        expect(toastOf('T'), findsOneWidget, reason: 'its life waited');
        expect(left, isEmpty, reason: 'its life waited');
      }
      Navigator.of(sheet).pop();
      await tester.pumpAndSettle();
      if (held) expect(takesTap(tester, 'T'), isTrue, reason: 'closed');
      return [covered, under, later];
    }

    final (bare, held, _, _) = await _both(
      tester,
      holdApp(home: tabs.toShell()),
      script,
    );
    expectNoToast(held[0], bare[0], 'covered');
    expectNoToast(held[1], bare[1], 'the page popped');
    expectNoToast(held[2], bare[2], '6s later');
    await drain(tester);
    expect(left, {'T': 1});
  });
}
