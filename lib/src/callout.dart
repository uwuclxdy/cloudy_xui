// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyCallout: the callout family and the page-level notice, one shell
// (components.css "---- Callout / alert ----" and "---- Page-level notice
// ----"). The bare callout is neutral: surface1 and the `i-info` glyph at
// text3; a status variant mixes 6 percent of its colour into surface1 and
// paints its glyph in it. In flow it wears the card's drawn line on r2 with
// 20px inline and 12px block padding (inside a card no line, and the bare one
// on well; seated as a table's full-width row, no corner either), on a
// wrapping flex row: the status glyph, the text on a 200px
// basis that grows, the actions, the dismiss. Under the width the row needs,
// the actions drop to their own row and end at its right edge; the icon
// centres on the text. Under RTL the port mirrors every role, as the web's
// flex row does once its auto margins are logical: the web's physical
// `margin-left: auto` keeps a wrapped row's actions at the right under
// `dir="rtl"`, where the port ends them at the left. The bleed form spans
// its parent, square-cornered under the lit edge over a line-soft bottom, and
// holds its row to the page column (`.callout-inner`), the navbar's own
// construction. The strip is the bleed form as a one-line band: 36 tall at
// text scale 1.0 (the --ctl rung) with no block padding, the condition in the
// title's 500 --t-3/1.3, its text basis scaled with the text and giving way to
// the glyph, and its actions ghost small buttons with the small controls'
// ring.
// One leave clock carries every way a callout goes: a dismiss and `shown:
// false` play `callout-out` (fade and a 4px rise over the exit duration;
// reduced motion keeps the fade) once, then `shown: false` folds the height;
// `shown: true` turns the same clock around into the arrival. A dismiss calls
// onDismiss at the exit's end, the web's "hold the costume, then remove the
// node".
import 'dart:math' as math;

import 'package:cloudy_xui/src/button.dart' show CloudyStripActions;
import 'package:cloudy_xui/src/close.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/spring.dart';
import 'package:cloudy_xui/src/surface.dart' show CloudyLitEdgeDecoration;
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:flutter/foundation.dart' show internal, listEquals, setEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

/// The callout's tone: [neutral] informs, the others are statuses.
enum CloudyCalloutVariant {
  /// The bare `.callout`: surface1, `i-info` at text3, no status mark.
  neutral,

  /// `.callout-success`, `i-success`.
  success,

  /// `.callout-warning`, `i-warning`.
  warning,

  /// `.callout-danger`, `i-error`.
  danger,
}

/// The glyph colour for [variant]: text3 bare, else the status colour.
Color cloudyCalloutStatus(CloudyPalette p, CloudyCalloutVariant variant) =>
    switch (variant) {
      CloudyCalloutVariant.neutral => p.text3,
      CloudyCalloutVariant.success => p.success,
      CloudyCalloutVariant.warning => p.warning,
      CloudyCalloutVariant.danger => p.danger,
    };

/// The callout's ground: surface1 bare, else 6 percent of the status colour
/// mixed into surface1.
Color cloudyCalloutGround(CloudyPalette p, CloudyCalloutVariant variant) =>
    variant == CloudyCalloutVariant.neutral
    ? p.surface1
    : CloudyMix.tint(cloudyCalloutStatus(p, variant), 0.06, p.surface1, p);

/// The dismiss control's (glyph, fill): `--text-3` bare at rest, the remove
/// hover's `--danger` on `--well` when hovered.
({Color glyph, Color fill}) cloudyCalloutCloseColors(
  CloudyPalette p, {
  required bool hovered,
}) => hovered
    ? (glyph: p.danger, fill: p.well)
    : (glyph: p.text3, fill: p.well.withValues(alpha: 0));

const Map<CloudyCalloutVariant, CloudyIcons> _glyphs = {
  CloudyCalloutVariant.neutral: CloudyIcons.info,
  CloudyCalloutVariant.success: CloudyIcons.success,
  CloudyCalloutVariant.warning: CloudyIcons.warning,
  CloudyCalloutVariant.danger: CloudyIcons.error,
};

/// Marks a subtree whose announcement an ancestor owns, as the data table
/// does for its failure seat and a [CloudyCallout.pageNotice] callout for its
/// own content: a page-notice callout under it drops its live region, and a
/// labelled `CloudySpinner` built in the owner's first frame, the frame its
/// region arrives in, posts nothing of its own, so that arrival is one post.
/// A spinner the app adds or relabels in any later frame posts its own
/// label, a frame after the arrival included. Internal.
class CloudyAnnouncementOwner extends StatefulWidget {
  /// Constructs the marker.
  // ignore: unnecessary_type_name_in_constructor
  const CloudyAnnouncementOwner({required this.child, super.key, this.speaks});

  /// The subtree the owner's region speaks for.
  final Widget child;

  /// The callout whose title and body the owner's region speaks itself: that
  /// callout keeps them out of the semantics tree, so a reader meets them
  /// once. Null leaves every callout's text where it is.
  final CloudyCallout? speaks;

