// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:cloudy_xui/src/gauge.dart' show CloudyLinePainter;
import 'package:cloudy_xui/src/pushed.dart' show CloudyPushedPages;
import 'package:cloudy_xui/src/theme.dart' show buildCloudyTheme;
import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// A CorePalette (seed 0xFFE91E63) in the wire format dynamic_color's channel
// carries: five tonal palettes, thirteen tones each. Hardcoded so the test
// never calls the deprecated CorePalette.of.
const List<int> _corePalette = [
  4278190080,
  4282384404,
  4284874789,
  4287627320,
  4290510923,
  4293270113,
  4294921852,
  4294936221,
  4294947518,
  4294957534,
  4294962414,
  4294966271,
  4294967295,
  4278190080,
  4281079065,
  4282591533,
  4284235587,
  4285879899,
  4287655539,
  4289431692,
  4291338919,
  4293246402,
  4294957534,
  4294962414,
  4294966271,
  4294967295,
  4278190080,
  4281014016,
  4282723080,
  4284432668,
  4286142513,
  4287918151,
  4289759583,
  4291667063,
  4293640080,
  4294958522,
  4294962911,
  4294966271,
  4294967295,
  4278190080,
  4280293915,
  4281741103,
  4283254086,
  4284832861,
  4286477685,
  4288188047,
  4290029993,
  4291806404,
  4293714144,
  4294700782,
  4294966271,
  4294967295,
  4278190080,
  4280555802,
  4282002735,
  4283581253,
  4285160028,
  4286870389,
  4288646286,
  4290422440,
  4292264643,
  4294172127,
  4294962414,
  4294966271,
  4294967295,
];

/// Independent sRGB -> oklch (L, C, H degrees), written here rather than
/// calling the generator's `cloudyColorHue`, so the hue/ladder assertions do
/// not re-run the code under test.
(double, double, double) _oklchOf(Color c) {
  final argb = c.toARGB32();
  double lin(int v) {
    final x = v / 255;
    return x <= 0.04045
        ? x / 12.92
        : math.pow((x + 0.055) / 1.055, 2.4).toDouble();
  }

  final r = lin((argb >> 16) & 0xFF);
  final g = lin((argb >> 8) & 0xFF);
  final b = lin(argb & 0xFF);
  final l = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b;
  final m = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b;
  final s = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b;
  final lp = math.pow(l, 1 / 3).toDouble();
  final mp = math.pow(m, 1 / 3).toDouble();
  final sp = math.pow(s, 1 / 3).toDouble();
  final a = 1.9779984951 * lp - 2.428592205 * mp + 0.4505937099 * sp;
  final bb = 0.0259040371 * lp + 0.7827717662 * mp - 0.808675766 * sp;
  final ll = 0.2104542553 * lp + 0.793617785 * mp - 0.0040720468 * sp;
  return (ll, math.sqrt(a * a + bb * bb), math.atan2(bb, a) * 180 / math.pi);
}

