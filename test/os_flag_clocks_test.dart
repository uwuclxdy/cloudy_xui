// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The OS remove-animations flag (Android's "remove animations", the web's
// reduced motion through the engine) scales every `AnimationBehavior.normal`
// controller's `forward`, `reverse`, `animateTo` and `animateBack` to 5% of
// its duration. The package follows `MediaQuery` instead: a fade the web
// keeps under reduced motion plays whole, and an app forcing
// `MediaQuery(disableAnimations: false)` gets every move whole.
// Every implicit clock (`Animated*`, `TweenAnimationBuilder`) builds a normal
// controller unless the package gives it another.
import 'dart:io';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/moving.dart' show RenderCloudyTileTrack;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/chart_samples.dart';
import 'helpers/os_flags.dart';

/// Short of every 5% clock in the package (the longest, 440 ms, ends at
/// 22 ms) and inside every whole one (the shortest, `outNear`, 108 ms).
const Duration _probe = Duration(milliseconds: 25);

const String _entryPrefix = 'gallery:';

/// A gallery entry: a name the clock sweep attributes each clock to.
Widget _entry(String name, Widget child) =>
    KeyedSubtree(key: ValueKey('$_entryPrefix$name'), child: child);

/// One implicit clock in the tree: the gallery entry holding it, the SDK
/// widget it animates, and its controller.
typedef _Clock = ({String entry, String widget, AnimationController clock});

/// Whether [state] is the text-style clock `Material` wraps around its own
/// child: the SDK's clock, not the package's, so it keeps the flag's 5% cut.
/// Matched by the child's identity, so a package `AnimatedDefaultTextStyle`
/// never matches.
bool _isMaterialsOwn(ImplicitlyAnimatedWidgetState state) {
  final widget = state.widget;
  if (widget is! AnimatedDefaultTextStyle) return false;
  final material = state.context.findAncestorWidgetOfExactType<Material>();
  return material != null && identical(material.child, widget.child);
}

List<_Clock> _implicitClocks(WidgetTester tester) {
  final clocks = <_Clock>[];
  for (final state
      in tester.allStates.whereType<ImplicitlyAnimatedWidgetState>()) {
    if (_isMaterialsOwn(state)) continue;
    var entry = '(outside the gallery)';
    state.context.visitAncestorElements((element) {
      final key = element.widget.key;
      if (key is ValueKey<String> && key.value.startsWith(_entryPrefix)) {
        entry = key.value.substring(_entryPrefix.length);
        return false;
      }
      return true;
    });
    clocks.add((
      entry: entry,
      widget: state.widget.runtimeType.toString(),
      // The clock's behaviour is the subject under test, and the state
      // exposes its controller only to subclasses.
      // ignore: invalid_use_of_protected_member
      clock: state.controller,
    ));
  }
  return clocks;
}

/// The clocks of [entry], those whose widget's type name starts with [widget]
/// when given.
List<AnimationController> _clocksOf(
  WidgetTester tester,
  String entry, [
  String widget = '',
]) => [
  for (final c in _implicitClocks(tester))
    if (c.entry == entry && c.widget.startsWith(widget)) c.clock,
];

/// The app every test mounts: a tonal desktop platform (no native control,
/// no Android spring), the OS flag's `MediaQuery` unless [forceMotion].
Widget _app(Widget child, {bool forceMotion = false}) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: TargetPlatform.macOS),
  builder: forceMotion
      ? (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: false),
          child: child!,
        )
      : null,
  home: Scaffold(
    body: SingleChildScrollView(
      child: Padding(padding: const EdgeInsets.all(24), child: child),
    ),
  ),
);

const List<CloudyTableColumn> _columns = [
  CloudyTableColumn(label: 'Service', sortKey: 'service'),
  CloudyTableColumn(label: 'P50', numeric: true),
];

Widget _table({Set<Object> selected = const {}}) => CloudyDataTable(
  columns: _columns,
  rows: const [
    CloudyTableRow(key: 'a', cells: [Text('api'), Text('12ms')]),
    CloudyTableRow(key: 'b', cells: [Text('web'), Text('30ms')]),
  ],
  selected: selected,
  onSelectionChanged: (_) {},
  onSortChanged: (_) {},
);

Widget _tabs({int selected = 0}) => CloudyTabs(
  tabs: const [CloudyTab('One'), CloudyTab('Two')],
  selectedIndex: selected,
  onSelected: (_) {},
);

