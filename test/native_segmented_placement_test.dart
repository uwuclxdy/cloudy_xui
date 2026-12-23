// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The iOS 26+ native segmented control where an app places it, edits it and
// races it: each segment's focus node and ring sit over Apple's segment at any
// width and in either text direction, titles edited in place reach native, a
// pick racing a shorter list is dropped quietly, one kind's malformed metrics
// leave the other kind's, and a menu anchored on it opens without a refusal.
import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/glass.dart'
    show cloudyMeasuredButtonMetrics, cloudyMeasuredSelectMetrics;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

const _control = 'cloudy_xui/control';

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

Widget _app(Widget child, {TextDirection? direction}) => MaterialApp(
  theme: buildCloudyTheme(),
  home: direction == null
      ? child
      : Directionality(textDirection: direction, child: child),
);

CloudySegmented _segmented(List<String> segments) =>
    CloudySegmented(segments: segments, selectedIndex: 0, onSelected: (_) {});

/// Each segment key's painted rect, in order.
List<Rect> _keyRects(WidgetTester tester) => tester
    .elementList(
      find.descendant(
        of: find.byType(CloudySegmented),
        matching: find.descendant(
          of: find.byType(Row),
          matching: find.byType(CustomPaint),
        ),
      ),
    )
    .map((e) => tester.getRect(find.byElementPredicate((x) => x == e)))
    .toList();

/// Each key sits over its own equal share of Apple's control, first to last
/// from the left, or from the right when [rtl].
void _keysOverView(WidgetTester tester, {bool rtl = false}) {
  final view = tester.getRect(find.byType(UiKitView));
  final keys = _keyRects(tester);
  expect(keys, hasLength(3));
  final share = view.width / 3;
  for (var i = 0; i < 3; i++) {
    final left = rtl ? view.right - (i + 1) * share : view.left + i * share;
    expect(
      keys[i],
      Rect.fromLTWH(left, view.top, share, view.height),
      reason: 'segment $i over $view',
    );
  }
}

