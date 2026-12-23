// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The gallery the example opens on with no launch config: a home list of
// every check screen and one page per family group, a theme switch, and
// together every public family of the package on screen.
import 'dart:io';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui_example/gallery.dart';
import 'package:cloudy_xui_example/gallery_forms.dart';
import 'package:cloudy_xui_example/gallery_frame.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/inert.dart';

/// Every family the package's component map names that draws in the page,
/// plus the package's own public helpers that draw (the scroll-edge fade).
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
  CloudyCodeField,
  CloudyScrollFade,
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
const _rigs = [
  'phone',
  'check',
  'bars',
  'overlays',
  'panels',
  'controls',
  'alert',
];

final RegExp _crockford = RegExp(r'^[0-9A-HJKMNP-TV-Z]$');
final RegExp _space = RegExp(r'\s');

/// The pairing code rule run over the runes of one character: `-` and
/// whitespace runes skipped, any other non-ASCII rune refused, case folded,
/// `O` as `0`, `I` and `L` as `1`, anything else outside Crockford's base32
/// refused; the mapped runes join.
String? _pairingChar(String char) {
  final code = StringBuffer();
  for (final rune in char.runes) {
    final raw = String.fromCharCode(rune);
    if (raw == '-' || _space.hasMatch(raw)) continue;
    if (rune > 0x7f) return null;
    final upper = raw.toUpperCase();
    final mapped = switch (upper) {
      'O' => '0',
      'I' || 'L' => '1',
      _ => upper,
    };
    if (!_crockford.hasMatch(mapped)) return null;
    code.write(mapped);
  }
  return code.toString();
}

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

/// Types [chars] one at a time through the IME, as a soft keyboard does: each
/// replaces the selection and lands the caret after it.
Future<void> _typeInto(
  WidgetTester tester,
  Finder editable,
  String chars,
) async {
  for (final char in chars.characters) {
    final value = tester.widget<EditableText>(editable).controller.value;
    final selection = value.selection.isValid
        ? value.selection
        : TextSelection.collapsed(offset: value.text.length);
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: value.text.replaceRange(selection.start, selection.end, char),
        selection: TextSelection.collapsed(
          offset: selection.start + char.length,
        ),
      ),
    );
    await tester.pump();
  }
}

/// Serves [text] as the clipboard's content for one test.
void _clipboard(WidgetTester tester, String text) {
  final messenger = tester.binding.defaultBinaryMessenger
    ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
      switch (call.method) {
        case 'Clipboard.getData':
          return <String, Object?>{'text': text};
        case 'Clipboard.hasStrings':
          return <String, Object?>{'value': true};
      }
      return null;
    });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
}

