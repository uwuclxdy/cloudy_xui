// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The scroll-edge fade's platform length (32 on Android and iOS, 24 on every
// other platform), its full-strength centre in a box shorter than both
// windows, its dartdoc, and the package scrollers' silence about scrollbars
// on a phone. The crossfade is read off painted pixels over black and the
// mask's shader for a caller.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/bar_item.dart' show cloudyBarGlyphs;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';
import 'helpers/os_flags.dart';

const ValueKey<String> _boundary = ValueKey('boundary');
const ValueKey<String> _scroller = ValueKey('scroller');

double _fadeFor(TargetPlatform platform) =>
    platform == TargetPlatform.android || platform == TargetPlatform.iOS
    ? CloudySpace.s8
    : CloudySpace.s6;

/// The mask alpha at pixel [index] across a ramp of [fade] px, for a linear
/// window from clear at the edge to solid [fade] px in.
int _rampValue(int index, double fade) =>
    (255 * ((index + 0.5) / fade)).clamp(0, 255).round();

Widget _app(
  Widget child, {
  TargetPlatform platform = TargetPlatform.android,
  bool reduce = false,
  double textScale = 1,
}) {
  return MaterialApp(
    theme: buildCloudyTheme().copyWith(platform: platform),
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
          disableAnimations: reduce,
        ),
        child: Align(alignment: Alignment.topLeft, child: child),
      ),
    ),
  );
}

/// A bare fade over white content on a black ground: the captured red channel
/// is the mask's alpha.
Widget _direct({
  required Axis axis,
  required double length,
  required double cross,
  required TargetPlatform platform,
  BorderRadius? borderRadius,
  bool reduce = false,
  double textScale = 1,
}) {
  final vertical = axis == Axis.vertical;
  return _app(
    RepaintBoundary(
      key: _boundary,
      child: SizedBox(
        width: vertical ? cross : length,
        height: vertical ? length : cross,
        child: ColoredBox(
          color: const Color(0xFF000000),
          child: CloudyScrollFade(
            axis: axis,
            borderRadius: borderRadius,
            child: SingleChildScrollView(
              key: _scroller,
              scrollDirection: axis,
              child: SizedBox(
                width: vertical ? cross : 1000,
                height: vertical ? 1000 : cross,
                child: const ColoredBox(color: Color(0xFFFFFFFF)),
              ),
            ),
          ),
        ),
      ),
    ),
    platform: platform,
    reduce: reduce,
    textScale: textScale,
  );
}

Future<(ByteData, int, int)> _pixels(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_boundary),
  );
  final w = boundary.size.width.round();
  final h = boundary.size.height.round();
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData();
    image.dispose();
    return data!;
  });
  return (bytes!, w, h);
}

Future<void> _jumpTo(WidgetTester tester, double fraction) async {
  final position = tester
      .state<ScrollableState>(
        find
            .descendant(
              of: find.byKey(_scroller),
              matching: find.byType(Scrollable),
            )
            .first,
      )
      .position;
  position.jumpTo(position.maxScrollExtent * fraction);
  await tester.pump();
}

/// The painted alpha down the middle of a direct fixture of [axis], at each
/// pixel index along it.
Future<List<int>> _column(
  WidgetTester tester, {
  required Axis axis,
  required double length,
}) async {
  final (bytes, w, h) = await _pixels(tester);
  final n = length.round();
  final out = <int>[];
  for (var i = 0; i < n; i++) {
    out.add(
      axis == Axis.vertical
          ? bytes.getUint8(((i * w) + w ~/ 2) * 4)
          : bytes.getUint8(((h ~/ 2) * w + i) * 4),
    );
  }
  return out;
}

Future<List<int>> _shaderAlpha(
  WidgetTester tester,
  RenderShaderMask render,
  Axis axis,
  List<double> at,
) async {
  final size = render.size;
  final w = size.width.ceil();
  final h = size.height.ceil();
  final bytes = await tester.runAsync(() async {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawRect(
      Offset.zero & size,
      Paint()..shader = render.shaderCallback(Offset.zero & size),
    );
    final image = await recorder.endRecording().toImage(w, h);
    final data = await image.toByteData();
    image.dispose();
    return data!;
  });
  final length = axis == Axis.vertical ? h : w;
  return [
    for (final a in at)
      bytes!.getUint8(
        (axis == Axis.vertical
                    ? (a < 0 ? length + a : a).floor() * w + w ~/ 2
                    : (h ~/ 2) * w + (a < 0 ? length + a : a).floor()) *
                4 +
            3,
      ),
  ];
}

