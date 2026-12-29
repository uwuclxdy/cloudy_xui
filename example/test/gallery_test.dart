// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The gallery the example opens on with no launch config: its list reaches
// every check screen, its switch turns the theme of what it opens, and its
// pages together use every part the package draws.
import 'dart:io';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/gallery.dart';
import 'package:cloudy_xui_example/show_pictures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/inert.dart';

/// Every part a page places, so that none is in the package and nowhere to be
/// seen.
const _families = <Type>[
  CloudyAnnot,
  CloudyAvatar,
  CloudyButton,
  CloudyCallout,
  CloudyCard,
  CloudyChart,
  CloudyCheckbox,
  CloudyCodeBlock,
  CloudyCodeField,
  CloudyCodeHead,
  CloudyCopyChip,
  CloudyDataTable,
  CloudyDiffMark,
  CloudyDisclosure,
  CloudyEmptyState,
  CloudyField,
  CloudyIcon,
  CloudyIconTile,
  CloudyImagePlaceholder,
  CloudyInfoTable,
  CloudyInput,
  CloudyLabel,
  CloudyLogView,
  CloudyMenuItem,
  CloudyMeter,
  CloudyProgress,
  CloudyProse,
  CloudyProseHeading,
  CloudyProseList,
  CloudyProseParagraph,
  CloudyProseQuote,
  CloudyRing,
  CloudyScrollFade,
  CloudySegmented,
  CloudySelect,
  CloudySettingRow,
  CloudySkeleton,
  CloudySky,
  CloudySlider,
  CloudySona,
  CloudySpinner,
  CloudyStatCard,
  CloudySwatch,
  CloudyTabBar,
  CloudyTabs,
  CloudyTag,
  CloudyTopBar,
  CloudyZoomImage,
];

const _rigs = ['check', 'bars', 'overlays', 'panels', 'controls', 'alert'];

/// The families no source of [sources] places.
List<Type> _unplaced(Iterable<String> sources) {
  final text = sources.map(codeOnly).join('\n');
  return [
    for (final family in _families)
      if (!RegExp(
        '\\b${'$family'.split('<').first}\\s*(?:<[^>]*>)?(?:\\.\\w+)?\\s*\\(',
      ).hasMatch(text))
        family,
  ];
}

Finder _entry(String id) =>
    find.byKey(ValueKey(('galleryEntry', id)), skipOffstage: false);

void main() {
  setUp(() => CloudyGlassSupport.debugOverride(available: false));
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets('the list reaches every check screen', (tester) async {
    await tester.pumpWidget(const GalleryApp());
    for (final rig in _rigs) {
      expect(_entry(rig), findsOneWidget, reason: rig);
    }
  });

  testWidgets('the switch turns the theme of the list and of what it opens', (
    tester,
  ) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(const GalleryApp());
    await tester.pump(const Duration(seconds: 1));
    Brightness at(Finder finder) => Theme.of(tester.element(finder)).brightness;
    // It starts as the phone is.
    expect(at(find.byType(GalleryHome)), Brightness.light);
    await tester.tap(find.byKey(const ValueKey('galleryTheme')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(at(find.byType(GalleryHome)), Brightness.dark);
    final page = find.byKey(const ValueKey(('galleryShow', 'pictures')));
    await tester.ensureVisible(page);
    await tester.pump();
    await tester.tap(page);
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(at(find.byType(ShowPictures)), Brightness.dark);
  });

  test('every part stands on a page', () {
    // The search finds a part that is placed, by whatever constructor, and
    // misses one that is only named.
    final all = [for (final f in _families) 'final x = $f(1);'];
    expect(_unplaced(all), isEmpty);
    final others = all.where((s) => !s.contains('CloudySona('));
    expect(_unplaced([...others, 'CloudySona.round(size: 12)']), isEmpty);
    for (final only in ['', '// CloudySona(size: 12)', "'CloudySona('"]) {
      expect(_unplaced([...others, only]), [CloudySona], reason: only);
    }
    expect(
      _unplaced([
        for (final file in Directory('lib').listSync(recursive: true))
          if (file is File && file.path.endsWith('.dart'))
            file.readAsStringSync(),
      ]),
      isEmpty,
    );
  });
}
