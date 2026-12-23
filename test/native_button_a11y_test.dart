// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The iOS 26+ native controls keep what the drawn ones give VoiceOver and the
// app (a control goes native only once VoiceOver reaches it as it
// reaches ours): a tooltip's message and a menu anchor's open state on the
// control's own Flutter node, the live view across an icon change, and
// native's own size across a change that cannot move it.
import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' show Tristate;

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/bar_item.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

const _control = 'cloudy_xui/control';

final _iOS = TargetPlatformVariant.only(TargetPlatform.iOS);

Widget _app(Widget child) => MaterialApp(
  theme: buildCloudyTheme(),
  home: Center(child: child),
);

int _created(GlassNative native) => native.viewCalls
    .where(
      (c) =>
          c.method == 'create' &&
          (c.arguments as Map<Object?, Object?>)['viewType'] == _control,
    )
    .length;

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(() async {
    debugCloudyGlyphRenderer = null;
    debugCloudyGlyphsReset();
    await CloudyGlassSupport.debugReset();
  });

  testWidgets(
    'a new icon still rendering keeps the live view, never a new one',
    (tester) async {
      final native = GlassNative(tester)..install();
      final gate = Completer<void>();
      final bytes = Uint8List.fromList([1, 2, 3]);
      debugCloudyGlyphRenderer = (icon) async {
        if (icon != CloudyIcons.copy) await gate.future;
        return bytes;
      };
      await tester.runAsync(() => cloudyBarGlyphs([CloudyIcons.copy]));
      Widget button(CloudyIcons icon) =>
          _app(CloudyButton(label: 'Copy', icon: icon, onPressed: () {}));
      await tester.pumpWidget(button(CloudyIcons.copy));
      await tester.pumpAndSettle();
      expect(_created(native), 1);
      await tester.pumpWidget(button(CloudyIcons.check));
      await tester.pump();
      final during = find.byType(UiKitView).evaluate().length;
      gate.complete();
      await tester.runAsync(() => cloudyBarGlyphs([CloudyIcons.check]));
      await tester.pumpAndSettle();
      expect(
        (viewsDuringRender: during, created: _created(native)),
        (viewsDuringRender: 1, created: 1),
      );
    },
    variant: _iOS,
  );

  testWidgets(
    "a change that cannot move the size keeps native's reported box",
    (tester) async {
      final native = GlassNative(tester)..install();
      Widget app({required bool enabled}) => _app(
        CloudyButton(
          key: const ValueKey('b'),
          label: 'Save',
          onPressed: enabled ? () {} : null,
        ),
      );
      await tester.pumpWidget(app(enabled: true));
      await tester.pumpAndSettle();
      await native.barEvent(_control, 'size', {'width': 71.0, 'height': 32.0});
      await tester.pump();
      expect(
        tester.getSize(find.byKey(const ValueKey('b'))),
        const Size(71, 32),
      );
      await tester.pumpWidget(app(enabled: false));
      expect(
        tester.getSize(find.byKey(const ValueKey('b'))),
        const Size(71, 32),
      );
    },
    variant: _iOS,
  );

  testWidgets(
    "a tooltip's message is the hint of Apple's button's and switch's own "
    'nodes, never sent to UIKit',
    (tester) async {
      // The switch's size as UIKit measured it: a zero-size view's node is no
      // screen-reader element.
      final native = GlassNative(tester)
        ..support = {
          'available': true,
          'reduceTransparency': false,
          'controls': {
            'switch': {'width': 63.0, 'height': 28.0},
          },
        }
        ..install();
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CloudyTooltip(
                message: 'Copy api key',
                child: CloudyButton(label: 'Copy', onPressed: () {}),
              ),
              CloudyTooltip(
                message: 'Join nearby networks',
                child: CloudyToggle(
                  value: true,
                  onChanged: (_) {},
                  semanticLabel: 'Wi-Fi',
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final view in find.byType(UiKitView).evaluate().toList()) {
        expect(tester.getSemantics(find.byWidget(view.widget)), isNotNull);
      }
      expect(tester.takeException(), isNull);
      final hints = {
        for (final label in ['Copy', 'Wi-Fi'])
          label: find.semantics.byLabel(label).evaluate().single.hint,
      };
      expect(hints, {'Copy': 'Copy api key', 'Wi-Fi': 'Join nearby networks'});
      expect([
        ...native.barCreated[_control]!,
        ...?native.barUpdates[_control],
      ], everyElement(isNot(contains('hint'))));
      semantics.dispose();
    },
    variant: _iOS,
  );

  testWidgets(
    "a tooltip alone around Apple's button builds its semantics cleanly",
    (tester) async {
      GlassNative(tester).install();
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          CloudyTooltip(
            message: 'Copy api key',
            child: CloudyButton(label: 'Copy', onPressed: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.getSemantics(find.byType(UiKitView)), isNotNull);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    },
    variant: _iOS,
  );

  testWidgets(
    "a menu anchor's open state is Apple's button's node's expanded state; a "
    "plain button's node has none",
    (tester) async {
      final native = GlassNative(tester)..install();
      final semantics = tester.ensureSemantics();
      Widget app({required bool open}) => _app(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CloudyMenu(
              open: open,
              onOpenChanged: (_) {},
              anchor: CloudyButton(label: 'Actions', onPressed: () {}),
              items: [CloudyMenuItem(label: 'Rename', onPressed: () {})],
            ),
            CloudyButton(label: 'Save', onPressed: () {}),
          ],
        ),
      );
      Map<String, Tristate> expanded() => {
        for (final label in ['Actions', 'Save'])
          label: find.semantics
              .byLabel(label)
              .evaluate()
              .single
              .getSemanticsData()
              .flagsCollection
              .isExpanded,
      };
      await tester.pumpWidget(app(open: false));
      await tester.pumpAndSettle();
      expect(expanded(), {'Actions': Tristate.isFalse, 'Save': Tristate.none});
      await tester.pumpWidget(app(open: true));
      await tester.pumpAndSettle();
      expect(expanded(), {'Actions': Tristate.isTrue, 'Save': Tristate.none});
      expect([
        ...native.barCreated[_control]!,
        ...?native.barUpdates[_control],
      ], everyElement(isNot(contains('expanded'))));
      semantics.dispose();
    },
    variant: _iOS,
  );

  testWidgets(
    'a titled button gaining an icon still rendering keeps the live view',
    (tester) async {
      final native = GlassNative(tester)..install();
      final gate = Completer<void>();
      final bytes = Uint8List.fromList([1, 2, 3]);
      debugCloudyGlyphRenderer = (icon) async {
        await gate.future;
        return bytes;
      };
      Widget button(CloudyIcons? icon) =>
          _app(CloudyButton(label: 'Copy', icon: icon, onPressed: () {}));
      await tester.pumpWidget(button(null));
      await tester.pumpAndSettle();
      expect(_created(native), 1);
      await tester.pumpWidget(button(CloudyIcons.check));
      await tester.pump();
      final during = find.byType(UiKitView).evaluate().length;
      gate.complete();
      await tester.runAsync(() => cloudyBarGlyphs([CloudyIcons.check]));
      await tester.pumpAndSettle();
      expect(
        (viewsDuringRender: during, created: _created(native)),
        (viewsDuringRender: 1, created: 1),
      );
    },
    variant: _iOS,
  );

  testWidgets(
    'a later icon that fails to render drops the glyph as a first failure '
    'does, never keeping the old one',
    (tester) async {
      final native = GlassNative(tester)..install();
      final bytes = Uint8List.fromList([1, 2, 3]);
      debugCloudyGlyphRenderer = (icon) async {
        if (icon == CloudyIcons.check) throw StateError('no glyph');
        return bytes;
      };
      await tester.runAsync(() => cloudyBarGlyphs([CloudyIcons.copy]));
      Widget button(CloudyIcons icon) =>
          _app(CloudyButton(label: 'Copy', icon: icon, onPressed: () {}));
      await tester.pumpWidget(button(CloudyIcons.copy));
      await tester.pumpAndSettle();
      expect(native.bar(_control)['icon'], isNotNull);
      final errors = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = previous);
      await tester.pumpWidget(button(CloudyIcons.check));
      await tester.runAsync(() => cloudyBarGlyphs([CloudyIcons.check]));
      await tester.pumpAndSettle();
      FlutterError.onError = previous;
      expect(errors, hasLength(1));
      expect(native.bar(_control), containsPair('icon', null));
      expect(native.bar(_control), containsPair('title', 'Copy'));
      expect(_created(native), 1);
    },
    variant: _iOS,
  );

  testWidgets(
    'a tooltip around two native buttons is refused in debug, as around two '
    'drawn ones',
    (tester) async {
      GlassNative(tester).install();
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          CloudyTooltip(
            message: 'Edit or delete',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CloudyButton(label: 'Edit', onPressed: () {}),
                CloudyButton(label: 'Delete', onPressed: () {}),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(UiKitView), findsNWidgets(2));
      expect(tester.takeException(), isA<FlutterError>());
      semantics.dispose();
    },
    variant: _iOS,
  );

  testWidgets(
    'one control beside a plain labelled container is never refused, under a '
    'tooltip or a menu anchor',
    (tester) async {
      GlassNative(tester).install();
      final semantics = tester.ensureSemantics();
      Widget trigger(String label) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CloudyButton(label: label, onPressed: () {}),
          Semantics(container: true, label: 'beta', child: const Text('β')),
        ],
      );
      await tester.pumpWidget(
        _app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CloudyTooltip(message: 'Copy api key', child: trigger('Copy')),
              CloudyMenu(
                open: false,
                onOpenChanged: (_) {},
                anchor: trigger('Actions'),
                items: [CloudyMenuItem(label: 'Rename', onPressed: () {})],
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      semantics.dispose();
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets(
    'a tooltip around a native button and a drawn checkbox is refused in '
    'debug, as around two drawn controls',
    (tester) async {
      GlassNative(tester).install();
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          CloudyTooltip(
            message: 'Edit',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CloudyButton(label: 'Edit', onPressed: () {}),
                CloudyCheckbox(value: true, onChanged: (_) {}, label: 'Sure'),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(UiKitView), findsOneWidget);
      expect(tester.takeException(), isA<FlutterError>());
      semantics.dispose();
    },
    variant: _iOS,
  );

  testWidgets(
    'two, then one, then two native buttons under a tooltip: refused each '
    'time there are two',
    (tester) async {
      GlassNative(tester).install();
      final semantics = tester.ensureSemantics();
      Widget tooltip({required bool second}) => _app(
        CloudyTooltip(
          message: 'Edit or delete',
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CloudyButton(label: 'Edit', onPressed: () {}),
              if (second) CloudyButton(label: 'Delete', onPressed: () {}),
            ],
          ),
        ),
      );
      final refused = <bool>[];
      for (final second in [true, false, true]) {
        await tester.pumpWidget(tooltip(second: second));
        await tester.pumpAndSettle();
        refused.add(tester.takeException() is FlutterError);
      }
      expect(refused, [true, false, true]);
      semantics.dispose();
    },
    variant: _iOS,
  );
}