void _expectRampPoint(int actual, int index, double fade, String label) {
  expect(
    actual,
    closeTo(_rampValue(index, fade), 4),
    reason: '$label: pixel $index of a ${fade.round()}px ramp',
  );
}

void _expectOpenStart(List<int> column, double fade, String when) {
  for (final k in [
    0,
    (fade / 4).round(),
    (fade / 2).round(),
    fade.round() - 4,
    fade.round() - 1,
  ]) {
    _expectRampPoint(column[k], k, fade, '$when start');
  }
  expect(column[fade.round() + 2], greaterThanOrEqualTo(254));
}

void _expectOpenEnd(List<int> column, double fade, String when) {
  final length = column.length;
  for (final k in [
    0,
    (fade / 4).round(),
    (fade / 2).round(),
    fade.round() - 4,
    fade.round() - 1,
  ]) {
    _expectRampPoint(column[length - 1 - k], k, fade, '$when end');
  }
  expect(column[length - 1 - fade.round() - 2], greaterThanOrEqualTo(254));
}

void _expectSolidEdge(
  List<int> column, {
  required bool start,
  required String when,
}) {
  final probes = start
      ? [0, 4, column.length ~/ 4]
      : [column.length - 1, column.length - 5, column.length * 3 ~/ 4];
  for (final i in probes) {
    expect(
      column[i],
      greaterThanOrEqualTo(254),
      reason: '$when: ${start ? 'start' : 'end'} edge pixel $i is solid',
    );
  }
}

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  group('the fade length follows the platform', () {
    for (final platform in [
      TargetPlatform.android,
      TargetPlatform.iOS,
      TargetPlatform.macOS,
      TargetPlatform.windows,
      TargetPlatform.linux,
      TargetPlatform.fuchsia,
    ]) {
      for (final axis in Axis.values) {
        testWidgets(
          '${platform.name} ${axis.name}: 32 on a phone, 24 elsewhere, and '
          'each window opens alone or together',
          (tester) async {
            final fade = _fadeFor(platform);
            await tester.pumpWidget(
              _direct(axis: axis, length: 200, cross: 120, platform: platform),
            );
            await tester.pump();
            const length = 200.0;

            // At rest: the start is solid, the end fades over the window.
            var col = await _column(tester, axis: axis, length: length);
            _expectSolidEdge(col, start: true, when: 'rest');
            _expectOpenEnd(col, fade, 'rest');

            // Scrolled to the end: the end is solid, the start fades.
            await _jumpTo(tester, 1);
            col = await _column(tester, axis: axis, length: length);
            _expectOpenStart(col, fade, 'end');
            _expectSolidEdge(col, start: false, when: 'end');

            // In the middle: both windows open, the middle solid.
            await _jumpTo(tester, 0.5);
            col = await _column(tester, axis: axis, length: length);
            _expectOpenStart(col, fade, 'middle');
            _expectOpenEnd(col, fade, 'middle');
            expect(col[100], greaterThanOrEqualTo(254));
          },
        );
      }
    }

    for (final platform in [TargetPlatform.android, TargetPlatform.macOS]) {
      testWidgets(
        '${platform.name}: a rounded box fades over the same window as a '
        'square one',
        (tester) async {
          final fade = _fadeFor(platform);
          await tester.pumpWidget(
            _direct(
              axis: Axis.vertical,
              length: 200,
              cross: 120,
              platform: platform,
              borderRadius: BorderRadius.circular(CloudyRadii.r1),
            ),
          );
          await tester.pump();
          await _jumpTo(tester, 0.5);
          final col = await _column(tester, axis: Axis.vertical, length: 200);
          _expectOpenStart(col, fade, 'rounded middle');
          _expectOpenEnd(col, fade, 'rounded middle');
        },
      );
    }
  });

  group('a box shorter than both windows keeps its centre full', () {
    for (final platform in [TargetPlatform.android, TargetPlatform.macOS]) {
      final fade = _fadeFor(platform);
      final lengths = platform == TargetPlatform.android
          ? [4.0, 8.0, 20.0, 31.0, 33.0, 40.0, 50.0, 60.0, 63.0]
          : [4.0, 8.0, 20.0, 31.0, 33.0, 40.0, 47.0];
      for (final length in lengths) {
        for (final axis in Axis.values) {
          testWidgets(
            '${platform.name} ${axis.name} ${length.round()}px box: the '
            'centre pixels draw at full strength',
            (tester) async {
              await tester.pumpWidget(
                _direct(
                  axis: axis,
                  length: length,
                  cross: 120,
                  platform: platform,
                ),
              );
              await tester.pump();
              await _jumpTo(tester, 0.5);
              final col = await _column(tester, axis: axis, length: length);
              final n = length.round();
              final centre = n.isEven ? [n ~/ 2 - 1, n ~/ 2] : [n ~/ 2];
              for (final i in centre) {
                expect(
                  col[i],
                  255,
                  reason:
                      '${length.round()}px box: centre pixel $i (of '
                      '${fade.round()}px ramps) draws at full strength',
                );
              }
              for (var i = 0; i < n - 1; i++) {
                if (i < n ~/ 2) {
                  expect(
                    col[i],
                    lessThanOrEqualTo(col[i + 1] + 1),
                    reason:
                        '${length.round()}px box: pixel $i rises to the '
                        'centre',
                  );
                } else {
                  expect(
                    col[i],
                    greaterThanOrEqualTo(col[i + 1] - 1),
                    reason:
                        '${length.round()}px box: pixel $i falls from the '
                        'centre',
                  );
                }
              }
            },
          );
        }
      }
    }

    for (final platform in [TargetPlatform.android, TargetPlatform.macOS]) {
      for (final length in [20.0, 40.0, 63.0]) {
        testWidgets(
          '${platform.name} ${length.round()}px rounded box: its centre '
          'stays full and its corners whole',
          (tester) async {
            await tester.pumpWidget(
              _direct(
                axis: Axis.vertical,
                length: length,
                cross: 120,
                platform: platform,
                borderRadius: BorderRadius.circular(CloudyRadii.r1),
              ),
            );
            await tester.pump();
            await _jumpTo(tester, 0.5);
            final (bytes, w, _) = await _pixels(tester);
            final n = length.round();
            int at(int x, int y) => bytes.getUint8(((y * w) + x) * 4);
            for (final y in n.isEven ? [n ~/ 2 - 1, n ~/ 2] : [n ~/ 2]) {
              expect(at(w ~/ 2, y), 255, reason: 'rounded centre at $y');
            }
            // Just outside the 12px arc the cut leaves the corner whole.
            expect(at(0, 0), 255, reason: 'top-left corner arc');
            expect(at(w - 1, n - 1), 255, reason: 'bottom-right corner arc');
          },
        );
      }
    }
  });

  group('reduced motion and text scale keep the platform fade', () {
    for (final platform in [TargetPlatform.android, TargetPlatform.macOS]) {
      testWidgets('${platform.name}: the fade keeps its length under reduced '
          'motion', (tester) async {
        final fade = _fadeFor(platform);
        Future<void> check() async {
          await tester.pumpWidget(
            _direct(
              axis: Axis.vertical,
              length: 200,
              cross: 120,
              platform: platform,
              reduce: true,
            ),
          );
          await tester.pump();
          await _jumpTo(tester, 0.5);
          final col = await _column(tester, axis: Axis.vertical, length: 200);
          _expectOpenStart(col, fade, 'reduced');
          _expectOpenEnd(col, fade, 'reduced');
        }

        await check();
        osRemoveAnimations(tester);
        await tester.pump();
        await check();
      });
    }

    testWidgets('a log view at text scale 2.0 on Android fades over 32', (
      tester,
    ) async {
      final text = [
        for (var i = 0; i < 60; i++)
          '14:02:${i.toString().padLeft(2, '0')} line $i',
      ].join('\n');
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme().copyWith(platform: TargetPlatform.android),
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(width: 300, child: CloudyLogView(text: text)),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final mask = tester.renderObject<RenderShaderMask>(
        find.descendant(
          of: find.byKey(const ValueKey('cloudyLogFade')),
          matching: find.byType(ShaderMask),
        ),
      );
      const fade = CloudySpace.s8;
      final alpha = await _shaderAlpha(tester, mask, Axis.vertical, [
        0,
        fade - 4,
        fade + 2,
        -(fade - 2),
        -(fade + 3),
        -1,
      ]);
      expect(alpha[0], greaterThanOrEqualTo(250), reason: 'top closed');
      expect(alpha[1], greaterThanOrEqualTo(250), reason: 'top closed');
      expect(alpha[2], greaterThanOrEqualTo(250), reason: 'top closed');
      expect(alpha[3], closeTo(_rampValue((fade - 3).round(), fade), 5));
      expect(alpha[4], greaterThanOrEqualTo(250), reason: 'past the window');
      expect(alpha[5], lessThan(20), reason: 'the bottom edge is clear');
    });
  });

  test('the dartdoc states both lengths and why they differ', () {
    final source = File('lib/src/scroll_fade.dart').readAsStringSync();
    final at = source.indexOf('class CloudyScrollFade ');
    expect(at, greaterThan(0));
    final doc = source
        .substring(0, at)
        .split('\n')
        .reversed
        .skip(1)
        .takeWhile((l) => l.trimLeft().startsWith('///'))
        .toList()
        .reversed
        .join('\n');
    expect(doc, contains('32'));
    expect(doc, contains('24'));
    expect(doc, contains('Android'));
    expect(doc, contains('iOS'));
    expect(doc, contains('scrollbar'));
  });

  group('no package scroller draws a scrollbar on a phone', () {
    Widget app(Widget child, TargetPlatform platform) => MaterialApp(
      theme: buildCloudyTheme().copyWith(platform: platform),
      home: Scaffold(body: child),
    );

    final cases =
        <(String, Finder, Future<void> Function(WidgetTester, TargetPlatform))>[
          (
            'modal body',
            find.byKey(const ValueKey('cloudyModalBody')),
            (tester, platform) async {
              await tester.pumpWidget(
                app(
                  Builder(
                    builder: (context) => Align(
                      alignment: Alignment.topLeft,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => showCloudyModal<void>(
                          context: context,
                          builder: (context) => const CloudyModal(
                            head: Text('Release notes'),
                            body: SizedBox(height: 2000, child: Text('notes')),
                          ),
                        ),
                        child: const SizedBox(
                          width: 80,
                          height: 80,
                          child: Text('Open'),
                        ),
                      ),
                    ),
                  ),
                  platform,
                ),
              );
              await tester.tap(find.text('Open'));
              await tester.pumpAndSettle();
            },
          ),
          (
            'log view',
            find.byKey(const ValueKey('cloudyLogScroll')),
            (tester, platform) async {
              final text = [for (var i = 0; i < 60; i++) 'line $i'].join('\n');
              await tester.pumpWidget(
                app(
                  SizedBox(width: 300, child: CloudyLogView(text: text)),
                  platform,
                ),
              );
              await tester.pumpAndSettle();
            },
          ),
          (
            'code block',
            find.byKey(const ValueKey('cloudyCodePre')),
            (tester, platform) async {
              await tester.pumpWidget(
                app(
                  SizedBox(
                    width: 300,
                    child: CloudyCodeBlock(
                      code: 'kubectl rollout restart ${'x' * 200}',
                      fileName: 'deploy.sh',
                    ),
                  ),
                  platform,
                ),
              );
              await tester.pumpAndSettle();
            },
          ),
          (
            'data table wrap',
            find.byKey(const ValueKey('cloudyTableWrap')),
            (tester, platform) async {
              await tester.pumpWidget(
                app(
                  const SizedBox(
                    width: 200,
                    child: CloudyDataTable(
                      columns: [
                        CloudyTableColumn(label: 'Service'),
                        CloudyTableColumn(label: 'Region'),
                        CloudyTableColumn(label: 'Owner'),
                        CloudyTableColumn(label: 'P50', numeric: true),
                      ],
                      rows: [
                        CloudyTableRow(
                          key: 'a',
                          cells: [
                            Text('api-gateway'),
                            Text('us-east-1'),
                            Text('platform team'),
                            Text('12ms'),
                          ],
                        ),
                        CloudyTableRow(
                          key: 'b',
                          cells: [
                            Text('billing-sync'),
                            Text('eu-central-1'),
                            Text('payments team'),
                            Text('44ms'),
                          ],
                        ),
                      ],
                    ),
                  ),
                  platform,
                ),
              );
              await tester.pumpAndSettle();
            },
          ),
          (
            'pagination strip',
            find.byKey(const ValueKey('cloudyPaginationStrip')),
            (tester, platform) async {
              await tester.pumpWidget(
                app(
                  SizedBox(
                    width: 120,
                    child: CloudyPagination(
                      page: 1,
                      pageSize: 1,
                      total: 30,
                      noun: 'services',
                      onPageChanged: (_) {},
                    ),
                  ),
                  platform,
                ),
              );
              await tester.pumpAndSettle();
            },
          ),
          (
            'nav rail',
            find.descendant(
              of: find.byKey(const ValueKey('cloudyNavRail')),
              matching: find.byType(SingleChildScrollView),
            ),
            (tester, platform) async {
              await tester.pumpWidget(
                app(
                  SizedBox(
                    height: 300,
                    child: CloudyNavRail(
                      groups: [
                        for (var g = 0; g < 2; g++)
                          CloudyNavGroup(
                            label: 'group $g',
                            items: [
                              for (var i = 0; i < 20; i++)
                                CloudyNavItem('Row $g-$i'),
                            ],
                          ),
                      ],
                      selectedIndex: 0,
                      onSelected: (_) {},
                    ),
                  ),
                  platform,
                ),
              );
              await tester.pumpAndSettle();
            },
          ),
          (
            'multiline input composer',
            find.byType(EditableText),
            (tester, platform) async {
              final controller = TextEditingController(
                text: [for (var i = 0; i < 10; i++) 'line $i'].join('\n'),
              );
              addTearDown(controller.dispose);
              await tester.pumpWidget(
                app(
                  SizedBox(
                    width: 320,
                    child: CloudyInput(
                      controller: controller,
                      variant: CloudyInputVariant.multiline,
                      minLines: 1,
                      maxLines: 6,
                    ),
                  ),
                  platform,
                ),
              );
              await tester.pumpAndSettle();
            },
          ),
        ];

    for (final (platform, glass) in [
      (TargetPlatform.android, null),
      (TargetPlatform.iOS, false),
      (TargetPlatform.iOS, true),
    ]) {
      final label = platform == TargetPlatform.iOS
          ? (glass! ? 'iOS with glass' : 'iOS without glass')
          : 'Android';
      for (final (name, root, pump) in cases) {
        testWidgets('$name on $label', (tester) async {
          if (platform == TargetPlatform.iOS) {
            final native = GlassNative(tester);
            if (!glass!) {
              native.support = {
                'available': false,
                'reduceTransparency': false,
              };
            }
            native.install();
            if (name == 'pagination strip') {
              await tester.runAsync(
                () => cloudyBarGlyphs([
                  CloudyIcons.chevronLeft,
                  CloudyIcons.chevronRight,
                ]),
              );
            }
          }
          await pump(tester, platform);
          final scrollable = tester.state<ScrollableState>(
            find.descendant(of: root, matching: find.byType(Scrollable)).first,
          );
          expect(
            scrollable.position.maxScrollExtent,
            greaterThan(0),
            reason: '$name overflows',
          );
          scrollable.position.jumpTo(scrollable.position.maxScrollExtent / 2);
          await tester.pump();
          await tester.pumpAndSettle();
          expect(
            find.byWidgetPredicate((w) => w is Scrollbar || w is RawScrollbar),
            findsNothing,
            reason: '$name draws no scrollbar on $label',
          );
        });
      }
    }
  });
}
