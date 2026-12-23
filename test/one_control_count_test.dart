// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The one-control check under a tooltip counts a control by what it is: a
// node with a control's role and an enabled state is a control even while it
// can do nothing yet, drawn (Android) and native (iOS 26+) alike. What is not
// a control (a disabled meter carries an enabled state and no role), or is
// one control however many nodes it builds, stays unrefused.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

const _both = TargetPlatformVariant({
  TargetPlatform.iOS,
  TargetPlatform.android,
});

const Map<String, Object?> _measured = {
  'available': true,
  'reduceTransparency': false,
  'controls': {
    'switch': {'width': 63.0, 'height': 28.0},
  },
};

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Scaffold(
    body: Center(
      child: SizedBox(
        width: 480,
        child: CloudyTooltip(message: 'More', child: child),
      ),
    ),
  ),
);

Widget _row(List<Widget> children) =>
    Row(mainAxisSize: MainAxisSize.min, children: children);

Widget _detector() =>
    GestureDetector(onTap: () {}, child: const SizedBox(width: 60, height: 44));

Widget _roleTap(Widget child) =>
    Semantics(button: true, label: 'Go', onTap: () {}, child: child);

/// What mounting [child] under the tooltip threw, if anything.
Future<Object?> _thrown(WidgetTester tester, Widget child) async {
  GlassNative(tester)
    ..support = Map.of(_measured)
    ..install();
  await tester.pumpWidget(_app(child));
  await tester.pumpAndSettle();
  return tester.takeException();
}

