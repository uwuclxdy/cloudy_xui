// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The phone sizes: on Android and iOS the drawn controls draw 36 tall (the
// square ones 36 wide), menu and select rows 48, and a settings row of one-line
// text 56; every one keeps the tap area it had at 44, the router's 48 ring on
// Android and the 44 ring on iOS, driven here with real pointers. The rows that
// are themselves the target keep 44, and a desktop platform keeps its sizes to
// the pixel.
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart' hide CloudyPressable;
import 'package:cloudy_xui/src/alert.dart' show CloudyAlertPanel;
import 'package:cloudy_xui/src/glass.dart' show cloudyMeasuredButtonMetrics;
import 'package:cloudy_xui/src/menu.dart' show CloudyAnchoredMenu;
import 'package:cloudy_xui/src/pressable.dart' show CloudyPressable;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:cloudy_xui/src/toggle.dart' show CloudyToggleTrack;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';
import 'helpers/hit_ring.dart';
import 'helpers/pixel_grid.dart';

const List<TargetPlatform> _phones = [
  TargetPlatform.android,
  TargetPlatform.iOS,
];

const ValueKey<String> _body = ValueKey('cloudyButtonBody');
const ValueKey<String> _inputBox = ValueKey('cloudyInputBox');
const ValueKey<String> _close = ValueKey('cloudyCalloutClose');
const ValueKey<String> _trigger = ValueKey('cloudySelectTriggerBox');