void main() {
  test("the theme names each platform's page transition", () {
    // material_ui 1.6.0's own defaults, Android's aside, pinned so the
    // package owns them.
    for (final brightness in Brightness.values) {
      final pages = buildCloudyTheme(brightness: brightness)
          .pageTransitionsTheme
          .builders;
      // Each plays in the box a sheet moves.
      final builders = pages.map(
        (platform, pages) =>
            MapEntry(platform, (pages as CloudyPushedPages).moves),
      );
      expect(
        builders.keys,
        unorderedEquals(<TargetPlatform>[
          TargetPlatform.android,
          TargetPlatform.iOS,
          TargetPlatform.macOS,
          TargetPlatform.windows,
          TargetPlatform.linux,
        ]),
      );
      // Android's is the package's own, FadeForwards' pop scrubbed by the
      // back drag (test/android_page_back_test.dart pins the motion), never
      // material_ui's shrinking predictive back builder.
      expect(builders[TargetPlatform.android], isNotNull);
      expect(
        builders[TargetPlatform.android],
        isNot(isA<PredictiveBackPageTransitionsBuilder>()),
      );
      // Its push and pop keep the predictive back builder's: its clock, and
      // no delegated transition for the route under it (FadeForwards hands
      // one, so the null binds).
      const material = PredictiveBackPageTransitionsBuilder();
      final android = pages[TargetPlatform.android]!;
      expect(android.transitionDuration, material.transitionDuration);
      expect(material.delegatedTransition, isNull);
      expect(android.delegatedTransition, isNull);
      expect(
        const FadeForwardsPageTransitionsBuilder().delegatedTransition,
        isNotNull,
      );
      // cupertino_ui's builder, the one material_ui's own map holds; the
      // package does not depend on cupertino_ui directly, so it is named.
      for (final apple in [TargetPlatform.iOS, TargetPlatform.macOS]) {
        expect(
          builders[apple].runtimeType.toString(),
          'CupertinoPageTransitionsBuilder',
          reason: apple.name,
        );
      }
      expect(
        builders[TargetPlatform.windows],
        isA<ZoomPageTransitionsBuilder>(),
      );
      expect(builders[TargetPlatform.linux], isA<ZoomPageTransitionsBuilder>());
    }
  });

  test('buildCloudyTheme defaults to dark and maps the palette onto '
      'ColorScheme', () {
    final theme = buildCloudyTheme();
    expect(theme.brightness, Brightness.dark);
    expect(theme.scaffoldBackgroundColor, cloudyMocha.bg);
    expect(theme.colorScheme.primary, cloudyMocha.accent);
    expect(theme.colorScheme.onPrimary, cloudyMocha.onAccent);
    expect(theme.colorScheme.onPrimaryContainer, cloudyMocha.accentText);
    expect(theme.colorScheme.error, cloudyMocha.danger);
    expect(theme.colorScheme.onError, cloudyMocha.onDanger);
    expect(theme.colorScheme.secondary, cloudyMocha.accent2);
    expect(theme.colorScheme.surfaceTint, Colors.transparent);
    // Material ink is killed.
    expect(theme.splashFactory, NoSplash.splashFactory);
    expect(theme.splashColor, Colors.transparent);
  });

  test('light theme maps the light palette', () {
    final theme = buildCloudyTheme(brightness: Brightness.light);
    expect(theme.brightness, Brightness.light);
    expect(theme.scaffoldBackgroundColor, cloudyLatte.bg);
    expect(theme.colorScheme.primary, cloudyLatte.accent);
    expect(theme.colorScheme.onPrimary, cloudyLatte.onAccent);
    expect(theme.colorScheme.error, cloudyLatte.danger);
  });

  // The light accent label on the quiet fill is the web's shared remix,
  // `color-mix(in srgb, var(--accent) 70%, var(--text) 30%)`, which Chrome
  // paints 0xFF00428D.
  test('light onPrimaryContainer paints the web accent-label remix', () {
    final label = buildCloudyTheme(brightness: Brightness.light)
        .colorScheme
        .onPrimaryContainer;
    const web = Color(0xFF00428D);
    expect((label.r - web.r).abs() * 255, lessThanOrEqualTo(1.01));
    expect((label.g - web.g).abs() * 255, lessThanOrEqualTo(1.01));
    expect((label.b - web.b).abs() * 255, lessThanOrEqualTo(1.01));
  });

  // Material paints labelMedium on navigation destinations in sentence case:
  // note (13/400), text-3.
  for (final (brightness, p) in [
    (Brightness.dark, cloudyMocha),
    (Brightness.light, cloudyLatte),
  ]) {
    test('${brightness.name} labelMedium is note', () {
      final s = buildCloudyTheme(brightness: brightness).textTheme.labelMedium!;
      expect(s.letterSpacing, 0);
      expect(s.fontSize, 13);
      expect(s.fontWeight, FontWeight.w400);
      expect(s.height, 18 / 13);
      expect(s.color, p.text3);
    });
  }

  testWidgets('a plain Text and bodyMedium are 15 on 22', (tester) async {
    for (final brightness in Brightness.values) {
      final theme = buildCloudyTheme(brightness: brightness);
      final medium = theme.textTheme.bodyMedium!;
      expect(medium.fontSize, 15);
      expect(medium.height, 22 / 15);
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const Scaffold(body: Text('Plain text')),
        ),
      );
      await tester.pump();
      final paragraph = tester.renderObject<RenderParagraph>(
        find.text('Plain text'),
      );
      expect(paragraph.text.style!.fontSize, 15);
      expect(paragraph.text.style!.height, 22 / 15);
      expect(paragraph.size.height, 22);
    }
  });

  test('a hue swaps the accent role and keeps the sapphire ladder', () {
    const hue = 9.61260077450366; // the stub palette's hue (see below)
    final plain = buildCloudyTheme();
    final swapped = buildCloudyTheme(hue: hue);
    expect(plain.colorScheme.primary, cloudyMocha.accent);
    expect(swapped.colorScheme.primary, isNot(cloudyMocha.accent));
    final (l, c, h) = _oklchOf(swapped.colorScheme.primary);
    expect(h, closeTo(hue, 0.5));
    expect(l, closeTo(cloudyAccentDark.accentL, 0.01));
    expect(c, closeTo(cloudyAccentDark.accentC, 0.01));
    // Everything that is not the accent role stays on the const palette.
    expect(swapped.scaffoldBackgroundColor, cloudyMocha.bg);
    expect(swapped.colorScheme.error, cloudyMocha.danger);
    expect(swapped.colorScheme.onPrimary, cloudyMocha.onAccent);
  });

  test("the web's own hue yields exactly the sapphire tiers", () {
    final theme = buildCloudyTheme(hue: 238);
    expect(theme.colorScheme.primary, cloudyMocha.accent);
    expect(theme.colorScheme.onPrimaryContainer, cloudyMocha.accentText);
    final p = theme.extension<CloudyTokens>()!.palette;
    expect(p.accentHover, cloudyMocha.accentHover);
    expect(p.accentPress, cloudyMocha.accentPress);
    expect(p.accentQuiet, cloudyMocha.accentQuiet);
    // The line and glow tints follow the fill at the same alphas; the const
    // palette stores them as 8-bit colors, the derivation as float alphas, so
    // compare against the fill re-derived at the same alpha.
    expect(p.accentLine, cloudyMocha.accent.withValues(alpha: 0.38));
    expect(
      p.accentGlow,
      BoxShadow(
        color: cloudyMocha.accent.withValues(alpha: 0.55),
        blurRadius: 10,
      ),
    );
    // Light too, whose sapphire sits at 255.
    final light = buildCloudyTheme(brightness: Brightness.light, hue: 255);
    expect(light.colorScheme.primary, cloudyLatte.accent);
    final l = light.extension<CloudyTokens>()!.palette;
    expect(l.accentText, cloudyLatte.accentText);
    expect(l.accentQuiet, cloudyLatte.accentQuiet);
  });

  test('a stepped case lands at the hand-derived L', () {
    const cyan = Color(0xFF00BCD4);
    final theme = buildCloudyTheme(
      brightness: Brightness.light,
      hue: _oklchOf(cyan).$3,
    );
    // Hand-derived: the first 0.005 step below sapphire's 0.40 that clears
    // 4.5:1 on every surface accentText sits on is L 0.365. The sky's peak,
    // #AAB8DA, binds: oklch(0.370 0.150 210.8) paints #00506B, 4.48:1 there,
    // and oklch(0.365 0.150 210.8) paints #004E6A, 4.60:1.
    final p = theme.extension<CloudyTokens>()!.palette;
    expect(p.accentText, const Color(0xFF004E6A));
    expect(p.focusRing, const Color(0xFF004E6A), reason: 'the ring goes along');
  });

  // A label on a tint of its own hue sinks with the tint; the web's tag
  // formula (80/20 toward the text dark, 70/30 light) is what holds it.
  for (final (name, brightness, palette) in [
    ('dark', Brightness.dark, cloudyMocha),
    ('light', Brightness.light, cloudyLatte),
  ]) {
    test('$name error and secondary containers hold their label at 4.5:1', () {
      final scheme = buildCloudyTheme(brightness: brightness).colorScheme;
      for (final (slot, fill, label) in [
        ('error', scheme.errorContainer, scheme.onErrorContainer),
        ('secondary', scheme.secondaryContainer, scheme.onSecondaryContainer),
      ]) {
        for (final (groundName, ground) in [
          ('page', palette.bg),
          ('card', palette.surface1),
        ]) {
          final painted = Color.alphaBlend(fill, ground);
          final la = label.computeLuminance();
          final lb = painted.computeLuminance();
          final ratio = (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
          expect(
            ratio,
            greaterThanOrEqualTo(4.5),
            reason: '$name $slot container on $groundName',
          );
        }
      }
    });
  }

  test('CloudyTokens carries the palette through the theme extension', () {
    final theme = buildCloudyTheme();
    final tokens = theme.extension<CloudyTokens>();
    expect(tokens, isNotNull);
    expect(tokens!.palette, same(cloudyMocha));
  });

  testWidgets('CloudyThemeBuilder: switch off stays sapphire', (tester) async {
    ThemeData? built;
    await tester.pumpWidget(
      CloudyThemeBuilder(
        brightness: Brightness.dark,
        builder: (_, theme) {
          built = theme;
          return const SizedBox();
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(built!.colorScheme.primary, cloudyMocha.accent);
  });

  testWidgets('CloudyThemeBuilder: no platform palette stays sapphire', (
    tester,
  ) async {
    ThemeData? built;
    await tester.pumpWidget(
      CloudyThemeBuilder(
        brightness: Brightness.dark,
        useDynamicColor: true,
        builder: (_, theme) {
          built = theme;
          return const SizedBox();
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(built!.colorScheme.primary, cloudyMocha.accent);
  });

  testWidgets('CloudyThemeBuilder: stubbed palette takes the wallpaper hue', (
    tester,
  ) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(DynamicColorPlugin.channel, (call) async {
          if (call.method == DynamicColorPlugin.methodName) {
            // Int64List survives the method-channel codec as a typed list,
            // which dynamic_color's getCorePalette reads back as List<int>.
            return Int64List.fromList(_corePalette);
          }
          return null;
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(DynamicColorPlugin.channel, null);
    });

    ThemeData? built;
    await tester.pumpWidget(
      CloudyThemeBuilder(
        brightness: Brightness.dark,
        useDynamicColor: true,
        builder: (_, theme) {
          built = theme;
          return const SizedBox();
        },
      ),
    );
    await tester.pumpAndSettle();

    final accent = built!.colorScheme.primary;
    // The palette's primary at tone 50 is 0xFFE61A61; its oklch hue is what
    // the switch must take.
    final (_, _, paletteHue) = _oklchOf(const Color(0xFFE61A61));
    final (l, c, h) = _oklchOf(accent);
    expect(h, closeTo(paletteHue, 0.5));
    expect(l, closeTo(cloudyAccentDark.accentL, 0.01));
    expect(c, closeTo(cloudyAccentDark.accentC, 0.01));
    // Only the accent role changed; the page tone stays the const palette.
    expect(built!.scaffoldBackgroundColor, cloudyMocha.bg);
  });

  testWidgets(
    'CloudyThemeBuilder: macOS with a stubbed palette stays sapphire',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      try {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(DynamicColorPlugin.channel, (call) async {
              if (call.method == DynamicColorPlugin.methodName) {
                return Int64List.fromList(_corePalette);
              }
              return null;
            });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(DynamicColorPlugin.channel, null);
        });

        ThemeData? built;
        await tester.pumpWidget(
          CloudyThemeBuilder(
            brightness: Brightness.dark,
            useDynamicColor: true,
            builder: (_, theme) {
              built = theme;
              return const SizedBox();
            },
          ),
        );
        await tester.pumpAndSettle();
        expect(built!.colorScheme.primary, cloudyMocha.accent);
      } finally {
        // Reset inside the body: the test binding asserts this before tearDown.
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );

  testWidgets('CloudyThemeBuilder follows the system from the first frame '
      'and turns with it', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    Color? accent;
    Brightness? shown;
    await tester.pumpWidget(
      CloudyThemeBuilder(
        builder: (context, theme) => MaterialApp(
          theme: theme,
          home: Builder(
            builder: (context) {
              accent = CloudyTokens.of(context).palette.accent;
              shown = Theme.of(context).brightness;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    expect(shown, Brightness.light);
    expect(accent, cloudyLatte.accent);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    // The same soft turn as a brightness handed in: halfway between the two.
    expect(accent, isNot(cloudyLatte.accent));
    expect(accent, isNot(cloudyMocha.accent));
    await tester.pumpAndSettle();
    expect(shown, Brightness.dark);
    expect(accent, cloudyMocha.accent);
  });

  testWidgets('CloudyThemeBuilder follows a MediaQuery over it when it names '
      'another brightness than the system', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    Brightness? shown;
    Widget wrap(Brightness brightness) => MediaQuery(
      data: MediaQueryData(platformBrightness: brightness),
      child: CloudyThemeBuilder(
        builder: (_, theme) {
          shown = theme.brightness;
          return const SizedBox();
        },
      ),
    );
    await tester.pumpWidget(wrap(Brightness.dark));
    expect(shown, Brightness.dark);
    await tester.pumpWidget(wrap(Brightness.light));
    expect(shown, Brightness.light);
  });

  testWidgets('CloudyThemeBuilder with a brightness keeps it as the system '
      'turns', (tester) async {
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    Brightness? shown;
    Widget app(Brightness brightness) => CloudyThemeBuilder(
      brightness: brightness,
      builder: (_, theme) {
        shown = theme.brightness;
        return const SizedBox();
      },
    );
    for (final brightness in Brightness.values) {
      final opposite = brightness == Brightness.dark
          ? Brightness.light
          : Brightness.dark;
      tester.platformDispatcher.platformBrightnessTestValue = opposite;
      await tester.pumpWidget(app(brightness));
      expect(shown, brightness, reason: '${brightness.name} against $opposite');
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      await tester.pump();
      expect(
        shown,
        brightness,
        reason: '${brightness.name} with ${brightness.name}',
      );
      tester.platformDispatcher.platformBrightnessTestValue = opposite;
      await tester.pump();
      expect(shown, brightness, reason: '${brightness.name} back to $opposite');
    }
  });

  group('value equality', () {
    for (final brightness in Brightness.values) {
      test('two ${brightness.name} themes are equal', () {
        final a = buildCloudyTheme(brightness: brightness);
        final b = buildCloudyTheme(brightness: brightness);
        expect(a, b);
        expect(a.hashCode, b.hashCode);
      });

      test('two ${brightness.name} themes at one hue are equal', () {
        final a = buildCloudyTheme(brightness: brightness, hue: 140);
        final b = buildCloudyTheme(brightness: brightness, hue: 140);
        expect(a, b);
        expect(a.hashCode, b.hashCode);
      });
    }

    test('a different hue or brightness is a different theme', () {
      expect(buildCloudyTheme(hue: 140), isNot(buildCloudyTheme(hue: 141)));
      expect(
        buildCloudyTheme(),
        isNot(buildCloudyTheme(brightness: Brightness.light)),
      );
    });

    test('a palette differing in one list slot is a different palette', () {
      final shadows = [...cloudyMocha.elev1];
      shadows[2] = shadows[2].copyWith(blurRadius: 9);
      final series = [...cloudyMocha.chartSeries];
      series[3] = const Color(0xFF000001);
      // Fresh lists with the same values are still equal.
      expect(_withLists(cloudyMocha), cloudyMocha);
      expect(_withLists(cloudyMocha).hashCode, cloudyMocha.hashCode);
      expect(_withLists(cloudyMocha, elev1: shadows), isNot(cloudyMocha));
      expect(_withLists(cloudyMocha, chartSeries: series), isNot(cloudyMocha));
      expect(
        const CloudyTokens(cloudyMocha),
        CloudyTokens(_withLists(cloudyMocha)),
      );
    });

    test('copyWith replaces only the fields it names', () {
      expect(cloudyMocha.copyWith(), cloudyMocha);
      final dimmed = cloudyMocha.copyWith(
        text3: cloudyMocha.glassDim,
        iconDim: CloudyIconDim.glass,
      );
      expect(dimmed.text3, cloudyMocha.glassDim);
      expect(dimmed.iconDim, CloudyIconDim.glass);
      expect(
        dimmed.copyWith(text3: cloudyMocha.text3, iconDim: cloudyMocha.iconDim),
        cloudyMocha,
      );
    });

    test('the glass colour and share fields enter equality and lerp', () {
      expect(
        _withLists(cloudyMocha, glassEdge: const Color(0x1BFFFFFF)),
        isNot(cloudyMocha),
      );
      expect(
        _withLists(cloudyMocha, glassQuietShare: 0.17),
        isNot(cloudyMocha),
      );
      final mid = CloudyPalette.lerp(cloudyMocha, cloudyLatte, 0.5);
      // Halfway between the web's dark and light values: (16 + 12) / 2 %,
      // (38 + 34) / 2 %, (0.7 + 0.9) / 2.
      expect(mid.glassQuietShare, closeTo(0.14, 1e-9));
      expect(mid.glassLineShare, closeTo(0.36, 1e-9));
      expect(mid.iconDim, closeTo(0.8, 1e-9));
      // glassDim 0xFFCCD4E9 -> 0xFF3A4256: each channel halfway, rounded
      // half up (131, 139, 159.5).
      expect(mid.glassDim.toARGB32(), 0xFF838BA0);
    });

    test('the eye, ink, cel and notice grounds copy, lerp and compare', () {
      // Each colour's own channels ride the declared table, so a mix or a
      // transition reads them as the web declares them.
      const swap = Color(0xFF010203);
      for (final (name, read, swapped) in [
        ('eye', (CloudyPalette p) => p.eye, cloudyMocha.copyWith(eye: swap)),
        (
          'inkOnEye',
          (CloudyPalette p) => p.inkOnEye,
          cloudyMocha.copyWith(inkOnEye: swap),
        ),
        ('ink', (CloudyPalette p) => p.ink, cloudyMocha.copyWith(ink: swap)),
        ('cel', (CloudyPalette p) => p.cel, cloudyMocha.copyWith(cel: swap)),
        (
          'successQuiet',
          (CloudyPalette p) => p.successQuiet,
          cloudyMocha.copyWith(successQuiet: swap),
        ),
        (
          'warningQuiet',
          (CloudyPalette p) => p.warningQuiet,
          cloudyMocha.copyWith(warningQuiet: swap),
        ),
        (
          'dangerQuiet',
          (CloudyPalette p) => p.dangerQuiet,
          cloudyMocha.copyWith(dangerQuiet: swap),
        ),
      ]) {
        expect(read(swapped), swap, reason: name);
        expect(swapped, isNot(cloudyMocha), reason: name);
        expect(
          read(CloudyPalette.lerp(cloudyMocha, swapped, 0.5)),
          Color.lerp(read(cloudyMocha), swap, 0.5),
          reason: name,
        );
        for (final p in [cloudyMocha, cloudyLatte]) {
          expect(p.declared, contains(read(p).toARGB32()), reason: name);
        }
      }
    });

    testWidgets('CloudyThemeBuilder rebuilt at a wallpaper hue is equal', (
      tester,
    ) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(DynamicColorPlugin.channel, (call) async {
            if (call.method == DynamicColorPlugin.methodName) {
              return Int64List.fromList(_corePalette);
            }
            return null;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(DynamicColorPlugin.channel, null);
      });
      final built = <ThemeData>[];
      Widget host() => CloudyThemeBuilder(
        brightness: Brightness.dark,
        useDynamicColor: true,
        builder: (_, theme) {
          built.add(theme);
          return const SizedBox();
        },
      );
      await tester.pumpWidget(host());
      await tester.pumpAndSettle();
      await tester.pumpWidget(host());
      final last = built[built.length - 1];
      final before = built[built.length - 2];
      expect(last.colorScheme.primary, isNot(cloudyMocha.accent));
      expect(identical(last, before), isFalse);
      expect(last, before);
    });

    testWidgets(
      'a rebuild with a fresh theme leaves a running fade where it is',
      (tester) async {
        Color fillColor() =>
            (tester
                        .widget<CustomPaint>(
                          find.byKey(const ValueKey('cloudyMeterLine')),
                        )
                        .painter!
                    as CloudyLinePainter)
                .run
                .color(cloudyMocha);
        Widget app(CloudyMeterVariant variant) => MaterialApp(
          theme: buildCloudyTheme(),
          home: Center(
            child: SizedBox(
              width: 300,
              child: CloudyMeter(
                label: 'Object storage',
                value: 0.62,
                valueText: '9.2 / 15 GB',
                variant: variant,
              ),
            ),
          ),
        );
        await tester.pumpWidget(app(CloudyMeterVariant.normal));
        await tester.pumpAndSettle();
        await tester.pumpWidget(app(CloudyMeterVariant.warn));
        await tester.pump(const Duration(milliseconds: 60));
        final mid = fillColor();
        expect(mid, isNot(cloudyMocha.accent));
        expect(mid, isNot(cloudyMocha.warning));
        await tester.pumpWidget(app(CloudyMeterVariant.warn));
        expect(fillColor(), mid);
        await tester.pumpAndSettle();
        expect(fillColor(), cloudyMocha.warning);
      },
    );
  });
}

/// [p] rebuilt with fresh list instances, each overridable.
CloudyPalette _withLists(
  CloudyPalette p, {
  List<BoxShadow>? elev1,
  List<Color>? chartSeries,
  Color? glassEdge,
  double? glassQuietShare,
}) => CloudyPalette(
  well: p.well,
  bg: p.bg,
  surface1: p.surface1,
  surface2: p.surface2,
  surface3: p.surface3,
  line: p.line,
  lineSoft: p.lineSoft,
  text: p.text,
  text2: p.text2,
  text3: p.text3,
  text4: p.text4,
  textPlaceholder: p.textPlaceholder,
  textDisabled: p.textDisabled,
  skyPeak: p.skyPeak,
  skyMid: p.skyMid,
  bandAccent: p.bandAccent,
  accent: p.accent,
  accentHover: p.accentHover,
  accentPress: p.accentPress,
  accentText: p.accentText,
  accentQuiet: p.accentQuiet,
  accentLine: p.accentLine,
  accentGlow: p.accentGlow,
  onAccent: p.onAccent,
  focusRing: p.focusRing,
  eye: p.eye,
  inkOnEye: p.inkOnEye,
  ink: p.ink,
  cel: p.cel,
  accent2: p.accent2,
  success: p.success,
  warning: p.warning,
  danger: p.danger,
  dangerText: p.dangerText,
  onDanger: p.onDanger,
  successQuiet: p.successQuiet,
  warningQuiet: p.warningQuiet,
  dangerQuiet: p.dangerQuiet,
  chartSeries: chartSeries ?? [...p.chartSeries],
  backdrop: p.backdrop,
  elev1: elev1 ?? [...p.elev1],
  elev2: [...p.elev2],
  elevFloat: [...p.elevFloat],
  litEdge: p.litEdge,
  litEdge2: p.litEdge2,
  cardLine: p.cardLine,
  brandRing: p.brandRing,
  glassBarTint: p.glassBarTint,
  glassTint: p.glassTint,
  glassText2: p.glassText2,
  glassDim: p.glassDim,
  glassDanger: p.glassDanger,
  glassDangerText: p.glassDangerText,
  glassDisabled: p.glassDisabled,
  glassEdge: glassEdge ?? p.glassEdge,
  glassSeries: [...p.glassSeries],
  glassAccentText: p.glassAccentText,
  glassAccent: p.glassAccent,
  glassQuietShare: glassQuietShare ?? p.glassQuietShare,
  glassLineShare: p.glassLineShare,
  tintGround: p.tintGround,
  glassGround: p.glassGround,
  iconDim: p.iconDim,
  declared: p.declared,
);