/// Every family that holds an implicit clock while shut, each under its name.
Map<String, Widget> _gallery() => {
  'tabs': _tabs(),
  'select': CloudySelect<String>(
    value: 'a',
    options: const [
      CloudySelectOption(value: 'a', label: 'Alpha'),
      CloudySelectOption(value: 'b', label: 'Beta'),
    ],
    onChanged: (_) {},
    semanticLabel: 'Pick',
  ),
  'toggle': CloudyToggle(
    value: false,
    onChanged: (_) {},
    semanticLabel: 'Sync',
  ),
  'checkbox': CloudyCheckbox(
    value: false,
    onChanged: (_) {},
    semanticLabel: 'Agree',
  ),
  'tab bar': SizedBox(
    height: 120,
    child: CloudyTabBar(
      items: const [
        CloudyTabBarItem(label: 'Home', icon: CloudyIcons.grid),
        CloudyTabBarItem(label: 'Files', icon: CloudyIcons.folder),
      ],
      selectedIndex: 0,
      onSelected: (_) {},
    ),
  ),
  'setting row': CloudySettingRow(
    label: 'Sync',
    value: true,
    onChanged: (_) {},
  ),
  'disclosure': const CloudyDisclosure(title: 'More', child: Text('Body')),
  'chart': SizedBox(width: 480, child: chartLineSample()),
  'callout': CloudyCallout(
    title: 'Card expires',
    body: 'Runs keep going until 7 september.',
    onDismiss: () {},
    dismissLabel: 'Dismiss the notice',
  ),
  'data table': SizedBox(width: 480, child: _table()),
  'card': CloudyCard(onTap: () {}, child: const Text('Card')),
  'segmented': CloudySegmented(
    segments: const ['Day', 'Week'],
    selectedIndex: 0,
    onSelected: (_) {},
  ),
  'swatch': CloudySwatch(
    color: cloudyMocha.accent,
    label: '--accent',
    semanticLabel: 'Accent',
    onTap: () {},
  ),
  'zoom image': const CloudyZoomImage(child: SizedBox(width: 80, height: 60)),
  'code block': CloudyCodeBlock(code: 'make deploy', onCopy: () {}),
  'button': CloudyButton(label: 'Save', onPressed: () {}),
};

Future<void> _pumpEntry(
  WidgetTester tester,
  String name,
  Widget child, {
  bool forceMotion = false,
}) => tester.pumpWidget(_app(_entry(name, child), forceMotion: forceMotion));

/// widget, or an `AnimationController` whose constructor never names
/// `AnimationBehavior.preserve`.
List<String> _shortenedClocks(Map<String, String> sources) {
  final implicit = RegExp(
    r'\b(Animated(Container|Opacity|Scale|Rotation|Align|DefaultTextStyle|'
    'Padding|Positioned|PositionedDirectional|Size|Slide|PhysicalModel|'
    'FractionallySizedBox|CrossFade|Switcher)|TweenAnimationBuilder)'
    r'(<[^>(]*>)?\(',
  );
  final controller = RegExp(r'\bAnimationController\(');
  final hits = <String>[];
  for (final e in sources.entries) {
    final code = e.value
        .split('\n')
        .map((line) => line.trimLeft().startsWith('//') ? '' : line)
        .join('\n');
    for (final m in implicit.allMatches(code)) {
      hits.add('${e.key}: ${m.group(0)}');
    }
    for (final m in controller.allMatches(code)) {
      var depth = 0;
      var end = m.end;
      for (; end < code.length; end++) {
        final ch = code[end];
        if (ch == '(') depth++;
        if (ch == ')') {
          if (depth == 0) break;
          depth--;
        }
      }
      final args = code.substring(m.end, end);
      if (!args.contains('AnimationBehavior.preserve')) {
        hits.add('${e.key}: AnimationController(${args.trim()})');
      }
    }
  }
  return hits;
}

