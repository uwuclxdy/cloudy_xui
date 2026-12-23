// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyPopover, the floating-panel surface (components.css `.popover`):
// native glass on one static panel pane at r2 on iOS 26+, the opaque
// surface1 + elev-float + lit-2 surface everywhere else, the live swap
// between the two, the content clipped to r2 and reading the panel's
// re-floored palette, and the nesting rule.
import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/glass.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/glass_native.dart';

const _size = Size(200, 120);

/// What the popover's content saw.
class _Seen {
  BuildContext? context;
}

/// The content: a short label, so a loose parent shrinks the panel to it.
Widget _content(_Seen seen) => Builder(
  builder: (context) {
    seen.context = context;
    return const Text('Rename', key: ValueKey('popover-content'));
  },
);

Widget _app(
  _Seen seen, {
  Brightness brightness = Brightness.dark,
  bool tight = true,
}) {
  final popover = CloudyPopover(child: _content(seen));
  return MaterialApp(
    theme: buildCloudyTheme(brightness: brightness),
    home: Align(
      alignment: Alignment.topLeft,
      child: tight ? SizedBox.fromSize(size: _size, child: popover) : popover,
    ),
  );
}

/// The panel tint Flutter paints over the untinted glass, in the pane's r2.
const _glassTint = ShapeDecoration(
  color: Color(0xC72B2D3A),
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(20)),
  ),
);

/// The pane's own surface decoration; asserts the one pane first.
Decoration _decoration(WidgetTester tester) {
  expect(find.byType(CloudyGlassPane), findsOneWidget);
  return tester
      .widget<DecoratedBox>(
        find
            .descendant(
              of: find.byType(CloudyGlassPane),
              matching: find.byType(DecoratedBox),
            )
            .first,
      )
      .decoration;
}

final Map<String, Object?> _pane = {
  'id': 0,
  'x': 0.0,
  'y': 0.0,
  'w': _size.width,
  'h': _size.height,
  'shape': 'radius',
  'radius': 20.0,
  'interactive': false,
};

