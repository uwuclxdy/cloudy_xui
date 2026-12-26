// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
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

  /// The signature: 11px tracked caps, at 0.09em. The text brings its capitals
  /// itself.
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

  /// A KPI value: mono, tabular, tracked at -0.03em. The one mono slot outside
  /// code.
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

  // The phone scale: each style is named for what it sets. Each centres its
  // letters in its line, so a mark beside a line lines up with them, and
  // spells out its tracking, or it would take a Material parent's.
  /// The one heading of a page that opens an app or a tab, 24/700.
  static const TextStyle title = TextStyle(
    fontFamily: sansFamily,
    fontSize: 24,
    height: 30 / 24,
    leadingDistribution: TextLeadingDistribution.even,
    fontWeight: FontWeight.w700,
    letterSpacing: 0,
  );

  /// The name of one thing, 16/600: a session in a list, the page it opens, a
  /// question.
  static const TextStyle name = TextStyle(
    fontFamily: sansFamily,
    fontSize: 16,
    height: 22 / 16,
    leadingDistribution: TextLeadingDistribution.even,
    fontWeight: w600,
    letterSpacing: 0,
  );

  /// Text that is read rather than scanned, 15/400: an answer, a message, what
  /// is typed.
  static const TextStyle reading = TextStyle(
    fontFamily: sansFamily,
    fontSize: 15,
    height: 22 / 15,
    leadingDistribution: TextLeadingDistribution.even,
    fontWeight: w400,
    letterSpacing: 0,
  );

  /// The label of a row, a menu entry or a button, 15/500.
  static const TextStyle row = TextStyle(
    fontFamily: sansFamily,
    fontSize: 15,
    height: 20 / 15,
    leadingDistribution: TextLeadingDistribution.even,
    fontWeight: w500,
    letterSpacing: 0,
  );

  /// The second line under a [name] or a [row], and a value at a row's end,
  /// 13/400.
  static const TextStyle note = TextStyle(
    fontFamily: sansFamily,
    fontSize: 13,
    height: 18 / 13,
    leadingDistribution: TextLeadingDistribution.even,
    fontWeight: w400,
    letterSpacing: 0,
  );

  /// One short word in a control, 13/500: a choice in a segmented pick.
  static const TextStyle word = TextStyle(
    fontFamily: sansFamily,
    fontSize: 13,
    height: 18 / 13,
    leadingDistribution: TextLeadingDistribution.even,
    fontWeight: w500,
    letterSpacing: 0,
  );

  /// The heading over a group of blocks, and the strong word in a [note],
  /// 13/600.
  static const TextStyle group = TextStyle(
    fontFamily: sansFamily,
    fontSize: 13,
    height: 18 / 13,
    leadingDistribution: TextLeadingDistribution.even,
    fontWeight: w600,
    letterSpacing: 0,
  );

  /// The one figure a card or a ring is about, 24/700, its digits equally wide
  /// so a counting number stands still.
  static const TextStyle figure = TextStyle(
    fontFamily: sansFamily,
    fontSize: 24,
    height: 30 / 24,
    leadingDistribution: TextLeadingDistribution.even,
    fontWeight: FontWeight.w700,
    fontFeatures: tnum,
    letterSpacing: 0,
  );

  /// Lines of code, mono 12/400.
  static const TextStyle codeLines = TextStyle(
    fontFamily: monoFamily,
    fontSize: 12,
    height: 19 / 12,
    leadingDistribution: TextLeadingDistribution.even,
    fontWeight: w400,
    letterSpacing: 0,
  );

  /// One character of a code in its box, mono 17/500.
  static const TextStyle cell = TextStyle(
    fontFamily: monoFamily,
    fontSize: 17,
    height: 22 / 17,
    leadingDistribution: TextLeadingDistribution.even,
    fontWeight: w500,
    fontFeatures: tnum,
    letterSpacing: 0,
  );

  /// The heading of a chapter in running text, 18/600, between a [title] and
  /// a [name].
  static const TextStyle chapter = TextStyle(
    fontFamily: sansFamily,
    fontSize: 18,
    height: 24 / 18,
    leadingDistribution: TextLeadingDistribution.even,
    fontWeight: w600,
    letterSpacing: 0,
  );

  /// The strong word in a [reading], and the lowest heading in running text,
  /// 15/600.
  static const TextStyle strong = TextStyle(
    fontFamily: sansFamily,
    fontSize: 15,
    height: 22 / 15,
    leadingDistribution: TextLeadingDistribution.even,
    fontWeight: w600,
    letterSpacing: 0,
  );

  /// A code word inside a [reading], mono 13/400.
  static const TextStyle codeWord = TextStyle(
    fontFamily: monoFamily,
    fontSize: 13,
    height: 22 / 13,
    leadingDistribution: TextLeadingDistribution.even,
    fontWeight: w400,
    letterSpacing: 0,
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

  // The phone spaces: each is named for the two things it stands between.
  /// 8px, the screen's edge to a block.
  static const double edge = 8;

  /// 12px, a block's edge to the text in it.
  static const double inset = 12;

  /// 20px, the screen's edge to text, inside a block and outside one alike.
  static const double text = edge + inset;

  /// 2px, the cut that parts the rows of one block.
  static const double cut = 2;

  /// 6px, a block's edge to a block or a button lying in it.
  static const double nested = 6;

  /// 4px, a ground that only shows under a finger or a mouse to the edge of the
  /// place it shows in, and the least between two such grounds.
  static const double loose = 4;

  /// 8px, one block to the next.
  static const double between = 8;

  /// 12px, one part of an answer to the next.
  static const double part = 12;

  /// 18px, one speaker to the next.
  static const double speaker = 18;

  /// 4px, one message to the next by the same person.
  static const double joined = 4;

  /// 3px, how far a menu stands past the button it grew out of.
  static const double lap = 3;

  /// 6px, a control to the small line under it and to the label over it.
  static const double line = 6;

  /// 24px, how far what scrolls inside a field fades at an edge with more
  /// behind it.
  static const double fade = 24;

  /// 4px, one box of a code to the next.
  static const double cell = 4;

  /// 16px, one group of a code's boxes to the next.
  static const double cellGroup = 16;

  /// 10px, a row's mark or drawing to the text beside it.
  static const double beside = 10;

  /// 14px, a sheet's edge to what lies in it: the room its handle stands in.
  static const double handle = 14;

  /// 16px, the words of a dialog to its buttons.
  static const double answers = 16;

  /// 6px, one point of a list to the next, and a mark to the words it leads.
  static const double point = 6;

  /// 16px, how far a list's points stand in, at the least.
  static const double hang = 16;

  /// 20px, what stands over a heading in running text.
  static const double chapter = 20;

  /// 10px, a text to the button under it.
  static const double action = 10;

  /// 16px, the top of a notice to its first line.
  static const double notice = 16;

  /// 5px, how far the cross on a file stands out over its corner.
  static const double crossOver = 5;

  /// 10px, one file of a pile to the next.
  static const double pileStep = 10;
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

  // The phone corners.
  /// 20px: a block, a dialog, and a page on its way.
  static const double block = 20;

  /// 14px: what lies inside a block.
  static const double nested = 14;

  /// 16px: the ground a row shows only under a finger, as much smaller than its
  /// [block]'s as it lies inside it.
  static const double loose = block - CloudySpace.loose;

  /// 17px: a menu.
  static const double menu = 17;

  /// 18px: a sent message.
  static const double message = 18;

  /// 10px: one box of a code.
  static const double cell = 10;

  /// 5px: the ground of a code word, and the smallest marks.
  static const double word = 5;

  /// [block] on every corner.
  static const BorderRadius allBlock = BorderRadius.all(Radius.circular(block));

  /// [nested] on every corner.
  static const BorderRadius allNested = BorderRadius.all(
    Radius.circular(nested),
  );

  /// [loose] on every corner.
  static const BorderRadius allLoose = BorderRadius.all(Radius.circular(loose));

  /// [cell] on every corner.
  static const BorderRadius allCell = BorderRadius.all(Radius.circular(cell));

  /// [menu] on every corner.
  static const BorderRadius allMenu = BorderRadius.all(Radius.circular(menu));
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

  // The phone heights. A row's height is its least: larger text makes it
  // taller.
  /// 48px, a row of one line: a setting, a menu entry.
  static const double row = 48;

  /// 54px, a [row] with a note under its label.
  static const double rowNoted = 54;

  /// 52px, one answer to a question.
  static const double rowAnswer = 52;

  /// 53px, a menu entry with a note under its label.
  static const double rowMenuNoted = 53;

  /// 58px, a name over a meta line.
  static const double rowNamed = 58;

  /// 88px, a name over a note over a meta line.
  static const double rowStory = 88;

  /// 52px, a page's head and the typing box at rest.
  static const double head = 52;

  /// 40px, a button as it is drawn; the finger reaches [hit].
  static const double button = 40;

  /// 48px, the box of an icon that stands alone, and what a finger reaches.
  static const double hit = 48;

  /// 36px, a segmented pick and a field inside a row, as drawn.
  static const double inRow = 36;

  /// 72px, the least width of an action a pushed row uncovers.
  static const double swipeAction = 72;

  /// 44 by 26, a switch.
  static const Size toggle = Size(44, 26);

  /// 40 by 48, one box of a code; a wide place makes it up to 60 wide.
  static const Size cell = Size(40, 48);

  /// 40px, the name over a group of rows, inside the group's tray.
  static const double groupHead = 40;

  /// 20px, the place a row keeps at its start for a mark or a drawing.
  static const double mark = 20;

  /// 18px, a drawing in a row's [mark], and the icon that leads a notice.
  static const double glyph = 18;

  /// 14px, the arrow at a row's end.
  static const double arrow = 14;

  /// 36 by 4, the handle of a sheet, as drawn; the finger reaches [hit].
  static const Size handle = Size(36, 4);

  /// 10px, the line of a meter.
  static const double level = 10;

  /// 6px, the line of a meter in a row, beside others.
  static const double levelInRow = 6;

  /// 14px, a ring at the end of a row.
  static const double ringInRow = 14;

  /// 20px, a ring in a page's head.
  static const double ringInHead = 20;

  /// 24px, a pill.
  static const double pill = 24;

  /// 32px, a pill that does something; the finger reaches [hit].
  static const double pillPressed = 32;

  /// 16px, an icon in a control or beside a line of text.
  static const double glyphInText = 16;

  /// 10px, the small stone that carries a state's colour.
  static const double stone = 10;

  /// 128px, the place of a drawing on a page that explains.
  static const double drawing = 128;

  /// 64px, a picture or a file in the typing box.
  static const double attachment = 64;

  /// 152px, the width of a file shown by its name.
  static const double attachmentCard = 152;

  /// 28px, a file in the pile of a typing box at rest.
  static const double pile = 28;

  /// 20px, the cross that takes a file out; the finger reaches [hit].
  static const double cross = 20;
}

