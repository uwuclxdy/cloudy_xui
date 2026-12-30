// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// What the package opens over the page holds the toasts: while a dialog, an
// alert or a sheet is up they are out of sight, take no tap and no screen
// reader finds them, and their time waits. A surface on a tab
// nobody sees holds nothing, and a tab bar that comes or goes meanwhile moves
// them unseen.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/back_gesture.dart';

const ValueKey<String> _page = ValueKey('page');

Widget _app({Widget home = const SizedBox.expand(key: _page)}) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
  builder: (context, child) => CloudyToastStack(child: child!),
  home: home,
);

BuildContext _context(WidgetTester tester) => tester.element(find.byKey(_page));

/// Opens and closes one of the package's surfaces.
typedef _Surface = ({
  String name,
  void Function(WidgetTester tester) open,
  void Function(WidgetTester tester) close,
});

void _pop(WidgetTester tester) =>
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();

final List<_Surface> _surfaces = [
  (
    name: 'a dialog',
    open: (tester) => unawaited(
      showCloudyModal<void>(
        context: _context(tester),
        builder: (_) => const CloudyModal(body: Text('Dialog')),
      ),
    ),
    close: _pop,
  ),
  (
    name: 'an alert',
    open: (tester) => unawaited(
      showCloudyAlert<void>(
        context: _context(tester),
        title: 'Delete?',
        actions: const [
          CloudyAlertAction(
            label: 'OK',
            value: null,
            role: CloudyAlertRole.cancel,
          ),
        ],
      ),
    ),
    close: _pop,
  ),
  (
    name: 'a sheet',
    open: (tester) => unawaited(
      showCloudySheet<void>(
        context: _context(tester),
        builder: (_, scroll) =>
            ListView(controller: scroll, children: const [Text('Sheet')]),
      ),
    ),
    close: _pop,
  ),
];

Finder _reach(String title) => find
    .ancestor(of: find.text(title), matching: find.byType(CloudyToast))
    .hitTestable();

