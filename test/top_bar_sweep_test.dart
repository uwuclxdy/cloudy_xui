// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The top bar never overflows and never lays a control over another, at
// every width and text scale: 320, 360 and 393 dp wide, text at 1.0, 1.3, 1.5,
// 2.0, 2.25, 2.5 and 3.0, on Android (coarse, no back), macOS and Windows
// (fine, `< Back` drawn), both directions, over fifteen bar shapes: 1890 cases.
// Each case checks what the bar draws on its first frame against the give-way
// order: a labelled action shows only its icon, then the trailing actions fold
// into one overflow menu, the last ones first, the CTA after every action, and
// only then does the title cut, each step taken only while the rest still
// does not fit. Every width the order is judged by is measured off a control
// laid out on its own (`helpers/top_bar_fit.dart`).
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/bar_samples.dart';
import 'helpers/top_bar_fit.dart';

const String _arabicTitle = 'الإعدادات العامة';
const String _arabicCta = 'التبديل إلى حساب التطوير الرئيسي';

final FitItem _search = iconItem('Search', CloudyIcons.search);
final FitItem _alerts = iconItem('Alerts', CloudyIcons.bell);

final List<FitItem> _sixIcons = [
  _search,
  _alerts,
  iconItem('Files', CloudyIcons.folder),
  iconItem('Grid', CloudyIcons.grid),
  iconItem('Settings', CloudyIcons.settings),
  iconItem('Delete', CloudyIcons.trash),
];

final List<FitShape> _shapes = [
  const FitShape('title', title: 'Deploys'),
  const FitShape('title and subtitle', title: 'Library', subtitle: 'Synced'),
  FitShape(
    'full',
    back: true,
    title: 'Library',
    subtitle: 'Synced',
    actions: [_search, _alerts],
    cta: textItem('Save'),
  ),
  FitShape(
    'drawer full',
    drawer: true,
    back: true,
    title: 'Library',
    subtitle: 'Synced',
    actions: [_search, _alerts],
    cta: textItem('Save'),
  ),
  FitShape(
    'long cta',
    drawer: true,
    title: 'Every change',
    actions: [_search, _alerts],
    cta: textItem('Save every change'),
  ),
  FitShape(
    'four icons',
    drawer: true,
    title: 'Inbox',
    actions: _sixIcons.take(4).toList(),
    cta: textItem('Save'),
  ),
  FitShape(
    'desktop labels',
    drawer: true,
    back: true,
    title: 'Deploys',
    actions: [textItem('Share link')],
    cta: textItem('Save every change'),
  ),
  FitShape(
    'six icons',
    drawer: true,
    title: 'Inbox',
    subtitle: 'Synced',
    actions: _sixIcons,
  ),
  FitShape(
    'six icons and back',
    back: true,
    title: 'Inbox',
    actions: _sixIcons,
  ),
  FitShape(
    'arabic',
    drawer: true,
    back: true,
    title: _arabicTitle,
    actions: [_search],
    cta: textItem(_arabicCta),
  ),
  FitShape(
    'long title',
    title: 'Workspace settings for the whole team',
    subtitle: 'Synced a minute ago',
    actions: [_search],
    cta: textItem('Save'),
  ),
  const FitShape(
    'long subtitle',
    title: 'Logs',
    subtitle: 'Streaming from the deploy server in eu-west',
  ),
  FitShape(
    'no title',
    actions: [_search, textItem('Share link')],
    cta: textItem('Save'),
  ),
  FitShape(
    'labels',
    title: 'Mail',
    actions: [textItem('Inbox'), textItem('Go')],
    cta: textItem('Save every change for this'),
  ),
  const FitShape(
    'disabled and emoji',
    title: 'Release',
    actions: [
      (label: 'Search', icon: CloudyIcons.search, enabled: false),
      (label: 'Promote', icon: null, enabled: true),
    ],
    cta: (label: '👩‍💻 Deploy', icon: null, enabled: false),
  ),
];