  /// The nearest owner above [context], or null.
  static CloudyAnnouncementOwner? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_OwnerScope>()?.owner;

  /// Whether an ancestor of [context] owns the announcement.
  static bool owns(BuildContext context) => maybeOf(context) != null;

  /// Whether the owner above [context] is in its first frame, the frame its
  /// region arrives in: what a descendant shows in it posts with it.
  /// Registers no dependency, so a `State` may read it outside `build`.
  static bool arriving(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_OwnerScope>()?.arrival.arriving ??
      false;

  @override
  State<CloudyAnnouncementOwner> createState() =>
      _CloudyAnnouncementOwnerState();
}

/// Whether the owner is in its first frame.
final class _Arrival {
  bool arriving = false;
}

class _CloudyAnnouncementOwnerState extends State<CloudyAnnouncementOwner> {
  final _Arrival _arrival = _Arrival();

  // The arrival is the owner's first frame only: descendants build after the
  // owner within it, and that frame's end closes it. A change of the region's
  // text later is no arrival, so a spinner changing with it posts its own.
  @override
  void initState() {
    super.initState();
    _arrival.arriving = true;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _arrival.arriving = false,
    );
  }

  @override
  Widget build(BuildContext context) =>
      _OwnerScope(owner: widget, arrival: _arrival, child: widget.child);
}

class _OwnerScope extends InheritedWidget {
  /// Constructs the scope.
  // ignore: unnecessary_type_name_in_constructor
  const _OwnerScope({
    required this.owner,
    required this.arrival,
    required super.child,
  });

  final CloudyAnnouncementOwner owner;
  final _Arrival arrival;

  @override
  bool updateShouldNotify(_OwnerScope oldWidget) =>
      !identical(oldWidget.owner.speaks, owner.speaks);
}

/// One widget for the callout family and the page-level notice.
///
/// ```dart
/// CloudyCallout(
///   variant: CloudyCalloutVariant.warning,
///   title: 'Your card expires in 6 days',
///   body: 'Runs keep going until 7 september, then queue.',
///   actions: [
///     CloudyButton(label: 'Update card', size: CloudyButtonSize.sm,
///         onPressed: openBilling),
///   ],
///   onDismiss: hideNotice,
///   dismissLabel: 'Dismiss the card notice',
///   pageNotice: true,
/// )
/// ```
///
/// Disabled belongs to its actions. Only a [pageNotice] announces; an inline
/// callout announces nothing of its own. Inside a `CloudyCard` the in-flow
/// form drops its line and the neutral one sits on well; as a
/// `CloudyDataTable`'s failure or empty row it also drops its corner.
class CloudyCallout extends StatefulWidget {
  /// Constructs a [CloudyCallout].
  // ignore: unnecessary_type_name_in_constructor
  const CloudyCallout({
    required this.body,
    super.key,
    this.title,
    this.variant = CloudyCalloutVariant.neutral,
    this.actions = const [],
    this.onDismiss,
    this.dismissLabel,
    this.icon,
    this.bleed = false,
    this.pageNotice = false,
    this.strip = false,
    this.detail,
    this.shown = true,
  }) : assert(
         onDismiss == null || dismissLabel != null,
         'CloudyCallout: a dismissible callout names its dismiss control',
       );

  /// The title line, above [body]. Null draws the body alone. A screen reader
  /// reads it trimmed, and a blank one not at all.
  final String? title;

  /// The body line, wraps anywhere; read trimmed, a blank one not at all.
  final String body;

  /// The tone: the ground, the glyph and its colour.
  final CloudyCalloutVariant variant;

  /// The way out, laid in a wrapping row (small buttons).
  final List<Widget> actions;

  /// Called once the exit has played. Null drops the dismiss control.
  final VoidCallback? onDismiss;

  /// The dismiss control's accessible name, required with [onDismiss].
  final String? dismissLabel;

  /// Replaces the variant's glyph in the icon slot: a running operation puts
  /// a spinner there. Null draws the variant's sprite glyph. In a
  /// [pageNotice] or a `CloudyDataTable` failure, a labelled spinner built in
  /// the frame the notice or failure arrives posts nothing of its own; one
  /// the app adds or relabels a frame or more later posts its own label.
  final Widget? icon;

  /// The full-bleed form (`.callout-bleed`), for a notice placed outside the
  /// page column: it spans its parent and holds its row to the column.
  final bool bleed;

  /// Whether this is the page-level notice rather than an in-flow
  /// explanation. A callout has two jobs: an explanation that stands where
  /// it is and stays, and a condition the whole page is under, one per page
  /// at the top, that stays until it is dismissed or resolved. True makes it
  /// that condition: a status (an alert on [CloudyCalloutVariant.danger])
  /// over a live region, so a screen reader announces it when it arrives,
  /// once: a labelled spinner in [icon] built in the notice's first frame
  /// stays readable and posts nothing of its own, and one the app adds or
  /// relabels a frame or more later posts its own label, even in a frame that
  /// also changes the notice's text. False, the default, announces nothing
  /// of its own. As a `CloudyDataTable` failure, or anywhere inside one, the
  /// table's alert announces it, and true adds nothing.
  final bool pageNotice;

