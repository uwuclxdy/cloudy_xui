// The one-control check under a tooltip counts a control by what it is: a
// node with a control's role and an enabled state is a control even while it
// can do nothing yet, drawn (Android) and native (iOS 26+) alike. What is not
// a control (a disabled meter carries an enabled state and no role), or is
// one control however many nodes it builds, stays unrefused.
import 'package:cloudy_xui/cloudy_xui.dart';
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
      CloudyToggle(value: false, onChanged: null, label: 'Wi-Fi'),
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
  };
  for (final MapEntry(key: name, value: build) in refused.entries) {
    testWidgets('a tooltip around $name is refused', (tester) async {
      final semantics = tester.ensureSemantics();
      expect(await _thrown(tester, build()), _refusal);
      semantics.dispose();
    }, variant: _both);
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
  };
  for (final MapEntry(key: name, value: build) in kept.entries) {
    testWidgets('a tooltip around $name is not refused', (tester) async {
      final semantics = tester.ensureSemantics();
      expect(await _thrown(tester, build()), isNull);
      semantics.dispose();
    }, variant: _both);
  }
}
