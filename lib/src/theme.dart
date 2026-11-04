// design system theme: maps tokens onto ThemeData and neutralizes Material
// defaults (ink splash, tonal-elevation overlay, drop shadow).
import 'dart:async';

import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/pointer_trail.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';

/// Carries palette tokens Material's ColorScheme cannot express. Read via
/// CloudyTokens.of(context). Only the palette varies by brightness, so only it
/// lerps on a theme switch; sizes/radii/motion stay const (see tokens.dart).
@immutable
class CloudyTokens extends ThemeExtension<CloudyTokens> {
  // The ThemeExtension contract is `const X(this.field)`; a primary constructor
  // cannot express the const constructor an extension needs.
  /// Constructs a [CloudyTokens] carrying [palette].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyTokens(this.palette);

  /// The palette this extension carries.
  final CloudyPalette palette;

  /// Reads the [CloudyTokens] extension off [context].
  static CloudyTokens of(BuildContext context) =>
      Theme.of(context).extension<CloudyTokens>()!;

  @override
  CloudyTokens copyWith({CloudyPalette? palette}) =>
      CloudyTokens(palette ?? this.palette);

  @override
  CloudyTokens lerp(covariant ThemeExtension<CloudyTokens>? other, double t) {
    if (other is! CloudyTokens) return this;
    return CloudyTokens(CloudyPalette.lerp(palette, other.palette, t));
  }

  // ThemeData compares its extensions by ==; identity here would make every
  // rebuilt theme new, and AnimatedTheme would lerp it.
  @override
  bool operator ==(Object other) =>
      other is CloudyTokens && other.palette == palette;

  @override
  int get hashCode => palette.hashCode;
}

/// Build the theme for one brightness. Dark (Mocha) is the intended default.
///
/// [hue] is the opt-in dynamic colour switch: when set, the wallpaper's oklch
/// hue takes the accent role, each accent tier re-derived at that hue with the
/// web's own oklch lightness and chroma (keeps the sapphire ladder's contrast).
/// When null, the const sapphire palette applies.
ThemeData buildCloudyTheme({
  Brightness brightness = Brightness.dark,
  double? hue,
}) {
  final base = brightness == Brightness.dark ? cloudyMocha : cloudyLatte;
  final p = hue == null ? base : _accentFromHue(base, hue, brightness);

  return ThemeData(
    brightness: brightness,
    colorScheme: _scheme(p, brightness),
    extensions: <ThemeExtension<dynamic>>[CloudyTokens(p)],
    textTheme: _textTheme(p),
    fontFamily: CloudyType.sansFamily,
    scaffoldBackgroundColor: p.bg,
    canvasColor: p.bg,
    dividerColor: p.line,
    // Kill Material ink. Custom widgets carry their own pressed/hover state.
    splashFactory: NoSplash.splashFactory,
    splashColor: Colors.transparent,
    highlightColor: Colors.transparent,
    hoverColor: Colors.transparent,
    // Focus is the ring (cloudyFocusRing), never an ink fill.
    focusColor: Colors.transparent,
    // The web's `.icon` base, so a bare CloudyIcon sits on the ladder.
    iconTheme: IconThemeData(color: p.text3, size: 16),
    textSelectionTheme: _selection(p),
    // A bare TextField reaches the family's colours through this theme but not
    // its 36/44px ladder or 3px halo (geometry InputDecorationTheme cannot
    // express); the CloudyInput widget paints those itself.
    inputDecorationTheme: _inputDecoration(p),
    // A raw SnackBar wears the toast's tone and corners; CloudyToast is the
    // toast, with its float shadow and timing.
    snackBarTheme: _snackBar(p),
    // Dialogs and sheets: raised tone, r2 corners, no Material shadow.
    dialogTheme: _dialog(p),
    bottomSheetTheme: _bottomSheet(p),
    pageTransitionsTheme: _pageTransitions,
  );
}