/// The 393 x 852 phone window the gallery is judged at.
void _phoneWindow(WidgetTester tester, {double width = 393}) {
  tester.view
    ..physicalSize = Size(width * 3, 852 * 3)
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Future<void> _pump(
  WidgetTester tester,
  TargetPlatform platform,
  Widget child, {
  double textScale = 1,
  TextDirection direction = TextDirection.ltr,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildCloudyTheme().copyWith(platform: platform),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: Directionality(
          textDirection: direction,
          child: CloudyHitAreaRouter(child: child!),
        ),
      ),
      home: Scaffold(
        body: Center(
          child: KeyedSubtree(key: UniqueKey(), child: child),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Widget _callout(VoidCallback onDismiss) => SizedBox(
  width: 300,
  child: CloudyCallout(
    body: 'Saved.',
    onDismiss: onDismiss,
    dismissLabel: 'Dismiss',
  ),
);

const List<CloudySelectOption<String>> _themes = [
  CloudySelectOption(value: 'auto', label: 'Auto'),
  CloudySelectOption(value: 'light', label: 'Light'),
  CloudySelectOption(value: 'dark', label: 'Dark'),
];

Widget _select({ValueChanged<String>? onChanged}) => SizedBox(
  width: 200,
  child: CloudySelect<String>(
    value: 'dark',
    options: _themes,
    onChanged: onChanged ?? (_) {},
    semanticLabel: 'Theme',
  ),
);

/// [expectTouchRing] on a control whose drawn height is [height] and whose
/// width is its own, read from a first pump of the same app.
Future<void> _ring(
  WidgetTester tester, {
  required TargetPlatform platform,
  required Widget Function() build,
  required Finder box,
  required int Function() count,
  double height = 36,
}) async {
  await tester.pumpWidget(routedApp(platform, build()));
  await tester.pumpAndSettle();
  await expectTouchRing(
    tester,
    platform: platform,
    build: build,
    box: box,
    size: Size(tester.getSize(box).width, height),
    count: count,
  );
}

void main() {
  group('rows 48 on a phone', () {
    testWidgets('menu rows and select options', (tester) async {
      _phoneWindow(tester);
      for (final platform in _phones) {
        final reason = platform.name;
        await _pump(
          tester,
          platform,
          _Menu(
            items: [
              CloudyMenuItem(label: 'Rename', onPressed: () {}),
              CloudyMenuItem(
                label: 'Duplicate',
                icon: CloudyIcons.copy,
                onPressed: () {},
              ),
            ],
          ),
        );
        await tester.tap(find.text('Actions'));
        await tester.pumpAndSettle();
        for (final label in ['Rename', 'Duplicate']) {
          expect(
            tester.getSize(find.byKey(ValueKey('cloudyMenuRow:$label'))).height,
            48,
            reason: '$reason menu $label',
          );
        }

        await _pump(tester, platform, _select());
        await tester.tap(find.byKey(_trigger));
        await tester.pumpAndSettle();
        for (final label in ['Auto', 'Light']) {
          expect(
            tester
                .getSize(
                  find.ancestor(
                    of: find.text(label),
                    matching: find.byType(CloudyPressable),
                  ),
                )
                .height,
            48,
            reason: '$reason option $label',
          );
        }
      }
    });
  });

  group('the rows that are the target keep 44', () {
    testWidgets('the switch, the checkbox and radio rows', (tester) async {
      _phoneWindow(tester);
      for (final platform in _phones) {
        await _pump(
          tester,
          platform,
          SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CloudyToggle(
                  value: true,
                  onChanged: (_) {},
                  semanticLabel: 'Wi-Fi',
                ),
                CloudyCheckbox(
                  value: true,
                  onChanged: (_) {},
                  label: 'Remember',
                ),
                CloudyCheckbox(
                  value: false,
                  onChanged: (_) {},
                  label: 'Weekly',
                  variant: CloudyCheckboxVariant.radio,
                ),
              ],
            ),
          ),
        );
        final reason = platform.name;
        expect(
          tester.getSize(find.byType(CloudyToggleTrack)),
          const Size(44, 26),
          reason: '$reason switch',
        );
        for (final e in find.byType(CloudyCheckbox).evaluate()) {
          expect(e.size!.height, 48, reason: '$reason checkbox row');
        }
      }
    });
  });

  group('the tap area does not shrink', () {
    testWidgets('each control under the floor takes a finger in its ring', (
      tester,
    ) async {
      var taps = 0;
      for (final platform in _phones) {
        await _ring(
          tester,
          platform: platform,
          build: () => CloudyButton(label: 'Deploy', onPressed: () => taps++),
          box: find.byKey(_body),
          height: 40,
          count: () => taps,
        );
        await _ring(
          tester,
          platform: platform,
          build: () => CloudyButton(
            icon: CloudyIcons.settings,
            semanticLabel: 'Settings',
            onPressed: () => taps++,
          ),
          box: find.byKey(_body),
          height: 40,
          count: () => taps,
        );
        await _ring(
          tester,
          platform: platform,
          build: () => _callout(() => taps++),
          box: find.byKey(_close),
          count: () => taps,
        );
        await _ring(
          tester,
          platform: platform,
          build: () => SizedBox(
            width: 200,
            child: CloudyCallout(
              body: 'Saved.',
              onDismiss: () {},
              dismissLabel: 'Dismiss',
              actions: [CloudyButton(label: 'Undo', onPressed: () => taps++)],
            ),
          ),
          box: find.byKey(_body),
          height: 40,
          count: () => taps,
        );
        await _ring(
          tester,
          platform: platform,
          build: _select,
          height: CloudyControls.button,
          box: find.byKey(_trigger),
          count: () =>
              find.byKey(const ValueKey('cloudySelectMenu')).evaluate().length,
        );
      }
    });

    testWidgets('a finger in its ring focuses the field', (tester) async {
      for (final platform in _phones) {
        var gained = 0;
        // A node per mount: a node kept across remounts can stay focused and
        // report no gain.
        FocusNode fresh() {
          final node = FocusNode();
          addTearDown(node.dispose);
          node.addListener(() {
            if (node.hasFocus) gained++;
          });
          return node;
        }

        await _ring(
          tester,
          platform: platform,
          // In a row a field is drawn lower than a finger needs.
          build: () => CloudyBlock(
            children: [
              CloudySettingRow(
                label: 'Name',
                control: CloudyInput(semanticLabel: 'Name', focusNode: fresh()),
              ),
            ],
          ),
          box: find.byKey(_inputBox),
          count: () => gained,
        );
      }
    });

    testWidgets('a router that arrives re-reads the node as the ring', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      const field = Material(
        child: CloudyBlock(
          children: [
            CloudySettingRow(
              label: 'Name',
              control: CloudyInput(semanticLabel: 'Name'),
            ),
          ],
        ),
      );
      Widget app(TargetPlatform platform, {required bool router}) =>
          MaterialApp(
            theme: buildCloudyTheme().copyWith(platform: platform),
            builder: router
                ? (context, child) => CloudyHitAreaRouter(child: child!)
                : null,
            home: const Center(child: field),
          );

      final box = find.byKey(_inputBox);
      await tester.pumpWidget(app(TargetPlatform.macOS, router: false));
      await tester.pumpAndSettle();
      expect(tester.getSize(box).height, 36, reason: 'a desktop field');
      await tester.pumpWidget(app(TargetPlatform.iOS, router: true));
      await tester.pumpAndSettle();
      expect(
        semanticsRectInView(
          tester,
          tester.getSemantics(find.byType(EditableText)),
        ).height,
        iosTarget,
        reason: 'the node follows the router',
      );
      handle.dispose();
    });

    testWidgets('a package scroller keeps each ringed control its whole '
        'node', (tester) async {
      final handle = tester.ensureSemantics();
      _phoneWindow(tester);
      for (final platform in _phones) {
        final target = platform == TargetPlatform.android
            ? androidTarget
            : iosTarget;
        final why = platform.name;

        // The alert's actions scroll inside the alert's height cap.
        await tester.pumpWidget(
          routedApp(
            platform,
            const SizedBox(
              width: 300,
              child: CloudyAlertPanel<String>(
                title: 'Discard changes?',
                message: null,
                actions: [
                  CloudyAlertAction(label: 'Keep', value: 'keep'),
                  CloudyAlertAction(label: 'Discard', value: 'discard'),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (final label in ['Keep', 'Discard']) {
          final action = find.widgetWithText(CloudyButton, label);
          final box = tester.getRect(action);
          final node = semanticsRectInView(tester, tester.getSemantics(action));
          expect(
            node.width,
            closeTo(math.max(box.width, target), 0.01),
            reason: '$why alert action $label',
          );
          expect(
            node.height,
            closeTo(math.max(box.height, target), 0.01),
            reason: '$why alert action $label',
          );
        }
      }
      handle.dispose();
    });

    testWidgets("a tap on a control's own pixels stays its own", (
      tester,
    ) async {
      for (final platform in _phones) {
        final target = platform == TargetPlatform.android
            ? androidTarget
            : iosTarget;
        final log = <String>[];
        final field = FocusNode();
        addTearDown(field.dispose);
        await _pump(
          tester,
          platform,
          SizedBox(
            width: 300,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CloudyInput(
                  placeholder: 'Name',
                  focusNode: field,
                  semanticLabel: 'Name',
                ),
                // 2 apart: each neighbour's own pixels sit inside the
                // other's ring overhang, so every point below reds with the
                // own-pixel rule gone.
                const SizedBox(height: 2),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CloudyButton(
                      label: 'Cancel',
                      size: CloudyButtonSize.sm,
                      onPressed: () => log.add('cancel'),
                    ),
                    const SizedBox(width: 2),
                    CloudyButton(
                      label: 'Save',
                      size: CloudyButtonSize.sm,
                      onPressed: () => log.add('save'),
                    ),
                    const SizedBox(width: 2),
                    CloudyButton(
                      icon: CloudyIcons.copy,
                      semanticLabel: 'Copy',
                      size: CloudyButtonSize.sm,
                      onPressed: () => log.add('copy'),
                    ),
                    CloudyButton(
                      icon: CloudyIcons.edit,
                      semanticLabel: 'Edit',
                      size: CloudyButtonSize.sm,
                      onPressed: () => log.add('edit'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
        final reason = platform.name;
        final box = tester.getRect(find.byKey(_inputBox));
        final buttons = find.byKey(_body);
        final cancel = tester.getRect(buttons.at(0));
        final save = tester.getRect(buttons.at(1));
        final copy = tester.getRect(buttons.at(2));
        final edit = tester.getRect(buttons.at(3));
        expect(cancel.height, 36, reason: '$reason button drawn');
        // Each edge point lies on one control's own pixels and inside the
        // neighbour's ring. A ring grows only where a box is under the
        // target, so a labelled button's ring past its width is its box:
        // only the icon pair reaches a neighbour's own pixels, and a button's
        // ring those of the field above, which is as high as a finger needs.
        final edges = <(Offset, Rect)>[
          (Offset(copy.right - 1, copy.center.dy), edit),
          (Offset(edit.left + 1, edit.center.dy), copy),
          (Offset(cancel.center.dx, box.bottom - 1), cancel),
        ];
        for (final (point, neighbour) in edges) {
          expect(
            targetRect(neighbour, target).contains(point),
            isTrue,
            reason: '$reason $point inside the neighbour ring',
          );
        }
        for (final point in [
          Offset(cancel.right - 1, cancel.center.dy),
          Offset(save.left + 1, save.center.dy),
          Offset(copy.right - 1, copy.center.dy),
          Offset(edit.left + 1, edit.center.dy),
          Offset(cancel.center.dx, cancel.top + 1),
        ]) {
          await tester.tapAt(point);
          await tester.pumpAndSettle();
        }
        expect(log, [
          'cancel',
          'save',
          'copy',
          'edit',
          'cancel',
        ], reason: reason);
        expect(field.hasFocus, isFalse, reason: '$reason field untouched');
        // The field's own bottom pixel row, inside the button's ring.
        await tester.tapAt(Offset(cancel.center.dx, box.bottom - 1));
        await tester.pumpAndSettle();
        expect(field.hasFocus, isTrue, reason: "$reason the field's own");
        expect(log, hasLength(5), reason: reason);
        field.unfocus();
        await tester.pumpAndSettle();
        // The 2 between them are the button's.
        await tester.tapAt(Offset(cancel.center.dx, cancel.top - 0.5));
        await tester.pumpAndSettle();
        expect(log, hasLength(6), reason: '$reason the nearer button');
        expect(log.last, 'cancel', reason: reason);
        expect(field.hasFocus, isFalse, reason: reason);
      }
    });

    testWidgets("a chip's remove keeps its own pixels", (tester) async {
      _phoneWindow(tester);
      for (final platform in _phones) {
        final target = platform == TargetPlatform.android
            ? androidTarget
            : iosTarget;
        final why = platform.name;

        // The chip's remove fills the chip; 2 under the button above puts the
        // chip's own top pixels inside that button's ring, and the button's
        // own bottom pixels inside the chip's 48 (44) ring.
        final log = <String>[];
        await _pump(
          tester,
          platform,
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CloudyButton(
                label: 'Add',
                size: CloudyButtonSize.sm,
                onPressed: () => log.add('add'),
              ),
              const SizedBox(height: 2),
              CloudyTag(
                'live',
                removeLabel: 'Remove live',
                onRemove: () => log.add('remove'),
              ),
            ],
          ),
        );
        final add = tester.getRect(find.byKey(_body).first);
        final chip = tester.getRect(find.byType(CloudyTag));
        expect(chip.top, add.bottom + 2, reason: why);
        expect(
          targetRect(
            add,
            target,
          ).contains(Offset(chip.center.dx, chip.top + 1)),
          isTrue,
          reason: '$why chip pixel in the button ring',
        );
        expect(
          targetRect(
            chip,
            target,
          ).contains(Offset(add.center.dx, add.bottom - 1)),
          isTrue,
          reason: '$why button pixel in the chip ring',
        );
        await tester.tapAt(Offset(add.center.dx, add.bottom - 1));
        await tester.pumpAndSettle();
        await tester.tapAt(Offset(chip.center.dx, chip.top + 1));
        await tester.pumpAndSettle();
        expect(log, ['add', 'remove'], reason: why);
      }
    });

    testWidgets('on Android a stylus takes the ring and a mouse only the box', (
      tester,
    ) async {
      var taps = 0;
      await _pump(
        tester,
        TargetPlatform.android,
        CloudyButton(label: 'Deploy', onPressed: () => taps++),
      );
      final box = tester.getRect(find.byKey(_body));
      final ring = Offset(box.center.dx, box.top - 3);
      await tester.tapAt(ring, kind: PointerDeviceKind.stylus);
      await tester.pumpAndSettle();
      expect(taps, 1, reason: 'a stylus in the ring');
      await tester.tapAt(ring, kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(taps, 1, reason: 'a mouse in the ring');
      await tester.tapAt(
        Offset(box.center.dx, box.top + 1),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(taps, 2, reason: 'a mouse on the box');
    });
  });

  _nativeGroup();
}

/// Apple's controls on iOS 26+: a native button keeps UIKit's measured size,
/// and the drawn field and close beside it in a row centre on it, as they
/// did at 44.
void _nativeGroup() {
  group("Apple's controls", () {
    setUp(CloudyGlassSupport.debugReset);
    tearDown(CloudyGlassSupport.debugReset);

    testWidgets("a native button keeps UIKit's size and the drawn field and "
        'close beside it centre on it', (tester) async {
      GlassNative(tester).install();
      Widget screen() => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CloudyButton(
            key: const ValueKey('save'),
            label: 'Save',
            onPressed: () {},
          ),
          const SizedBox(width: 8),
          const SizedBox(
            width: 160,
            child: CloudyInput(placeholder: 'Name', semanticLabel: 'Name'),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 120,
            child: CloudyCallout(
              body: 'Hi',
              onDismiss: () {},
              dismissLabel: 'Dismiss',
            ),
          ),
          Text(
            'Save',
            key: const ValueKey('oracle'),
            textScaler: TextScaler.noScaling,
            style: CloudyType.reading.copyWith(
              fontSize: 14,
              fontWeight: CloudyType.w500,
            ),
          ),
        ],
      );
      Widget app() => MaterialApp(
        theme: buildCloudyTheme(),
        home: Center(child: screen()),
      );
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      expect(CloudyGlassSupport.instance.available, isTrue);
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      final medium = cloudyMeasuredButtonMetrics['medium']! as Map;
      final title = medium['title']! as Map;
      final oracle = tester.getSize(find.byKey(const ValueKey('oracle')));
      final button = tester.getRect(find.byKey(const ValueKey('save')));
      expect(
        button.size,
        Size(
          onPixelGrid((title['width']! as double) + oracle.width),
          title['height']! as double,
        ),
        reason: "UIKit's medium button",
      );
      final field = tester.getRect(find.byKey(_inputBox));
      expect(field.height, 52, reason: 'the drawn field');
      expect(field.center.dy, closeTo(button.center.dy, 0.01));
      final close = tester.getRect(find.byKey(_close));
      expect(close.size, const Size(36, 36), reason: 'the drawn close');
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });
}

/// A menu with its own open state on a button anchor.
class _Menu extends StatefulWidget {
  const new({required this.items});

  final List<CloudyMenuEntry> items;

  @override
  State<_Menu> createState() => _MenuState();
}

class _MenuState extends State<_Menu> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => CloudyAnchoredMenu(
    open: _open,
    onOpenChanged: (open) => setState(() => _open = open),
    anchor: CloudyButton(
      label: 'Actions',
      onPressed: () => setState(() => _open = !_open),
    ),
    items: widget.items,
  );
}