void main() {
  group('no package clock the OS flag shortens', () {
    test('the scan flags each shape and passes its preserved form', () {
      expect(
        _shortenedClocks({
          'a.dart': 'final w = AnimatedOpacity(opacity: 1);',
          'b.dart': 'final w = TweenAnimationBuilder<Color?>(tween: t);',
          'c.dart': 'final c = AnimationController(vsync: this);',
          'd.dart':
              'final w = AnimatedOpacityPreserved(opacity: 1);\n'
              'final c = AnimationController(\n  vsync: this,\n'
              '  animationBehavior: AnimationBehavior.preserve,\n);\n'
              '// AnimatedContainer( in a comment\n'
              'final b = AnimatedBuilder(animation: a);',
        }),
        [
          'a.dart: AnimatedOpacity(',
          'b.dart: TweenAnimationBuilder<Color?>(',
          'c.dart: AnimationController(vsync: this)',
        ],
      );
    });

    test('lib/src builds none outside the preserved widgets', () {
      final sources = {
        for (final f in Directory('lib/src').listSync(recursive: true))
          if (f is File &&
              f.path.endsWith('.dart') &&
              !f.path.endsWith('preserved_clock.dart'))
            f.path: f.readAsStringSync(),
      };
      expect(sources, isNotEmpty);
      expect(_shortenedClocks(sources), isEmpty);
    });
  });

  // The sweep's own control: it must see an SDK implicit widget's clock and
  // read the SDK's default, or a green sweep proves nothing.
  testWidgets('the sweep reads a plain AnimatedOpacity as a normal clock', (
    tester,
  ) async {
    await _pumpEntry(
      tester,
      'control',
      const AnimatedOpacity(
        opacity: 1,
        duration: Duration(milliseconds: 100),
        child: SizedBox(width: 10, height: 10),
      ),
    );
    final clocks = _clocksOf(tester, 'control', 'AnimatedOpacity');
    expect(clocks, hasLength(1));
    expect(clocks.single.animationBehavior, AnimationBehavior.normal);
  });

  // The Material exception's own control: it skips only the clock Material
  // wraps around its child, never a package-built text style inside one.
  testWidgets('the sweep skips only the text style Material builds itself', (
    tester,
  ) async {
    await _pumpEntry(
      tester,
      'control',
      const Material(
        type: MaterialType.transparency,
        child: AnimatedDefaultTextStyle(
          style: TextStyle(fontSize: 12),
          duration: Duration(milliseconds: 100),
          child: SizedBox(width: 10, height: 10),
        ),
      ),
    );
    final entry = find.byKey(const ValueKey('${_entryPrefix}control'));
    final states = tester.stateList<ImplicitlyAnimatedWidgetState>(
      find.descendant(
        of: entry,
        matching: find.byWidgetPredicate((w) => w is AnimatedDefaultTextStyle),
      ),
    );
    // Material's own and the package-built one inside it.
    expect(states, hasLength(2));
    expect(states.where(_isMaterialsOwn), hasLength(1));
    final kept = _clocksOf(tester, 'control', 'AnimatedDefaultTextStyle');
    expect(kept, hasLength(1));
    expect(
      (states.firstWhere((s) => !_isMaterialsOwn(s)).widget
              as AnimatedDefaultTextStyle)
          .style
          .fontSize,
      12,
    );
  });

  testWidgets('every implicit clock of every family keeps its length under '
      'the OS flag', (tester) async {
    osRemoveAnimations(tester);
    final gallery = _gallery();
    await tester.pumpWidget(
      _app(
        Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [for (final e in gallery.entries) _entry(e.key, e.value)],
        ),
      ),
    );
    await tester.pumpAndSettle();
    // The copied check exists only after a copy.
    final copy = find.byKey(const ValueKey('cloudyCodeCopy'));
    await tester.ensureVisible(copy);
    await tester.pumpAndSettle();
    await tester.tap(copy);
    await tester.pump();

    final clocks = _implicitClocks(tester);
    final seen = {for (final c in clocks) c.entry};
    expect(
      gallery.keys.where((name) => !seen.contains(name)).toList(),
      isEmpty,
      reason: 'every gallery family should hold at least one implicit clock',
    );
    final normal = [
      for (final c in clocks)
        if (gallery.containsKey(c.entry) &&
            c.clock.animationBehavior != AnimationBehavior.preserve)
          '${c.entry}: ${c.widget}',
    ];
    expect(normal, isEmpty, reason: 'clocks the OS flag cuts to 5%');
    // The copied check holds 1200 ms before it clears.
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pumpAndSettle();
  });

  // An app forcing motion on over the OS flag gets every move whole.
  group('a forced-motion app gets the move whole under the OS flag', () {
    testWidgets('the tile of the tabs', (tester) async {
      osRemoveAnimations(tester);
      double left() => tester.allRenderObjects
          .whereType<RenderCloudyTileTrack>()
          .first
          .tile!
          .left;
      Future<void> pick(int selected) => _pumpEntry(
        tester,
        'tabs',
        _tabs(selected: selected),
        forceMotion: true,
      );
      await pick(1);
      await tester.pumpAndSettle();
      final second = left();
      await pick(0);
      await tester.pumpAndSettle();
      final first = left();
      expect(second, greaterThan(first));
      await pick(1);
      await tester.pump();
      await tester.pump(_probe);
      expect(left(), inExclusiveRange(first, second));
      await tester.pumpAndSettle();
    });
  });
}