/// Ctrl+V, the paste shortcut on Android, Linux and Windows; the clipboard
/// read resolves on the next frames.
Future<void> _paste(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

/// The forms page's pairing code field, focused.
Future<Finder> _pairField(WidgetTester tester) async {
  await _home(tester);
  await _open(tester, 'forms');
  final editable = find.descendant(
    of: find.byType(CloudyCodeField),
    matching: find.byType(EditableText),
  );
  await tester.showKeyboard(editable);
  await tester.pump();
  return editable;
}

String _code(WidgetTester tester, Finder editable) =>
    tester.widget<EditableText>(editable).controller.text;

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

  testWidgets('the forms page holds a text field row in a settings card of '
      'more than one row, and focusing it lights the band', (tester) async {
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      CloudyThemeBuilder(
        brightness: Brightness.dark,
        builder: (context, theme) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: theme,
          home: GalleryTheme(
            dark: true,
            onToggle: () {},
            child: RepaintBoundary(key: boundary, child: const FormsPage()),
          ),
        ),
      ),
    );
    await _settle(tester);
    final row = find.ancestor(
      of: find.byType(CloudyInput),
      matching: find.byType(CloudySettingRow),
    );
    expect(row, findsOneWidget, reason: 'one text field in a setting row');
    final card = find.ancestor(
      of: row,
      matching: find.byType(CloudySettingsCard),
    );
    expect(card, findsOneWidget, reason: 'in a settings card');
    expect(
      find.descendant(of: card, matching: find.byType(CloudySettingRow)),
      findsAtLeastNWidgets(2),
      reason: 'a card of more than one row',
    );
    final surface = find.descendant(
      of: row,
      matching: find.byKey(const ValueKey('cloudySettingSurface')),
    );
    final semantics = tester.ensureSemantics();
    final fieldNode = tester.getSemantics(
      find.descendant(of: row, matching: find.byType(EditableText)),
    );
    expect(fieldNode.label, 'Pool prefix', reason: 'the field is named');
    semantics.dispose();
    final palette = CloudyTokens.of(tester.element(card)).palette;
    int distance(Color a, Color b) {
      int ch(double v) => (v * 255).round();
      return [
        (ch(a.r) - ch(b.r)).abs(),
        (ch(a.g) - ch(b.g)).abs(),
        (ch(a.b) - ch(b.b)).abs(),
      ].reduce((x, y) => x > y ? x : y);
    }

    Future<Color> bandPixel() async {
      final origin = tester.getTopLeft(find.byKey(boundary));
      final rect = tester.getRect(surface).shift(-origin);
      final render =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final width = render.size.width.round();
      final data = (await tester.runAsync(() async {
        final image = await render.toImage();
        final bytes = await image.toByteData();
        image.dispose();
        return bytes!;
      }))!;
      final at = Offset(rect.left + 16.5, rect.center.dy);
      final i = (at.dy.floor() * width + at.dx.floor()) * 4;
      return Color.fromARGB(
        data.getUint8(i + 3),
        data.getUint8(i),
        data.getUint8(i + 1),
        data.getUint8(i + 2),
      );
    }

    final field = find.descendant(of: row, matching: find.byType(CloudyInput));
    await Scrollable.ensureVisible(tester.element(field), alignment: 0.5);
    await tester.pump(const Duration(milliseconds: 50));
    expect(distance(await bandPixel(), palette.surface1), 0, reason: 'rest');
    await tester.showKeyboard(field);
    // Focus lands a frame late; then the tint clock settles the band.
    await tester.pump();
    await tester.pump();
    await tester.pump(CloudyMotion.tint);
    await tester.pump(const Duration(milliseconds: 16));
    final editable = tester.widget<EditableText>(
      find.descendant(of: row, matching: find.byType(EditableText)),
    );
    expect(editable.focusNode.hasFocus, isTrue, reason: 'focused');
    expect(distance(await bandPixel(), palette.surface2), 0, reason: 'band');
  });

  // The composer's own send button sends on every platform and leaves the
  // field focused, whether a mouse, a stylus or a touch presses it: a press
  // outside the field drops its focus (a mouse or stylus press on every
  // platform, a touch on a desktop or the web), so the sample's button sits
  // in the field's tap region.
  for (final kind in [
    PointerDeviceKind.mouse,
    PointerDeviceKind.stylus,
    PointerDeviceKind.touch,
  ]) {
    testWidgets(
      'a ${kind.name} press on the Send button sends with the field still '
      'focused',
      (tester) async {
        tester.view.physicalSize = const Size(1290, 2796);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        await _home(tester);
        await _open(tester, 'forms');

        final send = find.widgetWithText(CloudyButton, 'Send');
        final composer = find.byWidgetPredicate(
          (w) => w is CloudyInput && w.minLines == 1 && w.maxLines == 6,
        );
        final field = find.descendant(
          of: composer,
          matching: find.byType(EditableText),
        );
        await tester.ensureVisible(send);
        await tester.pump();

        await tester.enterText(field, 'The deploy is paused until 14:00.');
        await tester.pump();
        final editable = tester.widget<EditableText>(field);
        expect(editable.focusNode.hasFocus, isTrue, reason: 'focused first');

        await tester.tap(send, kind: kind);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Note sent'), findsOneWidget, reason: 'the send ran');
        expect(
          editable.controller.text,
          isEmpty,
          reason: 'the send cleared it',
        );
        expect(
          editable.focusNode.hasFocus,
          isTrue,
          reason: 'the composer keeps focus on ${defaultTargetPlatform.name}',
        );
        // The toast's own 5000ms runs out before the test ends.
        await _settle(tester, const Duration(seconds: 6));
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.macOS,
        TargetPlatform.linux,
        TargetPlatform.windows,
        TargetPlatform.android,
        TargetPlatform.iOS,
      }),
    );
  }

  testWidgets('the pairing sample refuses non-ASCII look-alikes and keeps the '
      'ASCII mappings', (tester) async {
    final editable = await _pairField(tester);
    String code() => _code(tester, editable);
    final nel = String.fromCharCode(0x85);
    await _typeInto(tester, editable, 'ıſ$nel');
    expect(code(), '');
    await _typeInto(tester, editable, 'o');
    expect(code(), '0');
    await _typeInto(tester, editable, 'i');
    expect(code(), '01');
    await _typeInto(tester, editable, 'l');
    expect(code(), '011');
    await _typeInto(tester, editable, '-');
    expect(code(), '011');
    await _typeInto(tester, editable, ' ');
    expect(code(), '011');
    _clipboard(tester, 'abſcd');
    await _paste(tester);
    expect(code(), '011');
    _clipboard(tester, 'abıcd');
    await _paste(tester);
    expect(code(), '011');
    _clipboard(tester, 'ab${nel}cd');
    await _paste(tester);
    expect(code(), '011');
  });

  testWidgets('the pairing sample drops a dash in a paste into an empty '
      'field', (tester) async {
    final editable = await _pairField(tester);
    _clipboard(tester, 'abcd-efgh');
    await _paste(tester);
    expect(_code(tester, editable), 'ABCDEFGH');
  });

  testWidgets('the pairing sample drops spaces in a paste into an empty '
      'field', (tester) async {
    final editable = await _pairField(tester);
    _clipboard(tester, ' abcd efgh ');
    await _paste(tester);
    expect(_code(tester, editable), 'ABCDEFGH');
  });

  testWidgets('a paste holding a space beside a combining mark changes '
      'nothing', (tester) async {
    final editable = await _pairField(tester);
    _clipboard(tester, ' \u{301}abcd-efgh');
    await _paste(tester);
    expect(_code(tester, editable), '');
  });

  testWidgets('the pairing sample drops a space or dash typed over a cell', (
    tester,
  ) async {
    final editable = await _pairField(tester);
    final controller = tester.widget<EditableText>(editable).controller;
    await _typeInto(tester, editable, 'k7');
    expect(_code(tester, editable), 'K7');
    controller.selection = const TextSelection(baseOffset: 1, extentOffset: 2);
    await tester.pump();
    await _typeInto(tester, editable, ' ');
    expect(_code(tester, editable), 'K');
    controller.selection = const TextSelection(baseOffset: 0, extentOffset: 1);
    await tester.pump();
    await _typeInto(tester, editable, '-');
    expect(_code(tester, editable), '');
  });

  testWidgets("the pairing sample's per-character rule matches the pairing "
      'rule over every code point', (tester) async {
    await _pairField(tester);
    final rule = tester
        .widget<CloudyCodeField>(find.byType(CloudyCodeField))
        .normalize!;
    final divergences = <String>[];
    for (var cp = 0; cp <= 0x10ffff; cp++) {
      final char = String.fromCharCode(cp);
      final sample = rule(char);
      final expected = _pairingChar(char);
      if (sample != expected) {
        divergences.add(
          'U+${cp.toRadixString(16).toUpperCase().padLeft(4, '0')}: '
          'sample ${sample ?? 'null'}, expected ${expected ?? 'null'}',
        );
      }
    }
    expect(divergences, isEmpty);
  });

  testWidgets("the pairing sample's rule runs the pairing loop over a "
      "cluster's runes", (tester) async {
    await _pairField(tester);
    final rule = tester
        .widget<CloudyCodeField>(find.byType(CloudyCodeField))
        .normalize!;
    final cases = <(String, String?, String)>[
      (String.fromCharCodes([0x20, 0x301]), null, 'space + U+0301'),
      (String.fromCharCodes([0x2d, 0x301]), null, 'dash + U+0301'),
      ('\r\n', '', 'CRLF'),
      (String.fromCharCodes([0x41, 0x301]), null, 'A + U+0301'),
      (String.fromCharCodes([0x1f44d, 0x1f3fd]), null, 'emoji + skin tone'),
      (String.fromCharCodes([0x1f1fa, 0x1f1f8]), null, 'regional flag'),
    ];
    for (final (cluster, mapped, name) in cases) {
      expect(rule(cluster), mapped, reason: 'sample, $name');
      expect(_pairingChar(cluster), mapped, reason: 'expected, $name');
    }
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
