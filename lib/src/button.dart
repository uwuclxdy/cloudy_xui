// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

// CloudyButton: a word, an icon, or both, to press. It lies on a tone and has
// no line: the one main action of a screen is filled with the eye blue, a
// plain one is lifted a tone off whatever it lies on, one that cannot be
// undone wears the stopped tone, and a quiet one is its words alone. The press
// is CloudyPressable's, so a menu or a page can grow out of any button. What
// changes in it (its words, its icon, its tone, whether it is busy) changes in
// one movement, and it grows or shrinks along. On iOS 26+ it is Apple's
// (apple_button.dart).
import 'dart:math' as math;

import 'package:cloudy_xui/src/apple_button.dart';
import 'package:cloudy_xui/src/control_paint.dart';
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/letters.dart';
import 'package:cloudy_xui/src/menu.dart' show CloudyMenuEntry, CloudyPartMenu;
import 'package:cloudy_xui/src/native_control.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/setting_row.dart' show CloudySettingControlScope;
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/thin_ground.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:cloudy_xui/src/unavailable.dart' show CloudyUnavailableScope;
import 'package:cloudy_xui/src/whole.dart';
import 'package:cloudy_xui/src/words.dart';
import 'package:cloudy_xui/src/words_joined.dart' show CloudyApart;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// How loud a button is.
enum CloudyButtonVariant {
  /// The plain one, the default: lifted a tone off what it lies on.
  primary,

  /// The one main action of a screen: the filled button. Never two of them.
  fill,

  /// The quiet one beside another: its words or its icon alone, with a ground
  /// only under a finger.
  secondary,

  /// What cannot be undone.
  danger,
}

/// A button's least height, larger text growing it. The same on every
/// platform; on iOS 26+ each is one of Apple's own, at the box UIKit draws.
enum CloudyButtonSize {
  /// [CloudyControls.inRow], 36px, inside a row; Apple's `.small`.
  sm,

  /// [CloudyControls.button], 40px, the default; Apple's `.medium`.
  md,

  /// [CloudyControls.row], 48px, across a whole page or alone in a head;
  /// Apple's `.large`.
  lg,
}

/// A button's ground at rest, its ground under a finger, and what is written
/// on both. Internal.
typedef CloudyButtonTone = ({Color fill, Color up, Color ink});

/// The tone of a [variant] lying on [ground], the page when null. [off] is
/// one that cannot be pressed: it loses its colour and keeps its place.
/// Internal.
CloudyButtonTone cloudyButtonTone(
  CloudyPalette p,
  CloudyButtonVariant variant, {
  CloudyGround? ground,
  bool off = false,
}) {
  final tone = ground?.tone ?? CloudyTone.plain;
  final fills =
      ground?.fills(p) ??
      CloudyToneFills.of(CloudyTone.plain, p, nested: false);
  final quiet = off ? p.textDisabled : p.text;
  // One tone up from the ground, and one more under a finger. A status ground
  // steps toward its status, a plain one toward the ink.
  CloudyButtonTone lifted(Color ink) {
    final (toward, step) = switch (tone) {
      CloudyTone.needsYou => (p.warning, _step),
      CloudyTone.stopped => (p.danger, _step),
      CloudyTone.plain || CloudyTone.chosen => (p.ink, _step / 2),
    };
    return (
      fill: fills.up,
      up: fills.up == p.surface2
          ? p.surface3
          : CloudyMix.tint(toward, step, fills.up, p),
      ink: ink,
    );
  }

  return switch (variant) {
    CloudyButtonVariant.secondary => (
      fill: const Color(0x00000000),
      up: ground == null ? p.surface1 : fills.up,
      ink: quiet,
    ),
    CloudyButtonVariant.danger when off => lifted(p.text3),
    _ when off => lifted(quiet),
    CloudyButtonVariant.primary => lifted(quiet),
    CloudyButtonVariant.fill => (
      fill: p.eye,
      up: cloudyOneUp(p.eye, p.inkOnEye, p),
      ink: p.inkOnEye,
    ),
    CloudyButtonVariant.danger => _danger(p),
  };
}

CloudyButtonTone _danger(CloudyPalette p) {
  final fill = cloudyThinGround(p.danger, p);
  return (
    fill: fill,
    up: CloudyMix.tint(p.danger, 0.05, fill, p),
    ink: p.dangerText,
  );
}