const List<double> _widths = [320, 360, 393];
const List<double> _scales = [1.0, 1.3, 1.5, 2.0, 2.25, 2.5, 3.0];
const List<TargetPlatform> _platforms = [
  TargetPlatform.android,
  TargetPlatform.macOS,
  TargetPlatform.windows,
];

/// Short of a layout rounding, wide of any real misfit.
const double _eps = 0.01;

/// What is wrong with the bar on screen for [shape], each problem a line.
Future<List<String>> _check(
  WidgetTester tester,
  FitShape shape,
  FitNaturals naturals, {
  required TargetPlatform platform,
  required double width,
  required double scale,
  required TextDirection direction,
}) async {
  final problems = <String>[];
  final taps = <String>[];
  sizeWindow(tester, width: width);
  await tester.pumpWidget(
    KeyedSubtree(
      key: UniqueKey(),
      child: barApp(
        Directionality(textDirection: direction, child: fitPage(shape, taps)),
        platform: platform,
        scaler: TextScaler.linear(scale),
      ),
    ),
  );
  for (Object? e; (e = tester.takeException()) != null;) {
    problems.add('reports ${'$e'.split('\n').first}');
  }
  final coarse = platform == TargetPlatform.android;
  final backDrawn = shape.back && drawsBackOn(platform);
  final bar = tester.getRect(find.byType(CloudyTopBar));
  final content = Rect.fromLTRB(
    bar.left + 16,
    bar.top + osTop,
    bar.right - 16,
    bar.bottom - 1,
  );
  final items = drawnItems(tester);

  // Every control at its own size, inside the bar, apart from the others.
  // Each draws 36; on a phone a labelled one grows when its 14px label's
  // 1.2 line (whole in the test font) and 1px edges need more, up to the
  // bar's content box.
  final grown = (14 * 1.2 * scale).roundToDouble() + 2;
  for (final item in items) {
    final height = coarse && item.labelled && grown > 36
        ? (grown < content.height ? grown : content.height)
        : 36.0;
    final natural = !item.labelled
        ? naturals.icon
        : item.kind == FitKind.back
        ? naturals.backLabelled
        : naturals.labelled[item.name]!;
    if ((item.box.width - natural).abs() > _eps ||
        (item.box.height - height).abs() > _eps) {
      problems.add(
        '${item.name} draws ${item.box.size}, not $natural x $height',
      );
    }
    if (item.box.left < content.left - _eps ||
        item.box.right > content.right + _eps ||
        item.box.top < content.top - _eps ||
        item.box.bottom > content.bottom + _eps) {
      problems.add('${item.name} ${item.box} leaves the bar $content');
    }
  }
  // Android's 48 ring reaches 6 past a 36 box, into the next one's: a tap
  // there goes to the nearer, and 4 apart keeps each box a target of its own.
  final apart = coarse ? 4.0 : 0.0;
  for (var i = 1; i < items.length; i++) {
    final a = items[i - 1];
    final b = items[i];
    if (b.box.left - a.box.right < apart - _eps) {
      problems.add('${a.name} ${a.box} and ${b.name} ${b.box} overlap');
    }
  }

  // The title and subtitle: inside the bar's content box, clear of every
  // control.
  for (final text in [?shape.title, ?shape.subtitle]) {
    final rect = tester.getRect(find.text(text));
    if (rect.top < content.top - _eps || rect.bottom > content.bottom + _eps) {
      problems.add('"$text" $rect leaves the bar $content');
    }
    for (final item in items) {
      if (rect.width > 0 &&
          rect.left < item.box.right - _eps &&
          item.box.left < rect.right - _eps) {
        problems.add('"$text" $rect lies over ${item.name} ${item.box}');
      }
    }
  }
  if (bar.height - osTop < 52 - _eps) {
    problems.add('the bar is ${bar.height - osTop} tall, under its 52');
  }

  // Which state of the give-way the bar is in.
  final ltr = direction == TextDirection.ltr;
  final reading = ltr ? items : items.reversed.toList();
  final back = items.where((i) => i.kind == FitKind.back).toList();
  final actions = [
    for (final i in reading)
      if (i.kind == FitKind.action) i.name,
  ];
  final labels = [for (final a in shape.actions) a.label];
  if (!(labels.length >= actions.length &&
      labels.take(actions.length).toList().join('|') == actions.join('|'))) {
    problems.add('the actions shown $actions are not the first of $labels');
  }
  final config = (
    backLabelled: back.isNotEmpty && back.single.labelled,
    shown: actions.length,
    // A bar with no CTA reads as one keeping it, as the order states it.
    ctaShown: shape.cta == null || items.any((i) => i.kind == FitKind.cta),
  );
  if (back.isEmpty == backDrawn) {
    problems.add('back drawn: ${back.isNotEmpty}, expected $backDrawn');
  }
  final folds = fitFolds(shape, config);
  final more = items.where((i) => i.kind == FitKind.overflow).length;
  if (more != (folds ? 1 : 0)) {
    problems.add('$more overflow buttons while folding: $folds');
  }
  final middle = drawnMiddle(tester, shape);
  final order = giveWayOrder(
    shape,
    backDrawn: backDrawn,
    naturals: naturals,
    middle: middle,
  );
  final j = order.indexOf(config);
  if (j < 0) {
    problems.add('$config is no state of the give-way order $order');
  } else {
    double need(FitConfig c) =>
        fitNeed(shape, c, naturals, backDrawn: backDrawn, middle: middle);
    final room = content.width;
    if (j > 0 && need(order[j - 1]) <= room + _eps) {
      problems.add(
        'gave way to $config while ${order[j - 1]} fits '
        '(${need(order[j - 1])} of $room)',
      );
    }
    final cut = [
      for (final text in [?shape.title, ?shape.subtitle])
        if (drawnCut(tester, text)) text,
    ];
    final fits = need(config) <= room + _eps;
    if (cut.isNotEmpty && j < order.length - 1) {
      problems.add('cut $cut before the last give-way step ($config)');
    }
    if (cut.isNotEmpty && fits) {
      problems.add('cut $cut though it fits (${need(config)} of $room)');
    }
    if (shape.hasMiddle && cut.isEmpty && need(config) > room + 1) {
      problems.add('nothing cut though ${need(config)} > $room');
    }
  }

  // A tap on each control's centre runs that control alone.
  for (final item in items) {
    if (item.kind == FitKind.menu || item.kind == FitKind.overflow) continue;
    taps.clear();
    await tester.tapAt(item.box.center);
    await tester.pump(const Duration(milliseconds: 50));
    final enabled =
        item.kind == FitKind.back ||
        [
          ?shape.cta,
          ...shape.actions,
        ].firstWhere((a) => a.label == item.name).enabled;
    final name = item.kind == FitKind.back ? 'back' : item.name;
    final expected = [if (enabled) name];
    if (taps.join('|') != expected.join('|')) {
      problems.add('a tap on ${item.name} ran $taps');
    }
  }
  for (Object? e; (e = tester.takeException()) != null;) {
    problems.add('reports ${'$e'.split('\n').first}');
  }
  return problems;
}

void main() {
  for (final shape in _shapes) {
    testWidgets('${shape.name}: no overflow, no overlap, the give-way order '
        'at every width, scale, platform and direction', (tester) async {
      final failures = <String>[];
      var cases = 0;
      for (final platform in _platforms) {
        for (final scale in _scales) {
          final naturals = await measureNaturals(
            tester,
            shape,
            platform: platform,
            scaler: TextScaler.linear(scale),
          );
          for (final width in _widths) {
            for (final direction in TextDirection.values) {
              cases++;
              final problems = await _check(
                tester,
                shape,
                naturals,
                platform: platform,
                width: width,
                scale: scale,
                direction: direction,
              );
              for (final p in problems) {
                failures.add(
                  '${platform.name} $width ${scale}x ${direction.name}: $p',
                );
              }
            }
          }
        }
      }
      expect(cases, _platforms.length * _scales.length * _widths.length * 2);
      expect(
        failures,
        isEmpty,
        reason:
            '${failures.length} problems in $cases cases; first:\n'
            '${failures.take(12).join('\n')}',
      );
    });
  }
}
