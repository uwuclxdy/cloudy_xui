// The package's own sizes: type, spacing, corners, control heights, the page
// column, motion and the dimmed icon. Hand-kept, unlike the colours beside them
// in tokens.dart: a web kit change never moves a value here.
import 'package:flutter/widgets.dart';

/// Type scale: sizes in logical px, line heights as unitless multipliers.
/// `letterSpacing` is em x px at a 1.0x text scale; [CloudyType.scaled]
/// re-resolves it under any other. Styles carry no colour; the theme applies
/// the tier colour through its TextTheme.
abstract final class CloudyType {
  /// The proportional sans, Onest.
  static const String sansFamily = 'packages/cloudy_xui/Onest';

  /// The monospace, JetBrains Mono.
  static const String monoFamily = 'packages/cloudy_xui/JetBrainsMono';

  // Whole hundreds only.
  /// Body text.
  static const FontWeight w400 = FontWeight.w400;

  /// Labels and small headings.
  static const FontWeight w500 = FontWeight.w500;

  /// Headings.
  static const FontWeight w600 = FontWeight.w600;

  /// Equal-width digits for any numeric readout on the proportional sans.
  static const List<FontFeature> tnum = [FontFeature.tabularFigures()];

  /// 11px, the smallest step.
  static const TextStyle xs = TextStyle(
    fontFamily: sansFamily,
    fontSize: 11,
    height: 1.4,
    fontWeight: w500,
  );

  /// 12px, secondary text.
  static const TextStyle sm = TextStyle(
    fontFamily: sansFamily,
    fontSize: 12,
    height: 1.5,
    fontWeight: w400,
  );

  /// 14px, body text.
  static const TextStyle base = TextStyle(
    fontFamily: sansFamily,
    fontSize: 14,
    height: 1.55,
    fontWeight: w400,
  );

  /// 16px, large body text.
  static const TextStyle md = TextStyle(
    fontFamily: sansFamily,
    fontSize: 16,
    height: 1.55,
    fontWeight: w400,
  );

  /// 20px, a card or section title, tracked at -0.01em.
  static const TextStyle lg = TextStyle(
    fontFamily: sansFamily,
    fontSize: 20,
    height: 1.2,
    fontWeight: w500,
    letterSpacing: -0.2,
  );

  /// 26px, a page section heading, tracked at -0.02em.
  static const TextStyle xl = TextStyle(
    fontFamily: sansFamily,
    fontSize: 26,
    height: 1.15,
    fontWeight: w600,
    letterSpacing: -0.52,
  );

  /// 34px, a page-state title, tracked at -0.025em.
  static const TextStyle x2l = TextStyle(
    fontFamily: sansFamily,
    fontSize: 34,
    height: 1.15,
    fontWeight: w600,
    letterSpacing: -0.85,
  );

  /// 46px, a top heading, tracked at -0.03em.
  static const TextStyle x3l = TextStyle(
    fontFamily: sansFamily,
    fontSize: 46,
    height: 1.1,
    fontWeight: w600,
    letterSpacing: -1.38,
  );

  /// 64px, the display step, tracked at -0.045em.
  static const TextStyle x4l = TextStyle(
    fontFamily: sansFamily,
    fontSize: 64,
    height: 1,
    fontWeight: w600,
    letterSpacing: -2.88,
  );

  /// The signature: 11px tracked caps, at 0.09em. Paint it through
  /// CloudyLabel, which uppercases for the caller.
  static const TextStyle label = TextStyle(
    fontFamily: sansFamily,
    fontSize: 11,
    height: 1.4,
    fontWeight: w500,
    letterSpacing: 0.99,
  );

  /// A field's label: sentence case, not caps.
  static const TextStyle fieldLabel = TextStyle(
    fontFamily: sansFamily,
    fontSize: 12,
    height: 1.2,
    fontWeight: w500,
  );

  /// A KPI value: mono, tabular, tracked at -0.03em. One of two mono slots
  /// outside code; the other is [kbd].
  static const TextStyle statValue = TextStyle(
    fontFamily: monoFamily,
    fontSize: 34,
    height: 1,
    fontWeight: w600,
    fontFeatures: tnum,
    letterSpacing: -1.02,
  );