/// The tooltip's own refusal, never any other error.
final Matcher _refusal = isA<FlutterError>().having(
  (e) => e.message,
  'message',
  startsWith('CloudyTooltip wraps exactly one trigger.\n'),
);

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  final refused = <String, Widget Function()>{
    'a disabled button and a disabled toggle': () => _row(const [
      CloudyButton(label: 'Go', onPressed: null),
      CloudyToggle(value: false, onChanged: null, semanticLabel: 'Wi-Fi'),
    ]),
    'a segmented control and a disabled button': () => _row([
      CloudySegmented(
        segments: const ['Day', 'Week'],
        selectedIndex: 0,
        onSelected: (_) {},
      ),
      const CloudyButton(label: 'Go', onPressed: null),
    ]),
    'two tabs controls': () => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final tabs in const [
          [CloudyTab('Day'), CloudyTab('Week')],
          [CloudyTab('Open'), CloudyTab('Closed')],
        ])
          CloudyTabs(tabs: tabs, selectedIndex: 0, onSelected: (_) {}),
      ],
    ),
    'a control with only a custom action beside a button': () => _row([
      Semantics(
        container: true,
        label: 'Mail',
        customSemanticsActions: {
          const CustomSemanticsAction(label: 'Archive'): () {},
        },
        child: const SizedBox(width: 60, height: 44),
      ),
      CloudyButton(label: 'Go', onPressed: () {}),
    ]),
    'a tappable card around an InkWell': () => CloudyCard(
      semanticLabel: 'One',
      onTap: () {},
      child: InkWell(onTap: () {}, child: const Text('Open')),
    ),
    'a tappable card around a caption and an InkWell': () => CloudyCard(
      semanticLabel: 'One',
      onTap: () {},
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Caption'),
          InkWell(onTap: () {}, child: const Text('Open')),
        ],
      ),
    ),
    'a reorderable list of two rows': () => ReorderableListView(
      shrinkWrap: true,
      onReorderItem: (_, _) {},
      children: const [
        ListTile(key: ValueKey(1), title: Text('a')),
        ListTile(key: ValueKey(2), title: Text('b')),
      ],
    ),
    'a tap node around a button scaled inside it': () => Semantics(
      container: true,
      onTap: () {},
      child: Transform.scale(
        scale: 0.5,
        child: CloudyButton(label: 'Go', onPressed: () {}),
      ),
    ),
  };
  for (final MapEntry(key: name, value: build) in refused.entries) {
    testWidgets('a tooltip around $name is refused', (tester) async {
      final semantics = tester.ensureSemantics();
      expect(await _thrown(tester, build()), _refusal);
      semantics.dispose();
    }, variant: _both);
  }

  final counted = <String, Widget Function()>{
    'two tappable swatches': () => _row([
      CloudySwatch(color: Colors.red, semanticLabel: 'Red', onTap: () {}),
      CloudySwatch(color: Colors.blue, semanticLabel: 'Blue', onTap: () {}),
    ]),
    'two tappable cards': () => _row([
      CloudyCard(semanticLabel: 'One', onTap: () {}),
      CloudyCard(semanticLabel: 'Two', onTap: () {}),
    ]),
    'a tap node with no role over a detector filling it': () =>
        Semantics(container: true, onTap: () {}, child: _detector()),
    'a tap with a role around a button filling it': () => Semantics(
      container: true,
      button: true,
      onTap: () {},
      child: CloudyButton(label: 'Go', onPressed: () {}),
    ),
    'two taps with a role, each around a custom action node': () => _row([
      for (final label in const ['x', 'y'])
        _roleTap(
          Semantics(
            container: true,
            label: label,
            customSemanticsActions: {
              const CustomSemanticsAction(label: 'Archive'): () {},
            },
            child: const SizedBox(width: 60, height: 44),
          ),
        ),
    ]),
    'two taps with a role, each around a labelled container': () => _row([
      for (final label in const ['x', 'y'])
        _roleTap(
          Semantics(
            container: true,
            label: label,
            child: const SizedBox(width: 60, height: 44),
          ),
        ),
    ]),
  };
  final countedThree = <String, Widget Function()>{
    'a tap with a role over a scaled detector, beside one filling': () => _row([
      _roleTap(Transform.scale(scale: 0.5, child: _detector())),
      _roleTap(_detector()),
    ]),
    'a tap with a role over a shifted detector, beside one filling': () => _row(
      [
        _roleTap(
          Transform.translate(offset: const Offset(10, 0), child: _detector()),
        ),
        _roleTap(_detector()),
      ],
    ),
    'a tap with a role over an inset detector, beside one filling': () => _row([
      _roleTap(Padding(padding: const EdgeInsets.all(8), child: _detector())),
      _roleTap(_detector()),
    ]),
    'a tap with a role over a detector adding a long press, beside one filling':
        () => _row([
          _roleTap(
            GestureDetector(
              onTap: () {},
              onLongPress: () {},
              child: const SizedBox(width: 60, height: 44),
            ),
          ),
          _roleTap(_detector()),
        ]),
  };
  for (final (expected, shapes) in [(2, counted), (3, countedThree)]) {
    for (final MapEntry(key: name, value: build) in shapes.entries) {
      testWidgets('a tooltip around $name counts $expected controls', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        final thrown = await _thrown(tester, build());
        expect(thrown, _refusal);
        expect(
          (thrown! as FlutterError).message,
          contains('Its child holds $expected controls,'),
        );
        semantics.dispose();
      }, variant: _both);
    }
  }

  final kept = <String, Widget Function()>{
    'a disabled button alone': () =>
        const CloudyButton(label: 'Go', onPressed: null),
    'a disabled select alone': () => const CloudySelect<String>(
      value: 'a',
      options: [CloudySelectOption(value: 'a', label: 'Alpha')],
      onChanged: null,
    ),
    'a disabled input alone': () =>
        const CloudyInput(placeholder: 'Name', enabled: false),
    'a switch setting row (its switch excluded)': () => CloudySettingsCard(
      rows: [CloudySettingRow(label: 'Alerts', value: true, onChanged: (_) {})],
    ),
    'a disabled switch setting row': () => const CloudySettingsCard(
      rows: [CloudySettingRow(label: 'Alerts', value: true)],
    ),
    'a field merging an input': () => const CloudyField(
      label: 'Name',
      hint: 'Yours',
      child: CloudyInput(placeholder: 'Name'),
    ),
    'a field merging a disabled button': () => const CloudyField(
      label: 'Run',
      child: CloudyButton(label: 'Go', onPressed: null),
    ),
    'a labelled container beside a disabled button': () => _row([
      Semantics(container: true, label: 'beta', child: const Text('β')),
      const CloudyButton(label: 'Go', onPressed: null),
    ]),
    'a disabled meter beside a button': () => _row([
      const SizedBox(
        width: 200,
        child: CloudyMeter(
          label: 'Disk',
          value: 0.4,
          valueText: '40%',
          enabled: false,
        ),
      ),
      CloudyButton(label: 'Clean', onPressed: () {}),
    ]),
    'a segmented control alone': () => CloudySegmented(
      segments: const ['Day', 'Week'],
      selectedIndex: 0,
      onSelected: (_) {},
    ),
    'one tabs control alone': () => CloudyTabs(
      tabs: const [CloudyTab('Day'), CloudyTab('Week')],
      selectedIndex: 0,
      onSelected: (_) {},
    ),
    'an unlabelled Material checkbox': () =>
        Checkbox(value: false, onChanged: (_) {}),
    'an unlabelled Material switch': () =>
        Switch(value: false, onChanged: (_) {}),
    'an unlabelled Material radio': () => RadioGroup<int>(
      groupValue: 0,
      onChanged: (_) {},
      child: const Radio<int>(value: 0),
    ),
    'an unlabelled Material icon button': () =>
        IconButton(onPressed: () {}, icon: const Icon(Icons.add)),
    'a Semantics tap over a GestureDetector': () => Semantics(
      button: true,
      label: 'Go',
      onTap: () {},
      child: GestureDetector(
        onTap: () {},
        child: const SizedBox(width: 60, height: 44),
      ),
    ),
    'a tappable swatch alone': () =>
        CloudySwatch(color: Colors.red, semanticLabel: 'Red', onTap: () {}),
    'a tappable card alone': () =>
        CloudyCard(semanticLabel: 'One', onTap: () {}),
    'a Material list tile alone': () =>
        ListTile(title: const Text('Wi-Fi'), onTap: () {}),
    'a Material switch list tile': () => SwitchListTile(
      title: const Text('Wi-Fi'),
      value: false,
      onChanged: (_) {},
    ),
    'a Material checkbox list tile': () => CheckboxListTile(
      title: const Text('Wi-Fi'),
      value: false,
      onChanged: (_) {},
    ),
    'a custom action on a button': () => Semantics(
      customSemanticsActions: {
        const CustomSemanticsAction(label: 'Archive'): () {},
      },
      child: CloudyButton(label: 'Go', onPressed: () {}),
    ),
    'a detector around a segmented control': () => GestureDetector(
      onTap: () {},
      child: CloudySegmented(
        segments: const ['Day', 'Week'],
        selectedIndex: 0,
        onSelected: (_) {},
      ),
    ),
    'a Semantics tap around a segmented control': () => Semantics(
      onTap: () {},
      child: CloudySegmented(
        segments: const ['Day', 'Week'],
        selectedIndex: 0,
        onSelected: (_) {},
      ),
    ),
    'a tap around an empty text and a button': () => Semantics(
      onTap: () {},
      child: _row([
        const Text(''),
        CloudyButton(label: 'Go', onPressed: () {}),
      ]),
    ),
    'a tap around a focusable box and a button': () => Semantics(
      onTap: () {},
      child: _row([
        const Focus(child: SizedBox(width: 20, height: 20)),
        CloudyButton(label: 'Go', onPressed: () {}),
      ]),
    ),
    'a tap around an undescribed image and a button': () => Semantics(
      onTap: () {},
      child: _row([
        Semantics(image: true, child: const SizedBox(width: 20, height: 20)),
        CloudyButton(label: 'Go', onPressed: () {}),
      ]),
    ),
    'a tap around a progress indicator and a button': () => Semantics(
      onTap: () {},
      child: _row([
        const SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(value: 0.5),
        ),
        CloudyButton(label: 'Go', onPressed: () {}),
      ]),
    ),
    'a tap around a text blocked by a button': () => Semantics(
      onTap: () {},
      child: Stack(
        children: [
          const Text('Under'),
          BlockSemantics(
            child: CloudyButton(label: 'Go', onPressed: () {}),
          ),
        ],
      ),
    ),
    'a detector around a tappable card': () => GestureDetector(
      onTap: () {},
      child: CloudyCard(semanticLabel: 'One', onTap: () {}),
    ),
    'a custom action node around a button': () => Semantics(
      container: true,
      customSemanticsActions: {
        const CustomSemanticsAction(label: 'Archive'): () {},
      },
      child: CloudyButton(label: 'Go', onPressed: () {}),
    ),
    'an empty custom action map beside a button': () => _row([
      Semantics(
        container: true,
        label: 'Mail',
        customSemanticsActions: const {},
        child: const SizedBox(width: 60, height: 44),
      ),
      CloudyButton(label: 'Go', onPressed: () {}),
    ]),
    'a tappable card around a custom action node': () => CloudyCard(
      semanticLabel: 'One',
      onTap: () {},
      child: Semantics(
        container: true,
        customSemanticsActions: {
          const CustomSemanticsAction(label: 'Archive'): () {},
        },
        child: const Text('Open'),
      ),
    ),
    'a Material button around a custom action node': () => ElevatedButton(
      onPressed: () {},
      child: Semantics(
        container: true,
        customSemanticsActions: {
          const CustomSemanticsAction(label: 'Archive'): () {},
        },
        child: const Text('Open'),
      ),
    ),
    'a reorderable list of one row beside a button': () => _row([
      SizedBox(
        width: 200,
        child: ReorderableListView(
          shrinkWrap: true,
          onReorderItem: (_, _) {},
          children: const [ListTile(key: ValueKey(1), title: Text('a'))],
        ),
      ),
      CloudyButton(label: 'Go', onPressed: () {}),
    ]),
    'a Material list tile with its own tap and a switch': () => ListTile(
      title: const Text('Wi-Fi'),
      onTap: () {},
      trailing: Switch(value: false, onChanged: (_) {}),
    ),
    'a Material InkWell around a checkbox and its text': () => InkWell(
      onTap: () {},
      child: _row([
        Checkbox(value: false, onChanged: (_) {}),
        const Text('Accept'),
      ]),
    ),
  };
  for (final MapEntry(key: name, value: build) in kept.entries) {
    testWidgets('a tooltip around $name is not refused', (tester) async {
      final semantics = tester.ensureSemantics();
      expect(await _thrown(tester, build()), isNull);
      semantics.dispose();
    }, variant: _both);
  }

  // A busy button's ring never settles, so these mount on fixed frames.
  Future<Object?> thrownBusy(WidgetTester tester, Widget child) async {
    GlassNative(tester)
      ..support = Map.of(_measured)
      ..install();
    await tester.pumpWidget(_app(child));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    return tester.takeException();
  }

  testWidgets('a tooltip around a busy button alone is not refused', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    expect(
      await thrownBusy(
        tester,
        CloudyButton(label: 'Go', loading: true, onPressed: () {}),
      ),
      isNull,
    );
    semantics.dispose();
  }, variant: _both);

  testWidgets('a tooltip around a busy and a disabled button counts 2 '
      'controls', (tester) async {
    final semantics = tester.ensureSemantics();
    final thrown = await thrownBusy(
      tester,
      _row([
        CloudyButton(label: 'Go', loading: true, onPressed: () {}),
        const CloudyButton(label: 'Stop', onPressed: null),
      ]),
    );
    expect(thrown, _refusal);
    expect(
      (thrown! as FlutterError).message,
      contains('Its child holds 2 controls,'),
    );
    semantics.dispose();
  }, variant: _both);
}