/// The page column. A full-bleed bar holds its content to
/// `pageW - 2 * CloudySpace.s8`, the column minus the page's gutter.
abstract final class CloudyLayout {
  /// The column's full width.
  static const double pageW = 1200;

  /// The column a phone page keeps in a wider window: the 528 reading measure
  /// with [CloudySpace.text] on both sides.
  static const double column = 528 + 2 * CloudySpace.text;

  /// The side menu's full width.
  static const double menu = 320;

  /// The least of the page that stays in sight beside an open side menu.
  static const double besideMenu = 64;

  /// The most of its row somebody else's message takes; one's own leaves 32px
  /// free at its start.
  static const double message = 0.855;
}

/// Motion. Duration follows distance: [tint] (no travel), [near] (under
/// 12px), [far] (a panel), [cross] (the viewport), [slide] (indicators only).
/// Exits run at 0.6x.
abstract final class CloudyMotion {
  /// A colour, an opacity or a border.
  static const Duration tint = Duration(milliseconds: 120);

  /// Toasts, popovers.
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

  // The phone movement: one spring for whatever travels, a slower one for a
  // page, and two for the finger. CloudyGlide runs them.
  /// Whatever travels: a menu, a thumb going home, a fold.
  static const SpringDescription travel = SpringDescription(
    mass: 1,
    stiffness: 420,
    damping: 41,
  );

