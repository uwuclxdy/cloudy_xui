// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The pager: the first page (prev disabled), a middle page and the last
// (next disabled) on a 420px row; a 358px row (a 390 viewport's page) of 20
// pages, where the count wraps above and the strip scrolls inside itself; the
// coarse strip on iOS; then a resting page hovered (held past the press
// clock) and the current page keyboard-focused, one golden per corner. Fine
// pointer (macOS) unless named; both brightnesses, both text scales, on the
// page and card grounds.
//
// ignore_for_file: discarded_futures
// goldenTest registers tests; awaiting each would deadlock the runner.
import 'package:alchemist/alchemist.dart';
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/golden_harness.dart';

void _noop(int _) {}

Widget _pager(int page, {double width = 420, int total = 12, int size = 5}) =>
    SizedBox(
      width: width,
      child: CloudyPagination(
        page: page,
        pageSize: size,
        total: total,
        noun: 'services',
        onPageChanged: _noop,
      ),
    );

Widget _three() => Column(
  mainAxisSize: MainAxisSize.min,
  spacing: CloudySpace.s3,
  children: [_pager(1), _pager(2), _pager(3)],
);

Finder _page(int n) => find.byKey(ValueKey(('cloudyPage', n)));

Future<Future<void> Function()?> _hover(WidgetTester tester) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: Offset.zero);
  await mouse.moveTo(tester.getCenter(_page(3)));
  await tester.pump();
  // Past the press clock: the hover grow settles with the tint inside it.
  await tester.pump(CloudyMotion.press + const Duration(milliseconds: 20));
  return mouse.removePointer;
}

Future<Future<void> Function()?> _focus(WidgetTester tester) async {
  FocusManager.instance.highlightStrategy =
      FocusHighlightStrategy.alwaysTraditional;
  // The harness's route scope takes the first Tab, so focus the current
  // page's own node directly; the strategy above makes it keyboard focus.
  Focus.of(
    tester.element(find.descendant(of: _page(2), matching: find.text('2'))),
  ).requestFocus();
  await tester.pump();
  return null;
}

void main() {
  goldenTest(
    'pagination',
    fileName: 'pagination',
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        ...cloudyCorners(
          namePrefix: 'pages',
          platform: TargetPlatform.macOS,
          childBuilder: _three,
        ),
        for (final brightness in Brightness.values) ...[
          cloudyScenario(
            name: 'narrow 358 ${brightness.name} 1.0x',
            brightness: brightness,
            textScaler: TextScaler.noScaling,
            platform: TargetPlatform.macOS,
            childBuilder: () => _pager(4, width: 358, total: 20, size: 1),
          ),
          cloudyScenario(
            name: 'coarse ${brightness.name} 1.0x',
            brightness: brightness,
            textScaler: TextScaler.noScaling,
            platform: TargetPlatform.iOS,
            childBuilder: () => _pager(2),
          ),
        ],
      ],
    ),
  );

  for (final brightness in Brightness.values) {
    for (final (scaleLabel, scaler) in cloudyGoldenScales) {
      for (final (state, interaction) in [
        ('hover', _hover),
        ('focused', _focus),
      ]) {
        goldenTest(
          'pagination page $state ${brightness.name} $scaleLabel',
          fileName: 'pagination_page_${state}_${brightness.name}_$scaleLabel',
          whilePerforming: interaction,
          builder: () => GoldenTestGroup(
            children: [
              cloudyScenario(
                name: state,
                brightness: brightness,
                textScaler: scaler,
                platform: TargetPlatform.macOS,
                singleGround: true,
                childBuilder: () => _pager(2),
              ),
            ],
          ),
        );
      }
    }
  }
}