  /// The one-line notice strip: a full-width band 36 tall at text scale 1.0,
  /// square under the lit edge with a 1px line-soft bottom, its row on the
  /// page gutter (16 at 768 and under, 32 above, held to the page column),
  /// the glyph, [body] and [actions] on one line, the actions dropping to
  /// their own row at the end when the body keeps under 200px (scaled with
  /// the text) beside them. Its actions are ghost small buttons; on iOS 26+
  /// with glass Apple's plain button. A strip refuses [title], [onDismiss]
  /// and [bleed]: debug builds report each refused set once, release builds
  /// draw the strip without them. It plays its arrival on its first frame.
  final bool strip;

  /// What a screen reader reads after [body], trimmed, as the callout's
  /// text; never drawn, and not read without a body. As a `CloudyDataTable`
  /// failure the table's alert speaks it after the body too.
  final String? detail;

  /// Whether the callout is on screen. False plays the dismiss's exit, then
  /// folds the height to nothing; true again plays the arrival, turning a
  /// leave around from the pose on screen. Reduced motion keeps the fades
  /// and snaps the height. Folded, the callout takes no space and has no
  /// semantics node, and a [pageNotice] announces again when it is shown.
  ///
  /// A press already down on an action or the dismiss control when the
  /// callout starts leaving completes on its release while the callout still
  /// stands (the action runs once); a press still down when it has folded
  /// away runs nothing on its release. From the frame it starts leaving, a
  /// new touch, ring tap, key or screen-reader action reaches none of them.
  /// A dismiss released before the fold ends calls [onDismiss] once.
  final bool shown;

  /// The lines a screen reader reads as the callout's text, each trimmed and
  /// a blank one dropped: the title (never a strip's), the body, and the
  /// detail after a body. Internal: a data table's failure alert speaks
  /// them.
  @internal
  List<String> get spokenLines {
    final body = this.body.trim();
    return [
      if (!strip) ?title?.trim(),
      body,
      if (body.isNotEmpty) ?detail?.trim(),
    ].where((line) => line.isNotEmpty).toList();
  }

  @override
  State<CloudyCallout> createState() => _CloudyCalloutState();
}

/// Where the one clock stands: [leaving] runs the exit and then, unless the
/// callout stays shown, the fold; the clock's value is the share of that run.
enum _Phase { standing, arriving, leaving, folded }

/// The pose on screen: the exit's fade and rise, and the fold's share of the
/// laid-out height.
typedef _Pose = ({double opacity, double rise, double height});

const _Pose _standing = (opacity: 1, rise: 0, height: 1);
const _Pose _unborn = (opacity: 0, rise: 0, height: 0);