  /// A page opening or closing.
  static const SpringDescription page = SpringDescription(
    mass: 1,
    stiffness: 340,
    damping: 36.9,
  );

  /// A pressed part going down.
  static const SpringDescription fingerDown = SpringDescription(
    mass: 1,
    stiffness: 2200,
    damping: 94,
  );

  /// A pressed part coming back up: the one spring that swings past its end.
  static const SpringDescription fingerUp = SpringDescription(
    mass: 1,
    stiffness: 700,
    damping: 32,
  );

  /// A sent message on its way into the chat, let go at [followsSpeed], and
  /// what goes along with it from rest: it brakes for long and lands softly.
  static const SpringDescription follows = SpringDescription(
    mass: 1,
    stiffness: 170,
    damping: 26,
  );

  /// The speed a sent message sets out at, in whole ways a second: it is fast
  /// at first.
  static const double followsSpeed = 8;

  /// A side menu on its way open, from the speed the finger had.
  static const SpringDescription menuOpens = SpringDescription(
    mass: 1,
    stiffness: 380,
    damping: 37.04,
  );

  /// A side menu on its way shut: it never swings past.
  static const SpringDescription menuCloses = SpringDescription(
    mass: 1,
    stiffness: 380,
    damping: 38.99,
  );

  /// How far a pressed ground draws in on every side, in px, at most. What is
  /// written on it stands still.
  static const double sink = 2;