void main() {
  setUp(CloudyGlassSupport.debugReset);
  tearDown(CloudyGlassSupport.debugReset);

  testWidgets(
    'iOS glass: one native view, one static r2 panel pane the popover size, '
    'no glass edge, no shadow, no BackdropFilter',
    (tester) async {
      final native = GlassNative(tester)..install();
      await tester.pumpWidget(_app(_Seen()));
      await tester.pumpAndSettle();
      expect(find.byType(UiKitView), findsOneWidget);
      expect(native.setPanes, [
        {
          'spacing': 0.0,
          'panes': [_pane],
        },
      ]);
      final pane = tester.widget<CloudyGlassPane>(find.byType(CloudyGlassPane));
      expect(pane.material, CloudyGlassMaterial.panel);
      // `--r-2: 20px`: the popover's own corner, on glass too.
      expect(pane.shape, const CloudyGlassShape.radius(20));
      expect(pane.interactive, isFalse);
      // Apple's material draws its own rim and depth; Flutter paints the tint.
      expect(_decoration(tester), _glassTint);
      expect(find.byType(BackdropFilter), findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  for (final brightness in Brightness.values) {
    testWidgets(
      'tonal ${brightness.name}: surface1, r2, elev-float and the lit-2 edge',
      (tester) async {
        GlassNative(tester).install();
        await tester.pumpWidget(_app(_Seen(), brightness: brightness));
        await tester.pumpAndSettle();
        final p = brightness == Brightness.dark ? cloudyMocha : cloudyLatte;
        expect(find.byType(UiKitView), findsNothing);
        expect(find.byType(BackdropFilter), findsNothing);
        final decoration = _decoration(tester) as BoxDecoration;
        expect(decoration.color, p.surface1);
        expect(decoration.borderRadius, CloudyRadii.allR2);
        expect(decoration.boxShadow, p.elevFloat);
        // `--lit-2`, by hand from tokens.css: dark `inset 0 1px 0 0
        // oklch(1 0 0 / 0.100)`, a top edge; light `inset 0 -1px 0 0
        // oklch(0.55 0.03 275 / 0.145)` = rgb(108 113 132) at 37/255, a
        // bottom edge.
        expect(
          decoration.border,
          brightness == Brightness.dark
              ? const Border(top: BorderSide(color: Color(0x1AFFFFFF)))
              : const Border(bottom: BorderSide(color: Color(0x256C7184))),
        );
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );
  }

  testWidgets('a Reduce Transparency flip swaps an open popover in place', (
    tester,
  ) async {
    final native = GlassNative(tester)..install();
    final seen = _Seen();
    await tester.pumpWidget(_app(seen));
    await tester.pumpAndSettle();
    expect(find.byType(UiKitView), findsOneWidget);
    final content = tester.element(
      find.byKey(const ValueKey('popover-content')),
    );

    native.transparency!.success(true);
    await tester.pumpAndSettle();
    expect(find.byType(UiKitView), findsNothing);
    expect((_decoration(tester) as BoxDecoration).color, cloudyMocha.surface1);
    expect(CloudyTokens.of(seen.context!).palette, cloudyMocha);
    // The content kept its element across the swap.
    expect(
      tester.element(find.byKey(const ValueKey('popover-content'))),
      content,
    );

    native.transparency!.success(false);
    await tester.pumpAndSettle();
    expect(find.byType(UiKitView), findsOneWidget);
    expect(_decoration(tester), _glassTint);
    expect(CloudyTokens.of(seen.context!).palette.text3, cloudyMocha.glassDim);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('the content clips to r2 (${platform.name})', (tester) async {
      GlassNative(tester).install();
      await tester.pumpWidget(_app(_Seen()));
      await tester.pumpAndSettle();
      final clip = find.ancestor(
        of: find.byKey(const ValueKey('popover-content')),
        matching: find.byType(ClipRRect),
      );
      expect(clip, findsOneWidget);
      final widget = tester.widget<ClipRRect>(clip);
      expect(widget.borderRadius, CloudyRadii.allR2);
      expect(widget.clipBehavior, Clip.antiAlias);
      // The clip spans the whole panel, inside the pane.
      expect(tester.getSize(clip), _size);
      expect(
        find.descendant(of: find.byType(CloudyGlassPane), matching: clip),
        findsOneWidget,
      );
    }, variant: TargetPlatformVariant.only(platform));
  }

  testWidgets(
    'tonal: the clip paints as an r2 rounded rect over the whole panel',
    (tester) async {
      GlassNative(tester).install();
      await tester.pumpWidget(_app(_Seen()));
      await tester.pumpAndSettle();
      expect(
        tester.renderObject(find.byType(CloudyPopover)),
        paints..clipRRect(
          rrect: RRect.fromRectAndRadius(
            Offset.zero & _size,
            const Radius.circular(20),
          ),
        ),
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    "glass: the content reads the panel's re-floored palette, tints opaque",
    (tester) async {
      GlassNative(tester).install();
      final seen = _Seen();
      await tester.pumpWidget(_app(seen));
      await tester.pumpAndSettle();
      final p = CloudyTokens.of(seen.context!).palette;
      const m = cloudyMocha;
      expect(p.text3, m.glassDim);
      expect(p.text4, m.glassDim);
      expect(p.danger, m.glassDanger);
      expect(p.tintGround, m.surface1);
      expect(p.glassGround, m.surface1);
      expect(p, cloudyGlassPalette(m, m.surface1));
      // A danger hover inside it mixes onto the panel tone: opaque.
      expect(CloudyMix.tint(p.danger, 0.10, p.tintGround, p).a, 1.0);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'tonal: the content reads the plain palette, tints stay translucent',
    (tester) async {
      GlassNative(tester).install();
      final seen = _Seen();
      await tester.pumpWidget(_app(seen));
      await tester.pumpAndSettle();
      final p = CloudyTokens.of(seen.context!).palette;
      expect(p, cloudyMocha);
      expect(
        CloudyMix.tint(p.danger, 0.10, p.tintGround, p).a,
        closeTo(0.1, 1e-9),
      );
      expect(find.byType(CloudyGlassPane), findsOneWidget);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets('a tight parent sizes the panel, a loose one wraps the content', (
    tester,
  ) async {
    GlassNative(tester).install();
    await tester.pumpWidget(_app(_Seen()));
    await tester.pumpAndSettle();
    expect(find.byType(CloudyGlassPane), findsOneWidget);
    expect(tester.getSize(find.byType(CloudyGlassPane)), _size);

    await tester.pumpWidget(_app(_Seen(), tight: false));
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byType(CloudyGlassPane)),
      tester.getSize(find.byKey(const ValueKey('popover-content'))),
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  group('nesting', () {
    testWidgets(
      'inside another glass surface it names the fix and stays tonal',
      (tester) async {
        GlassNative(tester).install();
        final seen = _Seen();
        await tester.pumpWidget(
          MaterialApp(
            theme: buildCloudyTheme(),
            home: Align(
              alignment: Alignment.topLeft,
              child: SizedBox.fromSize(
                size: _size,
                child: CloudyGlassHost(
                  child: CloudyGlassPane(
                    material: CloudyGlassMaterial.bar,
                    shape: const CloudyGlassShape.capsule(),
                    tonal: cloudyMocha.bg,
                    tonalRadius: CloudyRadii.pillAll,
                    child: CloudyPopover(child: _content(seen)),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final error = tester.takeException();
        expect(error, isA<FlutterError>());
        expect(
          error.toString(),
          'CloudyPopover inside another glass surface.\n'
          'A floating panel never nests in glass: mount it through an '
          'OverlayPortal, so it floats in the Overlay beside the surface '
          'that opens it. Until then it paints its tonal surface.',
        );
        // Only the outer surface's native view; the popover is tonal, an
        // opaque ground that resets the bar's tint ground (`.popover`'s
        // `--tint-ground: transparent`).
        expect(find.byType(UiKitView), findsOneWidget);
        final popoverPane = find.descendant(
          of: find.byType(CloudyPopover),
          matching: find.byType(CloudyGlassPane),
        );
        final decoration =
            tester
                    .widget<DecoratedBox>(
                      find
                          .descendant(
                            of: popoverPane,
                            matching: find.byType(DecoratedBox),
                          )
                          .first,
                    )
                    .decoration
                as BoxDecoration;
        expect(decoration.color, cloudyMocha.surface1);
        expect(
          CloudyTokens.of(seen.context!).palette,
          cloudyGlassPalette(
            cloudyMocha,
            cloudyMocha.bg,
          ).copyWith(tintGround: const Color(0x00000000)),
        );
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      'opened through an OverlayPortal from inside a glass surface, it '
      'floats on its own glass',
      (tester) async {
        final native = GlassNative(tester)..install();
        final portal = OverlayPortalController()..show();
        final seen = _Seen();
        await tester.pumpWidget(
          MaterialApp(
            theme: buildCloudyTheme(),
            home: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 400,
                height: 60,
                child: CloudyGlassHost(
                  child: OverlayPortal(
                    controller: portal,
                    overlayChildBuilder: (context) => Positioned(
                      left: 16,
                      top: 80,
                      width: _size.width,
                      height: _size.height,
                      child: CloudyPopover(child: _content(seen)),
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(UiKitView), findsNWidgets(2));
        expect(
          native.setPanes,
          anyElement(
            equals({
              'spacing': 0.0,
              'panes': [_pane],
            }),
          ),
        );
        expect(
          CloudyTokens.of(seen.context!).palette,
          cloudyGlassPalette(cloudyMocha, cloudyMocha.surface1),
        );
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      'an OverlayPortal whose Overlay sits inside a glass surface still nests',
      (tester) async {
        GlassNative(tester).install();
        final portal = OverlayPortalController()..show();
        await tester.pumpWidget(
          MaterialApp(
            theme: buildCloudyTheme(),
            home: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 400,
                height: 400,
                child: CloudyGlassHost(
                  child: Overlay(
                    initialEntries: [
                      OverlayEntry(
                        builder: (context) => OverlayPortal(
                          controller: portal,
                          overlayChildBuilder: (context) => Positioned(
                            left: 16,
                            top: 80,
                            width: _size.width,
                            height: _size.height,
                            child: CloudyPopover(child: _content(_Seen())),
                          ),
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isA<FlutterError>());
        expect(find.byType(UiKitView), findsOneWidget);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      'an OverlayPortal lifting to the root Overlay past an Overlay inside a '
      'glass surface floats on its own glass',
      (tester) async {
        GlassNative(tester).install();
        final portal = OverlayPortalController()..show();
        await tester.pumpWidget(
          MaterialApp(
            theme: buildCloudyTheme(),
            home: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 400,
                height: 400,
                child: CloudyGlassHost(
                  child: Overlay(
                    initialEntries: [
                      OverlayEntry(
                        builder: (context) => OverlayPortal(
                          overlayLocation: OverlayChildLocation.rootOverlay,
                          controller: portal,
                          overlayChildBuilder: (context) => Positioned(
                            left: 16,
                            top: 80,
                            width: _size.width,
                            height: _size.height,
                            child: CloudyPopover(child: _content(_Seen())),
                          ),
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(UiKitView), findsNWidgets(2));
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      "an OverlayPortal's own child inside a glass surface still nests",
      (tester) async {
        GlassNative(tester).install();
        final portal = OverlayPortalController()..show();
        await tester.pumpWidget(
          MaterialApp(
            theme: buildCloudyTheme(),
            home: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: _size.width,
                height: _size.height,
                child: CloudyGlassHost(
                  child: OverlayPortal(
                    controller: portal,
                    overlayChildBuilder: (context) => const SizedBox(),
                    child: CloudyPopover(child: _content(_Seen())),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final error = tester.takeException();
        expect(error, isA<FlutterError>());
        expect(
          error.toString(),
          'CloudyPopover inside another glass surface.\n'
          'A floating panel never nests in glass: mount it through an '
          'OverlayPortal, so it floats in the Overlay beside the surface '
          'that opens it. Until then it paints its tonal surface.',
        );
        expect(find.byType(UiKitView), findsOneWidget);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      'an OverlayPortal lifting to a root Overlay that sits inside a glass '
      'surface still nests',
      (tester) async {
        GlassNative(tester).install();
        final portal = OverlayPortalController()..show();
        await tester.pumpWidget(
          MaterialApp(
            theme: buildCloudyTheme(),
            builder: (context, child) => CloudyGlassHost(child: child!),
            home: OverlayPortal(
              overlayLocation: OverlayChildLocation.rootOverlay,
              controller: portal,
              overlayChildBuilder: (context) => Positioned(
                left: 16,
                top: 80,
                width: _size.width,
                height: _size.height,
                child: CloudyPopover(child: _content(_Seen())),
              ),
              child: const SizedBox.expand(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final error = tester.takeException();
        expect(error, isA<FlutterError>());
        expect(
          error.toString(),
          'CloudyPopover inside another glass surface.\n'
          'A floating panel never nests in glass: mount it through an '
          'OverlayPortal, so it floats in the Overlay beside the surface '
          'that opens it. Until then it paints its tonal surface.',
        );
        expect(find.byType(UiKitView), findsOneWidget);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  });
}
