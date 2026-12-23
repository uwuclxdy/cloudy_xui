// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The harness the toast hold tests share: an app whose page opens the
// package's surfaces, on the root navigator or a nested one, a page to push
// over them, and shots: whole frames with each scrim's share on screen, so a
// run with toasts reads against the same run without them.
import 'dart:typed_data';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'bar_samples.dart';

const String holdMessage =
    'Production updated to v3.2.1 across every region, the old build kept '
    'for a rollback.';
const Duration holdFrame = Duration(milliseconds: 16);
const ValueKey<String> scrimKey = ValueKey('cloudyScrim');
const ValueKey<String> coverKey = ValueKey('cover');

/// The nested page's context, once built.
BuildContext? innerContext;

/// An app shell: a nested navigator over [area] of the window, the outer
/// page around it.
class HoldShell extends StatelessWidget {
  /// Constructs the shell.
  const new({required this.area, super.key});

  /// The nested navigator's rect in the window.
  final Rect area;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return ColoredBox(
      color: p.bg,
      child: Stack(
        children: [
          const Positioned.fill(child: SizedBox.expand(key: ValueKey('page'))),
          Positioned.fromRect(
            rect: area,
            child: Navigator(
              onGenerateRoute: (settings) => PageRouteBuilder<void>(
                pageBuilder: (context, animation, secondaryAnimation) {
                  innerContext = context;
                  return ColoredBox(color: p.well);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The package surfaces that hold the toasts.
enum HoldSurface { modal, alert, sheet, palette }

/// The surface opened last, its own context: an action inside it runs off
/// this, as an app's does.
BuildContext? surfaceContext;

/// The page: the palette's open state is its own, as an app's is.
class HoldPage extends StatefulWidget {
  /// Constructs the page.
  const new({super.key});

  @override
  State<HoldPage> createState() => HoldPageState();
}

/// The page's state.
class HoldPageState extends State<HoldPage> {
  /// Whether the palette is open.
  bool open = false;

  /// Whether the app declines a palette ask and keeps it open, as it may.
  bool declineAsk = false;

  /// What a palette row runs.
  VoidCallback onRun = () {};

  /// Opens or closes the palette.
  void openPalette({required bool open}) => setState(() => this.open = open);

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return ColoredBox(
      color: p.bg,
      child: Stack(
        children: [
          const SizedBox.expand(key: ValueKey('page')),
          CloudyCommandPalette(
            open: open,
            onOpenChanged: (value) {
              if (!declineAsk || value) setState(() => open = value);
            },
            query: '',
            onQueryChanged: (_) {},
            groups: [
              CloudyPaletteGroup('Go', [
                for (var i = 0; i < 4; i++)
                  CloudyPaletteItem(label: 'Row $i', onPressed: () => onRun()),
              ]),
            ],
          ),
        ],
      ),
    );
  }
}

/// The app: the stack over [home], the page by default.
Widget holdApp({
  TargetPlatform platform = TargetPlatform.macOS,
  Widget? home,
}) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: platform),
  builder: (context, child) => CloudyToastStack(child: child!),
  home: home ?? const HoldPage(),
);

/// Mounts a fresh [app] (the page by default) and settles; the onLeave
/// counts start over once the app before it is gone.
Future<void> mountApp(WidgetTester tester, {Widget? app}) async {
  await tester.pumpWidget(
    KeyedSubtree(key: UniqueKey(), child: app ?? holdApp()),
  );
  await tester.pumpAndSettle();
  resetLeft();
}

/// The page's context.
BuildContext pageOf(WidgetTester tester) =>
    tester.element(find.byKey(const ValueKey('page')));

/// The page's state.
HoldPageState pageState(WidgetTester tester) =>
    tester.state<HoldPageState>(find.byType(HoldPage));

/// Each toast's onLeave count, a fresh map per test.
Map<String, int> left = {};

/// Starts a test's onLeave counts.
void resetLeft() => left = {};

/// Shows [title] off the page.
void showToast(WidgetTester tester, String title) =>
    showToastFrom(pageOf(tester), title);

/// Shows [title] off [context], counting its onLeave.
void showToastFrom(BuildContext context, String title) {
  final counts = left;
  CloudyToast.show(
    context,
    title: title,
    message: holdMessage,
    onLeave: () => counts[title] = (counts[title] ?? 0) + 1,
  );
}

/// The toast titled [title].
Finder toastOf(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(CloudyToast));

/// The toast's body.
Finder toastBody(String title) => find.ancestor(
  of: find.text(title),
  matching: find.byKey(const ValueKey('cloudyToastBody')),
);

/// The toast's close.
Finder toastClose(String title) => find.descendant(
  of: toastOf(title),
  matching: find.byKey(const ValueKey('cloudyToastClose')),
);

/// The toast's own fade, its entrance's or its exit's.
double toastOpacity(WidgetTester tester, String title) => tester
    .widget<Opacity>(
      find.descendant(
        of: toastOf(title),
        matching: find.byKey(const ValueKey('cloudyPanelOpacity')),
      ),
    )
    .opacity;

/// Spots the toast paints opaque over: its fill, inside its 16px padding,
/// and the middle of its title's first glyph, which the test font draws as a
/// solid box in the text colour.
List<Offset> toastSpots(WidgetTester tester, String title) {
  final body = tester.getRect(toastBody(title));
  final text = tester.getRect(find.text(title));
  return [
    Offset(body.left + 8, body.center.dy),
    Offset(text.left + 3, text.center.dy),
  ];
}

/// The toasts of [titles] mounted now.
List<String> mountedToasts(List<String> titles) => [
  for (final t in titles)
    if (toastOf(t).evaluate().isNotEmpty) t,
];

/// The page pushed over a surface: it slides in from the end side over
/// [push], an opaque page of its own ground.
Route<void> coverRoute({
  bool material = false,
  Duration push = const Duration(milliseconds: 300),
}) {
  Widget page(BuildContext context) => ColoredBox(
    key: coverKey,
    color: CloudyTokens.of(context).palette.surface2,
    child: const SizedBox.expand(),
  );
  if (material) return MaterialPageRoute<void>(builder: page);
  return PageRouteBuilder<void>(
    transitionDuration: push,
    reverseTransitionDuration: push,
    pageBuilder: (context, animation, secondaryAnimation) => page(context),
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        SlideTransition(
          position: Tween(
            begin: const Offset(1, 0),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOut)),
          child: child,
        ),
  );
}

/// The surface's own action buttons: one closes it, one pushes the cover
/// over it on its own navigator, one on the root navigator.
List<Widget> surfaceActions(BuildContext context, {bool material = false}) => [
  CloudyButton(label: 'Done', onPressed: () => Navigator.pop(context)),
  CloudyButton(
    label: 'Page',
    onPressed: () => Navigator.of(context).push(coverRoute(material: material)),
  ),
  CloudyButton(
    label: 'Root',
    onPressed: () => Navigator.of(
      context,
      rootNavigator: true,
    ).push(coverRoute(material: material)),
  ),
];

/// Opens [surface] off [context] (the page's by default); the returned
/// future is its result.
Future<Object?> openSurface(
  WidgetTester tester,
  HoldSurface surface, {
  BuildContext? context,
  bool useRootNavigator = true,
  bool material = false,
}) {
  final from = context ?? pageOf(tester);
  // The alert's own context is never the app's; it pops off the opener's.
  surfaceContext = from;
  switch (surface) {
    case HoldSurface.modal:
      return showCloudyModal<Object?>(
        context: from,
        useRootNavigator: useRootNavigator,
        builder: (context) {
          surfaceContext = context;
          return CloudyModal(
            head: const Text('Delete project?'),
            body: const SizedBox(height: 40),
            actions: surfaceActions(context, material: material),
          );
        },
      );
    case HoldSurface.alert:
      return showCloudyAlert<String>(
        context: from,
        title: 'Delete project?',
        message: 'Its 12 files go too.',
        actions: const [
          CloudyAlertAction(
            label: 'Cancel',
            value: 'cancel',
            role: CloudyAlertRole.cancel,
          ),
          CloudyAlertAction(
            label: 'Delete',
            value: 'delete',
            role: CloudyAlertRole.destructive,
          ),
        ],
      );
    case HoldSurface.sheet:
      return showCloudySheet<Object?>(
        context: from,
        useRootNavigator: useRootNavigator,
        builder: (context, scroll) {
          surfaceContext = context;
          return ListView(
            controller: scroll,
            children: [
              ...surfaceActions(context, material: material),
              const SizedBox(height: 600),
            ],
          );
        },
      );
    case HoldSurface.palette:
      pageState(tester).openPalette(open: true);
      return Future.value();
  }
}

/// Starts [surface]'s own close, as its close does.
void startClose(WidgetTester tester, HoldSurface surface) {
  if (surface == HoldSurface.palette) {
    pageState(tester).openPalette(open: false);
  } else {
    Navigator.of(surfaceContext ?? pageOf(tester)).pop();
  }
}

/// Closes [surface] as its own close does, and settles.
Future<void> closeSurface(WidgetTester tester, HoldSurface surface) async {
  startClose(tester, surface);
  await tester.pumpAndSettle();
}

/// Drags the sheet up to its full stop and lets go.
Future<void> sheetToFullStop(WidgetTester tester) async {
  final pane = tester.getRect(find.byKey(const ValueKey('cloudySheetPane')));
  final drag = await tester.startGesture(pane.topCenter.translate(0, 40));
  for (var moved = 0.0; moved < 600; moved += 20) {
    await drag.moveBy(const Offset(0, -20));
    await tester.pump(holdFrame);
  }
  await drag.up();
  await tester.pumpAndSettle();
}

/// The frame on screen, straight RGBA, with its width.
Future<(int, ByteData)> captureFrame(WidgetTester tester) async {
  final shot = await tester.runAsync(() async {
    final image = await captureImage(
      tester.element(find.byType(CloudyToastStack)),
    );
    final data = await image.toByteData();
    final width = image.width;
    image.dispose();
    return (width, data!);
  });
  return shot!;
}

/// The colour at [spot] of [shot].
Color colorAt((int, ByteData) shot, Offset spot) {
  final (width, data) = shot;
  final i = (spot.dy.round() * width + spot.dx.round()) * 4;
  return Color.fromARGB(
    data.getUint8(i + 3),
    data.getUint8(i),
    data.getUint8(i + 1),
    data.getUint8(i + 2),
  );
}

/// The colour at [spot] on screen now.
Future<Color> pixelAt(WidgetTester tester, Offset spot) async =>
    colorAt(await captureFrame(tester), spot);

int _level(double channel) => (channel * 255).round();

/// The largest channel difference between [a] and [b], in levels.
int levelsApart(Color a, Color b) => [
  (_level(a.r) - _level(b.r)).abs(),
  (_level(a.g) - _level(b.g)).abs(),
  (_level(a.b) - _level(b.b)).abs(),
].reduce((x, y) => x > y ? x : y);

/// [over] at [share] over [under], as an opacity layer composites it.
Color composite(Color under, Color over, double share) =>
    Color.lerp(under, over, share)!;

/// The palette on screen.
CloudyPalette paletteOf(WidgetTester tester) =>
    CloudyTokens.of(tester.element(find.byType(CloudyToastStack))).palette;

/// Each scrim's share of the backdrop on screen now, lowest first.
List<double> scrimShares(WidgetTester tester) {
  final backdrop = paletteOf(tester).backdrop.a;
  return [
    for (final w in tester.widgetList<ColoredBox>(find.byKey(scrimKey)))
      w.color.a / backdrop,
  ];
}

/// One frame: the whole screen and each scrim's share.
final class Shot {
  /// Constructs the shot.
  new(this.image, this.shares);

  /// The screen.
  final (int, ByteData) image;

  /// Each scrim's share, lowest first.
  final List<double> shares;

  /// The top scrim's share, 0 with none up.
  double get top => shares.isEmpty ? 0 : shares.last;
}

/// Pumps [count] frames of [holdFrame], shooting each and running [check]
/// on it.
Future<List<Shot>> shoot(
  WidgetTester tester,
  int count, {
  void Function(int frame, Shot shot)? check,
}) async {
  final shots = <Shot>[];
  for (var i = 0; i < count; i++) {
    await tester.pump(holdFrame);
    final shot = Shot(await captureFrame(tester), scrimShares(tester));
    shots.add(shot);
    check?.call(i, shot);
  }
  return shots;
}

/// How many pixels [a] and [b] differ at.
int pixelsApart((int, ByteData) a, (int, ByteData) b) {
  Uint32List words(ByteData data) =>
      data.buffer.asUint32List(data.offsetInBytes, data.lengthInBytes ~/ 4);
  final x = words(a.$2);
  final y = words(b.$2);
  expect(x.length, y.length);
  var apart = 0;
  for (var i = 0; i < x.length; i++) {
    if (x[i] != y[i]) apart++;
  }
  return apart;
}

/// Expects each of [held] to equal [bare] at every pixel: no toast paints
/// anywhere on any frame.
void expectNoToast(List<Shot> held, List<Shot> bare, String phase) {
  expect(held.length, bare.length);
  for (var f = 0; f < held.length; f++) {
    expect(
      pixelsApart(held[f].image, bare[f].image),
      0,
      reason: 'a toast pixel at $phase frame $f',
    );
  }
}

/// Expects each of [held] to read, at each of [spots], the toast's own
/// colour there ([rest], one per spot) at [opacity] of that frame over what
/// [bare] reads there, within two levels a channel; some frame mid-fade must
/// read a spot far from both ends, or the film could not tell a cut.
void expectFade(
  List<Shot> held,
  List<Shot> bare,
  List<Offset> spots,
  List<Color> rest,
  double Function(int frame, Shot shot) opacity,
  String phase,
) {
  expect(held.length, bare.length);
  var telling = 0;
  for (var f = 0; f < held.length; f++) {
    final share = opacity(f, held[f]);
    for (var s = 0; s < spots.length; s++) {
      final under = colorAt(bare[f].image, spots[s]);
      if (share > 0.2 && share < 0.8 && levelsApart(under, rest[s]) > 20) {
        telling++;
      }
      final expected = composite(under, rest[s], share);
      final actual = colorAt(held[f].image, spots[s]);
      expect(
        levelsApart(actual, expected),
        lessThanOrEqualTo(2),
        reason:
            'spot $s at $phase frame $f: $actual, not $expected '
            '(the toast at $share)',
      );
    }
  }
  expect(telling, greaterThan(0), reason: '$phase: no frame tells a fade');
}

/// Whether the toast titled [title] takes a tap at its close now.
bool takesTap(WidgetTester tester, String title) {
  final close = toastClose(title);
  final at = tester.getCenter(close);
  final box = tester.renderObject(close);
  return tester.hitTestOnBinding(at).path.any((e) => e.target == box);
}

/// Lets every toast run out and leave.
Future<void> drain(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 6));
  await tester.pumpAndSettle();
}

/// A tall phone window.
void tallWindow(WidgetTester tester) =>
    sizeWindow(tester, width: 412, height: 1000, top: 0, bottom: 0);

/// Expects [title]'s life to run out [left] ms from now: at rest on 10ms
/// frames up to 1ms before (an exit started 10ms early is under way by the
/// next), its exit under way 70ms after. Returns the ms it pumped.
Future<int> expectLifeLeft(WidgetTester tester, String title, int left) async {
  await tester.pump(Duration(milliseconds: left - 51));
  for (var at = left - 51; at < left - 1; at += 10) {
    await tester.pump(const Duration(milliseconds: 10));
    expect(toastOpacity(tester, title), 1, reason: '$title ${at + 10}ms on');
  }
  await tester.pump(const Duration(milliseconds: 17));
  await tester.pump(const Duration(milliseconds: 54));
  expect(
    toastOpacity(tester, title),
    allOf(greaterThan(0), lessThan(1)),
    reason: '$title ${left + 70}ms on',
  );
  return left + 70;
}