/// Each platform's page route transition, named so the package owns it:
/// material_ui 1.6.0's own map. Android follows the predictive back gesture;
/// iOS and macOS take Apple's slide, read off material_ui's map, whose
/// builder lives in cupertino_ui, a package this one does not depend on.
final PageTransitionsTheme _pageTransitions = PageTransitionsTheme(
  builders: {
    TargetPlatform.android: const PredictiveBackPageTransitionsBuilder(),
    TargetPlatform.iOS: _materialDefault(TargetPlatform.iOS),
    TargetPlatform.macOS: _materialDefault(TargetPlatform.macOS),
    TargetPlatform.windows: const ZoomPageTransitionsBuilder(),
    TargetPlatform.linux: const ZoomPageTransitionsBuilder(),
  },
);

PageTransitionsBuilder _materialDefault(TargetPlatform platform) =>
    const PageTransitionsTheme().builders[platform]!;

/// [ambient] with every colour [buildCloudyTheme] takes from the palette
/// re-derived from [p], so a subtree on another palette (a glass surface's
/// re-floor) keeps the rest of the app's theme: its platform, its own
/// extensions, its density.
ThemeData cloudyThemeWithPalette(ThemeData ambient, CloudyPalette p) =>
    ambient.copyWith(
      colorScheme: _scheme(p, ambient.brightness),
      // Keyed by type, the later CloudyTokens replaces the ambient one.
      extensions: ambient.extensions.values.followedBy([CloudyTokens(p)]),
      textTheme: ambient.textTheme.merge(_textTheme(p)),
      scaffoldBackgroundColor: p.bg,
      canvasColor: p.bg,
      dividerColor: p.line,
      iconTheme: ambient.iconTheme.copyWith(color: p.text3),
      textSelectionTheme: _selection(p),
      inputDecorationTheme: _inputDecoration(p),
      snackBarTheme: _snackBar(p),
      dialogTheme: _dialog(p),
      bottomSheetTheme: _bottomSheet(p),
    );

/// The subtree of a family that paints an opaque ground: its tints mix onto
/// that ground, not onto the glass tone around it (the web's
/// `--tint-ground: transparent` on every rule that paints an opaque
/// background). Off glass the tint ground is already transparent and nothing
/// changes; the Theme stays in the tree either way, so a Reduce Transparency
/// flip keeps the subtree's state. The ground also says what [kind] it is,
/// which decides whether its content is inside a card ([CloudyCardGround]).
class CloudyOpaqueGround extends StatelessWidget {
  /// Constructs a [CloudyOpaqueGround].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyOpaqueGround({
    required this.child,
    super.key,
    this.kind = CloudyGroundKind.inline,
  });

  /// The content painted on the opaque ground.
  final Widget child;

  /// What the ground is: an inline ground inside its container, a card's, or
  /// a new surface.
  final CloudyGroundKind kind;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = CloudyTokens.of(context).palette;
    return Theme(
      data: p.tintGround.a == 0
          ? theme
          : cloudyThemeWithPalette(
              theme,
              p.copyWith(tintGround: const Color(0x00000000)),
            ),
      // A Theme re-provides its own icon theme; keep the ambient one.
      child: IconTheme(
        data: IconTheme.of(context),
        child: switch (kind) {
          CloudyGroundKind.inline => child,
          CloudyGroundKind.card => CloudyCardGround._(
            inside: true,
            child: child,
          ),
          CloudyGroundKind.surface => CloudyCardGround._(
            inside: false,
            child: child,
          ),
        },
      ),
    );
  }
}

/// What a [CloudyOpaqueGround] is, for the web's in-card rule: a descendant
/// of `:is(.card, .tier, .page-state-card, .accordion)`, however many inline
/// grounds lie between, until a new surface starts.
enum CloudyGroundKind {
  /// A ground inside its container (an input, a code block, a table and its
  /// cells, a callout, the sky): its content stays wherever the container is.
  inline,

  /// A card's ground: its content is inside the card.
  card,

  /// A new surface (a panel, a sheet, a page): its content is off any card
  /// it opened over or sits in.
  surface,
}

/// Whether the content sits inside a card: set by a card's
/// [CloudyOpaqueGround], cleared by a new surface's, passed through by every
/// inline ground and by content that paints no ground of its own (a bare page
/// on a navigator inside the card, an overlay child with no surface).
class CloudyCardGround extends InheritedWidget {
  /// Constructs the marker; only [CloudyOpaqueGround] places one.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyCardGround._({required this.inside, required super.child});

