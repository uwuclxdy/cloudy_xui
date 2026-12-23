// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The phone sizes: on Android and iOS the drawn controls draw 36 tall (the
// square ones 36 wide), menu, select, filter-picker and palette rows 40, and
// a settings row of one-line text 56; every one keeps the tap area it had at
// 44, the router's 48 ring on Android and the 44 ring on iOS, driven here
// with real pointers. The rows that are themselves the target keep 44, and a
// desktop platform keeps its sizes to the pixel.
import 'dart:math' as math;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/glass.dart' show cloudyMeasuredButtonMetrics;
import 'package:cloudy_xui/src/menu.dart' show CloudyMenuRowFace;
import 'package:cloudy_xui/src/toggle.dart' show CloudyToggleTrack;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show RenderEditable, RenderParagraph;
import 'package:flutter/services.dart' show StandardMessageCodec;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';
import 'helpers/hit_ring.dart';
import 'helpers/pixel_grid.dart';

const List<TargetPlatform> _phones = [
  TargetPlatform.android,
  TargetPlatform.iOS,
];

const List<TargetPlatform> _desktops = [
  TargetPlatform.macOS,
  TargetPlatform.windows,
  TargetPlatform.linux,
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

Finder _page(int n) => find.descendant(
  of: find.byKey(ValueKey<(String, int)>(('cloudyPage', n))),
  matching: find.byKey(_body),
);

Finder _arrow(String key) => find.descendant(
  of: find.byKey(ValueKey<String>(key)),
  matching: find.byKey(_body),
);

Widget _pager({ValueChanged<int>? onPageChanged}) => SizedBox(
  width: 380,
  child: CloudyPagination(
    page: 2,
    pageSize: 5,
    total: 20,
    noun: 'services',
    onPageChanged: onPageChanged ?? (_) {},
  ),
);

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

/// [_pump]'s app, mounted fresh with only its first frame pumped: a
/// re-pumped app's theme still reads the old platform on that frame.
Future<void> _mount(
  WidgetTester tester,
  TargetPlatform platform,
  Widget child, {
  double textScale = 1,
  TextDirection direction = TextDirection.ltr,
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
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
      home: Scaffold(body: Center(child: child)),
    ),
  );
}

/// The rect of every widget each of [finders] finds, in order.
List<Rect> _rects(WidgetTester tester, List<Finder> finders) => [
  for (final finder in finders)
    for (var i = 0; i < finder.evaluate().length; i++)
      tester.getRect(finder.at(i)),
];