void main() {
  for (final surface in _surfaces) {
    testWidgets('${surface.name}: a toast is out of reach while it is up and '
        'keeps the time it had left', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(_app());
      var left = 0;
      CloudyToast.show(_context(tester), title: 'T', onLeave: () => left++);
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(_reach('T'), findsOneWidget);
      surface.open(tester);
      await tester.pumpAndSettle();
      expect(_reach('T'), findsNothing);
      expect(find.semantics.byLabel('T'), findsNothing);
      await tester.pump(const Duration(seconds: 20));
      expect(left, 0);
      surface.close(tester);
      await tester.pumpAndSettle();
      expect(_reach('T'), findsOneWidget);
      expect(find.semantics.byLabel('T'), findsOne);
      // 3 s of its 5 were left as the surface came.
      await tester.pump(const Duration(milliseconds: 2000));
      expect(_reach('T'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1100));
      await tester.pumpAndSettle();
      expect(left, 1);
      semantics.dispose();
    });

    testWidgets('${surface.name}: a toast shown while it is up comes after it, '
        'with its whole time', (tester) async {
      await tester.pumpWidget(_app());
      surface.open(tester);
      await tester.pumpAndSettle();
      var left = 0;
      CloudyToast.show(_context(tester), title: 'T', onLeave: () => left++);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 20));
      expect(_reach('T'), findsNothing);
      expect(left, 0);
      surface.close(tester);
      await tester.pumpAndSettle();
      expect(_reach('T'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 4000));
      expect(left, 0);
      await tester.pump(const Duration(milliseconds: 1100));
      await tester.pumpAndSettle();
      expect(left, 1);
    });
  }

  testWidgets('an answer that closes its dialog and tells about it: the toast '
      'comes once the dialog is gone', (tester) async {
    await tester.pumpWidget(_app());
    unawaited(
      showCloudyModal<void>(
        context: _context(tester),
        builder: (context) => CloudyModal(
          body: const Text('Dialog'),
          actions: [
            CloudyButton(
              label: 'Delete',
              onPressed: () {
                CloudyToast.show(context, title: 'Deleted');
                Navigator.pop(context);
              },
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Dialog'), findsOneWidget);
    expect(_reach('Deleted'), findsNothing);
    await tester.pumpAndSettle();
    expect(_reach('Deleted'), findsOneWidget);
  });

  testWidgets('a sheet a back gesture holds and lets go keeps the toasts out; '
      'closed by it they are back', (tester) async {
    await tester.pumpWidget(_app());
    CloudyToast.show(_context(tester), title: 'T');
    _surfaces[2].open(tester);
    await tester.pumpAndSettle();
    await backGesture(tester, 'startBackGesture');
    await backGesture(tester, 'updateBackGestureProgress', progress: 0.6);
    await backGesture(tester, 'cancelBackGesture');
    await tester.pumpAndSettle();
    expect(_reach('T'), findsNothing);
    await backGesture(tester, 'startBackGesture');
    await backGesture(tester, 'updateBackGestureProgress', progress: 0.6);
    await backGesture(tester, 'commitBackGesture');
    await tester.pumpAndSettle();
    expect(_reach('T'), findsOneWidget);
  });

  testWidgets('a toast shown and sent away while a dialog is up never comes', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    _surfaces[0].open(tester);
    await tester.pumpAndSettle();
    var left = 0;
    CloudyToast.show(_context(tester), title: 'T', onLeave: () => left++)();
    await tester.pumpAndSettle();
    expect(left, 1);
    _pop(tester);
    await tester.pumpAndSettle();
    expect(find.text('T'), findsNothing);
  });

  testWidgets('one surface over another: the toasts wait for the last', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    CloudyToast.show(_context(tester), title: 'T');
    _surfaces[2].open(tester);
    await tester.pumpAndSettle();
    _surfaces[0].open(tester);
    await tester.pumpAndSettle();
    _pop(tester);
    await tester.pumpAndSettle();
    expect(_reach('T'), findsNothing);
    _pop(tester);
    await tester.pumpAndSettle();
    expect(_reach('T'), findsOneWidget);
  });

  testWidgets('a foreign dialog holds nothing: the toast stays in reach and '
      'its time runs', (tester) async {
    await tester.pumpWidget(_app());
    CloudyToast.show(_context(tester), title: 'T');
    showDialog<void>(
      context: _context(tester),
      builder: (_) => const Dialog(child: SizedBox(height: 100)),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(_reach('T'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 4100));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('T'), findsNothing);
  });

  testWidgets('a sheet left open on another tab holds nothing until its tab is '
      'back', (tester) async {
    final tab = ValueNotifier(0);
    addTearDown(tab.dispose);
    final inner = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      _app(
        home: ValueListenableBuilder(
          valueListenable: tab,
          builder: (context, at, _) => IndexedStack(
            index: at,
            children: [
              Navigator(
                key: inner,
                onGenerateRoute: (_) => PageRouteBuilder<void>(
                  pageBuilder: (_, _, _) => const SizedBox.expand(),
                ),
              ),
              const SizedBox.expand(key: _page),
            ],
          ),
        ),
      ),
    );
    unawaited(
      showCloudySheet<void>(
        context: inner.currentState!.overlay!.context,
        builder: (_, scroll) =>
            ListView(controller: scroll, children: const [Text('Sheet')]),
      ),
    );
    await tester.pumpAndSettle();
    tab.value = 1;
    await tester.pumpAndSettle();
    CloudyToast.show(_context(tester), title: 'T');
    await tester.pumpAndSettle();
    expect(_reach('T'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    tab.value = 0;
    await tester.pumpAndSettle();
    expect(_reach('T'), findsNothing);
    await tester.pump(const Duration(seconds: 20));
    tab.value = 1;
    await tester.pumpAndSettle();
    expect(_reach('T'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 3100));
    await tester.pumpAndSettle();
    expect(find.text('T'), findsNothing);
  });

  testWidgets('a tab bar that goes while a dialog is up: nobody sees the toast '
      'move', (tester) async {
    final bar = ValueNotifier(true);
    addTearDown(bar.dispose);
    await tester.pumpWidget(
      _app(
        home: ValueListenableBuilder(
          valueListenable: bar,
          builder: (context, on, _) => CloudyScreen(
            foot: on
                ? CloudyTabBar(
                    items: const [
                      CloudyTabBarItem(icon: CloudyIcons.grid, label: 'One'),
                      CloudyTabBarItem(icon: CloudyIcons.user, label: 'Two'),
                    ],
                    selectedIndex: 0,
                    onSelected: (_) {},
                  )
                : null,
            body: (context, padding) => const SizedBox.expand(key: _page),
          ),
        ),
      ),
    );
    CloudyToast.show(_context(tester), title: 'T');
    await tester.pumpAndSettle();
    double bottom() => tester
        .getRect(
          find.ancestor(of: find.text('T'), matching: find.byType(CloudyToast)),
        )
        .bottom;
    final over = bottom();
    expect(over, lessThan(560));
    _surfaces[0].open(tester);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(bottom(), over, reason: 'it fades where it stands');
    }
    await tester.pumpAndSettle();
    bar.value = false;
    await tester.pumpAndSettle();
    _pop(tester);
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(bottom(), 590, reason: 'it comes back where it stands now');
    }
  });
}
