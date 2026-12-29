// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The haptics pins: on iOS and Android a user's change through a selection
// control plays Flutter's selection click once; an app-driven change, a
// disabled control, a no-op tap on the selected item and every other
// platform play nothing. The sheet's light impact and the native iOS tab
// bar's tick are pinned beside their families (sheet_test, tab_bar_test).
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/press.dart';
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/haptics.dart';

Widget _app(TargetPlatform platform, Widget child) => MaterialApp(
  theme: buildCloudyTheme().copyWith(platform: platform),
  home: Scaffold(body: Center(child: child)),
);

/// [build]'s control with its value held by the app, the way an app wires it:
/// `set` is the control's change callback.
Widget _live<T>(
  T initial,
  Widget Function(T value, ValueChanged<T> set) build,
) {
  var value = initial;
  return StatefulBuilder(
    builder: (context, setState) =>
        build(value, (next) => setState(() => value = next)),
  );
}

void main() {
  group('the toggle', () {
    Widget toggle({required bool value, ValueChanged<bool>? onChanged}) =>
        CloudyToggle(
          value: value,
          onChanged: onChanged,
          semanticLabel: 'Auto-scale',
        );

    for (final platform in [...touchPlatforms, ...quietPlatforms]) {
      final plays = touchPlatforms.contains(platform);
      testWidgets(
        '${platform.name}: a tap ${plays ? 'ticks once' : 'is '
                  'silent'}',
        (tester) async {
          final played = recordHaptics(tester);
          await tester.pumpWidget(
            _app(
              platform,
              _live<bool>(false, (v, set) => toggle(value: v, onChanged: set)),
            ),
          );
          await tester.tap(find.byType(CloudyToggle));
          await tester.pumpAndSettle();
          expect(played, plays ? [tick] : isEmpty);
        },
      );
    }

    testWidgets('android: Enter and Space tick once each', (tester) async {
      final played = recordHaptics(tester);
      final node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        _app(
          TargetPlatform.android,
          _live<bool>(
            false,
            (v, set) => CloudyToggle(
              value: v,
              onChanged: set,
              semanticLabel: 'x',
              focusNode: node,
              autofocus: true,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(played, [tick, tick]);
    });

    testWidgets('android: an app-driven flip and a disabled tap are silent', (
      tester,
    ) async {
      final played = recordHaptics(tester);
      await tester.pumpWidget(
        _app(TargetPlatform.android, toggle(value: false, onChanged: (_) {})),
      );
      await tester.pumpWidget(
        _app(TargetPlatform.android, toggle(value: true, onChanged: (_) {})),
      );
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        _app(TargetPlatform.android, toggle(value: true)),
      );
      await tester.tap(find.byType(CloudyToggle));
      await tester.pumpAndSettle();
      expect(played, isEmpty);
    });
  });

  group("a setting row's own switch", () {
    for (final platform in [TargetPlatform.iOS, TargetPlatform.macOS]) {
      final plays = platform == TargetPlatform.iOS;
      testWidgets(
        '${platform.name}: a tap ${plays ? 'ticks once' : 'is '
                  'silent'}; an app-driven flip is silent',
        (tester) async {
          final played = recordHaptics(tester);
          Widget row({required bool value, ValueChanged<bool>? onChanged}) =>
              CloudySettingRow(
                label: 'Autoscale',
                value: value,
                onChanged: onChanged ?? (_) {},
              );
          await tester.pumpWidget(
            _app(
              platform,
              _live<bool>(false, (v, set) => row(value: v, onChanged: set)),
            ),
          );
          await tester.tap(find.byType(CloudySettingRow));
          await tester.pumpAndSettle();
          expect(played, plays ? [tick] : isEmpty);
          played.clear();
          await tester.pumpWidget(_app(platform, row(value: false)));
          await tester.pumpWidget(_app(platform, row(value: true)));
          await tester.pumpAndSettle();
          expect(played, isEmpty);
        },
      );
    }
  });

  group('the checkbox and the radio', () {
    for (final platform in [...touchPlatforms, TargetPlatform.windows]) {
      final plays = touchPlatforms.contains(platform);
      testWidgets('${platform.name}: a checkbox tap '
          '${plays ? 'ticks once' : 'is silent'}', (tester) async {
        final played = recordHaptics(tester);
        await tester.pumpWidget(
          _app(
            platform,
            _live<bool>(
              false,
              (v, set) =>
                  CloudyCheckbox(value: v, onChanged: set, label: 'Deploy'),
            ),
          ),
        );
        await tester.tap(find.byType(CloudyCheckbox));
        await tester.pumpAndSettle();
        expect(played, plays ? [tick] : isEmpty);
      });
    }

    testWidgets('android: a radio ticks when it selects, never on the '
        'selected one; a disabled box and an app change are silent', (
      tester,
    ) async {
      final played = recordHaptics(tester);
      Widget radios(int selected, {ValueChanged<int>? pick}) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 2; i++)
            CloudyCheckbox(
              key: ValueKey('radio$i'),
              variant: CloudyCheckboxVariant.radio,
              value: i == selected,
              onChanged: pick == null ? null : (_) => pick(i),
              label: 'Region $i',
            ),
        ],
      );
      await tester.pumpWidget(
        _app(
          TargetPlatform.android,
          _live<int>(0, (v, set) => radios(v, pick: set)),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('radio0')));
      await tester.pumpAndSettle();
      expect(played, isEmpty);
      await tester.tap(find.byKey(const ValueKey('radio1')));
      await tester.pumpAndSettle();
      expect(played, [tick]);
      played.clear();
      await tester.pumpWidget(_app(TargetPlatform.android, radios(0)));
      await tester.pumpWidget(_app(TargetPlatform.android, radios(1)));
      await tester.tap(find.byKey(const ValueKey('radio0')));
      await tester.pumpAndSettle();
      expect(played, isEmpty);
    });
  });

  group('the index selections', () {
    final controls = <String, Widget Function(int, ValueChanged<int>)>{
      'segmented': (i, set) => CloudySegmented(
        segments: const ['7d', '30d', '90d'],
        selectedIndex: i,
        onSelected: set,
      ),
      'tabs': (i, set) => SizedBox(
        width: 420,
        child: CloudyTabs(
          tabs: const [CloudyTab('One'), CloudyTab('Two'), CloudyTab('Three')],
          selectedIndex: i,
          onSelected: set,
        ),
      ),
      'tab bar': (i, set) => CloudyScreen(
        body: (context, padding) => const SizedBox.shrink(),
        foot: CloudyTabBar(
          items: const [
            CloudyTabBarItem(label: 'Home', icon: CloudyIcons.grid),
            CloudyTabBarItem(label: 'Files', icon: CloudyIcons.folder),
            CloudyTabBarItem(label: 'You', icon: CloudyIcons.user),
          ],
          selectedIndex: i,
          onSelected: set,
        ),
      ),
    };
    for (final MapEntry(key: name, value: build) in controls.entries) {
      for (final platform in [...touchPlatforms, TargetPlatform.macOS]) {
        final plays = touchPlatforms.contains(platform);
        testWidgets('${platform.name} $name: a new selection '
            '${plays ? 'ticks once' : 'is silent'}; the selected item and an '
            'app change are silent', (tester) async {
          final played = recordHaptics(tester);
          await tester.pumpWidget(_app(platform, _live<int>(0, build)));
          await tester.pumpAndSettle();
          final items = find.byType(CloudyPress);
          await tester.tap(items.at(0));
          await tester.pumpAndSettle();
          expect(played, isEmpty, reason: 'the selected item');
          await tester.tap(items.at(2));
          await tester.pumpAndSettle();
          expect(played, plays ? [tick] : isEmpty);
          played.clear();
          await tester.pumpWidget(_app(platform, build(1, (_) {})));
          await tester.pumpAndSettle();
          expect(played, isEmpty, reason: 'an app change');
        });
      }
    }
  });
}