class _CloudyCalloutState extends State<CloudyCallout>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock =
      AnimationController(
          vsync: this,
          animationBehavior: AnimationBehavior.preserve,
        )
        ..addListener(_onTick)
        ..addStatusListener(_onStatus);

  _Phase _phase = _Phase.standing;
  bool _started = false;
  // The pose the running phase started from, whether it started under
  // reduced motion, the arrival's move, and the leave's fold: its length
  // (zero under reduced motion, which snaps it) and its curve.
  _Pose _from = _standing;
  bool _reduce = false;
  CloudyMove _arrival = const CloudyMove(
    CloudyMotion.near,
    CloudyMotion.easeOut,
    CloudyMotion.easeOut,
  );
  Duration _foldLength = CloudyMotion.far;
  Curve _foldCurve = CloudyMotion.standard;
  // A dismiss released and not yet delivered, and whether this leave
  // delivered one: the state outlives the fold, so the dismissal does.
  bool _owed = false;
  bool _spent = false;
  // The refused params last reported, debug only.
  Set<String> _refused = const {};

  Duration get _leaveLength => CloudyMotion.outNear + _foldLength;

  // The leave's time so far: the clock's share of the whole run.
  Duration get _elapsed => _leaveLength * _clock.value;

  bool get _exited => _elapsed >= CloudyMotion.outNear;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!widget.shown) {
      _phase = _Phase.folded;
    } else if (widget.strip) {
      _arrive(from: _unborn);
    }
  }

  @override
  void didUpdateWidget(CloudyCallout oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.shown == oldWidget.shown) return;
    if (widget.shown) {
      if (_phase == _Phase.leaving || _phase == _Phase.folded) {
        _arrive(from: _pose);
      }
    } else {
      _leave();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  void _motion() {
    _reduce = cloudyReduceMotion(context);
    final platform = Theme.of(context).platform;
    _arrival = cloudyMove(
      platform,
      CloudyMotion.near,
      CloudyMotion.easeOut,
      reduce: _reduce,
    );
    final fold = cloudyMove(
      platform,
      CloudyMotion.far,
      CloudyMotion.standard,
      reduce: _reduce,
    );
    _foldLength = _reduce ? Duration.zero : fold.duration;
    _foldCurve = fold.move;
  }

  // The arrival from [from]. A dismissal still owed was released on the exit
  // this turns around, so it is delivered once this frame is built.
  void _arrive({required _Pose from}) {
    _motion();
    _from = from;
    _phase = _Phase.arriving;
    _clock
      ..duration = _arrival.duration
      ..forward(from: 0);
    _spent = false;
    if (_owed) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) _deliver();
      }, debugLabel: 'CloudyCallout.dismiss');
    }
  }

  // Starts a leave from the pose on screen: the exit, then the fold when
  // [fold], else a hold at the exit's end.
  void _startLeave({required bool fold}) {
    final from = _pose;
    _motion();
    _from = from;
    _phase = _Phase.leaving;
    _clock
      ..duration = _leaveLength
      ..value = 0;
    _run(fold: fold);
  }

  void _run({required bool fold}) {
    final exitEnd =
        CloudyMotion.outNear.inMicroseconds / _leaveLength.inMicroseconds;
    _clock.animateTo(fold ? 1 : exitEnd);
  }

  // `shown: false`: a leave starts, a dismiss's leave goes on into the fold,
  // and one held at the exit's end folds from there.
  void _leave() {
    switch (_phase) {
      case _Phase.standing || _Phase.arriving:
        _startLeave(fold: true);
      case _Phase.leaving when _clock.value >= 1:
        _phase = _Phase.folded;
      case _Phase.leaving:
        _run(fold: true);
      case _Phase.folded:
        break;
    }
  }

  void _dismiss() {
    if (_owed || _spent) return;
    _owed = true;
    switch (_phase) {
      case _Phase.standing || _Phase.arriving:
        setState(() => _startLeave(fold: !widget.shown));
      case _Phase.leaving:
        if (_exited) _deliver();
      case _Phase.folded:
        _owed = false;
    }
  }

  void _deliver() {
    if (!_owed) return;
    _owed = false;
    // Delivered on an arrival, it leaves the shown callout dismissible.
    _spent = _phase == _Phase.leaving;
    if (!widget.strip) widget.onDismiss?.call();
  }

  // A strip refuses a title, a dismiss and the bleed form: each refused set
  // reports once, until the refusals change or clear.
  void _checkRefused() {
    assert(() {
      final refused = widget.strip
          ? {
              if (widget.title != null) 'title',
              if (widget.onDismiss != null) 'onDismiss',
              if (widget.bleed) 'bleed',
            }
          : const <String>{};
      if (refused.isEmpty) {
        _refused = const {};
      } else if (!setEquals(refused, _refused)) {
        _refused = refused;
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: FlutterError.fromParts([
              ErrorSummary(
                'CloudyCallout: a strip refuses ${refused.join(', ')}.',
              ),
              ErrorDescription(
                'A strip is one line with no title, no dismiss control and '
                'its own full-width form, so it draws without '
                '${refused.join(', ')}.',
              ),
              ErrorHint(
                'Drop ${refused.join(', ')} from the strip, or leave strip '
                'off for the callout that takes them. A strip leaves when '
                'its cause clears: set shown: false.',
              ),
            ]),
            stack: StackTrace.current,
            library: 'cloudy_xui',
          ),
        );
      }
      return true;
    }(), 'checks the refused params in debug builds only');
  }

  void _onTick() {
    if (_phase == _Phase.leaving && _exited) _deliver();
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    switch (_phase) {
      case _Phase.arriving:
        setState(() => _phase = _Phase.standing);
      case _Phase.leaving when _clock.value >= 1 && !widget.shown:
        setState(() => _phase = _Phase.folded);
      case _:
        break;
    }
  }

  _Pose get _pose {
    double lerp(double a, double b, double t) => a + (b - a) * t;
    final from = _from;
    switch (_phase) {
      case _Phase.standing:
        return _standing;
      case _Phase.folded:
        return _unborn;
      case _Phase.arriving:
        final t = _clock.value;
        final fade = _arrival.fade.transform(t);
        final move = _arrival.move.transform(t);
        return (
          opacity: lerp(from.opacity, 1, fade),
          rise: _reduce ? 0 : lerp(from.rise, 0, move),
          height: _reduce ? 1 : lerp(from.height, 1, move),
        );
      case _Phase.leaving:
        final elapsed = _elapsed.inMicroseconds;
        final exit = CloudyMotion.standard.transform(
          math.min(1, elapsed / CloudyMotion.outNear.inMicroseconds),
        );
        final folding = elapsed - CloudyMotion.outNear.inMicroseconds;
        final fold = _foldLength == Duration.zero
            ? 0.0
            : _foldCurve.transform(
                (folding / _foldLength.inMicroseconds).clamp(0, 1),
              );
        return (
          opacity: lerp(from.opacity, 0, exit),
          rise: _reduce ? 0 : lerp(from.rise, -4, exit),
          height: lerp(from.height, 0, fold),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    _checkRefused();
    if (_phase == _Phase.folded) return const SizedBox.shrink();
    // The callout's own ground is inline: it passes the in-card marker
    // through, so a callout nested in this one's actions is still in the card,
    // and ends a table cell's fill, so that one keeps its corner.
    final inCard = CloudyCardGround.of(context);
    final fillsCell = CloudyCardGround.fillsCell(context);
    return CloudyOpaqueGround(
      child: Builder(
        builder: (context) =>
            _buildOnGround(context, inCard: inCard, fillsCell: fillsCell),
      ),
    );
  }

  // Everything the opaque ground holds mixes its tints onto that ground.
  Widget _buildOnGround(
    BuildContext context, {
    required bool inCard,
    required bool fillsCell,
  }) {
    final p = CloudyTokens.of(context).palette;
    final strip = widget.strip;
    // A strip draws without the params it refuses.
    final title = strip ? null : widget.title;
    final onDismiss = strip ? null : widget.onDismiss;
    final bleed = !strip && widget.bleed;
    final owner = CloudyAnnouncementOwner.maybeOf(context);
    final spokenTitle = title?.trim() ?? '';
    final spokenBody = widget.body.trim();
    // The detail is read after the body, as part of it.
    final spokenDetail = spokenBody.isEmpty ? '' : widget.detail?.trim() ?? '';
    final bodyLabel = spokenDetail.isEmpty
        ? spokenBody
        : '$spokenBody\n$spokenDetail';
    // A strip's condition wears the title's line.
    final bodyStyle = strip
        ? CloudyType.base.copyWith(
            fontWeight: CloudyType.w500,
            height: 1.3,
            color: p.text,
          )
        : CloudyType.sm.copyWith(color: p.text2);
    // Each line is read trimmed, and a blank one not at all.
    final text = Column(
      key: const ValueKey('cloudyCalloutText'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (title != null) ...[
          ExcludeSemantics(
            excluding: spokenTitle.isEmpty,
            child: Text(
              title,
              semanticsLabel: spokenTitle,
              style: CloudyType.base.copyWith(
                fontWeight: CloudyType.w500,
                height: 1.3,
                color: p.text,
              ),
            ),
          ),
          const SizedBox(height: 2),
        ],
        ExcludeSemantics(
          excluding: spokenBody.isEmpty,
          child: Text(
            widget.body,
            key: const ValueKey('cloudyCalloutBodyText'),
            semanticsLabel: bodyLabel,
            style: bodyStyle,
          ),
        ),
      ],
    );
    final actions = Wrap(
      spacing: CloudySpace.s2,
      runSpacing: CloudySpace.s2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: widget.actions,
    );
    final flow = _CalloutFlow(
      textDirection: Directionality.of(context),
      roles: [
        _Role.icon,
        _Role.text,
        if (widget.actions.isNotEmpty) _Role.actions,
        if (onDismiss != null) _Role.close,
      ],
      gap: CloudySpace.s3,
      // `.callout-text { flex: 1 1 200px }`; a strip's basis grows with the
      // text and gives way to the glyph, so the glyph keeps the condition's
      // line at a large text size.
      textBasis: strip
          ? MediaQuery.textScalerOf(context).scale(_RenderCalloutFlow.basis)
          : _RenderCalloutFlow.basis,
      basisYields: strip,
      children: [
        IconTheme(
          data: IconThemeData(
            color: cloudyCalloutStatus(p, widget.variant),
            size: 16,
          ),
          child: SizedBox.square(
            dimension: 16,
            child: widget.icon ?? CloudyIcon(_glyphs[widget.variant]!),
          ),
        ),
        // An owner speaking this callout carries its text already.
        ExcludeSemantics(
          excluding: identical(owner?.speaks, widget),
          child: text,
        ),
        // A strip's actions are its ghost small buttons, each drawn under
        // the touch floor with the small controls' ring.
        if (widget.actions.isNotEmpty && strip)
          CloudyStripActions(child: CloudySmallTargets(child: actions))
        else if (widget.actions.isNotEmpty)
          actions,
        if (onDismiss != null)
          CloudyClose(
            label: widget.dismissLabel!,
            onPressed: _dismiss,
            colors: cloudyCalloutCloseColors,
            boxKey: const ValueKey('cloudyCalloutClose'),
          ),
      ],
    );
    final ground = cloudyCalloutGround(p, widget.variant);
    final Widget callout;
    if (bleed || strip) {
      // The bleed gutter is the page's: --space-8, --space-4 at 768px and
      // under (the web's inclusive `max-width: 768px`).
      final gutter = MediaQuery.sizeOf(context).width <= 768
          ? CloudySpace.s4
          : CloudySpace.s8;
      callout = Container(
        key: const ValueKey('cloudyCalloutBody'),
        // A strip is the --ctl rung tall, its line-soft bottom inside it,
        // and grows only with its content.
        constraints: strip
            ? const BoxConstraints(minHeight: CloudyControls.md)
            : null,
        padding: EdgeInsets.symmetric(
          horizontal: gutter,
          vertical: strip ? 0 : CloudySpace.s3,
        ),
        decoration: CloudyLitEdgeDecoration(
          color: ground,
          borderRadius: BorderRadius.zero,
          border: p.litEdge,
          layoutBorder: Border(bottom: BorderSide(color: p.lineSoft)),
        ),
        // `.callout-inner`: the page column minus the page's own gutter,
        // centred, so the row starts at the page's first word.
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            key: const ValueKey('cloudyCalloutInner'),
            constraints: const BoxConstraints(
              maxWidth: CloudyLayout.pageW - 2 * CloudySpace.s8,
            ),
            child: flow,
          ),
        ),
      );
    } else {
      // Inside a card the container already wears the line, so the notice
      // drops its own, and the bare one sinks one step to well. Filling a
      // table row, it runs edge to edge under the wrap's corners.
      callout = Container(
        key: const ValueKey('cloudyCalloutBody'),
        padding: const EdgeInsets.symmetric(
          horizontal: CloudySpace.s5,
          vertical: CloudySpace.s3,
        ),
        decoration: BoxDecoration(
          color: inCard && widget.variant == CloudyCalloutVariant.neutral
              ? p.well
              : ground,
          borderRadius: fillsCell ? BorderRadius.zero : CloudyRadii.allR2,
          boxShadow: inCard ? null : [p.cardLine],
        ),
        child: flow,
      );
    }
    final exit = AnimatedBuilder(
      animation: _clock,
      builder: (context, child) {
        final pose = _pose;
        return Opacity(
          opacity: pose.opacity,
          child: Transform.translate(
            offset: Offset(0, pose.rise),
            child: child,
          ),
        );
      },
      child: callout,
    );
    // The leave's one input gate: from its first frame no new pointer (a
    // ring tap included, which the router routes only to a control a hit
    // reaches), key, focus or screen-reader action gets to the controls, and
    // a focused one gives its focus up; a pointer already down keeps its
    // targets. Folded, the whole subtree is gone.
    final gated = _phase == _Phase.leaving;
    return AnimatedBuilder(
      animation: _clock,
      builder: (context, child) => _Fold(
        key: const ValueKey('cloudyCalloutFold'),
        share: _pose.height,
        child: child,
      ),
      child: IgnorePointer(
        ignoring: gated,
        child: ExcludeFocus(
          excluding: gated,
          child: ExcludeSemantics(
            excluding: gated,
            child: _announced(exit, owner: owner, onDismiss: onDismiss),
          ),
        ),
      ),
    );
  }

  Widget _announced(
    Widget exit, {
    required CloudyAnnouncementOwner? owner,
    required VoidCallback? onDismiss,
  }) {
    // A callout inside a notice's live region reads in that region's order,
    // and its text joins the region's announcement.
    if (owner != null) return exit;
    if (!widget.pageNotice) {
      // Only a row with a control has an order to keep: a text-only
      // callout stacks its text, which then merges into a node around it
      // (a tappable card's name, the chart's error state).
      final row = widget.actions.isNotEmpty || onDismiss != null;
      return row ? CloudyReadingOrder(child: exit) : exit;
    }
    // The framework rejects a role and a live region on one node, and only
    // the live region announces on iOS and Android, so the role node wraps
    // the live one. The notice owns what sits in it, so its arrival is one
    // post: a labelled spinner built in its first frame keeps its label and
    // posts nothing, and posts its own once built or relabelled later. The
    // text merging into the live node gives it the text direction that
    // orders the row under it, so it needs no `CloudyReadingOrder`, which
    // would keep the text from merging.
    return Semantics(
      container: true,
      role: widget.variant == CloudyCalloutVariant.danger
          ? SemanticsRole.alert
          : SemanticsRole.status,
      child: Semantics(
        container: true,
        liveRegion: true,
        child: CloudyAnnouncementOwner(child: exit),
      ),
    );
  }
}

