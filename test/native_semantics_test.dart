// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// Every iOS 26+ native control is reached by VoiceOver through a Flutter
// node of its own: inside a scrolling list the engine's accessibility hit test
// skips a label-less platform-view node and returns the nearest focusable
// ancestor (the list's scroll view, or a list child a Text merged its label
// into), so UIKit's own element is never reached there. Each control's node
// sits on the control's own rect and carries its label, value, state and
// actions, which drive the native control as a touch on it would; UIKit's
// element is hidden so VoiceOver stops once per control.
import 'dart:async';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/bar_item.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

const _control = 'cloudy_xui/control';

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

/// The probe's reply on an iOS 27 simulator: the fixed-size kinds' sizes
/// beside the content-sized kinds' metrics `GlassNative` adds.
const Map<String, Object?> _measured = {
  'available': true,
  'reduceTransparency': false,
  'controls': {
    'switch': {'width': 63.0, 'height': 28.0},
    'slider': {'width': null, 'height': 34.0},
    'spinner': {'width': 20.0, 'height': 20.0},
    'progress': {'width': null, 'height': 4.0},
  },
};

const List<CloudySelectOption<String>> _environments = [
  CloudySelectOption(value: 'production', label: 'Production'),
  CloudySelectOption(value: 'staging', label: 'Staging'),
];

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Scaffold(body: Center(child: child)),
);

GlassNative _native(WidgetTester tester) => GlassNative(tester)
  ..support = Map.of(_measured)
  ..install();

/// Every native control view's creation params.
List<Map<Object?, Object?>> _views(GlassNative native) =>
    native.barCreated[_control] ?? const [];

/// The one semantics node labelled [label].
SemanticsNode _only(String label) {
  final nodes = find.semantics.byLabel(label).evaluate().toList();
  expect(nodes, hasLength(1), reason: 'one node labelled $label');
  return nodes.single;
}

