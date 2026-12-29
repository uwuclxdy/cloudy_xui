// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// A page makes room for the keyboard of its own fields and stands still for
// one that belongs to something over it.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const double _keyboard = 300;
const Key _foot = ValueKey('foot');

final GlobalKey<NavigatorState> _navigator = GlobalKey();

Future<void> _pump(WidgetTester tester) async {
  tester.view
    ..physicalSize = const Size(400, 800)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme(),
      navigatorKey: _navigator,
      home: CloudyScreen(
        body: (context, padding) => ListView(padding: padding),
        foot: const SizedBox(
          key: _foot,
          height: 60,
          child: TextField(key: ValueKey('own')),
        ),
      ),
    ),
  );
  await tester.pump();
}

/// How far the foot stands off its page's lower edge.
double _off(WidgetTester tester) {
  final foot = find.byKey(_foot, skipOffstage: false);
  final page = find.ancestor(
    of: foot,
    matching: find.byType(CloudyScreen, skipOffstage: false),
  );
  return tester.getRect(page).bottom - tester.getRect(foot).bottom;
}

/// Brings the keyboard [to] a height in ten frames, reading the foot in each.
Future<List<double>> _move(WidgetTester tester, {required double to}) async {
  final from = tester.view.viewInsets.bottom;
  final seen = <double>[];
  for (var i = 1; i <= 10; i++) {
    tester.view.viewInsets = FakeViewPadding(
      bottom: from + (to - from) * i / 10,
    );
    await tester.pump(const Duration(milliseconds: 16));
    seen.add(_off(tester));
  }
  return seen;
}

BuildContext get _context => _navigator.currentState!.overlay!.context;

const Widget _field = TextField(key: ValueKey('theirs'), autofocus: true);

void main() {
  for (final (name, open) in <(String, void Function())>[
    (
      'a dialog',
      () => unawaited(
        showCloudyModal<void>(
          context: _context,
          builder: (_) => const CloudyModal(head: Text('Name'), body: _field),
        ),
      ),
    ),
    (
      'a sheet',
      () => unawaited(
        showCloudySheet<void>(
          context: _navigator.currentState!.context,
          useRootNavigator: true,
          builder: (_, _) => _field,
        ),
      ),
    ),
    (
      'a page',
      () => _navigator.currentState!.push(
        CloudyPageRoute<void>(
          builder: (_) => CloudyScreen(body: (_, _) => _field),
        ),
      ),
    ),
  ]) {
    testWidgets('a page stands still for the keyboard of $name', (
      tester,
    ) async {
      await _pump(tester);
      final rest = _off(tester);
      open();
      await tester.pump();
      expect(await _move(tester, to: _keyboard), everyElement(rest));
      await tester.pumpAndSettle();
      _navigator.currentState!.pop();
      // The page is on top again, and the keyboard is still there.
      await tester.pump();
      expect(_off(tester), rest);
      expect(await _move(tester, to: 0), everyElement(rest));
      await tester.pumpAndSettle();
      expect(await _move(tester, to: _keyboard), contains(rest + _keyboard));
    });
  }

  testWidgets('a sheet stands still for the keyboard of a dialog over it', (
    tester,
  ) async {
    const mine = ValueKey('mine');
    await _pump(tester);
    unawaited(
      showCloudySheet<void>(
        context: _navigator.currentState!.context,
        useRootNavigator: true,
        fits: true,
        builder: (_, _) => const SizedBox(key: mine, height: 200),
      ),
    );
    await tester.pumpAndSettle();
    final rest = tester.getRect(find.byKey(mine));
    unawaited(
      showCloudyModal<void>(
        context: _context,
        builder: (_) => const CloudyModal(head: Text('Name'), body: _field),
      ),
    );
    await tester.pump();
    await _move(tester, to: _keyboard);
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(mine)), rest);
    _navigator.currentState!.pop();
    await tester.pump();
    await _move(tester, to: 0);
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(mine)), rest);
  });

  testWidgets('a page goes down with its own keyboard, and has the one another '
      'field brought once somebody writes on it again', (tester) async {
    await _pump(tester);
    final rest = _off(tester);
    await tester.tap(find.byKey(const ValueKey('own')));
    await _move(tester, to: _keyboard);
    expect(_off(tester), rest + _keyboard);

    unawaited(
      showCloudyModal<void>(
        context: _context,
        builder: (_) => const CloudyModal(
          head: Text('Name'),
          body: TextField(key: ValueKey('theirs')),
        ),
      ),
    );
    await tester.pump();
    await _move(tester, to: 0);
    expect(_off(tester), rest);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('theirs')));
    expect(await _move(tester, to: _keyboard), everyElement(rest));

    // The field has the focus again, and the keyboard stays: the page goes up
    // at once.
    _navigator.currentState!.pop();
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(_off(tester), greaterThan(rest + _keyboard / 2));
    await tester.pumpAndSettle();
    expect(_off(tester), rest + _keyboard);
  });
}