/// How wide a button has to be for [label] to stand on one line, beside an icon
/// when it has an [icon]. Internal.
double cloudyButtonWidth(
  BuildContext context,
  String label, {
  required CloudyButtonSize size,
  required CloudyButtonVariant variant,
  required bool icon,
}) {
  final scaler = MediaQuery.textScalerOf(context);
  var style = DefaultTextStyle.of(context).style
      .merge(_CloudyButtonState._type(size, variant));
  if (MediaQuery.boldTextOf(context)) {
    style = style.merge(const TextStyle(fontWeight: FontWeight.bold));
  }
  final words = TextPainter.computeWidth(
    text: TextSpan(text: label, style: style),
    textDirection: Directionality.of(context),
    textScaler: scaler,
  );
  final measures = _CloudyButtonState._measures(size);
  return math.max(
    measures.least,
    words.ceilToDouble() +
        2 * measures.ends +
        (icon
            ? scaler.scale(_CloudyButtonState._icon) + CloudySpace.between
            : 0),
  );
}

// How far a pressed ground steps toward its own strong colour.
const double _step = 0.10;

/// One widget for every button: words, an icon, or both.
///
/// ```dart
/// CloudyButton(
///   variant: CloudyButtonVariant.fill,
///   label: 'Deploy',
///   onPressed: deploy,
/// )
/// ```
///
/// | what it looks like | how to ask for it |
/// |---|---|
/// | the main action | `label`, [CloudyButtonVariant.fill] |
/// | a plain button | `label` |
/// | words alone | `label`, [CloudyButtonVariant.secondary] |
/// | a pill | `label`, [round] |
/// | a bare icon | `icon`, [CloudyButtonVariant.secondary] |
/// | an icon on a tile | `icon` |
/// | a filled round icon | `icon`, [CloudyButtonVariant.fill], [round] |
///
/// An icon alone needs a [semanticLabel]. In a tight width the button fills
/// it, so two of them share a line as `Expanded` children.
class CloudyButton extends StatefulWidget {
  /// Constructs a [CloudyButton].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyButton({
    super.key,
    this.onPressed,
    this.menu,
    this.panel,
    this.label,
    this.variant = CloudyButtonVariant.primary,
    this.size = CloudyButtonSize.md,
    this.round = false,
    this.icon,
    this.semanticLabel,
    this.id,
    this.loading = false,
    this.focusNode,
    this.autofocus = false,
  }) : assert(
         label != null || (icon != null && semanticLabel != null),
         'CloudyButton: an icon-only button needs both icon and semanticLabel',
       ),
       assert(
         menu == null && panel == null ||
             onPressed == null && (menu == null || panel == null),
         'CloudyButton: a press does one thing; give it onPressed, menu or '
         'panel',
       ),
       _wraps = false,
       _drawn = true;

  @internal
  /// A button whose [label] wraps to the lines it needs, the button growing
  /// taller, as Apple's alert wraps a long action title; every other button
  /// keeps to two. Its [icon] is `drawn` only where it has room beside the
  /// words. Internal: the drawn alert builds it.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyButton.wrapping({
    required String this.label,
    required this.onPressed,
    super.key,
    this.variant = CloudyButtonVariant.primary,
    this.size = CloudyButtonSize.md,
    this.icon,
    this.loading = false,
    this._drawn = true,
  }) : round = false,
       semanticLabel = null,
       menu = null,
       panel = null,
       id = null,
       focusNode = null,
       autofocus = false,
       _wraps = true;

  final bool _wraps;

  final bool _drawn;

  /// The words, sentence case; null is an icon alone. They stand on one line.
  /// Wider than the room the button is given (a `Flexible` slot in a row, a
  /// column's width, large text), they break over a second one and the button
  /// grows with them; what two lines cannot hold ends in `…`, while a screen
  /// reader hears it whole. In a settings row's control slot they take the
  /// lines they need.
  final String? label;

  /// Invoked on a tap release, Enter, or Space. With neither this nor a [menu]
  /// nor a [panel] it is off. For one that is only off for now, and should say
  /// why, see `CloudyUnavailable`.
  final VoidCallback? onPressed;

  /// The rows of the menu a press opens, in the place of [onPressed]: see
  /// `CloudyMenuEntry`. One without a row switches it off.
  ///
  /// ```dart
  /// CloudyButton(
  ///   icon: CloudyIcons.more,
  ///   semanticLabel: 'More',
  ///   variant: CloudyButtonVariant.secondary,
  ///   menu: [
  ///     CloudyMenuItem(
  ///       label: 'Rename',
  ///       icon: CloudyIcons.edit,
  ///       onPressed: rename,
  ///     ),
  ///     CloudyMenuItem(
  ///       label: 'Muted',
  ///       checked: muted,
  ///       onToggled: (on) => setState(() => muted = on),
  ///     ),
  ///   ],
  /// )
  /// ```
  final List<CloudyMenuEntry>? menu;

  /// Builds what stands in the small panel a press opens, in the place of
  /// [onPressed]: a few facts, a slider, some switches, a field. A list of
  /// things to do is a [menu]. Six parts take either: this one, `CloudyRow`,
  /// `CloudyListRow`, `CloudyBlockRow.pressable`, `CloudyPressable` and
  /// `CloudyBarItem`.
  ///
  /// ```dart
  /// CloudyButton(
  ///   label: 'Sound',
  ///   panel: (context) => Column(
  ///     children: [
  ///       CloudySettingRow(
  ///         label: 'Volume',
  ///         slider: CloudySlider(
  ///           value: volume,
  ///           max: 100,
  ///           onChanged: (to) => setState(() => volume = to),
  ///         ),
  ///       ),
  ///       CloudySettingRow(
  ///         label: 'Skip silence',
  ///         value: skips,
  ///         onChanged: (on) => setState(() => skips = on),
  ///       ),
  ///     ],
  ///   ),
  /// )
  /// ```
  ///
  /// The panel grows out of the part and closes back into it: over the part,
  /// toward where there is room, the page dimmed under it. It brings its ground
  /// and the room round its content, is as wide as the widest thing in it, and
  /// scrolls when it is taller than the screen. A field and a slider, which
  /// take whatever width they are given, make it wide enough for themselves.
  /// What it shows is built anew whenever the part is. On iOS 26+ it stands on
  /// Apple's glass and dims nothing.
  ///
  /// The part, a tap beside it, Escape and back close it, and so does the part
  /// when it goes or is switched off. A press in the panel does not: a row that
  /// is to close it calls `Navigator.pop` first and does its work then. A text
  /// field keeps its keyboard under a panel a finger opened; one opened from
  /// the keyboard takes focus. A screen reader calls the panel what it calls
  /// the part.
  ///
  /// Its rows look and act as a menu's with nothing for the app to do. A row is
  /// whatever stands straight in it and is pressed all over: a `CloudyRow`, a
  /// `CloudyBlockRow.pressable`, a `CloudySettingRow` with its own switch, a
  /// `CloudyPressable` without a fill that is as wide as the panel. One light
  /// goes from row to row, and a finger picks the one it lets go on. A row with
  /// a `menu` or a `panel` of its own opens that over this one, which stays; a
  /// finger that rests on a row with a menu opens it too, and goes on into it.
  /// A long press an app puts round a row never runs, as in a menu: give the
  /// row a `menu` for it. The words of a row that only shows, or holds a slider
  /// or a control, stand in the column of the others'.
  ///
  /// A finger lets go of a row that becomes another one under it. It tells them
  /// apart by key, `id` or else name: a row whose name changes while the panel
  /// is up carries one of the first two.
  final WidgetBuilder? panel;

  /// How loud it is.
  final CloudyButtonVariant variant;

  /// Its least height, and its least width.
  final CloudyButtonSize size;

  /// Whether its ends are round: a pill, or a circle round an icon alone.
  /// Apple's button on iOS 26+ has its own shape.
  final bool round;

  /// The icon before the words, or alone. Beside words it grows with their
  /// text size. On iOS 26+ Apple's button draws it as the native bars do.
  final CloudyIcons? icon;

  /// What a screen reader calls it. Defaults to [label]; an icon alone needs
  /// it.
  final String? semanticLabel;

  /// What a page or a dialog that grows out of it finds it by: see
  /// [CloudyPressable.id]. Its own [menu] or [panel] needs none. Apple's button
  /// on iOS 26+ takes no part in that.
  final Object? id;

  /// Whether the last press is still at work: the busy mark takes the place of
  /// the words. The button keeps its size, its colour, the keyboard focus and
  /// its ring, and runs nothing on a tap, a click, Enter, Space or a screen
  /// reader's tap; a screen reader finds an enabled button with no tap action.
  /// On iOS 26+ Apple's button reads not enabled and gives up focus while
  /// loading.
  final bool loading;

  /// The focus node the button wires keyboard activation onto. One is created
  /// and disposed when null.
  final FocusNode? focusNode;

  /// Whether the button requests focus on mount.
  final bool autofocus;

  @override
  State<CloudyButton> createState() => _CloudyButtonState();
}

