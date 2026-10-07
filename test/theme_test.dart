import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cloudy_xui/cloudy_xui.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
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
  test('dark theme is the default and maps the palette onto ColorScheme', () {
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

  test('the input decoration theme matches the input family', () {
    final theme = buildCloudyTheme();
    final d = theme.inputDecorationTheme;
    expect(d.filled, isTrue);
    expect(d.fillColor, cloudyMocha.well);
    expect(d.hintStyle!.fontSize, 14);
    expect(d.hintStyle!.height, 1.4);
    expect(d.hintStyle!.color, cloudyMocha.textPlaceholder);
    expect(
      d.contentPadding,
      const EdgeInsets.symmetric(horizontal: CloudySpace.s3),
    );
    final border = d.border! as OutlineInputBorder;
    expect(border.borderRadius, CloudyRadii.all);
    expect(border.borderSide.width, 1);
    expect(border.borderSide.color, cloudyMocha.line);
    final focused = d.focusedBorder! as OutlineInputBorder;
    expect(focused.borderSide.width, 1);
    expect(focused.borderSide.color, cloudyMocha.accent);
    final error = d.errorBorder! as OutlineInputBorder;
    expect(error.borderSide.width, 1);
    expect(error.borderSide.color, cloudyMocha.danger);
    final focusedError = d.focusedErrorBorder! as OutlineInputBorder;
    expect(focusedError.borderSide.width, 1);
    expect(focusedError.borderSide.color, cloudyMocha.danger);
  });

  test('the text cursor is the field colour, not the accent', () {
    final theme = buildCloudyTheme();
    expect(theme.textSelectionTheme.cursorColor, cloudyMocha.text);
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

  test('hue 238 yields exactly the sapphire tiers', () {
    final theme = buildCloudyTheme(hue: 238);
    expect(theme.colorScheme.primary, cloudyMocha.accent);
    expect(theme.colorScheme.onPrimaryContainer, cloudyMocha.accentText);
    final p = theme.extension<CloudyTokens>()!.palette;
    expect(p.accentHover, cloudyMocha.accentHover);
    expect(p.accentPress, cloudyMocha.accentPress);
    // The quiet/line/glow tints follow the fill at the same alphas; the const
    // palette stores them as 8-bit colors, the derivation as float alphas, so
    // compare against the fill re-derived at the same alpha.
    expect(p.accentQuiet, cloudyMocha.accent.withValues(alpha: 0.16));
    expect(p.accentLine, cloudyMocha.accent.withValues(alpha: 0.38));
    expect(
      p.accentGlow,
      BoxShadow(
        color: cloudyMocha.accent.withValues(alpha: 0.55),
        blurRadius: 10,
      ),
    );
    // Light too.
    final light = buildCloudyTheme(brightness: Brightness.light, hue: 238);
    expect(light.colorScheme.primary, cloudyLatte.accent);
    expect(light.colorScheme.onPrimaryContainer, cloudyLatte.accentText);
  });

  test('a stepped case lands at the hand-derived L', () {
    const cyan = Color(0xFF00BCD4);
    final theme = buildCloudyTheme(
      brightness: Brightness.light,
      hue: _oklchOf(cyan).$3,
    );
    // Hand-derived: the first 0.005 step below sapphire's 0.50 that clears
    // 4.5:1 on every surface accentText sits on is L 0.485 —
    //   node ~/repos/claude-design/tools/contrast.mjs "oklch(0.485 0.130 211)" "#E4E6EC" -> 4.57:1
    //   node ~/repos/claude-design/tools/contrast.mjs "oklch(0.490 0.130 211)" "#E4E6EC" -> 4.47:1
    // and oklch(0.485 0.130 211) clips to #007088.
    expect(theme.colorScheme.onPrimaryContainer, const Color(0xFF007088));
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
}