bool _anyExpanded(WidgetTester tester) {
  var found = false;
  void walk(SemanticsNode node) {
    if (node.getSemanticsData().flagsCollection.isExpanded == Tristate.isTrue) {
      found = true;
    }
    node.visitChildren((child) {
      walk(child);
      return true;
    });
  }

  walk(
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  return found;
}

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets('loosely placed, each key sits over its segment', (tester) async {
    GlassNative(tester).install();
    await tester.pumpWidget(_app(Center(child: _segmented(_three))));
    await tester.pumpAndSettle();
    _keysOverView(tester);
  }, variant: _iOS);

  testWidgets('under a tight width, each key sits over its segment', (
    tester,
  ) async {
    GlassNative(tester).install();
    await tester.pumpWidget(
      _app(Center(child: SizedBox(width: 360, child: _segmented(_three)))),
    );
    await tester.pumpAndSettle();
    _keysOverView(tester);
  }, variant: _iOS);

  testWidgets('as a list child, each key sits over its segment', (
    tester,
  ) async {
    GlassNative(tester).install();
    await tester.pumpWidget(_app(ListView(children: [_segmented(_three)])));
    await tester.pumpAndSettle();
    _keysOverView(tester);
  }, variant: _iOS);

  testWidgets(
    'right to left, the keys run from the right over the segments, as the '
    'drawn control lays out',
    (tester) async {
      GlassNative(tester).install();
      await tester.pumpWidget(
        _app(Center(child: _segmented(_three)), direction: TextDirection.rtl),
      );
      await tester.pumpAndSettle();
      _keysOverView(tester, rtl: true);
    },
    variant: _iOS,
  );

  testWidgets(
    'right to left in a wide slot, the control sits at its right edge, as the '
    'drawn control does',
    (tester) async {
      GlassNative(tester).install();
      await tester.pumpWidget(
        _app(
          Center(
            child: SizedBox(
              key: const ValueKey('slot'),
              width: 360,
              child: _segmented(_three),
            ),
          ),
          direction: TextDirection.rtl,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byType(UiKitView)).right,
        tester.getRect(find.byKey(const ValueKey('slot'))).right,
      );
    },
    variant: _iOS,
  );

  testWidgets('titles edited in place reach native', (tester) async {
    final native = GlassNative(tester)..install();
    final titles = ['Day', 'Week', 'Month'];
    await tester.pumpWidget(_app(Center(child: _segmented(titles))));
    await tester.pumpAndSettle();
    titles[2] = 'Year';
    await tester.pumpWidget(_app(Center(child: _segmented(titles))));
    await tester.pumpAndSettle();
    expect(native.bar(_control)['segments'], ['Day', 'Week', 'Year']);
  }, variant: _iOS);

  testWidgets(
    'a pick native sent before a shorter list landed is dropped, never '
    'reported',
    (tester) async {
      final native = GlassNative(tester)..install();
      final heard = <int>[];
      Widget app(List<String> segments) => _app(
        Center(
          child: CloudySegmented(
            segments: segments,
            selectedIndex: 0,
            onSelected: heard.add,
          ),
        ),
      );
      await tester.pumpWidget(app(_three));
      await tester.pumpAndSettle();
      final gate = Completer<void>();
      native.updateGate = gate;
      await tester.pumpWidget(app(const ['Day', 'Week']));
      final errors = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = previous);
      await native.barEvent(_control, 'changed', {'value': 2});
      FlutterError.onError = previous;
      gate.complete();
      native.updateGate = null;
      await tester.pumpAndSettle();
      expect(heard, isEmpty);
      expect(errors, isEmpty);
    },
    variant: _iOS,
  );

  testWidgets(
    "malformed segmented metrics are reported once and leave the button's "
    'first frame at its own metrics',
    (tester) async {
      final native = GlassNative(tester)
        ..buttonMetrics = null
        ..support = {
          'available': true,
          'reduceTransparency': false,
          'metrics': {
            'button': cloudyMeasuredButtonMetrics,
            'segmented': {'font': 'thirteen'},
            'select': cloudyMeasuredSelectMetrics,
          },
        }
        ..install();
      final errors = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = previous);
      await tester.pumpWidget(
        _app(
          Center(
            child: CloudyButton(
              key: const ValueKey('b'),
              label: 'Save',
              onPressed: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      FlutterError.onError = previous;
      expect(errors, hasLength(1));
      expect(native.barCreated[_control], hasLength(1));
      final box = tester.getSize(find.byKey(const ValueKey('b')));
      expect(box.height, 32);
      expect(box.width, greaterThan(24.168));
    },
    variant: _iOS,
  );

  testWidgets(
    'a menu anchored on a segmented control opens without a refusal, its '
    'open state visual only',
    (tester) async {
      GlassNative(tester).install();
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          Center(
            child: CloudyMenu(
              open: true,
              onOpenChanged: (_) {},
              anchor: _segmented(_three),
              items: [CloudyMenuItem(label: 'Rename', onPressed: () {})],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_anyExpanded(tester), isFalse);
      semantics.dispose();
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  /// Native's pick of segment [picked] of [from], sent while the update to
  /// [to] is still on its way; returns what the app heard.
  Future<List<int>> race(
    WidgetTester tester,
    List<String> from,
    List<String> to,
    int picked,
  ) async {
    final native = GlassNative(tester)..install();
    final heard = <int>[];
    Widget app(List<String> segments) => _app(
      Center(
        child: CloudySegmented(
          segments: segments,
          selectedIndex: 0,
          onSelected: heard.add,
        ),
      ),
    );
    await tester.pumpWidget(app(from));
    await tester.pumpAndSettle();
    final gate = Completer<void>();
    native.updateGate = gate;
    await tester.pumpWidget(app(to));
    await native.barEvent(_control, 'changed', {'value': picked});
    gate.complete();
    native.updateGate = null;
    await tester.pumpAndSettle();
    return heard;
  }

  testWidgets(
    'a pick sent before new titles of the same count landed never reaches '
    'the app as a pick of a new title',
    (tester) async {
      expect(
        await race(tester, _three, const ['Mon', 'Tue', 'Wed'], 2),
        isEmpty,
      );
    },
    variant: _iOS,
  );

  testWidgets(
    'a pick sent before a longer list landed never reaches the app as a pick '
    'of a new title',
    (tester) async {
      expect(
        await race(tester, _three, const ['Year', 'Day', 'Week', 'Month'], 2),
        isEmpty,
      );
    },
    variant: _iOS,
  );

  testWidgets('a pick with the titles unchanged reaches the app', (
    tester,
  ) async {
    expect(await race(tester, _three, _three, 2), [2]);
  }, variant: _iOS);
}

const _three = ['Day', 'Week', 'Month'];
