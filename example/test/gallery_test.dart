// The gallery the example opens on with no launch config: a home list of
// every check screen and one page per family group, a theme switch, and
// together every public family of the package on screen.
import 'dart:io';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/gallery.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/inert.dart';

/// Every family the package's component map names that draws in the page.
/// The bare CloudyToggle is not one: a labelled switch on a page is a
/// CloudySettingRow, which draws the switch itself.
const _families = <Type>[
  CloudyButton,
  CloudySegmented,
  CloudySlider,
  CloudySelect,
  CloudyMenu,
  CloudySpinner,
  CloudyProgress,
  CloudyPagination,
  CloudySettingRow,
  CloudySettingsCard,
  CloudyTopBar,
  CloudyTabBar,
  CloudyScaffold,
  CloudyPopover,
  CloudyCommandPalette,
  CloudyField,
  CloudyInput,
  CloudyCheckbox,
  CloudyTabs,
  CloudyTooltip,
  CloudyCard,
  CloudyTag,
  CloudyCallout,
  CloudyAvatar,
  CloudyBreadcrumb,
  CloudyDisclosure,
  CloudyDataTable,
  CloudyFilterBar,
  CloudyNavRail,
  CloudyEmptyState,
  CloudyStatCard,
  CloudyChart,
  CloudyMeter,
  CloudyRing,
  CloudySkeleton,
  CloudyKeycap,
  CloudyInfoTable,
  CloudyCopyChip,
  CloudyCodeBlock,
  CloudyCodeHead,
  CloudyProse,
  CloudyProseHeading,
  CloudyProseParagraph,
  CloudyProseList,
  CloudyProseQuote,
  CloudyLogView,
  CloudyDiffMark,
  CloudyAnnot,
  CloudyLabel,
  CloudyIcon,
  CloudyIconTile,
  CloudyImagePlaceholder,
  CloudyZoomImage,
  CloudySwatch,
  CloudySky,
  CloudySona,
];

/// The check screens the launch config picks today, each reachable from home.
const _rigs = ['check', 'bars', 'overlays', 'panels', 'controls', 'alert'];

Finder _entry(String id) => find.byKey(ValueKey(('galleryEntry', id)));

/// Every home entry's id, in the order the home lists them.
List<String> _entries(WidgetTester tester) => tester
    .widgetList(
      find.byWidgetPredicate((w) {
        final key = w.key;
        return key is ValueKey<(String, String)> &&
            key.value.$1 == 'galleryEntry';
      }, skipOffstage: false),
    )
    .map((w) => (w.key! as ValueKey<(String, String)>).value.$2)
    .toList();