void main() {
  group('drawn 36 on a phone', () {
    testWidgets('every button size and the icon form', (tester) async {
      for (final platform in _phones) {
        for (final size in CloudyButtonSize.values) {
          await _pump(
            tester,
            platform,
            CloudyButton(label: 'Deploy', size: size, onPressed: () {}),
          );
          expect(
            tester.getSize(find.byKey(_body)).height,
            36,
            reason: '${platform.name} ${size.name}',
          );
          await _pump(
            tester,
            platform,
            CloudyButton(
              size: size,
              icon: CloudyIcons.settings,
              semanticLabel: 'Settings',
              onPressed: () {},
            ),
          );
          expect(
            tester.getSize(find.byKey(_body)),
            const Size(36, 36),
            reason: '${platform.name} icon ${size.name}',
          );
        }
      }
    });

    testWidgets('the close button, the field, the composer, the code field, '
        "the select trigger and the pager's buttons", (tester) async {
      for (final platform in _phones) {
        final reason = platform.name;
        await _pump(tester, platform, _callout(() {}));
        expect(
          tester.getSize(find.byKey(_close)),
          const Size(36, 36),
          reason: '$reason close',
        );

        await _pump(
          tester,
          platform,
          const SizedBox(width: 240, child: CloudyInput(placeholder: 'Name')),
        );
        expect(
          tester.getSize(find.byKey(_inputBox)).height,
          36,
          reason: '$reason field',
        );

        await _pump(
          tester,
          platform,
          const SizedBox(
            width: 240,
            child: CloudyInput(
              placeholder: 'Reply',
              variant: CloudyInputVariant.multiline,
              minLines: 1,
              maxLines: 4,
            ),
          ),
        );
        expect(
          tester.getSize(find.byKey(_inputBox)).height,
          36,
          reason: '$reason composer',
        );

        await _pump(
          tester,
          platform,
          const CloudyCodeField(length: 6, semanticLabel: 'Code'),
        );
        expect(
          tester.getSize(find.byKey(const ValueKey('cloudyCodeCells'))).height,
          36,
          reason: '$reason code field',
        );

        await _pump(tester, platform, _select());
        expect(
          tester.getSize(find.byKey(_trigger)).height,
          36,
          reason: '$reason select',
        );

        await _pump(tester, platform, _pager());
        for (final n in [1, 2, 3, 4]) {
          expect(
            tester.getSize(_page(n)),
            const Size(36, 36),
            reason: '$reason page $n',
          );
        }
        for (final key in ['cloudyPagePrev', 'cloudyPageNext']) {
          expect(
            tester.getSize(_arrow(key)),
            const Size(36, 36),
            reason: '$reason $key',
          );
        }
      }
    });

    testWidgets('a text scale that needs more grows them; at 1.3 the field '
        'and the default button still draw 36', (tester) async {
      for (final platform in _phones) {
        await _pump(
          tester,
          platform,
          CloudyButton(
            label: 'Deploy',
            size: CloudyButtonSize.lg,
            onPressed: () {},
          ),
          textScale: 2,
        );
        final label = tester.getSize(find.text('Deploy')).height;
        expect(label, greaterThan(34), reason: 'the 2.0x lg label');
        expect(
          tester.getSize(find.byKey(_body)).height,
          label + 2,
          reason: '${platform.name} lg at 2.0x: the line and its 1px edges',
        );

        await _pump(
          tester,
          platform,
          const SizedBox(width: 240, child: CloudyInput(placeholder: 'Name')),
          textScale: 2,
        );
        // 14px at 1.4, scaled twice: a 39.2 line.
        expect(
          tester.getSize(find.byKey(_inputBox)).height,
          closeTo(39.2, 0.01),
          reason: '${platform.name} field at 2.0x',
        );

        // The trigger's value line is the field's style: the same 39.2.
        await _pump(tester, platform, _select(), textScale: 2);
        expect(
          tester.getSize(find.byKey(_trigger)).height,
          closeTo(39.2, 0.01),
          reason: '${platform.name} trigger at 2.0x',
        );

        // The pager's number, 12px at 1.2, scaled three times: a 43.2 line
        // plus the box's 1px edges. Under 2.0x its line fits the 36.
        await _pump(tester, platform, _pager(), textScale: 3);
        final grown = tester.getSize(_page(2));
        expect(
          grown.width,
          closeTo(45.2, 0.01),
          reason: '${platform.name} page at 3.0x: the line and its 1px edges',
        );
        expect(grown.height, closeTo(45.2, 0.01), reason: platform.name);
        expect(
          tester
              .getSize(find.descendant(of: _page(2), matching: find.text('2')))
              .height,
          greaterThan(42),
          reason: '${platform.name} page at 3.0x: the number is not clipped',
        );
        await _pump(tester, platform, _pager(), textScale: 2);
        expect(
          tester.getSize(_page(2)),
          const Size(36, 36),
          reason: '${platform.name} page at 2.0x keeps 36',
        );

        await _pump(
          tester,
          platform,
          const SizedBox(width: 240, child: CloudyInput(placeholder: 'Name')),
          textScale: 1.3,
        );
        expect(
          tester.getSize(find.byKey(_inputBox)).height,
          36,
          reason: '${platform.name} field at 1.3x',
        );
        await _pump(
          tester,
          platform,
          CloudyButton(label: 'Deploy', onPressed: () {}),
          textScale: 1.3,
        );
        expect(
          tester.getSize(find.byKey(_body)).height,
          36,
          reason: '${platform.name} md at 1.3x',
        );
      }
    });

    testWidgets("on iOS a grown field holds Apple's caret, its line plus 2", (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCloudyTheme(),
          home: const Scaffold(
            body: Center(
              child: SizedBox(
                width: 240,
                child: CloudyInput(placeholder: 'Name', autofocus: true),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText), 'M');
      await tester.pump();
      final box = tester.getRect(find.byKey(_inputBox));
      // 14px at 1.4, scaled twice: a 39.2 line, and Apple's caret 2 taller.
      expect(box.height, closeTo(41.2, 0.01));
      final editable = tester.renderObject<RenderEditable>(
        find.descendant(
          of: find.byType(EditableText),
          matching: find.byWidgetPredicate(
            (w) => w.runtimeType.toString() == '_Editable',
          ),
        ),
      );
      final caret = MatrixUtils.transformRect(
        editable.getTransformTo(null),
        editable.getLocalRectForCaret(const TextPosition(offset: 1)),
      );
      // Flush with the box's edges to the test font's rounding, as the
      // composer holds its caret.
      expect(caret.top, greaterThan(box.top - 0.5), reason: 'caret top');
      expect(caret.bottom, lessThan(box.bottom + 0.5), reason: 'caret bottom');
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('a desktop platform keeps its sizes', (tester) async {
      for (final platform in _desktops) {
        for (final (size, height) in [
          (CloudyButtonSize.sm, 30.0),
          (CloudyButtonSize.md, 36.0),
          (CloudyButtonSize.lg, 44.0),
        ]) {
          await _pump(
            tester,
            platform,
            CloudyButton(label: 'Deploy', size: size, onPressed: () {}),
          );
          expect(
            tester.getSize(find.byKey(_body)).height,
            height,
            reason: '${platform.name} ${size.name}',
          );
        }
        await _pump(tester, platform, _callout(() {}));
        expect(
          tester.getSize(find.byKey(_close)),
          const Size(30, 30),
          reason: '${platform.name} close',
        );
        await _pump(
          tester,
          platform,
          const SizedBox(width: 240, child: CloudyInput(placeholder: 'Name')),
          textScale: 2,
        );
        expect(
          tester.getSize(find.byKey(_inputBox)).height,
          36,
          reason: '${platform.name} field at 2.0x keeps its height',
        );
        await _pump(tester, platform, _pager());
        expect(
          tester.getSize(_page(2)),
          const Size(36, 30),
          reason: '${platform.name} page',
        );
      }
    });
  });

  group('rows 40 on a phone', () {
    testWidgets('menu rows, select options, filter-picker rows and palette '
        'rows', (tester) async {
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
            40,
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
                    matching: find.byType(CloudyMenuRowFace),
                  ),
                )
                .height,
            40,
            reason: '$reason option $label',
          );
        }

        await _pump(
          tester,
          platform,
          SizedBox(
            width: 380,
            child: CloudyFilterBar(
              filters: const [],
              options: const [
                CloudyFilter(id: 'live', label: 'live'),
                CloudyFilter(id: 'paused', label: 'paused'),
              ],
              onAdd: (_) {},
              onRemove: (_) {},
            ),
          ),
        );
        await tester.tap(
          find.byWidgetPredicate(
            (w) => w is CloudyButton && w.label == 'Filters',
          ),
        );
        await tester.pumpAndSettle();
        for (final label in ['live', 'paused']) {
          expect(
            tester.getSize(find.byKey(ValueKey('cloudyMenuRow:$label'))).height,
            40,
            reason: '$reason picker $label',
          );
        }

        await _pump(
          tester,
          platform,
          CloudyCommandPalette(
            open: true,
            onOpenChanged: (_) {},
            query: '',
            onQueryChanged: (_) {},
            groups: [
              CloudyPaletteGroup('Go to', [
                CloudyPaletteItem(label: 'Deployments', onPressed: () {}),
                CloudyPaletteItem(label: 'Logs', onPressed: () {}),
              ]),
            ],
          ),
        );
        for (final label in ['Deployments', 'Logs']) {
          expect(
            tester
                .getSize(find.byKey(ValueKey('cloudyPaletteRow:$label')))
                .height,
            40,
            reason: '$reason palette $label',
          );
        }
        // At least the floor: its line under a Scaffold rounds past it.
        expect(
          tester.getSize(find.byType(TextField)).height,
          greaterThanOrEqualTo(44),
          reason: "$reason the palette's field keeps 44",
        );
      }
    });

    testWidgets('a desktop menu row keeps its height', (tester) async {
      for (final platform in _desktops) {
        await _pump(
          tester,
          platform,
          _Menu(
            items: [CloudyMenuItem(label: 'Rename', onPressed: () {})],
          ),
        );
        await tester.tap(find.text('Actions'));
        await tester.pumpAndSettle();
        // 8 above and below a 14px line at 1.55, laid out whole: 22.
        expect(
          tester
              .getSize(find.byKey(const ValueKey('cloudyMenuRow:Rename')))
              .height,
          38,
          reason: platform.name,
        );
      }
    });
  });

  group('settings rows on a phone', () {
    final surface = find.byKey(const ValueKey('cloudySettingSurface'));
    final text = find.byKey(const ValueKey('cloudySettingText'));

    Widget card(List<CloudySettingRow> rows, {double width = 361}) => SizedBox(
      width: width,
      child: CloudySettingsCard(rows: rows),
    );

    List<CloudySettingRow> oneLiners() => [
      CloudySettingRow(
        label: 'Show completed',
        description: 'Keeps them crossed out',
        value: true,
        onChanged: (_) {},
      ),
      CloudySettingRow(
        label: 'Backup',
        description: 'Copy these settings',
        control: CloudyButton(label: 'Export', onPressed: () {}),
      ),
      CloudySettingRow(
        label: 'Appearance',
        description: 'Theme and contrast',
        control: CloudySelect<String>(
          value: 'dark',
          options: _themes,
          onChanged: (_) {},
        ),
      ),
    ];

    final controls = [
      find.byType(CloudyToggleTrack),
      find.byType(CloudyButton),
      find.byKey(_trigger),
    ];

    testWidgets('one-line rows are 56 with the control at the end', (
      tester,
    ) async {
      _phoneWindow(tester);
      for (final platform in _phones) {
        for (final direction in TextDirection.values) {
          await _pump(
            tester,
            platform,
            card(oneLiners()),
            direction: direction,
          );
          final reason = '${platform.name} ${direction.name}';
          expect(surface, findsNWidgets(3), reason: reason);
          for (final (i, control) in controls.indexed) {
            final row = tester.getRect(surface.at(i));
            expect(row.height, 56, reason: '$reason row $i');
            final box = tester.getRect(control);
            expect(
              box.center.dy,
              closeTo(row.center.dy, 0.5),
              reason: '$reason row $i: the control centres on the row',
            );
            // The row's 20px gutter on the trailing side.
            expect(
              direction == TextDirection.ltr
                  ? row.right - box.right
                  : box.left - row.left,
              closeTo(20, 0.01),
              reason: '$reason row $i: the control at the end',
            );
            final words = tester.getRect(text.at(i));
            expect(
              direction == TextDirection.ltr
                  ? words.left - row.left
                  : row.right - words.right,
              closeTo(20, 0.01),
              reason: '$reason row $i: the text at the start',
            );
          }
        }
      }
    });

    testWidgets('a slider row is 56 beside its text past 768', (tester) async {
      _phoneWindow(tester, width: 852);
      for (final platform in _phones) {
        await _pump(
          tester,
          platform,
          card([
            CloudySettingRow(
              label: 'Text size',
              description: 'Lists and notes',
              slider: CloudySlider(
                value: 14,
                min: 10,
                max: 20,
                onChanged: (_) {},
              ),
            ),
          ], width: 800),
        );
        expect(
          tester.getSize(surface).height,
          56,
          reason: '${platform.name} slider row',
        );
      }
    });

    testWidgets('wrapped text and a text scale grow the row', (tester) async {
      _phoneWindow(tester);
      for (final platform in _phones) {
        await _pump(
          tester,
          platform,
          card([
            CloudySettingRow(
              label: 'Show completed tasks in every list and every board',
              description: 'Keeps them crossed out until the week ends',
              value: true,
              onChanged: (_) {},
            ),
          ]),
        );
        final wrapped = tester.getSize(text).height;
        expect(wrapped, greaterThan(42), reason: 'the text wraps');
        expect(
          tester.getSize(surface).height,
          wrapped + 14,
          reason: '${platform.name} wrapped: 7 above and below the text',
        );

        await _pump(tester, platform, card(oneLiners()), textScale: 1.3);
        for (var i = 0; i < 3; i++) {
          final lines = tester.getSize(text.at(i)).height;
          expect(lines + 14, greaterThan(56), reason: 'the 1.3x pair');
          expect(
            tester.getSize(surface.at(i)).height,
            lines + 14,
            reason: '${platform.name} 1.3x row $i',
          );
        }
      }
    });

    testWidgets("a button's label that outgrows its slot wraps, and the row "
        'grows with it', (tester) async {
      _phoneWindow(tester);
      const long =
          'Export every setting to a file now, with every theme and its '
          'colours, so the label outgrows the slot';
      Widget row() => card([
        CloudySettingRow(
          label: 'Backup',
          description: 'Keeps a copy',
          control: CloudyButton(label: long, onPressed: () {}),
        ),
      ]);
      for (final platform in _phones) {
        await _pump(tester, platform, row());
        final label = tester.renderObject<RenderParagraph>(find.text(long));
        expect(label.didExceedMaxLines, isFalse, reason: platform.name);
        expect(
          tester.getSize(find.text(long)).height,
          greaterThan(30),
          reason: '${platform.name} the label wraps',
        );
        final button = tester.getSize(find.byKey(_body));
        expect(
          button.height,
          greaterThan(36),
          reason: '${platform.name} the button grows with its label',
        );
        // The web's coarse `.setting-control .btn` pads 6 above and below a
        // wrapped label, never the alert's 8; the box keeps its 1px edge.
        expect(
          button.height,
          tester.getSize(find.text(long)).height + 14,
          reason: '${platform.name} the wrapped label pads 6',
        );
        expect(
          tester.getSize(surface).height,
          button.height + 14,
          reason: '${platform.name} the row grows with the button',
        );
      }
      // A desktop row never takes the phone's wrap rule: a narrow one keeps
      // the one ellipsized line and the button's 36.
      for (final platform in _desktops) {
        await _pump(tester, platform, row());
        final label = tester.renderObject<RenderParagraph>(find.text(long));
        expect(label.didExceedMaxLines, isTrue, reason: platform.name);
        expect(
          tester.getSize(find.text(long)).height,
          17,
          reason: '${platform.name} one line',
        );
        expect(
          tester.getSize(find.byKey(_body)).height,
          36,
          reason: '${platform.name} the button keeps 36',
        );
      }
    });

    testWidgets('a desktop row keeps its height', (tester) async {
      for (final platform in _desktops) {
        await _pump(tester, platform, card(oneLiners(), width: 900));
        // 16 above and below an 18 label, 4 and a 19 description: the
        // height before phones took 56, read on the same fixture.
        for (var i = 0; i < 3; i++) {
          expect(
            tester.getSize(surface.at(i)).height,
            73,
            reason: '${platform.name} row $i',
          );
        }
      }
    });

    testWidgets('a paired phone row lines up on its name in a baseline row, '
        'laid out and dry', (tester) async {
      _phoneWindow(tester);
      final style = CloudyType.base.copyWith(
        height: 1.3,
        fontWeight: CloudyType.w500,
      );
      for (final platform in _phones) {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          routedApp(
            platform,
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text('Ref', style: style),
                SizedBox(
                  width: 340,
                  child: CloudySettingsCard(
                    rows: [
                      CloudySettingRow(
                        label: 'Backup',
                        description: 'Copy these',
                        control: CloudyButton(
                          label: 'Export',
                          onPressed: () {},
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        final why = platform.name;
        final refTop = tester.getTopLeft(find.text('Ref')).dy;
        expect(
          tester.getTopLeft(find.text('Backup')).dy,
          closeTo(refTop, 0.01),
          reason: '$why: laid out on the name',
        );
        final ref = tester.renderObject<RenderParagraph>(find.text('Ref'));
        final card = tester.renderObject<RenderBox>(
          find.byType(CloudySettingsCard),
        );
        final cardTop = tester.getTopLeft(find.byType(CloudySettingsCard)).dy;
        final baseline =
            refTop +
            ref.getDryBaseline(ref.constraints, TextBaseline.alphabetic)! -
            cardTop;
        expect(
          card.getDryBaseline(
            const BoxConstraints.tightFor(width: 340),
            TextBaseline.alphabetic,
          ),
          closeTo(baseline, 0.01),
          reason: '$why: dry, on the name',
        );
      }
    });
  });

  group('a phone row lays out by what its control slot holds', () {
    final surface = find.byKey(const ValueKey('cloudySettingSurface'));
    final track = find.byKey(const ValueKey('cloudySliderTrack'));

    Widget card(Widget control) => SizedBox(
      width: 361,
      child: CloudySettingsCard(
        rows: [
          CloudySettingRow(
            label: 'Row environment',
            description: 'Theme and contrast',
            control: control,
          ),
        ],
      ),
    );

    CloudySelect<String> select() => CloudySelect<String>(
      value: 'dark',
      options: _themes,
      onChanged: (_) {},
    );

    testWidgets('a select or a button pairs at 56 through one wrapper and '
        'through several', (tester) async {
      _phoneWindow(tester);
      // The wrapper's own inset past the slot's 20px gutter.
      final wrappers = <(String, Widget Function(Widget), double)>[
        ('a SizedBox', (w) => SizedBox(width: 200, child: w), 0),
        (
          'a Padding in a SizedBox',
          (w) => Padding(
            padding: const EdgeInsets.all(2),
            child: SizedBox(child: w),
          ),
          2,
        ),
        ("an app's own widget", (w) => _AppBox(child: w), 0),
        (
          "an app's own widget in a Padding",
          (w) => _AppBox(
            child: Padding(padding: const EdgeInsets.all(2), child: w),
          ),
          2,
        ),
      ];
      for (final platform in _phones) {
        for (final (name, wrap, inset) in wrappers) {
          final controls = <Widget>[
            select(),
            CloudyButton(label: 'Export', onPressed: () {}),
          ];
          for (final control in controls) {
            await _pump(tester, platform, card(wrap(control)));
            final why = '${platform.name} $name ${control.runtimeType}';
            final row = tester.getRect(surface);
            expect(row.height, 56, reason: why);
            final box = tester.getRect(
              control is CloudyButton
                  ? find.byKey(_body)
                  : find.byKey(_trigger),
            );
            expect(
              row.right - box.right,
              closeTo(20 + inset, 0.01),
              reason: why,
            );
            expect(box.center.dy, closeTo(row.center.dy, 0.5), reason: why);
          }
        }
      }
    });

    testWidgets('a field or a slider through wrappers stacks under the text '
        'at 393', (tester) async {
      _phoneWindow(tester);
      for (final platform in _phones) {
        await _pump(
          tester,
          platform,
          card(
            const _AppBox(
              child: Padding(
                padding: EdgeInsets.all(2),
                child: CloudyInput(placeholder: 'Limit'),
              ),
            ),
          ),
        );
        final row = tester.getRect(surface);
        final input = tester.getRect(find.byKey(_inputBox));
        final words = tester.getRect(find.text('Row environment'));
        expect(input.top, greaterThan(words.bottom), reason: platform.name);
        expect(input.left - row.left, closeTo(22, 0.01), reason: platform.name);
        expect(
          input.width,
          closeTo(row.width - 44, 0.01),
          reason: 'the field takes the row',
        );

        await _pump(
          tester,
          platform,
          SizedBox(
            width: 361,
            child: CloudySettingsCard(
              rows: [
                CloudySettingRow(
                  label: 'Text size',
                  slider: CloudySlider(
                    value: 14,
                    min: 10,
                    max: 20,
                    onChanged: (_) {},
                  ),
                ),
              ],
            ),
          ),
        );
        final sliderRow = tester.getRect(surface);
        expect(
          tester.getRect(track).top,
          greaterThan(tester.getRect(find.text('Text size')).bottom),
          reason: '${platform.name} the slider stacks',
        );
        expect(sliderRow.height, greaterThan(56), reason: platform.name);
      }
    });
  });

  group('a phone row settles its shape before its first paint', () {
    final surface = find.byKey(const ValueKey('cloudySettingSurface'));
    final track = find.byKey(const ValueKey('cloudySliderTrack'));
    const labels = [
      'Show completed',
      'Backup',
      'Appearance',
      'Name',
      'Code',
      'View',
      'Text size',
    ];

    // Every kind of control a row holds, bare or inside an app's widgets.
    List<CloudySettingRow> rows({required bool wrapped}) {
      Widget wrap(Widget control) => wrapped
          ? _AppBox(
              child: Padding(padding: const EdgeInsets.all(2), child: control),
            )
          : control;
      return [
        CloudySettingRow(
          label: labels[0],
          description: 'Keeps them crossed out',
          value: true,
          onChanged: (_) {},
        ),
        CloudySettingRow(
          label: labels[1],
          description: 'Copy these settings',
          control: wrap(CloudyButton(label: 'Export', onPressed: () {})),
        ),
        CloudySettingRow(
          label: labels[2],
          description: 'Theme and contrast',
          control: wrap(
            CloudySelect<String>(
              value: 'dark',
              options: _themes,
              onChanged: (_) {},
            ),
          ),
        ),
        CloudySettingRow(
          label: labels[3],
          description: 'Shown to others',
          control: wrap(const CloudyInput(placeholder: 'Ada')),
        ),
        CloudySettingRow(
          label: labels[4],
          control: wrap(
            const CloudyCodeField(length: 6, semanticLabel: 'Code'),
          ),
        ),
        CloudySettingRow(
          label: labels[5],
          control: wrap(
            CloudySegmented(
              segments: const ['List', 'Board'],
              selectedIndex: 0,
              onSelected: (_) {},
            ),
          ),
        ),
        CloudySettingRow(
          label: labels[6],
          description: 'Lists and notes',
          slider: CloudySlider(value: 14, min: 10, max: 20, onChanged: (_) {}),
        ),
      ];
    }

    // What a frame shows of the page: each row, each label and each control.
    List<Rect> shown(WidgetTester tester) => _rects(tester, [
      surface,
      for (final label in labels) find.text(label),
      find.byType(CloudyToggleTrack),
      find.byKey(_body),
      find.byKey(_trigger),
      find.byKey(_inputBox),
      find.byType(CloudyCodeField),
      find.byType(CloudySegmented),
      track,
    ]);

    testWidgets('a card in a scroller and a page of rows draw their settled '
        'shapes from the first frame', (tester) async {
      _phoneWindow(tester);
      for (final platform in _phones) {
        for (final wrapped in [false, true]) {
          for (final direction in TextDirection.values) {
            for (final scale in [1.0, 1.3, 2.0]) {
              for (final lazy in [false, true]) {
                final card = CloudySettingsCard(rows: rows(wrapped: wrapped));
                // A list builds its children inside its own layout; a plain
                // scroller builds them before layout.
                await _mount(
                  tester,
                  platform,
                  SizedBox(
                    width: 361,
                    height: 800,
                    child: lazy
                        ? ListView(children: [card])
                        : SingleChildScrollView(child: card),
                  ),
                  textScale: scale,
                  direction: direction,
                );
                final why =
                    '${platform.name} wrapped=$wrapped ${direction.name} '
                    '${scale}x lazy=$lazy';
                expect(find.byKey(_inputBox), findsOneWidget, reason: why);
                final first = shown(tester);
                await tester.pumpAndSettle();
                expect(shown(tester), first, reason: '$why: nothing moved');
                // The settled shapes: a field under its label, a button at
                // the row's end.
                expect(
                  tester.getRect(find.byKey(_inputBox)).top,
                  greaterThan(tester.getRect(find.text(labels[3])).bottom),
                  reason: '$why: the field stacks',
                );
                final row = tester.getRect(surface.at(1));
                final button = tester.getRect(find.byKey(_body));
                expect(
                  direction == TextDirection.ltr
                      ? row.right - button.right
                      : button.left - row.left,
                  closeTo(wrapped ? 22 : 20, 0.01),
                  reason: '$why: the button pairs',
                );
              }
            }
          }
        }
      }
    });

    testWidgets('a field row stacks at 768 and sits beside its text at 769 '
        'from the first frame', (tester) async {
      for (final platform in _phones) {
        for (final width in [768.0, 769.0]) {
          _phoneWindow(tester, width: width);
          await _mount(
            tester,
            platform,
            SizedBox(
              width: width - 32,
              child: const CloudySettingsCard(
                rows: [
                  CloudySettingRow(
                    label: 'Name',
                    description: 'Shown to others',
                    control: CloudyInput(placeholder: 'Ada'),
                  ),
                ],
              ),
            ),
          );
          final first = [
            tester.getRect(surface),
            tester.getRect(find.byKey(_inputBox)),
          ];
          await tester.pumpAndSettle();
          final why = '${platform.name} at $width';
          expect(
            [tester.getRect(surface), tester.getRect(find.byKey(_inputBox))],
            first,
            reason: why,
          );
          final field = tester.getRect(find.byKey(_inputBox));
          final label = tester.getRect(find.text('Name'));
          if (width <= 768) {
            expect(field.top, greaterThan(label.bottom), reason: why);
          } else {
            expect(field.left, greaterThan(label.right), reason: why);
            expect(tester.getSize(surface).height, 56, reason: why);
          }
        }
      }
    });

    testWidgets('a change the app makes to what the slot holds reshapes the '
        'row from that frame, on the tint clock', (tester) async {
      _phoneWindow(tester);
      // The app's widget, and a fixed box whose tight size keeps the swap's
      // own relayout from reaching the row.
      final holders = <(String, Widget Function(Widget))>[
        ("an app's widget", (w) => _AppBox(child: w)),
        ('a fixed box', (w) => SizedBox(width: 160, height: 36, child: w)),
      ];
      for (final (holder, hold) in holders) {
        for (final platform in _phones) {
          final swap = GlobalKey<_SwapState>();
          Widget card({required bool field, Key? key}) => SizedBox(
            width: 361,
            child: CloudySettingsCard(
              rows: [
                CloudySettingRow(
                  label: 'Name',
                  description: 'Shown to others',
                  control: hold(_Swap(key: key, field: field)),
                ),
              ],
            ),
          );
          // A fresh row of each kind: where the reshaped one has to land.
          await _pump(tester, platform, card(field: false));
          final paired = [
            tester.getRect(surface),
            tester.getRect(find.byKey(_body)),
          ];
          await _pump(tester, platform, card(field: true));
          final stacked = [
            tester.getRect(surface),
            tester.getRect(find.byKey(_inputBox)),
          ];

          await _pump(tester, platform, card(field: true, key: swap));
          final label = find.text('Name');
          double padTop() =>
              tester.getRect(label).top - tester.getRect(surface).top;
          swap.currentState!.flip();
          await tester.pump();
          final why = '${platform.name} $holder field to button';
          final row = tester.getRect(surface);
          final button = tester.getRect(find.byKey(_body));
          // Where a fresh paired row puts it: at the slot's end, or at the
          // start of the app's fixed box there.
          expect(
            row.right - button.right,
            closeTo(paired.first.right - paired.last.right, 0.01),
            reason: why,
          );
          expect(button.center.dy, closeTo(row.center.dy, 0.5), reason: why);
          expect(padTop(), closeTo(16, 0.01), reason: '$why: the clock starts');
          // Half the tint clock's 120ms, spelled out so a shorter clock
          // reds here.
          await tester.pump(const Duration(milliseconds: 60));
          expect(padTop(), inExclusiveRange(7, 16), reason: '$why: mid-way');
          expect(
            padTop(),
            greaterThan(7.8),
            reason: '$why: still on the clock',
          );
          await tester.pumpAndSettle();
          expect(
            [tester.getRect(surface), tester.getRect(find.byKey(_body))],
            paired,
            reason: '$why: as a fresh row',
          );

          swap.currentState!.flip();
          await tester.pump();
          final back = '${platform.name} $holder button to field';
          expect(
            tester.getRect(find.byKey(_inputBox)).top,
            greaterThan(tester.getRect(label).bottom),
            reason: back,
          );
          expect(padTop(), closeTo(7, 0.01), reason: '$back: the clock starts');
          await tester.pump(CloudyMotion.tint ~/ 2);
          expect(padTop(), inExclusiveRange(7, 16), reason: '$back: mid-way');
          await tester.pumpAndSettle();
          expect(
            [tester.getRect(surface), tester.getRect(find.byKey(_inputBox))],
            stacked,
            reason: '$back: as a fresh row',
          );
        }
      }
    });

    testWidgets('a card sized by its intrinsics has its rows settled on the '
        'first frame', (tester) async {
      _phoneWindow(tester);
      for (final platform in _phones) {
        for (final wrapped in [false, true]) {
          Widget card({required bool intrinsic}) {
            final rows = CloudySettingsCard(
              rows: [
                CloudySettingRow(
                  label: 'Name',
                  description: 'Shown to others',
                  control: wrapped
                      ? const _AppBox(
                          child: Padding(
                            padding: EdgeInsets.all(2),
                            child: CloudyInput(placeholder: 'Ada'),
                          ),
                        )
                      : const CloudyInput(placeholder: 'Ada'),
                ),
              ],
            );
            // An alchemist golden group sizes each scenario this way.
            return SizedBox(
              width: 361,
              child: intrinsic ? IntrinsicHeight(child: rows) : rows,
            );
          }

          await _pump(tester, platform, card(intrinsic: false));
          final settled = [
            tester.getRect(surface),
            tester.getRect(find.byKey(_inputBox)),
          ];
          await _mount(tester, platform, card(intrinsic: true));
          final why = '${platform.name} wrapped=$wrapped';
          expect(tester.takeException(), isNull, reason: why);
          expect(
            [tester.getRect(surface), tester.getRect(find.byKey(_inputBox))],
            settled,
            reason: '$why: the stacked row from the first frame',
          );
        }
      }
    });

    testWidgets('a field an app builds during layout stacks the row from the '
        'first frame and when it swaps in', (tester) async {
      _phoneWindow(tester);
      for (final platform in _phones) {
        await _mount(
          tester,
          platform,
          SizedBox(
            width: 361,
            child: CloudySettingsCard(
              rows: [
                CloudySettingRow(
                  label: 'Name',
                  description: 'Shown to others',
                  control: LayoutBuilder(
                    builder: (context, box) =>
                        const CloudyInput(placeholder: 'Ada'),
                  ),
                ),
              ],
            ),
          ),
        );
        final why = platform.name;
        final first = [
          tester.getRect(surface),
          tester.getRect(find.byKey(_inputBox)),
        ];
        expect(
          first.last.top,
          greaterThan(tester.getRect(find.text('Name')).bottom),
          reason: '$why: stacked on the first frame',
        );
        await tester.pumpAndSettle();
        expect(
          [tester.getRect(surface), tester.getRect(find.byKey(_inputBox))],
          first,
          reason: '$why: nothing moved',
        );

        final swap = GlobalKey<_LayoutSwapState>();
        await _pump(
          tester,
          platform,
          SizedBox(
            width: 361,
            child: CloudySettingsCard(
              rows: [
                CloudySettingRow(
                  label: 'Name',
                  description: 'Shown to others',
                  control: _LayoutSwap(key: swap),
                ),
              ],
            ),
          ),
        );
        expect(tester.getSize(surface).height, 56, reason: '$why: paired');
        swap.currentState!.flip();
        await tester.pump();
        expect(
          tester.getRect(find.byKey(_inputBox)).top,
          greaterThan(tester.getRect(find.text('Name')).bottom),
          reason: '$why: the swapped-in field stacks the row on that frame',
        );
      }
    });

    testWidgets('a field an app builds during layout through a wrapper '
        'stacks the row from the first frame', (tester) async {
      _phoneWindow(tester);
      final wrappers = <(String, Widget Function(Widget))>[
        ('a fixed box', (w) => SizedBox(width: 160, height: 36, child: w)),
        (
          'a Padding',
          (w) => Padding(padding: const EdgeInsets.all(2), child: w),
        ),
        ('an Align', (w) => Align(widthFactor: 1, heightFactor: 1, child: w)),
        ("an app's widget", (w) => _AppBox(child: w)),
      ];
      for (final platform in _phones) {
        for (final (name, wrap) in wrappers) {
          await _mount(
            tester,
            platform,
            SizedBox(
              width: 361,
              child: CloudySettingsCard(
                rows: [
                  CloudySettingRow(
                    label: 'Name',
                    description: 'Shown to others',
                    control: wrap(
                      LayoutBuilder(
                        builder: (context, box) =>
                            const CloudyInput(placeholder: 'Ada'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
          final why = '${platform.name} $name';
          final first = [
            tester.getRect(surface),
            tester.getRect(find.byKey(_inputBox)),
          ];
          expect(
            first.last.top,
            greaterThan(tester.getRect(find.text('Name')).bottom),
            reason: '$why: stacked on the first frame',
          );
          await tester.pumpAndSettle();
          expect(
            [tester.getRect(surface), tester.getRect(find.byKey(_inputBox))],
            first,
            reason: '$why: nothing moved',
          );
        }
      }
    });

    testWidgets('a row that gains a divider as its slot changes reshapes on '
        'the tint clock', (tester) async {
      _phoneWindow(tester);
      for (final platform in _phones) {
        final rows = GlobalKey<_InsertState>();
        await _pump(tester, platform, _Insert(key: rows));
        final label = find.text('Second');
        final row = find.ancestor(of: label, matching: surface);
        double padTop() => tester.getRect(label).top - tester.getRect(row).top;
        final why = platform.name;
        expect(padTop(), closeTo(16, 0.01), reason: '$why: stacked at first');
        rows.currentState!.insert();
        await tester.pump();
        expect(padTop(), closeTo(16, 0.01), reason: '$why: the clock starts');
        // Half the tint clock's 120ms, spelled out so a shorter clock reds
        // here.
        await tester.pump(const Duration(milliseconds: 60));
        expect(padTop(), inExclusiveRange(7, 16), reason: '$why: mid-way');
        expect(padTop(), greaterThan(7.8), reason: '$why: still on the clock');
        await tester.pumpAndSettle();
        expect(tester.getSize(row).height, 56, reason: '$why: paired');
      }
    });

    testWidgets('a phone row reports the size it lays out at to intrinsics '
        'and dry layout', (tester) async {
      _phoneWindow(tester);
      const width = 361.0;
      Widget card(CloudySettingRow row, {bool intrinsic = false}) {
        final rows = CloudySettingsCard(rows: [row]);
        return SizedBox(
          width: width,
          child: intrinsic ? IntrinsicHeight(child: rows) : rows,
        );
      }

      // Every control a phone row holds, through every wrapper kind.
      CloudySettingRow row(int kind, Widget Function(Widget) wrap) {
        switch (kind) {
          case 0:
            return CloudySettingRow(
              label: 'Show completed',
              description: 'Keeps them crossed out',
              value: true,
              onChanged: (_) {},
            );
          case 1:
            return CloudySettingRow(
              label: 'Backup',
              description: 'Copy these settings',
              control: wrap(CloudyButton(label: 'Export', onPressed: () {})),
            );
          case 2:
            return CloudySettingRow(
              label: 'Appearance',
              description: 'Theme and contrast',
              control: wrap(
                CloudySelect<String>(
                  value: 'dark',
                  options: _themes,
                  onChanged: (_) {},
                ),
              ),
            );
          case 3:
            return CloudySettingRow(
              label: 'Name',
              description: 'Shown to others',
              control: wrap(const CloudyInput(placeholder: 'Ada')),
            );
          case 4:
            return CloudySettingRow(
              label: 'Code',
              control: wrap(
                const CloudyCodeField(length: 6, semanticLabel: 'Code'),
              ),
            );
          case 5:
            return CloudySettingRow(
              label: 'View',
              control: wrap(
                CloudySegmented(
                  segments: const ['List', 'Board'],
                  selectedIndex: 0,
                  onSelected: (_) {},
                ),
              ),
            );
          default:
            return CloudySettingRow(
              label: 'Text size',
              description: 'Lists and notes',
              slider: CloudySlider(
                value: 14,
                min: 10,
                max: 20,
                onChanged: (_) {},
              ),
            );
        }
      }

      final wrappers = <(String, Widget Function(Widget))>[
        ('bare', (w) => w),
        ('a box', (w) => SizedBox(width: 300, child: w)),
        (
          'a Padding',
          (w) => Padding(padding: const EdgeInsets.all(2), child: w),
        ),
        ('an Align', (w) => Align(widthFactor: 1, heightFactor: 1, child: w)),
        ("an app's widget", (w) => _AppBox(child: w)),
      ];
      for (final platform in _phones) {
        for (var kind = 0; kind < 7; kind++) {
          for (final (wrapName, wrap) in wrappers) {
            // A slider row owns its own slot, which takes no wrapper.
            if (kind == 6 && wrapName != 'bare') continue;
            final why = '${platform.name} kind $kind $wrapName';
            await _pump(tester, platform, card(row(kind, wrap)));
            final size = tester.getSize(surface);
            final box = tester.renderObject<RenderBox>(
              find.byType(CloudySettingRow),
            );
            expect(
              box.getMaxIntrinsicHeight(width),
              size.height,
              reason: '$why: max intrinsic',
            );
            expect(
              box.getMinIntrinsicHeight(width),
              size.height,
              reason: '$why: min intrinsic',
            );
            expect(
              box.getDryLayout(const BoxConstraints.tightFor(width: width)),
              size,
              reason: '$why: dry layout',
            );
            await _mount(
              tester,
              platform,
              card(row(kind, wrap), intrinsic: true),
            );
            final shown = tester.getRect(surface);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: why);
            expect(
              tester.getRect(surface),
              shown,
              reason: '$why: nothing moved',
            );
            expect(tester.getSize(surface), size, reason: '$why: as settled');
          }
        }
      }
    });

    testWidgets('a card of rows under IntrinsicHeight reports each row, '
        'dividers included', (tester) async {
      _phoneWindow(tester);
      const width = 361.0;
      for (final platform in _phones) {
        final why = platform.name;
        // Three rows: the second and third take a divider above the surface.
        await _mount(
          tester,
          platform,
          SizedBox(
            width: width,
            child: IntrinsicHeight(
              child: CloudySettingsCard(
                rows: [
                  for (var i = 0; i < 3; i++)
                    CloudySettingRow(
                      label: 'Row $i',
                      description: 'Shown number $i',
                      control: CloudyButton(label: 'Go', onPressed: () {}),
                    ),
                ],
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull, reason: why);
        final boxes = find.byType(CloudySettingRow);
        for (var i = 0; i < 3; i++) {
          final box = tester.renderObject<RenderBox>(boxes.at(i));
          final size = tester.getSize(boxes.at(i));
          // The surface is 56; a divider row carries its 1 above it.
          expect(size.height, i == 0 ? 56 : 57, reason: '$why row $i');
          expect(
            box.getMaxIntrinsicHeight(width),
            size.height,
            reason: '$why row $i max intrinsic',
          );
          expect(
            box.getMinIntrinsicHeight(width),
            size.height,
            reason: '$why row $i min intrinsic',
          );
          expect(
            box.getDryLayout(const BoxConstraints.tightFor(width: width)),
            size,
            reason: '$why row $i dry layout',
          );
        }
        expect(
          tester.getSize(find.byType(CloudySettingsCard)).height,
          56 + 57 + 57,
          reason: '$why the card',
        );
      }
    });

    testWidgets('a row laid beside a sibling with no width bound takes its '
        'own size', (tester) async {
      _phoneWindow(tester, width: 800);
      final rows = <(String, Widget, double)>[
        (
          'a switch row',
          CloudySettingRow(
            label: 'On',
            description: 'A row',
            value: true,
            onChanged: (_) {},
          ),
          130.1,
        ),
        (
          'a button row',
          CloudySettingRow(
            label: 'Backup',
            description: 'Copy',
            control: CloudyButton(label: 'Go', onPressed: () {}),
          ),
          155.5,
        ),
      ];
      for (final platform in _phones) {
        for (final (name, row, width) in rows) {
          final why = '${platform.name} $name';
          await _pump(
            tester,
            platform,
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [row, const Text('x')],
            ),
          );
          expect(tester.takeException(), isNull, reason: why);
          final rect = tester.getRect(find.byType(CloudySettingRow));
          // The width the row drew at before its divider parent arrived,
          // to the tenth that run printed.
          expect(rect.height, 56, reason: why);
          expect(rect.width, closeTo(width, 0.05), reason: why);
        }
      }
    });

    testWidgets('the shape decision raises no assertion through any wrapper '
        'the app puts around the slot', (tester) async {
      _phoneWindow(tester);
      final wrappers = <(String, Widget Function(Widget))>[
        ('no wrapper', (w) => w),
        ('a fixed box', (w) => SizedBox(width: 160, height: 36, child: w)),
        (
          'a Padding',
          (w) => Padding(padding: const EdgeInsets.all(2), child: w),
        ),
        (
          'a fixed box around a Padding',
          (w) => SizedBox(
            width: 160,
            height: 36,
            child: Padding(padding: const EdgeInsets.all(2), child: w),
          ),
        ),
        ('an Align', (w) => Align(widthFactor: 1, heightFactor: 1, child: w)),
        ("an app's widget", (w) => _AppBox(child: w)),
      ];
      for (final platform in _phones) {
        for (final (name, wrap) in wrappers) {
          final why = '${platform.name} $name';
          final swap = GlobalKey<_LayoutSwapState>();
          await _pump(
            tester,
            platform,
            SizedBox(
              width: 361,
              child: CloudySettingsCard(
                rows: [
                  CloudySettingRow(
                    label: 'Name',
                    description: 'Shown to others',
                    control: wrap(_LayoutSwap(key: swap)),
                  ),
                ],
              ),
            ),
          );
          swap.currentState!.flip();
          await tester.pump();
          expect(tester.takeException(), isNull, reason: why);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '$why: settled');
          expect(
            tester.getRect(find.byKey(_inputBox)).top,
            greaterThan(tester.getRect(find.text('Name')).bottom),
            reason: '$why: the field stacks',
          );
        }
      }
    });

    testWidgets('a field moving to another row reshapes both rows from that '
        'frame', (tester) async {
      _phoneWindow(tester);
      for (final platform in _phones) {
        final movers = GlobalKey<_MoversState>();
        await _pump(tester, platform, _Movers(key: movers));
        Rect label(String text) => tester.getRect(find.text(text));
        final why = platform.name;
        expect(
          tester.getRect(find.byKey(_inputBox)).top,
          greaterThan(label('First').bottom),
          reason: '$why: the first row holds the field',
        );
        movers.currentState!.move();
        await tester.pump();
        expect(
          tester.getRect(find.byKey(_inputBox)).top,
          greaterThan(label('Second').bottom),
          reason: '$why: the field stacks the second row',
        );
        final first = tester.getRect(surface.at(0));
        final button = tester.getRect(find.byKey(_body));
        expect(first.right - button.right, closeTo(20, 0.01), reason: why);
        expect(button.center.dy, closeTo(first.center.dy, 0.5), reason: why);
        await tester.pumpAndSettle();
        expect(tester.getSize(surface.at(0)).height, 56, reason: why);
      }
    });
  });

  group('the rows that are the target keep 44', () {
    testWidgets('the tab, the disclosure, the switch, the checkbox and radio '
        'rows', (tester) async {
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
                CloudyTabs(
                  tabs: const [CloudyTab('One'), CloudyTab('Two')],
                  selectedIndex: 0,
                  onSelected: (_) {},
                ),
                const CloudyDisclosure(title: 'Details', child: Text('Body')),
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
        // The 44 tab over the row's 1px rule.
        expect(
          tester.getSize(find.byType(CloudyTabs)).height,
          45,
          reason: '$reason tabs',
        );
        expect(
          tester
              .getSize(
                find
                    .descendant(
                      of: find.byType(CloudyDisclosure),
                      matching: find.byType(ConstrainedBox),
                    )
                    .first,
              )
              .height,
          44,
          reason: '$reason disclosure',
        );
        expect(
          tester.getSize(find.byType(CloudyToggleTrack)),
          const Size(44, 26),
          reason: '$reason switch',
        );
        for (final e in find.byType(CloudyCheckbox).evaluate()) {
          expect(e.size!.height, 44, reason: '$reason checkbox row');
        }
      }
    });
  });

  group('the tap area does not shrink', () {
    testWidgets('each drawn 36 control takes a finger in its ring', (
      tester,
    ) async {
      var taps = 0;
      for (final platform in _phones) {
        await _ring(
          tester,
          platform: platform,
          build: () => CloudyButton(label: 'Deploy', onPressed: () => taps++),
          box: find.byKey(_body),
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
          count: () => taps,
        );
        await _ring(
          tester,
          platform: platform,
          build: _select,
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
          build: () => SizedBox(
            width: 240,
            child: CloudyInput(placeholder: 'Name', focusNode: fresh()),
          ),
          box: find.byKey(_inputBox),
          count: () => gained,
        );
      }
    });

    testWidgets("a select's option rows keep the ring at 40", (tester) async {
      final handle = tester.ensureSemantics();
      for (final platform in _phones) {
        final picked = <String>[];
        await tester.pumpWidget(
          MaterialApp(
            theme: buildCloudyTheme().copyWith(platform: platform),
            builder: (context, child) => CloudyHitAreaRouter(child: child!),
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 200,
                  child: CloudySelect<String>(
                    value: 'dark',
                    options: _themes,
                    onChanged: picked.add,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(_trigger));
        await tester.pumpAndSettle();
        final first = find.ancestor(
          of: find.text('Auto'),
          matching: find.byType(CloudyMenuRowFace),
        );
        final box = tester.getRect(first);
        expect(box.height, 40, reason: '${platform.name} row 40');
        final target = platform == TargetPlatform.android
            ? androidTarget
            : iosTarget;
        expect(
          semanticsRectInView(tester, tester.getSemantics(first)).height,
          target,
          reason: '${platform.name} the node is the ring',
        );
        // 2 above the first row, on the panel's edge: inside its ring.
        await tester.tapAt(Offset(box.center.dx, box.top - 2));
        await tester.pumpAndSettle();
        expect(picked, ['auto'], reason: '${platform.name} the ring tap');
      }
      handle.dispose();
    });

    testWidgets('a router that arrives re-reads the node as the ring', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      const field = SizedBox(
        width: 240,
        child: CloudyInput(placeholder: 'Name'),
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
        semanticsRectInView(tester, tester.getSemantics(box)).height,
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

        // The pager's strip scrolls the page buttons inside itself.
        await tester.pumpWidget(routedApp(platform, _pager()));
        await tester.pumpAndSettle();
        for (final finder in [
          _arrow('cloudyPagePrev'),
          _page(1),
          _page(2),
          _page(4),
          _arrow('cloudyPageNext'),
        ]) {
          final box = tester.getRect(finder);
          final node = semanticsRectInView(tester, tester.getSemantics(finder));
          expect(
            node.width,
            closeTo(math.max(box.width, target), 0.01),
            reason: '$why pager $finder',
          );
          expect(
            node.height,
            closeTo(math.max(box.height, target), 0.01),
            reason: '$why pager $finder',
          );
          expect(
            node.center.dx,
            closeTo(box.center.dx, 0.01),
            reason: '$why pager $finder',
          );
          expect(
            node.center.dy,
            closeTo(box.center.dy, 0.01),
            reason: '$why pager $finder',
          );
        }

        // The select's panel scrolls its option rows.
        await tester.pumpWidget(routedApp(platform, _select()));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(_trigger));
        await tester.pumpAndSettle();
        for (final label in ['Auto', 'Light', 'Dark']) {
          final face = find.ancestor(
            of: find.text(label),
            matching: find.byType(CloudyMenuRowFace),
          );
          final box = tester.getRect(face);
          final node = semanticsRectInView(tester, tester.getSemantics(face));
          expect(node.width, closeTo(box.width, 0.01), reason: why);
          expect(
            node.height,
            math.max(box.height, target),
            reason: '$why option $label',
          );
        }

        // The palette scrolls its rows.
        await tester.pumpWidget(
          routedApp(
            platform,
            CloudyCommandPalette(
              open: true,
              onOpenChanged: (_) {},
              query: '',
              onQueryChanged: (_) {},
              groups: [
                CloudyPaletteGroup('Go to', [
                  CloudyPaletteItem(label: 'Deployments', onPressed: () {}),
                  CloudyPaletteItem(label: 'Logs', onPressed: () {}),
                ]),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (final label in ['Deployments', 'Logs']) {
          final row = find.byKey(ValueKey('cloudyPaletteRow:$label'));
          final box = tester.getRect(row);
          final node = semanticsRectInView(tester, tester.getSemantics(row));
          expect(node.width, closeTo(box.width, 0.01), reason: why);
          expect(
            node.height,
            closeTo(math.max(box.height, target), 0.01),
            reason: '$why palette $label',
          );
        }

        // The alert's actions scroll inside the alert's height cap.
        await tester.pumpWidget(
          routedApp(
            platform,
            SizedBox(
              width: 300,
              child: CloudyModal.alert(
                head: const Text('Discard changes?'),
                cancelLeads: false,
                actions: [
                  CloudyButton(label: 'Keep', onPressed: () {}),
                  CloudyButton(label: 'Discard', onPressed: () {}),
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
                CloudyInput(placeholder: 'Name', focusNode: field),
                // 2 apart: each neighbour's own pixels sit inside the
                // other's ring overhang, so every point below reds with the
                // own-pixel rule gone.
                const SizedBox(height: 2),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CloudyButton(
                      label: 'Cancel',
                      onPressed: () => log.add('cancel'),
                    ),
                    const SizedBox(width: 2),
                    CloudyButton(
                      label: 'Save',
                      onPressed: () => log.add('save'),
                    ),
                    const SizedBox(width: 2),
                    CloudyButton(
                      icon: CloudyIcons.copy,
                      semanticLabel: 'Copy',
                      onPressed: () => log.add('copy'),
                    ),
                    CloudyButton(
                      icon: CloudyIcons.edit,
                      semanticLabel: 'Edit',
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
        expect(box.height, 36, reason: '$reason field drawn');
        expect(cancel.height, 36, reason: '$reason button drawn');
        // Each edge point lies on one control's own pixels and inside the
        // neighbour's ring. A ring grows only where a box is under the
        // target, so a labelled button's ring past its width is its box:
        // only the icon pair and the field above reach a neighbour's own
        // pixels.
        final edges = <(Offset, Rect)>[
          (Offset(copy.right - 1, copy.center.dy), edit),
          (Offset(edit.left + 1, edit.center.dy), copy),
          (Offset(cancel.center.dx, cancel.top + 1), box),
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
        // In the 2 between them, half a pixel under the field is nearer the
        // field; half over the button, the button.
        await tester.tapAt(Offset(cancel.center.dx, box.bottom + 0.5));
        await tester.pumpAndSettle();
        expect(field.hasFocus, isTrue, reason: '$reason the nearer field');
        field.unfocus();
        await tester.pumpAndSettle();
        await tester.tapAt(Offset(cancel.center.dx, cancel.top - 0.5));
        await tester.pumpAndSettle();
        expect(log, hasLength(6), reason: '$reason the nearer button');
        expect(log.last, 'cancel', reason: reason);
        expect(field.hasFocus, isFalse, reason: reason);
      }
    });

    testWidgets("a chip's remove and a pager keep their own pixels", (
      tester,
    ) async {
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
              CloudyButton(label: 'Add', onPressed: () => log.add('add')),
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

        // A pager with a button 2 under page 2: page 2's own bottom pixels
        // lie inside that button's ring, and its top pixels inside page 2's.
        final pages = <String>[];
        await _pump(tester, platform, _pager());
        final page2 = tester.getRect(_page(2));
        final pager = tester.getRect(find.byType(CloudyPagination));
        await _pump(
          tester,
          platform,
          SizedBox(
            width: 380,
            height: 120,
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  top: 0,
                  child: _pager(onPageChanged: (p) => pages.add('page $p')),
                ),
                Positioned(
                  left: page2.left - pager.left,
                  top: page2.bottom - pager.top + 2,
                  child: CloudyButton(
                    label: 'Under',
                    onPressed: () => pages.add('under'),
                  ),
                ),
              ],
            ),
          ),
        );
        final under = tester.getRect(
          find.widgetWithText(CloudyButton, 'Under'),
        );
        final page = tester.getRect(_page(2));
        expect(
          targetRect(
            under,
            target,
          ).contains(Offset(page.center.dx, page.bottom - 1)),
          isTrue,
          reason: '$why page pixel in the button ring',
        );
        expect(
          targetRect(
            page,
            target,
          ).contains(Offset(under.center.dx, under.top + 1)),
          isTrue,
          reason: '$why button pixel in the page ring',
        );
        await tester.tapAt(Offset(page.center.dx, page.bottom - 1));
        await tester.pumpAndSettle();
        await tester.tapAt(Offset(under.center.dx, under.top + 1));
        await tester.pumpAndSettle();
        expect(pages, ['page 2', 'under'], reason: why);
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
      final ring = Offset(box.center.dx, box.top - 5);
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
          const SizedBox(width: 160, child: CloudyInput(placeholder: 'Name')),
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
            style: CloudyType.base.copyWith(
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
      expect(field.height, 36, reason: 'the drawn field');
      expect(field.center.dy, closeTo(button.center.dy, 0.01));
      final close = tester.getRect(find.byKey(_close));
      expect(close.size, const Size(36, 36), reason: 'the drawn close');
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('a native select wider than the slot keeps its measured '
        'width and stacks the row', (tester) async {
      GlassNative(tester).install();
      _phoneWindow(tester);
      const long = 'Production, primary region';
      CloudySelect<String> select() => CloudySelect<String>(
        value: 'production',
        options: const [
          CloudySelectOption(value: 'production', label: long),
          CloudySelectOption(value: 'staging', label: 'Staging'),
        ],
        onChanged: (_) {},
      );
      await tester.pumpWidget(
        routedApp(TargetPlatform.iOS, SizedBox(width: 361, child: select())),
      );
      await tester.pumpAndSettle();
      final own = tester.getSize(find.byType(UiKitView));
      await tester.pumpWidget(
        routedApp(
          TargetPlatform.iOS,
          SizedBox(
            width: 361,
            child: CloudySettingsCard(
              rows: [CloudySettingRow(label: 'Environment', control: select())],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final surface = tester.getRect(
        find.byKey(const ValueKey('cloudySettingSurface')),
      );
      final label = tester.getRect(find.text('Environment'));
      final view = tester.getRect(find.byType(UiKitView));
      expect(view.size, own, reason: "the select's measured width");
      expect(
        view.top,
        greaterThanOrEqualTo(label.bottom),
        reason: 'stacked under the label',
      );
      expect(
        view.left,
        closeTo(surface.left + 20, 0.01),
        reason: 'at the start',
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets("a native button wider than the slot keeps UIKit's size and "
        'stacks the row', (tester) async {
      GlassNative(tester).install();
      _phoneWindow(tester);
      const long = 'Export every setting';
      Widget button() => CloudyButton(label: long, onPressed: () {});
      await tester.pumpWidget(
        routedApp(
          TargetPlatform.iOS,
          SizedBox(
            width: 900,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                button(),
                Text(
                  long,
                  key: const ValueKey('oracle'),
                  textScaler: TextScaler.noScaling,
                  style: CloudyType.base.copyWith(
                    fontSize: 14,
                    fontWeight: CloudyType.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final title =
          (cloudyMeasuredButtonMetrics['medium']! as Map)['title']! as Map;
      final oracle = tester.getSize(find.byKey(const ValueKey('oracle')));
      final own = Size(
        onPixelGrid((title['width']! as double) + oracle.width),
        title['height']! as double,
      );
      expect(tester.getSize(find.byType(UiKitView)), own);
      await tester.pumpWidget(
        routedApp(
          TargetPlatform.iOS,
          SizedBox(
            width: 361,
            child: CloudySettingsCard(
              rows: [CloudySettingRow(label: 'Backup', control: button())],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final surface = tester.getRect(
        find.byKey(const ValueKey('cloudySettingSurface')),
      );
      final label = tester.getRect(find.text('Backup'));
      final view = tester.getRect(find.byType(UiKitView));
      expect(view.size, own, reason: "UIKit's measured button");
      expect(
        view.top,
        greaterThanOrEqualTo(label.bottom),
        reason: 'stacked under the label',
      );
      expect(view.left, closeTo(surface.left + 20, 0.01));
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('a native segmented control wider than the slot keeps its '
        'measured width and stacks the row', (tester) async {
      GlassNative(tester).install();
      _phoneWindow(tester);
      Widget segmented() => CloudySegmented(
        segments: const ['Production', 'Staging'],
        selectedIndex: 0,
        onSelected: (_) {},
      );
      await tester.pumpWidget(
        routedApp(TargetPlatform.iOS, SizedBox(width: 900, child: segmented())),
      );
      await tester.pumpAndSettle();
      final own = tester.getSize(find.byType(UiKitView));
      await tester.pumpWidget(
        routedApp(
          TargetPlatform.iOS,
          SizedBox(
            width: 361,
            child: CloudySettingsCard(
              rows: [CloudySettingRow(label: 'View', control: segmented())],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final surface = tester.getRect(
        find.byKey(const ValueKey('cloudySettingSurface')),
      );
      final label = tester.getRect(find.text('View'));
      final view = tester.getRect(find.byType(UiKitView));
      expect(view.size, own, reason: 'the measured width');
      expect(
        view.top,
        greaterThanOrEqualTo(label.bottom),
        reason: 'stacked under the label',
      );
      expect(view.left, closeTo(surface.left + 20, 0.01));
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('a native select wider than the slot is stacked from the '
        "row's first frame", (tester) async {
      GlassNative(tester).install();
      _phoneWindow(tester);
      // The probe answers first, so the row mounts on Apple's select.
      await tester.pumpWidget(routedApp(TargetPlatform.iOS, _select()));
      await tester.pumpAndSettle();
      final surface = find.byKey(const ValueKey('cloudySettingSurface'));
      for (final direction in TextDirection.values) {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          routedApp(
            TargetPlatform.iOS,
            Directionality(
              textDirection: direction,
              child: const SizedBox(
                width: 361,
                child: CloudySettingsCard(
                  rows: [
                    CloudySettingRow(
                      label: 'Environment',
                      control: _Picker(start: 'long'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        final why = direction.name;
        expect(find.byType(UiKitView), findsOneWidget, reason: why);
        List<Rect> shown() => [
          tester.getRect(surface),
          tester.getRect(find.byType(UiKitView)),
          tester.getRect(find.text('Environment')),
        ];
        final first = shown();
        await tester.pumpAndSettle();
        expect(shown(), first, reason: '$why: nothing moved');
        final [row, view, label] = first;
        expect(view.top, greaterThanOrEqualTo(label.bottom), reason: why);
        expect(
          direction == TextDirection.ltr
              ? view.left - row.left
              : row.right - view.right,
          closeTo(20, 0.01),
          reason: '$why: at the start',
        );
      }
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('a native select that narrows to fit pairs again, as a fresh '
        'row in that state does', (tester) async {
      GlassNative(tester).install();
      _phoneWindow(tester);
      await tester.pumpWidget(routedApp(TargetPlatform.iOS, _select()));
      await tester.pumpAndSettle();
      final surface = find.byKey(const ValueKey('cloudySettingSurface'));
      Widget app(String start, {Key? key}) => routedApp(
        TargetPlatform.iOS,
        SizedBox(
          width: 361,
          child: CloudySettingsCard(
            rows: [
              CloudySettingRow(
                label: 'Environment',
                control: _Picker(key: key, start: start),
              ),
            ],
          ),
        ),
      );
      List<Rect> shown() => [
        tester.getRect(surface),
        tester.getRect(find.byType(UiKitView)),
      ];
      Future<List<Rect>> fresh(String start) async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(app(start));
        await tester.pumpAndSettle();
        return shown();
      }

      final long = await fresh('long');
      final short = await fresh('short');
      expect(short.first.height, 56, reason: 'a fresh short row pairs');
      expect(
        short.first.right - short.last.right,
        closeTo(20, 0.01),
        reason: 'its select at the end',
      );
      expect(long.first.height, greaterThan(56), reason: 'a long one stacks');

      final picker = GlobalKey<_PickerState>();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(app('long', key: picker));
      await tester.pumpAndSettle();
      expect(shown(), long, reason: 'stacked at first');
      picker.currentState!.pick('short');
      await tester.pumpAndSettle();
      expect(shown(), short, reason: 'the short pick pairs again');
      picker.currentState!.pick('long');
      await tester.pumpAndSettle();
      expect(shown(), long, reason: 'the long pick stacks again');
      // The app swaps the select for a box of its own in the same row: the
      // select's width leaves the slot with it.
      await tester.pumpWidget(
        routedApp(
          TargetPlatform.iOS,
          const SizedBox(
            width: 361,
            child: CloudySettingsCard(
              rows: [
                CloudySettingRow(
                  label: 'Environment',
                  control: SizedBox(width: 40, height: 32),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(UiKitView), findsNothing);
      expect(tester.getSize(surface).height, 56, reason: 'the select left');
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('a native control wider than the slot reports its stacked '
        'size to intrinsics and dry layout', (tester) async {
      GlassNative(tester).install();
      _phoneWindow(tester);
      CloudySelect<String> select() => CloudySelect<String>(
        value: 'production',
        options: const [
          CloudySelectOption(
            value: 'production',
            label: 'Production, primary region',
          ),
          CloudySelectOption(value: 'staging', label: 'Staging'),
        ],
        onChanged: (_) {},
      );
      await tester.pumpWidget(
        routedApp(TargetPlatform.iOS, SizedBox(width: 361, child: select())),
      );
      await tester.pumpAndSettle();
      Widget card({required bool intrinsic}) {
        final rows = CloudySettingsCard(
          rows: [CloudySettingRow(label: 'Environment', control: select())],
        );
        return SizedBox(
          width: 361,
          child: intrinsic ? IntrinsicHeight(child: rows) : rows,
        );
      }

      final surface = find.byKey(const ValueKey('cloudySettingSurface'));
      await tester.pumpWidget(
        routedApp(TargetPlatform.iOS, card(intrinsic: false)),
      );
      await tester.pumpAndSettle();
      final size = tester.getSize(surface);
      expect(size.height, greaterThan(56), reason: 'the select stacks the row');
      final box = tester.renderObject<RenderBox>(find.byType(CloudySettingRow));
      expect(box.getMaxIntrinsicHeight(361), size.height);
      expect(box.getMinIntrinsicHeight(361), size.height);
      expect(box.getDryLayout(const BoxConstraints.tightFor(width: 361)), size);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        routedApp(TargetPlatform.iOS, card(intrinsic: true)),
      );
      final shown = tester.getRect(surface);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'no overflow in the card');
      expect(tester.getRect(surface), shown, reason: 'nothing moved');
      expect(tester.getSize(surface), size, reason: 'as settled');
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('a native control wider than the slot under a description '
        'reports its stacked size to intrinsics', (tester) async {
      GlassNative(tester).install();
      _phoneWindow(tester);
      CloudySelect<String> select() => CloudySelect<String>(
        value: 'production',
        options: const [
          CloudySelectOption(
            value: 'production',
            label: 'Production, primary region',
          ),
          CloudySelectOption(value: 'staging', label: 'Staging'),
        ],
        onChanged: (_) {},
      );
      await tester.pumpWidget(
        routedApp(TargetPlatform.iOS, SizedBox(width: 361, child: select())),
      );
      await tester.pumpAndSettle();
      Widget card({required bool intrinsic}) {
        final rows = CloudySettingsCard(
          rows: [
            CloudySettingRow(
              label: 'Environment',
              description: 'Where it runs',
              control: select(),
            ),
          ],
        );
        return SizedBox(
          width: 361,
          child: intrinsic ? IntrinsicHeight(child: rows) : rows,
        );
      }

      final surface = find.byKey(const ValueKey('cloudySettingSurface'));
      await tester.pumpWidget(
        routedApp(TargetPlatform.iOS, card(intrinsic: false)),
      );
      await tester.pumpAndSettle();
      final size = tester.getSize(surface);
      expect(size.height, greaterThan(56), reason: 'the select stacks the row');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        routedApp(TargetPlatform.iOS, card(intrinsic: true)),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'no overflow in the card');
      expect(tester.getSize(surface), size, reason: 'as settled');
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets("a native control's own size report stacks the row and pairs "
        'it again', (tester) async {
      final native = GlassNative(tester)..install();
      _phoneWindow(tester);
      await tester.pumpWidget(routedApp(TargetPlatform.iOS, _select()));
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        routedApp(
          TargetPlatform.iOS,
          SizedBox(
            width: 361,
            child: CloudySettingsCard(
              rows: [
                CloudySettingRow(
                  label: 'Backup',
                  control: CloudyButton(label: 'Export', onPressed: () {}),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final surface = find.byKey(const ValueKey('cloudySettingSurface'));
      Future<(Rect, Rect)> report(double width) async {
        await native.barEvent('cloudy_xui/control', 'size', {
          'width': width,
          'height': 32.0,
        });
        await tester.pumpAndSettle();
        return (
          tester.getRect(surface),
          tester.getRect(find.byType(UiKitView)),
        );
      }

      // The pair's cap at 361 is 128.5.
      final (wide, wideView) = await report(200);
      expect(wideView.size, const Size(200, 32), reason: 'its own width');
      expect(
        wideView.top,
        greaterThanOrEqualTo(tester.getRect(find.text('Backup')).bottom),
        reason: 'wider than the slot: stacked',
      );
      expect(wideView.left, closeTo(wide.left + 20, 0.01));
      final (narrow, narrowView) = await report(80);
      expect(narrow.height, 56, reason: 'narrow again: paired');
      expect(narrow.right - narrowView.right, closeTo(20, 0.01));
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('a native control with no node of its own in a phone row '
        'lays out with no size read past its parent', (tester) async {
      GlassNative(tester)
        ..support = {
          'available': true,
          'reduceTransparency': false,
          'controls': {
            'spinner': {'width': 20.0, 'height': 20.0},
          },
        }
        ..install();
      _phoneWindow(tester);
      // Apple's spinner with no label has no screen-reader node, so nothing
      // marks it native above its view.
      Widget card(String description) => routedApp(
        TargetPlatform.iOS,
        SizedBox(
          width: 361,
          child: CloudySettingsCard(
            rows: [
              CloudySettingRow(
                label: 'Sync',
                description: description,
                control: const CloudySpinner(),
              ),
            ],
          ),
        ),
      );
      await tester.pumpWidget(card('Every hour'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(UiKitView), findsOneWidget);
      await tester.pumpWidget(card('Every two hours'));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byKey(const ValueKey('cloudySettingSurface'))),
        const Size(361, 56),
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets("Apple's segmented control and an app's own platform view in "
        'a phone row lay out with no size read past their parent', (
      tester,
    ) async {
      GlassNative(tester).install();
      _phoneWindow(tester);
      await tester.pumpWidget(routedApp(TargetPlatform.iOS, _select()));
      await tester.pumpAndSettle();
      final surface = find.byKey(const ValueKey('cloudySettingSurface'));
      final controls = <(String, Widget)>[
        (
          'segmented',
          CloudySegmented(
            segments: const ['List', 'Board'],
            selectedIndex: 0,
            onSelected: (_) {},
          ),
        ),
        (
          'app view',
          const SizedBox(
            key: ValueKey('appView'),
            width: 60,
            height: 32,
            child: UiKitView(
              viewType: 'app/map',
              creationParams: <String, Object?>{'zoom': 1},
              creationParamsCodec: StandardMessageCodec(),
            ),
          ),
        ),
      ];
      for (final (name, control) in controls) {
        Widget card(String description) => routedApp(
          TargetPlatform.iOS,
          SizedBox(
            width: 361,
            child: CloudySettingsCard(
              rows: [
                CloudySettingRow(
                  label: 'Sync',
                  description: description,
                  control: control,
                ),
              ],
            ),
          ),
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(card('Every hour'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pumpWidget(card('Every two hours'));
        await tester.pump();
        expect(tester.takeException(), isNull, reason: name);
      }
      // The app's view is narrower than the slot: it pairs at the end.
      final row = tester.getRect(surface);
      final view = tester.getRect(find.byKey(const ValueKey('appView')));
      expect(row.height, 56);
      expect(row.right - view.right, closeTo(20, 0.01));
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });
}

/// An app's own widget around a row's control.
class _AppBox extends StatelessWidget {
  /// Constructs the wrapper.
  const new({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// An app's own widget in a row's slot that swaps a field for a button on
/// its own state, with no rebuild of the row.
class _Swap extends StatefulWidget {
  const new({required this.field, super.key});

  final bool field;

  @override
  State<_Swap> createState() => _SwapState();
}

class _SwapState extends State<_Swap> {
  late bool _field = widget.field;

  void flip() => setState(() => _field = !_field);

  // The swap's own box stays across the swap: in a box of fixed size its
  // relayout ends there, short of the row.
  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    widthFactor: 1,
    heightFactor: 1,
    child: _field
        ? const CloudyInput(placeholder: 'Ada')
        : CloudyButton(label: 'Export', onPressed: () {}),
  );
}

/// An app's own widget in a row's slot that builds its control during
/// layout, as a `LayoutBuilder` does, and swaps a button for a field.
class _LayoutSwap extends StatefulWidget {
  const new({super.key});

  @override
  State<_LayoutSwap> createState() => _LayoutSwapState();
}

class _LayoutSwapState extends State<_LayoutSwap> {
  bool _field = false;

  void flip() => setState(() => _field = !_field);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => _field
        ? const CloudyInput(placeholder: 'Ada')
        : CloudyButton(label: 'Export', onPressed: () {}),
  );
}

/// A card whose second row holds a field until a row is inserted above it,
/// which takes the field and leaves the second row a button.
class _Insert extends StatefulWidget {
  const new({super.key});

  @override
  State<_Insert> createState() => _InsertState();
}

class _InsertState extends State<_Insert> {
  final GlobalKey _field = GlobalKey();
  bool _inserted = false;

  void insert() => setState(() => _inserted = true);

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 361,
    child: CloudySettingsCard(
      rows: [
        if (_inserted)
          CloudySettingRow(
            key: const ValueKey('first'),
            label: 'First',
            description: 'Takes the field',
            control: CloudyInput(key: _field, placeholder: 'Ada'),
          ),
        CloudySettingRow(
          key: const ValueKey('second'),
          label: 'Second',
          description: 'Holds it first',
          control: _inserted
              ? CloudyButton(label: 'Export', onPressed: () {})
              : CloudyInput(key: _field, placeholder: 'Ada'),
        ),
      ],
    ),
  );
}

/// Two rows whose one field moves from the first to the second.
class _Movers extends StatefulWidget {
  const new({super.key});

  @override
  State<_Movers> createState() => _MoversState();
}

class _MoversState extends State<_Movers> {
  final GlobalKey _field = GlobalKey();
  bool _first = true;

  void move() => setState(() => _first = !_first);

  Widget _control({required bool field}) => field
      ? CloudyInput(key: _field, placeholder: 'Ada')
      : CloudyButton(label: 'Export', onPressed: () {});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 361,
    child: CloudySettingsCard(
      rows: [
        CloudySettingRow(
          label: 'First',
          description: 'Holds the field first',
          control: _control(field: _first),
        ),
        CloudySettingRow(
          label: 'Second',
          description: 'Holds it next',
          control: _control(field: !_first),
        ),
      ],
    ),
  );
}

/// An app's own select that keeps its value and picks on its own state.
class _Picker extends StatefulWidget {
  const new({required this.start, super.key});

  final String start;

  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  late String _value = widget.start;

  void pick(String value) => setState(() => _value = value);

  @override
  Widget build(BuildContext context) => CloudySelect<String>(
    value: _value,
    options: const [
      CloudySelectOption(value: 'long', label: 'Production, primary region'),
      CloudySelectOption(value: 'short', label: 'Dev'),
    ],
    onChanged: pick,
  );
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
  Widget build(BuildContext context) => CloudyMenu(
    open: _open,
    onOpenChanged: (open) => setState(() => _open = open),
    anchor: CloudyButton(
      label: 'Actions',
      onPressed: () => setState(() => _open = !_open),
    ),
    items: widget.items,
  );
}