enum _Role { icon, text, actions, close }

/// The callout's wrapping flex row, `display: flex; flex-wrap: wrap; gap`,
/// `align-items: center`: the text on `flex: 1 1 200px`, the actions and the
/// close each taking `margin-left: auto`, the close giving its own up when it
/// directly follows the actions. Under RTL every role's position mirrors:
/// the glyph at the right, the auto margins ending the actions and the close
/// at the left, as the web's row lays out once those margins are logical
/// (`margin-inline-start: auto`); the web's physical `margin-left` does not
/// mirror.
class _CalloutFlow extends MultiChildRenderObjectWidget {
  /// Constructs the flow.
  // ignore: unnecessary_type_name_in_constructor
  const _CalloutFlow({
    required this.textDirection,
    required this.roles,
    required this.gap,
    required this.textBasis,
    required this.basisYields,
    required super.children,
  });

  final TextDirection textDirection;
  final List<_Role> roles;
  final double gap;

  /// The text's flex basis.
  final double textBasis;

  /// Whether the basis gives way to the glyph before it, so the two share a
  /// line however wide the basis grows.
  final bool basisYields;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderCalloutFlow(
    textDirection: textDirection,
    roles: roles,
    gap: gap,
    textBasis: textBasis,
    basisYields: basisYields,
  );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderCalloutFlow renderObject,
  ) {
    renderObject
      ..textDirection = textDirection
      ..roles = roles
      ..gap = gap
      ..textBasis = textBasis
      ..basisYields = basisYields;
  }
}