  /// Whether the subtree sits inside a card.
  final bool inside;

  /// Whether [context] sits inside a card; false with no card above.
  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CloudyCardGround>()?.inside ??
      false;

  @override
  bool updateShouldNotify(CloudyCardGround oldWidget) =>
      inside != oldWidget.inside;
}

TextSelectionThemeData _selection(CloudyPalette p) => TextSelectionThemeData(
  cursorColor: p.text,
  selectionColor: p.accentQuiet,
  selectionHandleColor: p.accent,
);

InputDecorationTheme _inputDecoration(CloudyPalette p) => InputDecorationTheme(
  filled: true,
  fillColor: p.well,
  hintStyle: CloudyType.base.copyWith(height: 1.4, color: p.textPlaceholder),
  contentPadding: const EdgeInsets.symmetric(horizontal: CloudySpace.s3),
  border: OutlineInputBorder(
    borderRadius: CloudyRadii.all,
    borderSide: BorderSide(color: p.line),
  ),
  enabledBorder: OutlineInputBorder(
    borderRadius: CloudyRadii.all,
    borderSide: BorderSide(color: p.line),
  ),
  focusedBorder: OutlineInputBorder(
    borderRadius: CloudyRadii.all,
    borderSide: BorderSide(color: p.accent),
  ),
  errorBorder: OutlineInputBorder(
    borderRadius: CloudyRadii.all,
    borderSide: BorderSide(color: p.danger),
  ),
  focusedErrorBorder: OutlineInputBorder(
    borderRadius: CloudyRadii.all,
    borderSide: BorderSide(color: p.danger),
  ),
);

SnackBarThemeData _snackBar(CloudyPalette p) => SnackBarThemeData(
  behavior: SnackBarBehavior.floating,
  backgroundColor: p.surface1,
  elevation: 0,
  contentTextStyle: CloudyType.base.copyWith(color: p.text),
  shape: const RoundedRectangleBorder(borderRadius: CloudyRadii.allR2),
);

DialogThemeData _dialog(CloudyPalette p) => DialogThemeData(
  backgroundColor: p.surface1,
  surfaceTintColor: Colors.transparent,
  elevation: 0,
  shape: const RoundedRectangleBorder(borderRadius: CloudyRadii.allR2),
);

BottomSheetThemeData _bottomSheet(CloudyPalette p) => BottomSheetThemeData(
  backgroundColor: p.surface1,
  surfaceTintColor: Colors.transparent,
  elevation: 0,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(CloudyRadii.r2)),
  ),
);