/// Native view [index]'s channel, answering every call with null and
/// recording each method.
List<String> _listen(WidgetTester tester, GlassNative native, int index) {
  final create = native.viewCalls
      .where(
        (c) =>
            c.method == 'create' &&
            (c.arguments as Map<Object?, Object?>)['viewType'] == _control,
      )
      .elementAt(index);
  final id = (create.arguments as Map<Object?, Object?>)['id']! as int;
  final asked = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    MethodChannel('$_control/$id'),
    (call) async {
      asked.add(call.method);
      return null;
    },
  );
  return asked;
}

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(() async {
    debugCloudyGlyphRenderer = null;
    debugCloudyGlyphsReset();
    await CloudyGlassSupport.debugReset();
  });

  testWidgets("Apple's switch: one toggled node on its rect that flips it", (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final native = _native(tester);
    final heard = <bool>[];
    await tester.pumpWidget(
      _app(
        CloudyToggle(value: true, onChanged: heard.add, semanticLabel: 'Wi-Fi'),
      ),
    );
    await tester.pumpAndSettle();
    final node = _only('Wi-Fi');
    expect(
      node,
      isSemantics(
        hasToggledState: true,
        isToggled: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    expect(node.rect.size, tester.getSize(find.byType(UiKitView)));
    expect(_views(native).single, containsPair('accessibilityHidden', true));
    tester.semantics.tap(find.semantics.byLabel('Wi-Fi'));
    await tester.pump();
    expect(heard, [false]);
    semantics.dispose();
  }, variant: _iOS);

  testWidgets("a disabled switch's node says so and takes no tap", (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    _native(tester);
    await tester.pumpWidget(
      _app(
        const CloudyToggle(
          value: false,
          onChanged: null,
          semanticLabel: 'Wi-Fi',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      _only('Wi-Fi'),
      isSemantics(
        hasToggledState: true,
        isToggled: false,
        hasEnabledState: true,
        isEnabled: false,
        hasTapAction: false,
      ),
    );
    semantics.dispose();
  }, variant: _iOS);

  testWidgets("Apple's slider: a node reading the value it draws, adjustable", (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final native = _native(tester);
    final heard = <double>[];
    await tester.pumpWidget(
      _app(
        SizedBox(
          width: 300,
          child: CloudySlider(value: 30, onChanged: heard.add),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final nodes = find.semantics
        .byFlag(SemanticsFlag.isSlider)
        .evaluate()
        .toList();
    expect(nodes, hasLength(1));
    expect(
      nodes.single,
      isSemantics(
        value: '30',
        hasIncreaseAction: true,
        hasDecreaseAction: true,
      ),
    );
    expect(nodes.single.rect.size, tester.getSize(find.byType(UiKitView)));
    expect(_views(native).single, containsPair('accessibilityHidden', true));
    tester.semantics.increase(find.semantics.byFlag(SemanticsFlag.isSlider));
    await tester.pump();
    tester.semantics.decrease(find.semantics.byFlag(SemanticsFlag.isSlider));
    await tester.pump();
    expect(heard, hasLength(2));
    expect(heard[0], inExclusiveRange(30, 100.0001));
    expect(heard[1], inExclusiveRange(-0.0001, 30));
    semantics.dispose();
  }, variant: _iOS);

  testWidgets("Apple's button: a button node on its rect that presses it", (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final native = _native(tester);
    var pressed = 0;
    await tester.pumpWidget(
      _app(CloudyButton(label: 'Save', onPressed: () => pressed++)),
    );
    await tester.pumpAndSettle();
    final node = _only('Save');
    expect(
      node,
      isSemantics(
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    expect(node.rect.size, tester.getSize(find.byType(UiKitView)));
    expect(_views(native).single, containsPair('accessibilityHidden', true));
    tester.semantics.tap(find.semantics.byLabel('Save'));
    await tester.pump();
    expect(pressed, 1);
    semantics.dispose();
  }, variant: _iOS);

  testWidgets(
    'a disabled and a loading native button read not enabled, take no tap, '
    "and still hide UIKit's element",
    (tester) async {
      final semantics = tester.ensureSemantics();
      final native = _native(tester);
      await tester.pumpWidget(
        _app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CloudyButton(label: 'Off', onPressed: null),
              CloudyButton(label: 'Saving', loading: true, onPressed: () {}),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final label in ['Off', 'Saving']) {
        expect(
          _only(label),
          isSemantics(
            isButton: true,
            hasEnabledState: true,
            isEnabled: false,
            hasTapAction: false,
          ),
          reason: label,
        );
      }
      expect(
        _views(native).map((p) => p['accessibilityHidden']),
        everyElement(isTrue),
      );
      semantics.dispose();
    },
    variant: _iOS,
  );

  testWidgets(
    "the native pager: the current page's node is selected, another page's "
    'node turns the page',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final native = _native(tester);
      debugCloudyGlyphRenderer = (_) async => Uint8List.fromList([1, 2, 3]);
      await tester.runAsync(
        () => cloudyBarGlyphs([
          CloudyIcons.chevronLeft,
          CloudyIcons.chevronRight,
        ]),
      );
      final heard = <int>[];
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 380,
            child: CloudyPagination(
              page: 2,
              pageSize: 5,
              total: 12,
              noun: 'rows',
              onPageChanged: heard.add,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_only('Page 2'), isSemantics(isSelected: true));
      expect(
        _only('Page 3'),
        isSemantics(isSelected: false, hasTapAction: true),
      );
      expect(
        _views(native).map((p) => p['accessibilityHidden']),
        everyElement(isTrue),
      );
      tester.semantics.tap(find.semantics.byLabel('Page 3'));
      await tester.pump();
      expect(heard, [3]);
      semantics.dispose();
    },
    variant: _iOS,
  );

  testWidgets(
    "Apple's select: a button node reading the picked title that opens "
    "Apple's menu",
    (tester) async {
      final semantics = tester.ensureSemantics();
      final native = _native(tester);
      await tester.pumpWidget(
        _app(
          CloudySelect<String>(
            value: 'production',
            options: _environments,
            semanticLabel: 'Environment',
            onChanged: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      final node = _only('Environment');
      expect(
        node,
        isSemantics(isButton: true, value: 'Production', hasTapAction: true),
      );
      expect(node.rect.size, tester.getSize(find.byType(UiKitView)));
      expect(_views(native).single, containsPair('accessibilityHidden', true));
      final asked = _listen(tester, native, 0);
      tester.semantics.tap(find.semantics.byLabel('Environment'));
      await tester.pump();
      expect(asked, ['primaryAction']);
      semantics.dispose();
    },
    variant: _iOS,
  );

  testWidgets(
    "Apple's segmented control: one node per segment, in order, each a "
    'third of the control, the picked one selected',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final native = _native(tester);
      final heard = <int>[];
      await tester.pumpWidget(
        _app(
          CloudySegmented(
            segments: const ['Day', 'Week', 'Month'],
            selectedIndex: 0,
            onSelected: heard.add,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final width = tester.getSize(find.byType(UiKitView)).width;
      for (final (i, title) in ['Day', 'Week', 'Month'].indexed) {
        final node = _only(title);
        expect(
          node,
          isSemantics(
            isSelected: i == 0,
            isInMutuallyExclusiveGroup: true,
            hasTapAction: true,
          ),
          reason: title,
        );
        expect(node.rect.width, moreOrLessEquals(width / 3, epsilon: 0.01));
      }
      final order = tester.semantics
          .simulatedAccessibilityTraversal()
          .map((n) => n.label)
          .where(['Day', 'Week', 'Month'].contains)
          .toList();
      expect(order, ['Day', 'Week', 'Month']);
      expect(_views(native).single, containsPair('accessibilityHidden', true));
      tester.semantics.tap(find.semantics.byLabel('Week'));
      await tester.pump();
      expect(heard, [1]);
      semantics.dispose();
    },
    variant: _iOS,
  );

  testWidgets(
    "a tooltip's message is the native control's hint, a menu anchor's "
    'open state its expanded state, both on the Flutter node',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final native = _native(tester)..menuReply = Completer<Object?>();
      Widget page({required bool open}) => _app(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CloudyTooltip(
              message: 'Copy api key',
              child: CloudyButton(label: 'Copy', onPressed: () {}),
            ),
            CloudyMenu(
              open: open,
              onOpenChanged: (_) {},
              anchor: CloudyButton(label: 'More', onPressed: () {}),
              items: const [CloudyMenuItem(label: 'Rename')],
            ),
          ],
        ),
      );
      await tester.pumpWidget(page(open: false));
      await tester.pumpAndSettle();
      expect(_only('Copy'), isSemantics(hint: 'Copy api key'));
      expect(
        _only('More'),
        isSemantics(hasExpandedState: true, isExpanded: false),
      );
      await tester.pumpWidget(page(open: true));
      await tester.pump();
      expect(
        _only('More'),
        isSemantics(hasExpandedState: true, isExpanded: true),
      );
      expect(
        _views(native).map((p) => p['accessibilityHidden']),
        everyElement(isTrue),
      );
      native.menuReply!.complete(null);
      await tester.pumpAndSettle();
      semantics.dispose();
    },
    variant: _iOS,
  );

  testWidgets(
    "a switch setting row stays one element: the row's node, no second node "
    "for Apple's switch",
    (tester) async {
      final semantics = tester.ensureSemantics();
      final native = _native(tester);
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 480,
            child: CloudySettingsCard(
              rows: [
                CloudySettingRow(
                  label: 'Notifications',
                  value: true,
                  onChanged: (_) {},
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.semantics.byFlag(SemanticsFlag.hasToggledState).evaluate(),
        hasLength(1),
      );
      expect(_views(native).single, containsPair('accessibilityHidden', true));
      semantics.dispose();
    },
    variant: _iOS,
  );

  testWidgets(
    "a control's node stays its own inside a list child a Text labels",
    (tester) async {
      final semantics = tester.ensureSemantics();
      _native(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          home: Scaffold(
            body: ListView(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Deploy target'),
                    CloudySelect<String>(
                      value: 'production',
                      options: _environments,
                      semanticLabel: 'Environment',
                      onChanged: (_) {},
                    ),
                    CloudyButton(label: 'Deploy', onPressed: () {}),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final label in ['Environment', 'Deploy']) {
        final node = _only(label);
        expect(node.isMergedIntoParent, isFalse, reason: label);
        expect(node, isSemantics(hasTapAction: true), reason: label);
      }
      semantics.dispose();
    },
    variant: _iOS,
  );

  testWidgets(
    'an unlabelled spinner stays decorative on iOS: no node of its own and '
    "UIKit's element hidden, as the drawn ring gives none",
    (tester) async {
      final semantics = tester.ensureSemantics();
      final native = _native(tester);
      await tester.pumpWidget(_app(const CloudySpinner()));
      await tester.pump(const Duration(milliseconds: 600));
      expect(_views(native), hasLength(1));
      expect(_views(native).single, containsPair('accessibilityHidden', true));
      expect(
        find.semantics.byFlag(SemanticsFlag.isLiveRegion).evaluate(),
        isEmpty,
      );
      final labelled = tester.semantics.simulatedAccessibilityTraversal().where(
        (n) => n.label.isNotEmpty || n.value.isNotEmpty,
      );
      expect(labelled, isEmpty);
      semantics.dispose();
    },
    variant: _iOS,
  );

  testWidgets(
    "Apple's spinner: a blank label is no label, and a padded one speaks "
    'trimmed',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final native = _native(tester);
      List<String> live() => [
        for (final n
            in find.semantics.byFlag(SemanticsFlag.isLiveRegion).evaluate())
          n.label,
      ];
      for (final blank in ['  ', '']) {
        await tester.pumpWidget(_app(CloudySpinner(semanticLabel: blank)));
        await tester.pump(const Duration(milliseconds: 600));
        expect(live(), isEmpty, reason: '"$blank"');
      }
      await tester.pumpWidget(
        _app(const CloudySpinner(semanticLabel: ' Retrying\n')),
      );
      await tester.pump(const Duration(milliseconds: 600));
      expect(live(), ['Retrying']);
      expect(_views(native), isNotEmpty);
      semantics.dispose();
    },
    variant: _iOS,
  );

  testWidgets(
    "Apple's spinner and progress bar: a node each carrying the label, the "
    "spinner's polite announcement and the bar's percent",
    (tester) async {
      final semantics = tester.ensureSemantics();
      final native = _native(tester);
      await tester.pumpWidget(
        _app(
          const SizedBox(
            width: 300,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CloudySpinner(semanticLabel: 'Loading results'),
                CloudyProgress(value: 0.4, semanticLabel: 'Uploading'),
              ],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));
      expect(_only('Loading results'), isSemantics(isLiveRegion: true));
      expect(_only('Uploading'), isSemantics(value: '40%'));
      expect(_views(native), hasLength(2));
      expect(
        _views(native).map((p) => p['accessibilityHidden']),
        everyElement(isTrue),
      );
      semantics.dispose();
    },
    variant: _iOS,
  );
}