class _CalloutFlowParentData extends ContainerBoxParentData<RenderBox>;

class _RenderCalloutFlow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _CalloutFlowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _CalloutFlowParentData> {
  /// Constructs the render box.
  // ignore: unnecessary_type_name_in_constructor
  _RenderCalloutFlow({
    required this._textDirection,
    required this._roles,
    required this._gap,
    required this._textBasis,
    required this._basisYields,
  });

  /// `.callout .callout-text { flex: 1 1 200px }`.
  static const double basis = 200;

  TextDirection _textDirection;
  List<_Role> _roles;
  double _gap;
  double _textBasis;
  bool _basisYields;
  // The width the lines are being broken in; unbounded outside a break.
  double _within = double.infinity;

  double get textBasis => _textBasis;
  set textBasis(double value) {
    if (value == _textBasis) return;
    _textBasis = value;
    markNeedsLayout();
  }

  bool get basisYields => _basisYields;
  set basisYields(bool value) {
    if (value == _basisYields) return;
    _basisYields = value;
    markNeedsLayout();
  }

  TextDirection get textDirection => _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  List<_Role> get roles => _roles;
  set roles(List<_Role> value) {
    if (listEquals(value, _roles)) return;
    _roles = value;
    markNeedsLayout();
  }

  double get gap => _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _CalloutFlowParentData) {
      child.parentData = _CalloutFlowParentData();
    }
  }

  List<RenderBox> get _kids => getChildrenAsList();

  double _basis(int i, RenderBox kid) {
    if (_roles[i] != _Role.text) {
      return kid.getMaxIntrinsicWidth(double.infinity);
    }
    if (!_basisYields || i == 0 || _roles[i - 1] != _Role.icon) {
      return _textBasis;
    }
    final glyph = _kids[i - 1].getMaxIntrinsicWidth(double.infinity);
    return math.min(_textBasis, math.max(0, _within - glyph - _gap));
  }

  double _minWidth(int i, RenderBox kid) => switch (_roles[i]) {
    // `min-width: 0` on the text; the actions keep min-content; the glyph and
    // the close do not shrink.
    _Role.text => 0,
    _Role.actions => kid.getMinIntrinsicWidth(double.infinity),
    _Role.icon || _Role.close => _basis(i, kid),
  };

  bool _autoMargin(int i) =>
      _roles[i] == _Role.actions ||
      (_roles[i] == _Role.close && (i == 0 || _roles[i - 1] != _Role.actions));

  /// Breaks the items into lines and resolves each item's width: the CSS
  /// flex-wrap line break on hypothetical main sizes, then flex-grow (the
  /// text) or flex-shrink (the text and the actions, scaled by basis) per line.
  List<List<(int, double)>> _lines(double width) {
    _within = width;
    try {
      final kids = _kids;
      final lines = <List<int>>[];
      var used = 0.0;
      for (var i = 0; i < kids.length; i++) {
        final b = _basis(i, kids[i]);
        if (lines.isNotEmpty && used + _gap + b <= width + 1e-9) {
          lines.last.add(i);
          used += _gap + b;
        } else {
          lines.add([i]);
          used = b;
        }
      }
      return [for (final line in lines) _resolve(line, kids, width)];
    } finally {
      _within = double.infinity;
    }
  }

  List<(int, double)> _resolve(List<int> line, List<RenderBox> kids, double w) {
    final widths = {for (final i in line) i: _basis(i, kids[i])};
    double free() =>
        w - widths.values.fold(0.0, (a, b) => a + b) - _gap * (line.length - 1);
    final text = line.where((i) => _roles[i] == _Role.text);
    if (free() > 0 && text.isNotEmpty) {
      widths[text.first] = widths[text.first]! + free();
    }
    final frozen = <int>{
      for (final i in line)
        if (_roles[i] == _Role.icon || _roles[i] == _Role.close) i,
    };
    while (free() < -1e-9 && frozen.length < line.length) {
      final open = line.where((i) => !frozen.contains(i)).toList();
      final scaled = open.fold<double>(0, (a, i) => a + _basis(i, kids[i]));
      if (scaled <= 0) break;
      final deficit = -free();
      var clamped = false;
      for (final i in open) {
        final target = widths[i]! - deficit * _basis(i, kids[i]) / scaled;
        final floor = _minWidth(i, kids[i]);
        if (target <= floor) {
          widths[i] = floor;
          frozen.add(i);
          clamped = true;
        }
      }
      if (!clamped) {
        for (final i in open) {
          widths[i] = widths[i]! - deficit * _basis(i, kids[i]) / scaled;
        }
        break;
      }
    }
    return [for (final i in line) (i, widths[i]!)];
  }

  BoxConstraints _childConstraints(int i, double width) =>
      _roles[i] == _Role.text || _roles[i] == _Role.actions
      ? BoxConstraints.tightFor(width: width)
      : BoxConstraints(maxWidth: width);

  double _width(BoxConstraints constraints) => constraints.hasBoundedWidth
      ? constraints.maxWidth
      : _kids.indexed.fold(
          _gap * math.max(0, childCount - 1),
          (a, e) => a + _basis(e.$1, e.$2),
        );

  Size _run(
    BoxConstraints constraints,
    Size Function(RenderBox child, BoxConstraints c) layoutChild, {
    bool position = false,
  }) {
    final kids = _kids;
    final width = _width(constraints);
    var y = 0.0;
    final lines = _lines(width);
    for (var l = 0; l < lines.length; l++) {
      final line = lines[l];
      final sizes = [
        for (final (i, w) in line)
          layoutChild(kids[i], _childConstraints(i, w)),
      ];
      final lineHeight = sizes.fold<double>(0, (a, s) => math.max(a, s.height));
      if (position) {
        final used =
            sizes.fold<double>(0, (a, s) => a + s.width) +
            _gap * (line.length - 1);
        final autos = line.where((e) => _autoMargin(e.$1)).length;
        final margin = autos == 0
            ? 0.0
            : math.max<double>(0, width - used) / autos;
        var x = 0.0;
        for (var k = 0; k < line.length; k++) {
          final i = line[k].$1;
          if (_autoMargin(i)) x += margin;
          (kids[i].parentData! as _CalloutFlowParentData).offset = Offset(
            _textDirection == TextDirection.rtl
                ? constraints.constrainWidth(width) - x - sizes[k].width
                : x,
            y + (lineHeight - sizes[k].height) / 2,
          );
          x += sizes[k].width + _gap;
        }
      }
      y += lineHeight + (l == lines.length - 1 ? 0 : _gap);
    }
    return constraints.constrain(Size(width, y));
  }

  @override
  void performLayout() {
    size = _run(constraints, ChildLayoutHelper.layoutChild, position: true);
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _run(constraints, ChildLayoutHelper.dryLayoutChild);

  @override
  double computeMinIntrinsicWidth(double height) =>
      _kids.indexed.fold(0, (a, e) => math.max(a, _minWidth(e.$1, e.$2)));

  @override
  double computeMaxIntrinsicWidth(double height) => _kids.indexed.fold(
    _gap * math.max(0, childCount - 1),
    (a, e) =>
        a + math.max(_basis(e.$1, e.$2), e.$2.getMaxIntrinsicWidth(height)),
  );

  @override
  double computeMinIntrinsicHeight(double width) => _run(
    BoxConstraints(maxWidth: width),
    (child, c) => Size(c.maxWidth, child.getMinIntrinsicHeight(c.maxWidth)),
  ).height;

  @override
  double computeMaxIntrinsicHeight(double width) => _run(
    BoxConstraints(maxWidth: width),
    (child, c) => Size(c.maxWidth, child.getMaxIntrinsicHeight(c.maxWidth)),
  ).height;

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToFirstActualBaseline(baseline);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}