/// Re-derives the accent role at [hue] (an oklch hue in degrees) with the
/// web's own oklch chroma per tier, through the generator's clip conversion.
/// Lightness is the free variable: each tier starts at the web's sapphire
/// lightness and steps away from its surfaces (darker in light, lighter in
/// dark) in 0.005 steps, only as far as needed, until it clears its floor, so
/// every wallpaper hue keeps the sapphire ladder's contrast. The glass accent
/// text (4.5:1) and accent (3:1) start at the web's glass re-floor and clear
/// on the worst glass plates. `onAccent` stays
/// the const neutral: it is the on-colour, not the wallpaper hue. Each opaque
/// tier joins the palette's declared channels at its own oklch, so a mix
/// reads it as the web's `color-mix()` would, never as painted.
CloudyPalette _accentFromHue(
  CloudyPalette base,
  double hue,
  Brightness brightness,
) {
  final dark = brightness == Brightness.dark;
  final t = dark ? cloudyAccentDark : cloudyAccentLight;
  final declared = {...base.declared};
  Color tier(double l, double c) {
    final colour = cloudyOklchToColor(l, c, hue);
    declared[colour.toARGB32()] = CloudyChannels.oklch(l, c, hue);
    return colour;
  }

  bool fill(Color c) => _clears(c, base, false);
  bool text(Color c) => _clears(c, base, true);
  // The glass tiers clear on the worst plates a glass surface can show: the
  // bar and panel tints over pure white and pure black, as painted.
  final plates = [
    for (final tint in [base.glassTint, base.glassBarTint])
      for (final under in const [Color(0xFFFFFFFF), Color(0xFF000000)])
        Color(Color.alphaBlend(tint, under).toARGB32()),
  ];
  bool glassText(Color c) => plates.every((s) => _contrast(c, s) >= 4.5);
  bool glassGraphic(Color c) => plates.every((s) => _contrast(c, s) >= 3);
  final accentL = _tierL(t.accentL, t.accentC, hue, dark, fill);
  final hoverL = _tierL(t.hoverL, t.hoverC, hue, dark, fill);
  final pressL = _tierL(t.pressL, t.pressC, hue, dark, fill);
  final textL = _tierL(t.textL, t.textC, hue, dark, text);
  final glassTextL = _tierL(t.glassTextL, t.glassTextC, hue, dark, glassText);
  final glassAccentL = _tierL(
    t.glassAccentL,
    t.glassAccentC,
    hue,
    dark,
    glassGraphic,
  );
  final accent = tier(accentL, t.accentC);
  final accentHover = tier(hoverL, t.hoverC);
  final accentPress = tier(pressL, t.pressC);
  final accentText = tier(textL, t.textC);
  return base.copyWith(
    accent: accent,
    accentHover: accentHover,
    accentPress: accentPress,
    accentText: accentText,
    glassAccent: tier(glassAccentL, t.glassAccentC),
    glassAccentText: tier(glassTextL, t.glassTextC),
    accentQuiet: accent.withValues(alpha: dark ? 0.16 : 0.12),
    accentLine: accent.withValues(alpha: dark ? 0.38 : 0.34),
    accentGlow: BoxShadow(
      color: accent.withValues(alpha: dark ? 0.55 : 0.30),
      blurRadius: 10,
    ),
    declared: declared,
  );
}

/// Steps [l] away from the theme's surfaces in 0.005 increments until the tier
/// [clears] its floor (see [_clears] for the page tiers). Sapphire's page
/// tiers already clear, so the sapphire lightness comes back unchanged.
double _tierL(
  double l,
  double c,
  double hue,
  bool dark,
  bool Function(Color) clears,
) {
  final step = dark ? 0.005 : -0.005;
  var cur = l;
  while (!clears(cloudyOklchToColor(cur, c, hue))) {
    cur += step;
    if (cur <= 0.0 || cur >= 1.0) break;
  }
  return cur;
}

/// Whether [color] clears its floor. A text tier clears 4.5:1 on the seven
/// surfaces it sits on (the pressed `surface3` is a fill state, not a text
/// ground); a fill tier clears when [CloudyPalette.onAccent] reads 4.5:1 on it.
bool _clears(Color color, CloudyPalette base, bool isText) {
  if (!isText) return _contrast(base.onAccent, color) >= 4.5;
  final surfaces = [
    base.bg,
    base.surface1,
    base.surface2,
    base.well,
    base.skyPeak,
    base.skyMid,
    base.bandAccent,
  ];
  return surfaces.every((s) => _contrast(color, s) >= 4.5);
}

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

ColorScheme _scheme(CloudyPalette p, Brightness brightness) => ColorScheme(
  brightness: brightness,
  primary: p.accent,
  onPrimary: p.onAccent,
  primaryContainer: p.accentQuiet,
  onPrimaryContainer: CloudyMix.accentLabel(p),
  // Orange is annotation-only (never a fill), so the web ships no on-colour
  // for it; onSecondary reuses the neutral onAccent, which nothing paints.
  secondary: p.accent2,
  onSecondary: p.onAccent,
  // A container's label sits on a tint of its own hue, so it takes the web
  // tag's mix toward the text; the bare hue reads under 4.5:1 there.
  secondaryContainer: CloudyMix.tint(p.accent2, 0.14, p.tintGround, p),
  onSecondaryContainer: CloudyMix.tagText(p.accent2, p),
  tertiary: p.accent, // info folds into the accent
  onTertiary: p.onAccent,
  error: p.danger,
  onError: p.onDanger,
  errorContainer: CloudyMix.tint(p.danger, 0.14, p.tintGround, p),
  onErrorContainer: CloudyMix.tagText(p.danger, p),
  surface: p.bg,
  onSurface: p.text,
  onSurfaceVariant: p.text3,
  surfaceDim: p.well,
  surfaceBright: p.surface2,
  surfaceContainerLowest: p.well,
  surfaceContainerLow: p.bg,
  surfaceContainer: p.surface1,
  surfaceContainerHigh: p.surface2,
  surfaceContainerHighest: p.surface3,
  outline: p.line,
  outlineVariant: p.lineSoft,
  shadow: const Color(0xFF000000),
  // Transparent surfaceTint removes the M3 tonal-elevation overlay globally
  // (AppBar scroll tint, Card, Drawer, sheets). Elevation stays tone plus
  // the measured coats.
  surfaceTint: Colors.transparent,
);