  // The phone's fixed times, for what no finger moves.
  /// What would travel, under reduced motion: it fades in or out in place.
  static const Duration still = Duration(milliseconds: 180);

  /// A chat scrolling to its end.
  static const Duration toEnd = Duration(milliseconds: 360);

  /// One bead of a progress line filling.
  static const Duration bead = Duration(milliseconds: 220);

  /// One turn of the mark of something running.
  static const Duration turn = Duration(milliseconds: 1100);

  /// How long a list that was read anew says that it worked.
  static const Duration worked = Duration(milliseconds: 600);

  /// How long a list that could not be read anew says so.
  static const Duration notWorked = Duration(milliseconds: 1400);

  /// How long a message is on its way before it breathes: by then a person
  /// begins to wonder whether it went.
  static const Duration sending = Duration(seconds: 2);

  /// How long an answer can still be changed.
  static const Duration reopen = Duration(seconds: 2);

  /// How long a message at the bottom stays.
  static const Duration told = Duration(seconds: 5);

  /// How long a message at the bottom stays when it offers something to press.
  static const Duration offered = Duration(seconds: 8);

  /// How long something stands still before a press on it counts.
  static const Duration steady = Duration(milliseconds: 500);

  /// How long "Copied" stands.
  static const Duration copied = Duration(milliseconds: 1600);

  /// New words of a dictation coming up.
  static const Duration words = Duration(milliseconds: 260);

  /// One bar of the line a voice draws.
  static const Duration voice = Duration(milliseconds: 60);

  /// How long the words of a dictation take to stand for good once they have
  /// been put right.
  static const Duration settled = Duration(milliseconds: 440);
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
