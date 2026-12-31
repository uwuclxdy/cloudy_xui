// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The pages of the tabs: each keeps its place, one out of sight costs nothing,
// and a change of mind half way turns the slide round.
//
// ignore_for_file: unnecessary_type_name_in_constructor
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glide_oracle.dart';

const Duration _frame = Duration(milliseconds: 16);

class _App extends StatefulWidget {
  const _App({required this.built, this.controller});

  /// How often each page's list was built.
  final List<int> built;
  final CloudyTabPagesController? controller;

  @override
  State<_App> createState() => _AppState();
}

class _AppState extends State<_App> {
  int tab = 0;
  int news = 0;

  void open(int to) => setState(() => tab = to);
  void tell() => setState(() => news++);

  @override
  Widget build(BuildContext context) => CloudyScreen(
    body: (context, _) => CloudyTabPages(
      controller: widget.controller,
      selectedIndex: tab,
      children: [
        for (var page = 0; page < 3; page++)
          Builder(
            builder: (context) {
              widget.built[page]++;
              return ListView(
                children: [
                  Text('page $page, news $news'),
                  for (var i = 1; i < 60; i++)
                    SizedBox(height: 40, child: Text('$page.$i')),
                ],
              );
            },
          ),
      ],
    ),
  );
}

void main() {
  Future<(_AppState, List<int>)> pump(
    WidgetTester tester, {
    CloudyTabPagesController? controller,
  }) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 800);
    addTearDown(tester.view.reset);
    final built = [0, 0, 0];
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: _App(built: built, controller: controller),
      ),
    );
    return (tester.state<_AppState>(find.byType(_App)), built);
  }

  testWidgets(
    'a page keeps its scroll while another is open, and the open one goes to '
    'its beginning on request',
    (tester) async {
      final controller = CloudyTabPagesController();
      final (app, _) = await pump(tester, controller: controller);
      await tester.drag(find.text('0.9'), const Offset(0, -330));
      await tester.pumpAndSettle();
      final at = tester.getTopLeft(find.text('0.12')).dy;
      app.open(1);
      await tester.pumpAndSettle();
      expect(find.text('0.12'), findsNothing);
      expect(find.text('1.5'), findsOneWidget);
      app.open(0);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('0.12')).dy, at);
      controller.toStart();
      await tester.pumpAndSettle();
      expect(find.text('page 0, news 0'), findsOneWidget);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.linux,
    }),
  );

  testWidgets('the list of a page in a sheet pulls the sheet, then scrolls', (
    tester,
  ) async {
    late BuildContext page;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: Builder(
          builder: (context) {
            page = context;
            return const SizedBox.expand();
          },
        ),
      ),
    );
    unawaited(
      showCloudySheet<void>(
        context: page,
        builder: (_, _) => CloudyTabPages(
          selectedIndex: 0,
          children: [
            ListView(
              children: [
                for (var i = 0; i < 60; i++)
                  SizedBox(height: 40, child: Text('Row $i')),
              ],
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final sheet = find.byKey(const ValueKey('cloudySheetPane'));
    expect(tester.getTopLeft(sheet).dy, greaterThan(200));
    await tester.drag(find.text('Row 2'), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(sheet).dy, 0);
    await tester.drag(find.text('Row 6'), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(find.text('Row 0'), findsNothing);
  });

  testWidgets('a page out of sight is neither built nor laid out, and shows '
      'what is there by then when it comes back', (tester) async {
    final (app, built) = await pump(tester);
    expect(built, [1, 0, 0], reason: 'the others were never seen');
    app.open(1);
    await tester.pumpAndSettle();
    built.fillRange(0, 3, 0);
    app
      ..tell()
      ..tell();
    await tester.pump();
    tester.view.physicalSize = const Size(400, 500);
    await tester.pump();
    expect(built[0], 0);
    app.open(0);
    await tester.pumpAndSettle();
    expect(find.text('page 0, news 2'), findsOneWidget);
  });

  testWidgets('a slide turned round goes on from its place at its speed, and '
      'the page that comes can be scrolled on its way', (tester) async {
    final (app, built) = await pump(tester);
    app.open(1);
    await tester.pumpAndSettle();
    app.open(0);
    await tester.pumpAndSettle();
    app.open(1);
    await tester.pump();
    await tester.pump(_frame * 6);
    final half = glideFrom(travelSpring, 0, 1, 0, _frame * 6);
    double left() => tester.getTopLeft(find.text('0.5')).dx;
    expect(left(), closeTo(-400 * half.at, 1));
    app.open(0);
    await tester.pump();
    built.fillRange(0, 3, 0);
    final finger = await tester.startGesture(const Offset(300, 400));
    await finger.moveBy(const Offset(0, -20));
    await tester.pump(_frame);
    for (var i = 2; i < 8; i++) {
      final was = tester.getTopLeft(find.text('0.5')).dy;
      await finger.moveBy(const Offset(0, -6));
      await tester.pump(_frame);
      final now = glideFrom(travelSpring, half.at, 0, half.speed, _frame * i);
      expect(left(), closeTo(-400 * now.at, 1), reason: 'frame $i');
      expect(tester.getTopLeft(find.text('0.5')).dy, was - 6);
    }
    expect(built, [0, 0, 0], reason: 'a move builds nothing');
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a list in a tab keeps its place through another tab whose foot '
      'has no box', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 800);
    addTearDown(tester.view.reset);
    var tab = 0;
    late StateSetter change;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCloudyTheme(),
        home: StatefulBuilder(
          builder: (context, setState) {
            change = setState;
            return CloudyScreen(
              body: (context, _) => CloudyTabPages(
                selectedIndex: tab,
                children: [
                  for (var page = 0; page < 2; page++)
                    CloudyScreen(
                      body: (context, padding) => ListView(
                        padding: padding,
                        children: [
                          for (var i = 0; i < 60; i++)
                            SizedBox(height: 40, child: Text('$page.$i')),
                        ],
                      ),
                    ),
                ],
              ),
              foot: CloudyFoot(
                children: [
                  if (tab == 1)
                    const SizedBox(key: ValueKey('box'), height: 130),
                  CloudyTabBar(
                    selectedIndex: tab,
                    onSelected: (to) => setState(() => tab = to),
                    items: const [
                      CloudyTabBarItem(icon: CloudyIcons.home, label: 'A'),
                      CloudyTabBarItem(icon: CloudyIcons.terminal, label: 'B'),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    change(() => tab = 1);
    await tester.pumpAndSettle();
    ScrollPosition place() =>
        tester.state<ScrollableState>(find.byType(Scrollable)).position;
    place().jumpTo(place().maxScrollExtent);
    await tester.pumpAndSettle();
    final end = place().pixels;
    expect(end, greaterThan(0));
    change(() => tab = 0);
    await tester.pumpAndSettle();
    change(() => tab = 1);
    await tester.pumpAndSettle();
    expect(place().pixels, end);
    expect(place().maxScrollExtent, end);
  });
}