/// A fixed settle window: a page may hold a running spinner, which never
/// settles, so every route and overlay change runs this long instead.
Future<void> _settle(
  WidgetTester tester, [
  Duration window = const Duration(seconds: 1),
]) async {
  for (
    var t = Duration.zero;
    t < window;
    t += const Duration(milliseconds: 50)
  ) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _home(WidgetTester tester) async {
  await tester.pumpWidget(const GalleryApp());
  await _settle(tester);
}

Future<void> _open(WidgetTester tester, String id) async {
  await tester.scrollUntilVisible(_entry(id), 200);
  await tester.tap(_entry(id));
  await _settle(tester);
}

Future<void> _back(WidgetTester tester) async {
  final navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
  navigator.pop();
  await _settle(tester);
}

/// The families no gallery source constructs: a family the package builds
/// inside another one (the sona in the nav rail's brand) is on screen without
/// the gallery placing it, so presence alone cannot show the gallery uses it.
List<Type> _unconstructed(Iterable<String> sources) {
  final text = sources.map(codeOnly).join('\n');
  return [
    for (final family in _families)
      if (!RegExp('\\b${'$family'.split('<').first}\\s*[<(]').hasMatch(text))
        family,
  ];
}

List<String> _gallerySources() => [
  for (final f in Directory('lib').listSync())
    if (f is File && RegExp(r'gallery\w*\.dart$').hasMatch(f.path))
      f.readAsStringSync(),
];

void main() {
  setUp(() => CloudyGlassSupport.debugOverride(available: false));
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets('home lists every check screen and at least one family page', (
    tester,
  ) async {
    await _home(tester);
    final ids = _entries(tester);
    for (final rig in _rigs) {
      expect(ids, contains(rig), reason: 'check screen $rig');
    }
    expect(ids.where((id) => !_rigs.contains(id)).toList(), [
      'data',
      'forms',
      'navigation',
      'content',
      'surfaces',
      'foundations',
    ], reason: 'the family pages, in home order');
    expect(ids.toSet(), hasLength(ids.length), reason: 'unique ids');
  });

  testWidgets('every family page builds cleanly and together they show every '
      'family', (tester) async {
    tester.view.physicalSize = const Size(1290, 2796);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await _home(tester);
    final pages = _entries(tester).where((id) => !_rigs.contains(id)).toList();
    final seen = <Type>{};
    void collect() {
      for (final family in _families) {
        // by class name, so a generic family matches whatever it is typed on
        // (`find.byType(CloudySelect)` matches only `CloudySelect<dynamic>`)
        final name = '$family'.split('<').first;
        final found = find.byWidgetPredicate(
          (w) => '${w.runtimeType}'.split('<').first == name,
          skipOffstage: false,
        );
        if (found.evaluate().isNotEmpty) seen.add(family);
      }
    }

    for (final page in pages) {
      await _open(tester, page);
      expect(tester.takeException(), isNull, reason: page);
      collect();
      // a page's drawer builds only once its menu opens it
      final menu = find.bySemanticsLabel('Menu');
      if (menu.evaluate().isNotEmpty) {
        await tester.tap(menu);
        await _settle(tester);
        expect(tester.takeException(), isNull, reason: '$page drawer');
        collect();
        await _back(tester);
      }
      await _back(tester);
      if (_entry(page).evaluate().isEmpty) {
        // an open popover claimed the pop: the next back pops the page
        await _back(tester);
      }
      expect(_entry(page), findsOneWidget, reason: 'back home from $page');
    }
    expect(
      _families.where((f) => !seen.contains(f)).toList(),
      isEmpty,
      reason: 'families on no gallery page',
    );
  });

  testWidgets('the forms page holds no loose switch: health checks is a '
      'setting row in a settings card', (tester) async {
    await _home(tester);
    await _open(tester, 'forms');
    final row = find.ancestor(
      of: find.text('Health checks', skipOffstage: false),
      matching: find.byType(CloudySettingRow, skipOffstage: false),
    );
    expect(row, findsOneWidget);
    expect(
      find.ancestor(
        of: row,
        matching: find.byType(CloudySettingsCard, skipOffstage: false),
      ),
      findsOneWidget,
    );
    expect(find.byType(CloudyToggle, skipOffstage: false), findsNothing);
  });

  testWidgets('the forms page holds no slider outside a setting row: the '
      'instance ceiling is a card row', (tester) async {
    await _home(tester);
    await _open(tester, 'forms');
    final slider = find.byType(CloudySlider, skipOffstage: false);
    expect(slider, findsOneWidget);
    expect(
      find.ancestor(
        of: slider,
        matching: find.byType(CloudyField, skipOffstage: false),
      ),
      findsNothing,
    );
    final row = find.ancestor(
      of: slider,
      matching: find.byType(CloudySettingRow, skipOffstage: false),
    );
    expect(row, findsOneWidget);
    expect(
      find.ancestor(
        of: row,
        matching: find.byType(CloudySettingsCard, skipOffstage: false),
      ),
      findsOneWidget,
    );
  });

  testWidgets('the trailing info table sample sits in a zero-padded card', (
    tester,
  ) async {
    await _home(tester);
    await _open(tester, 'content');
    final table = find.byWidgetPredicate(
      (w) => w is CloudyInfoTable && w.layout == CloudyInfoLayout.trailing,
      skipOffstage: false,
    );
    expect(table, findsOneWidget);
    final card = tester.widget<CloudyCard>(
      find
          .ancestor(
            of: table,
            matching: find.byType(CloudyCard, skipOffstage: false),
          )
          .first,
    );
    expect(
      card.padding,
      EdgeInsets.zero,
      reason: 'the app\'s shape: the rows bleed to the card\'s edges',
    );
    // The inset the table no longer carries lives on the sample's own title.
    expect(
      tester
          .widget<Padding>(
            find
                .ancestor(
                  of: find.text('Canary runner', skipOffstage: false),
                  matching: find.byType(Padding, skipOffstage: false),
                )
                .first,
          )
          .padding,
      const EdgeInsets.fromLTRB(
        CloudySpace.s5,
        CloudySpace.s5,
        CloudySpace.s5,
        0,
      ),
    );
  });

  testWidgets('the on-demand surfaces open from a gallery button', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1290, 2796);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await _home(tester);
    final pages = _entries(tester).where((id) => !_rigs.contains(id)).toList();
    final shown = <String>{};
    for (final page in pages) {
      await _open(tester, page);
      for (final (id, opened) in [
        ('toast', find.byType(CloudyToast)),
        ('modal', find.byType(CloudyModal)),
        ('alert', find.byType(CloudyModal)),
        ('sheet', find.byKey(const ValueKey('gallerySheetBody'))),
      ]) {
        final trigger = find.byKey(ValueKey(('galleryShow', id)));
        if (trigger.evaluate().isEmpty) continue;
        await tester.scrollUntilVisible(trigger, 200);
        await tester.tap(trigger);
        await _settle(tester);
        expect(opened, findsWidgets, reason: '$id from $page');
        shown.add(id);
        if (id != 'toast') await _back(tester);
        // a toast times out on its own
        await _settle(tester, const Duration(seconds: 8));
      }
      await _back(tester);
      if (_entry(page).evaluate().isEmpty) {
        // an open popover claimed the pop: the next back pops the page
        await _back(tester);
      }
    }
    expect(shown, {'toast', 'modal', 'alert', 'sheet'});
  });

  testWidgets('the theme switch flips the gallery between dark and light', (
    tester,
  ) async {
    await _home(tester);
    Brightness brightness() =>
        Theme.of(tester.element(find.byType(Scaffold).first)).brightness;
    expect(brightness(), Brightness.dark);
    await tester.tap(find.byKey(const ValueKey('galleryTheme')));
    await _settle(tester);
    expect(brightness(), Brightness.light);
    // every page follows the app's brightness, not only home
    for (final page in _entries(tester).where((id) => !_rigs.contains(id))) {
      await _open(tester, page);
      expect(
        Theme.of(tester.element(find.byType(Scaffold).last)).brightness,
        Brightness.light,
        reason: page,
      );
      await _back(tester);
      if (_entry(page).evaluate().isEmpty) {
        // an open popover claimed the pop: the next back pops the page
        await _back(tester);
      }
    }
  });

  test('the prose row\'s five families are in the gallery list', () {
    expect(
      _families,
      containsAll(<Type>[
        CloudyProse,
        CloudyProseHeading,
        CloudyProseParagraph,
        CloudyProseList,
        CloudyProseQuote,
      ]),
    );
  });

  test('every family is constructed in a gallery source', () {
    // controls: a source naming every family passes, one dropping a family
    // (or naming it only in a comment) fails
    final all = [for (final f in _families) 'final x = $f(1);'];
    expect(_unconstructed(all), isEmpty);
    final others = all.where((s) => !s.contains('CloudySona('));
    for (final leftover in [
      '',
      '// CloudySona(size: 12),',
      '/* CloudySona(size: 12) */',
      "final label = 'CloudySona(';",
    ]) {
      expect(_unconstructed([...others, leftover]), [
        CloudySona,
      ], reason: leftover);
    }
    expect(_unconstructed(_gallerySources()), isEmpty);
  });
}