class _CloudyButtonState extends State<CloudyButton>
    with TickerProviderStateMixin {
  FocusNode? _own;

  // Whether the busy mark stood for the words until this build.
  bool _wasBusy = false;

  FocusNode get _focus => widget.focusNode ?? (_own ??= FocusNode());

  @override
  void didUpdateWidget(CloudyButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    _wasBusy = oldWidget.loading;
    if (widget.focusNode == null || _own == null) return;
    _own!.dispose();
    _own = null;
  }

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CloudyPartMenu(
    menu: widget.menu,
    panel: widget.panel,
    onPressed: widget.onPressed,
    enabled: !widget.loading,
    semanticLabel: widget.semanticLabel ?? widget.label,
    builder: (context, onPressed) => CloudyNativeSwitchover(
      builder: (context, {required native}) => native
          ? CloudyAppleButton(
              button: widget,
              onPressed: onPressed,
              focusNode: _focus,
            )
          : _drawn(context, onPressed),
    ),
  );

  // Its least height and width, the space at both ends of its words, the space
  // over and under them, their type, and an icon alone.
  static ({double least, double ends, double rim, TextStyle type, double icon})
  _measures(CloudyButtonSize size) => switch (size) {
    CloudyButtonSize.sm => (
      least: CloudyControls.inRow,
      ends: CloudySpace.inset,
      rim: 7,
      type: CloudyType.word,
      icon: _icon,
    ),
    CloudyButtonSize.md => (
      least: CloudyControls.button,
      ends: CloudySpace.inset,
      rim: 8,
      type: CloudyType.row,
      icon: CloudyControls.glyph,
    ),
    CloudyButtonSize.lg => (
      least: CloudyControls.row,
      ends: CloudySpace.text,
      rim: 10,
      type: CloudyType.row,
      icon: CloudyControls.glyph,
    ),
  };

  // The main action's words are the strongest on the screen.
  static TextStyle _type(CloudyButtonSize size, CloudyButtonVariant variant) =>
      _measures(size).type.copyWith(
        fontWeight: variant == CloudyButtonVariant.fill
            ? CloudyType.w600
            : null,
      );

  // An icon beside words.
  static const double _icon = 16;

  Widget _drawn(BuildContext context, VoidCallback? onPressed) {
    final p = CloudyTokens.of(context).palette;
    final CloudyButton(:variant, :label, :loading) = widget;
    final off = onPressed == null && !loading;
    // Off for now, a coloured button gives up its colour and keeps its ink:
    // what wraps it pales the whole.
    final unavailable = CloudyUnavailableScope.holds(context);
    final tone = cloudyButtonTone(
      p,
      unavailable && variant != CloudyButtonVariant.secondary
          ? CloudyButtonVariant.primary
          : variant,
      ground: CloudyGround.maybeOf(context),
      off: off,
    );
    final corners = widget.round ? CloudyRadii.allPill : CloudyRadii.allNested;
    final least = _measures(widget.size).least;
    return CloudyPressable(
      onPressed: onPressed,
      id: widget.id,
      focusNode: _focus,
      autofocus: widget.autofocus,
      busy: loading,
      semanticLabel: widget.semanticLabel ?? label ?? '',
      fill: tone.fill,
      pressedFill: tone.up,
      corners: corners,
      child: CloudyToneFade(
        state: (variant, off, unavailable),
        tone: (fill: tone.fill, ink: tone.ink),
        corners: corners,
        child: CloudyOneThing(
          child: ConstrainedBox(
            key: const ValueKey('cloudyButtonBody'),
            constraints: BoxConstraints(minHeight: least, minWidth: least),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: CloudyBusyMark(
                busy: loading,
                ink: tone.ink,
                grown: label == null
                    ? 1
                    : MediaQuery.textScalerOf(context).scale(_icon) / _icon,
                child: CloudyApart(child: _face(context, tone.ink)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // The icon and the words. Each takes its own room and gives it up again on
  // the one spring, so whatever changes the button is one movement.
  Widget _face(BuildContext context, Color ink) {
    final CloudyButton(:label, _drawn: drawn) = widget;
    final icon = drawn ? widget.icon : null;
    final measures = _measures(widget.size);
    final glyph = label == null
        ? measures.icon
        : MediaQuery.textScalerOf(context).scale(_icon);
    final wraps = widget._wraps || CloudySettingControlScope.inSlot(context);
    return CloudyGlideBuilder(
      to: label == null ? 0 : 1,
      builder: (context, worded, _) => Padding(
        padding: EdgeInsets.symmetric(
          horizontal: measures.ends * worded,
          vertical: measures.rim * worded,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CloudySwap(
              // One with no room is gone at once: on its way out the words
              // would have to break.
              key: ValueKey(drawn),
              state: icon,
              room: CloudySwapRoom.widens,
              inTurn: true,
              grows: true,
              focus: false,
              alignment: Alignment.center,
              child: icon == null
                  ? null
                  : Padding(
                      padding: EdgeInsetsDirectional.only(
                        end: CloudySpace.between * worded,
                      ),
                      // One that leaves goes in the ink it stood in.
                      child: IconTheme(
                        data: IconThemeData(color: ink, size: glyph),
                        child: SizedBox.square(
                          dimension: glyph,
                          child: CloudyIcon(icon),
                        ),
                      ),
                    ),
            ),
            Flexible(
              child: CloudyLetters(
                style: measures.type,
                child: CloudyWords(
                  label,
                  vsync: this,
                  glidesWidth: true,
                  balances: true,
                  unseen: _wasBusy,
                  textAlign: TextAlign.center,
                  maxLines: wraps ? null : 2,
                  overflow: wraps ? null : TextOverflow.ellipsis,
                  style: _type(
                    widget.size,
                    widget.variant,
                  ).copyWith(color: ink),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