/// The callout's fold: its child laid out under the constraints it stands
/// under, never relaid as the fold runs, and [share] of that height shown
/// from the top. The box takes that share where its constraints let it, so
/// what sits below moves up with the fold.
class _Fold extends SingleChildRenderObjectWidget {
  /// Constructs the fold.
  // ignore: unnecessary_type_name_in_constructor
  const _Fold({required this.share, super.key, super.child});

  final double share;

  @override
  _RenderFold createRenderObject(BuildContext context) => _RenderFold(share);

  @override
  void updateRenderObject(BuildContext context, _RenderFold renderObject) {
    renderObject.share = share;
  }
}

class _RenderFold extends RenderProxyBox {
  /// Constructs the render box.
  // ignore: unnecessary_type_name_in_constructor
  _RenderFold(this._share);

  double _share;
  double get share => _share;
  set share(double value) {
    if (value == _share) return;
    _share = value;
    markNeedsLayout();
  }

  final LayerHandle<ClipRectLayer> _clip = LayerHandle();

  // The share of the child's height on screen.
  double get _shown => (child?.size.height ?? 0) * _share;

  @override
  double computeMinIntrinsicHeight(double width) =>
      super.computeMinIntrinsicHeight(width) * _share;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      super.computeMaxIntrinsicHeight(width) * _share;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final inner = child?.getDryLayout(constraints) ?? Size.zero;
    return constraints.constrain(Size(inner.width, inner.height * _share));
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(constraints, parentUsesSize: true);
    size = constraints.constrain(
      Size(child.size.width, child.size.height * _share),
    );
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      position.dy < _shown && super.hitTest(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    if (_share >= 1) {
      _clip.layer = null;
      context.paintChild(child, offset);
      return;
    }
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & Size(child.size.width, _shown),
      (context, offset) => context.paintChild(child, offset),
      oldLayer: _clip.layer,
    );
  }

  @override
  Rect? describeApproximatePaintClip(RenderObject child) =>
      _share >= 1 ? null : Offset.zero & Size(size.width, _shown);

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }
}