  /// Mono numeric text.
  static const TextStyle data = TextStyle(
    fontFamily: monoFamily,
    fontSize: 12,
    height: 1.4,
    fontWeight: w400,
    fontFeatures: tnum,
  );

  /// Inline code.
  static const TextStyle code = TextStyle(
    fontFamily: monoFamily,
    fontSize: 12,
    height: 1,
    fontWeight: w400,
  );

  /// A keycap's glyph.
  static const TextStyle kbd = TextStyle(
    fontFamily: monoFamily,
    fontSize: 11,
    height: 1,
    fontWeight: w500,
  );

  /// [style] with its tracking re-resolved at the size [textScaler] renders it:
  /// tracking is an em share, and Flutter scales `fontSize` but not
  /// `letterSpacing`. Every package family calls this on a tracked style; call
  /// it on your own tracked headings. Material text read off the theme stays
  /// unscaled.
  static TextStyle scaled(TextStyle style, TextScaler textScaler) {
    final tracking = style.letterSpacing;
    final size = style.fontSize;
    if (tracking == null || size == null || size == 0) return style;
    return style.copyWith(
      letterSpacing: tracking / size * textScaler.scale(size),
    );
  }
}

/// The 4px spacing grid.
abstract final class CloudySpace {
  /// 0px.
  static const double s0 = 0;

  /// 4px.
  static const double s1 = 4;

  /// 8px.
  static const double s2 = 8;

  /// 12px.
  static const double s3 = 12;

  /// 16px.
  static const double s4 = 16;

  /// 20px.
  static const double s5 = 20;

  /// 24px.
  static const double s6 = 24;

  /// 32px.
  static const double s8 = 32;

  /// 40px.
  static const double s10 = 40;

  /// 48px.
  static const double s12 = 48;

  /// 64px.
  static const double s16 = 64;

  /// 80px.
  static const double s20 = 80;
}

/// Corner radii. [r1] is the default; [sharp] is opt-in.
abstract final class CloudyRadii {
  /// Controls and the small shapes, the default.
  static const double r1 = 12;

  /// Cards, menus, modals, sheets.
  static const double r2 = 20;

  /// A card docked to a phone's bottom edge.
  static const double dock = 24;

  /// Square corners, opt-in only.
  static const double sharp = 0;

  /// Tags, avatars and toggle tracks only.
  static const double pill = 999;

  /// [r1] on every corner.
  static const BorderRadius all = BorderRadius.all(Radius.circular(r1));

  /// [r2] on every corner.
  static const BorderRadius allR2 = BorderRadius.all(Radius.circular(r2));

  /// [pill] on every corner.
  static const BorderRadius pillAll = BorderRadius.all(Radius.circular(pill));
}

/// The height ladder buttons and inputs share, and the tap floor.
abstract final class CloudyControls {
  /// The small control.
  static const double sm = 30;

  /// The default control.
  static const double md = 36;

  /// The large control, at the tap floor.
  static const double lg = 44;

  /// The least a touch target measures.
  static const double minTarget = 44;
}

/// The page column. A full-bleed bar holds its content to
/// `pageW - 2 * CloudySpace.s8`, the column minus the page's gutter.
abstract final class CloudyLayout {
  /// The column's full width.
  static const double pageW = 1200;
}

/// Motion. Duration follows distance: [tint] (no travel), [near] (under
/// 12px), [far] (a panel), [cross] (the viewport), [slide] (indicators only).
/// Exits run at 0.6x.
abstract final class CloudyMotion {
  /// A colour, an opacity or a border.
  static const Duration tint = Duration(milliseconds: 120);

  /// Toasts, popovers, tooltips.
  static const Duration near = Duration(milliseconds: 180);

  /// Sheets and panels.
  static const Duration far = Duration(milliseconds: 260);

  /// A drawer across the viewport.
  static const Duration cross = Duration(milliseconds: 360);

  /// Sliding indicators.
  static const Duration slide = Duration(milliseconds: 440);

  /// The exit of a [tint].
  static const Duration outTint = Duration(milliseconds: 72);