TextTheme _textTheme(CloudyPalette p) {
  TextStyle t(TextStyle s, [Color? color]) =>
      s.copyWith(color: color ?? p.text);
  return TextTheme(
    displayLarge: t(CloudyType.x4l),
    displayMedium: t(CloudyType.x3l),
    headlineLarge: t(CloudyType.x2l),
    headlineMedium: t(CloudyType.xl),
    titleLarge: t(CloudyType.xl),
    titleMedium: t(CloudyType.lg),
    titleSmall: t(CloudyType.md),
    bodyLarge: t(CloudyType.md),
    bodyMedium: t(CloudyType.base),
    bodySmall: t(CloudyType.sm, p.text3),
    labelLarge: t(CloudyType.base),
    // Material paints it on navigation destinations in sentence case: the
    // web's tab label (`.tab-box`), never the tracked caps.
    labelMedium: t(CloudyType.fieldLabel, p.text3),
    labelSmall: t(CloudyType.fieldLabel, p.text3),
  );
}

/// The one dynamic-colour switch. Only on Android, with [useDynamicColor] on
/// and a wallpaper palette present, does the wallpaper's hue take the accent
/// role (each tier re-derived at that hue with the sapphire ladder's lightness
/// and chroma). Everywhere else — switch off, a non-Android platform, or no
/// palette — the accent stays sapphire. It also installs the
/// [CloudyHitAreaRouter] that gives Android controls their 48dp target, and
/// the [CloudyPointerTrail] that draws the comet and halo behind a mouse.
class CloudyThemeBuilder extends StatefulWidget {
  /// Constructs a [CloudyThemeBuilder].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyThemeBuilder({
    required this.builder,
    super.key,
    this.useDynamicColor = false,
    this.brightness = Brightness.dark,
  });

  /// Whether the Android wallpaper hue takes the accent role.
  final bool useDynamicColor;

  /// The brightness of the built theme.
  final Brightness brightness;

  /// Builds the child from the theme.
  final Widget Function(BuildContext context, ThemeData theme) builder;

  @override
  State<CloudyThemeBuilder> createState() => _CloudyThemeBuilderState();
}

class _CloudyThemeBuilderState extends State<CloudyThemeBuilder> {
  double? _hue;

  @override
  void initState() {
    super.initState();
    unawaited(_init());
  }

  Future<void> _init() async {
    if (!widget.useDynamicColor) return;
    if (defaultTargetPlatform != TargetPlatform.android) return;
    // The wallpaper hue is only reachable through dynamic_color's CorePalette
    // (deprecated type): DynamicColorBuilder yields only an already-derived
    // ColorScheme, which the ruling forbids re-seeding. We read the primary
    // colour at tone 50 and take its oklch hue with the generator's inverse.
    final palette = await DynamicColorPlugin.getCorePalette();
    if (!mounted) return;
    if (palette == null) return;
    final argb = palette.primary.get(50);
    setState(() => _hue = cloudyColorHue(Color(argb)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = buildCloudyTheme(brightness: widget.brightness, hue: _hue);
    return CloudyHitAreaRouter(
      // The trail sits above the app the builder returns, so it reads its
      // brightness from this theme rather than the app's own.
      child: Theme(
        data: theme,
        child: CloudyPointerTrail(child: widget.builder(context, theme)),
      ),
    );
  }
}