  /// The exit of a [near] move.
  static const Duration outNear = Duration(milliseconds: 108);

  /// The exit of a [far] move.
  static const Duration outFar = Duration(milliseconds: 156);

  /// The step between list items, capped at six.
  static const Duration stagger = Duration(milliseconds: 40);

  /// State changes and exits.
  static const Cubic standard = Cubic(0.2, 0, 0, 1);

  /// Entrances and arrivals.
  static const Cubic easeOut = Cubic(0.16, 1, 0.3, 1);

  /// The sliding indicators' curve.
  static const Cubic slideCurve = Cubic(0, 0.85, 0.35, 1);

  /// The jelly press's settle, on [pressSpring].
  static const Duration press = Duration(milliseconds: 380);

  /// The press's spring: it overshoots, then settles at 1.
  static const Curve pressSpring = _LinearCurve(
    [
      0,
      0.020833,
      0.041667,
      0.0625,
      0.083333,
      0.104167,
      0.125,
      0.145833,
      0.166667,
      0.1875,
      0.208333,
      0.229167,
      0.25,
      0.270833,
      0.291667,
      0.3125,
      0.333333,
      0.354167,
      0.375,
      0.395833,
      0.416667,
      0.4375,
      0.458333,
      0.479167,
      0.5,
      0.520833,
      0.541667,
      0.5625,
      0.583333,
      0.604167,
      0.625,
      0.645833,
      0.666667,
      0.6875,
      0.708333,
      0.729167,
      0.75,
      0.770833,
      0.791667,
      0.8125,
      0.833333,
      0.854167,
      0.875,
      0.895833,
      0.916667,
      0.9375,
      0.958333,
      0.979167,
      1,
    ],
    [
      0,
      0.0098,
      0.0372,
      0.0793,
      0.1334,
      0.197,
      0.2675,
      0.3428,
      0.4208,
      0.4996,
      0.5777,
      0.6538,
      0.7267,
      0.7954,
      0.8592,
      0.9176,
      0.9702,
      1.0168,
      1.0574,
      1.0919,
      1.1205,
      1.1435,
      1.1613,
      1.174,
      1.1823,
      1.1865,
      1.1871,
      1.1845,
      1.1793,
      1.1718,
      1.1626,
      1.152,
      1.1404,
      1.1281,
      1.1155,
      1.1028,
      1.0904,
      1.0783,
      1.0668,
      1.056,
      1.0461,
      1.037,
      1.0289,
      1.0217,
      1.0155,
      1.0103,
      1.006,
      1.0026,
      1,
    ],
  );

  // Only the transform rides the spring: a press flattens a control wider and
  // shorter, and a fine pointer's hover grows it.
  /// A pressed control's horizontal scale.
  static const double pressScaleX = 1.05;

  /// A pressed control's vertical scale.
  static const double pressScaleY = 0.90;

  /// A hovered control's scale, under a fine pointer only.
  static const double hoverScale = 1.03;
}

/// A piecewise-linear [Curve] through sampled stops; between two stops the
/// value lerps.
class _LinearCurve extends Curve {
  /// Constructs the curve through the stops ([_xs], [_ys]).
  // ignore: unnecessary_type_name_in_constructor
  const _LinearCurve(this._xs, this._ys);

  final List<double> _xs;
  final List<double> _ys;

  @override
  double transformInternal(double t) {
    // Curve.transform returns t exactly at 0 and 1 and asserts it lies in
    // [0, 1]; the first and last x are 0 and 1.
    var i = 0;
    while (i < _xs.length - 2 && t > _xs[i + 1]) {
      i++;
    }
    final span = _xs[i + 1] - _xs[i];
    return _ys[i] + (_ys[i + 1] - _ys[i]) * (t - _xs[i]) / span;
  }
}

/// A dimmed icon's opacity. It is a graphic against its surface, so each value
/// holds the 3:1 floor there; `CloudyPalette.iconDim` carries the theme's own.
abstract final class CloudyIconDim {
  /// The dark theme's.
  static const double dimDark = 0.7;

  /// The light theme's: a light page has less room under a dim.
  static const double dimLight = 0.9;

  /// A glass surface's, both themes.
  static const double glass = 0.9;
}
