// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyCallout: one notice, in the flow of a page or for the page as a whole.
// A block of its own on the tone of what it says: plain, waiting for the
// person, or broken. It comes and goes through CloudyFold.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'dart:math' as math;

import 'package:cloudy_xui/src/block.dart';
import 'package:cloudy_xui/src/fold.dart';
import 'package:cloudy_xui/src/glide.dart' show cloudyOutOfBuild;
import 'package:cloudy_xui/src/glued_text.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/page_room.dart' show CloudyPageRoom;
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:cloudy_xui/src/with_buttons.dart';
import 'package:cloudy_xui/src/words.dart';
import 'package:cloudy_xui/src/words_joined.dart' show CloudyApart;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, internal, listEquals, setEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// What a notice weighs: [neutral] informs, the others are statuses.
enum CloudyCalloutVariant {
  /// Something to know.
  neutral,

  /// It went well.
  success,

  /// It wants a look.
  warning,

  /// It is broken.
  danger,
}

/// The icon's colour for [variant]. Internal.
Color cloudyCalloutStatus(CloudyPalette p, CloudyCalloutVariant variant) =>
    switch (variant) {
      CloudyCalloutVariant.neutral => p.text3,
      CloudyCalloutVariant.success => p.success,
      CloudyCalloutVariant.warning => p.warning,
      CloudyCalloutVariant.danger => p.danger,
    };

/// The tone of a notice's block. Only what wants something of the person takes
/// a colour of its own; good news keeps the plain tone and a green icon.
/// Internal.
CloudyTone cloudyCalloutTone(CloudyCalloutVariant variant) => switch (variant) {
  CloudyCalloutVariant.neutral ||
  CloudyCalloutVariant.success => CloudyTone.plain,
  CloudyCalloutVariant.warning => CloudyTone.needsYou,
  CloudyCalloutVariant.danger => CloudyTone.stopped,
};

const Map<CloudyCalloutVariant, CloudyIcons> _glyphs = {
  CloudyCalloutVariant.neutral: CloudyIcons.info,
  CloudyCalloutVariant.success: CloudyIcons.success,
  CloudyCalloutVariant.warning: CloudyIcons.warning,
  CloudyCalloutVariant.danger: CloudyIcons.error,
};

/// From a notice's edge to its words, past the icon. Internal.
const double cloudyNoticeLead = 2 * CloudySpace.inset + CloudyControls.glyph;

/// How high a notice's first line stands, its icon included. Internal.
double cloudyNoticeLine(BuildContext context) {
  const line = CloudyType.row;
  return math.max(
    CloudyControls.glyph,
    MediaQuery.textScalerOf(context).scale(line.fontSize!) * line.height!,
  );
}

/// The icon that leads a notice, in a box as high as the first line, so it
/// stands level with it at any text size. Internal.
class CloudyCalloutMark extends StatelessWidget {
  /// Constructs the mark of [callout].
  const CloudyCalloutMark(this.callout, {super.key});

  /// The notice it leads.
  final CloudyCallout callout;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    return SizedBox(
      width: CloudyControls.glyph,
      height: cloudyNoticeLine(context),
      child: Center(
        child: SizedBox.square(
          dimension: CloudyControls.glyph,
          child: CloudySwap(
            inTurn: true,
            state: switch (callout.icon) {
              null => callout.variant,
              final icon => (icon.runtimeType, icon.key),
            },
            grows: true,
            focus: false,
            alignment: Alignment.center,
            child: IconTheme(
              data: IconThemeData(
                color: cloudyCalloutStatus(p, callout.variant),
                size: CloudyControls.glyph,
              ),
              child: callout.icon ?? CloudyIcon(_glyphs[callout.variant]!),
            ),
          ),
        ),
      ),
    );
  }
}

/// Marks a subtree whose announcement an ancestor owns, as the data table
/// does for its failure seat and a callout that is read out for its own
/// content: a callout under it drops its live region, and a labelled
/// `CloudySpinner` built in the owner's first frame, the frame its region
/// arrives in, posts nothing of its own, so that arrival is one post. A
/// spinner the app adds or relabels in any later frame posts its own label, a
/// frame after the arrival included. Internal.
class CloudyAnnouncementOwner extends StatefulWidget {
  /// Constructs the marker.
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

  /// Whether something round [context] reads it out as it comes: an owner, or
  /// a region of the app's own.
  static bool reads(BuildContext context) {
    if (owns(context)) return true;
    var reads = false;
    context.visitAncestorElements((element) {
      reads = switch (element.widget) {
        Semantics(
          properties: SemanticsProperties(liveRegion: true) ||
              SemanticsProperties(
                role: SemanticsRole.alert || SemanticsRole.status,
              ),
        ) =>
          true,
        _ => false,
      };
      return !reads;
    });
    return reads;
  }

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

/// The live region of [notice] round [child]: an alert when it is a danger,
/// else a status. Internal.
class CloudyLiveNotice extends StatefulWidget {
  /// Constructs the region.
  CloudyLiveNotice({
    required this.notice,
    required this.child,
    this.label,
    this.heard = false,
  }) : super(
         // One that turns into another variant by itself comes anew.
         key: notice.pageNotice == null ? ValueKey(notice.variant) : null,
       );

  /// What it reads out.
  final CloudyCallout notice;

  /// The words of it that stand on a button in [child], which no region round
  /// the button can hear.
  final String? label;

  /// Whether the person has done something with it: nothing of it is news.
  final bool heard;

  /// The notice as it is drawn.
  final Widget child;

  @override
  State<CloudyLiveNotice> createState() => _CloudyLiveNoticeState();
}

class _CloudyLiveNoticeState extends State<CloudyLiveNotice>
    with AutomaticKeepAliveClientMixin {
  static final RegExp _figures = RegExp(r'\p{N}+', unicode: true);

  // A list that threw it away would bring back a new one, and that is news.
  @override
  bool get wantKeepAlive => !_stands;

  String _says = '';
  bool _live = false;

  // Whether a reader has got it.
  bool _met = false;

  String get _saysNow => widget.notice.spokenLines.join('\n');

  // Words with other figures in them, as a count of seconds, are the same
  // notice, which has been read; other words are another one.
  static String _known(String says) => says.replaceAll(_figures, '0');

  // Whether the app asked for a region that stands as long as the notice.
  bool get _stands => widget.notice.pageNotice != null;

  @override
  void initState() {
    super.initState();
    _says = _saysNow;
    // One that a finger comes upon in a list has been there before.
    final list = context.findAncestorStateOfType<ScrollableState>()?.position;
    final back =
        list != null &&
        list.axis == Axis.vertical &&
        list.isScrollingNotifier.value &&
        list.userScrollDirection != ScrollDirection.idle;
    var child = context as Element;
    context.visitAncestorElements((above) {
      final key = child.widget.key;
      _place[above] = (child.widget.runtimeType, key is UniqueKey ? null : key);
      _at[above] = switch (child.slot) {
        final int at || IndexedSlot(index: final at) => at,
        _ => 0,
      };
      child = above;
      return true;
    });
    if (!widget.heard && (_stands || !back)) _come();
    _all.add(this);
  }

  @override
  void dispose() {
    _all.remove(this);
    _go();
    super.dispose();
  }

  @override
  void didUpdateWidget(CloudyLiveNotice oldWidget) {
    super.didUpdateWidget(oldWidget);
    final says = _saysNow;
    if (says != _says) {
      final another = _known(says) != _known(_says);
      _go();
      _says = says;
      if (another || _stands) {
        _come();
      } else {
        // Not read by itself; but one row on, it can be another's words.
        if (_met) _live = false;
        _came.add(this);
        _settle();
      }
    }
    if (widget.heard && !oldWidget.heard) _live = false;
  }

  // In a list without keys a row that comes or goes gives the notices after it
  // another state. One of those is no news: in the same picture its words have
  // left another row of that list. Who has left is known once it is done.
  static final Set<_CloudyLiveNoticeState> _all = {};
  static final Set<_CloudyLiveNoticeState> _came = {};
  static final List<_Notice> _left = [];

  // Whether a reader is told nothing of it for now. Android reads out a region
  // only as it gets its words, and never one that is out of sight just then.
  bool _waits = false;

  // What is round it, and the part of each it lies in: its type and its key,
  // by which Flutter knows it, but for one that no other could have.
  final Map<Element, (Type, Key?)> _place = {};

  // And where among the parts of each that is.
  final Map<Element, int> _at = {};

  // How many rows [from] lay away from this one.
  int _off(_Notice from) {
    final both = _place.keys.firstWhere(from.place.containsKey);
    return (_at[both]! - from.at[both]!).abs();
  }

  _Notice get _now => (
    what: (widget.key, _known(_says)),
    says: _says,
    place: _place,
    at: _at,
    news: _live && !_met,
  );

  // Whether [from] lay in the same kind of row as this one lies in now.
  bool _moved(_Notice from) {
    if (from.what != _now.what) return false;
    final both = _place.keys.where(from.place.containsKey).firstOrNull;
    List<Type> kinds(Map<Element, (Type, Key?)> place) => [
      for (final MapEntry(value: (type, _)) in place.entries.takeWhile(
        (entry) => entry.key != both,
      ))
        type,
    ];
    return both != null &&
        from.place[both] == _place[both] &&
        listEquals(kinds(from.place), kinds(_place));
  }

  void _come() {
    _live = true;
    _met = false;
    final others = _all.where((one) => one != this).map((one) => one._now);
    if (_stands || !_left.followedBy(others).any(_moved)) return;
    _waits = true;
    _came.add(this);
    _settle();
  }

  void _go() {
    if (_stands) return;
    _left.add(_now);
    _settle();
  }

  static void _settle() {
    if (_left.length + _came.length > 1) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final came = _came.where((one) => one.mounted).toList();
      final news = {for (final one in came) one: true};
      // Of several with its words, what left is the nearest that says the same
      // to the figure, else the one in its place.
      for (final same in [true, false]) {
        _left.removeWhere((from) {
          final to = came.where(
            (one) =>
                one._moved(from) &&
                (same ? one._says == from.says : one._off(from) == 0),
          );
          if (to.isEmpty) return false;
          final one = to.reduce((a, b) => b._off(from) < a._off(from) ? b : a);
          came.remove(one);
          news[one] = from.news;
          return true;
        });
      }
      news.forEach((one, live) {
        final alone = came.contains(one);
        if (alone) one._met = false;
        final waits = alone && !one._waits;
        if (one._live != live || one._waits != waits) {
          one._turn(live: live, waits: waits);
        }
      });
      _came.clear();
      _left.clear();
    });
  }

  void _turn({required bool live, required bool waits}) => setState(() {
    _live = live;
    _waits = waits;
  });

  // What a reader could not get at for a while is new to it as it comes back,
  // whatever took it away.
  void _told(SemanticsNode node) {
    if (_came.contains(this)) return;
    final there = node.attached;
    final hidden =
        node.flagsCollection.isHidden &&
        defaultTargetPlatform != TargetPlatform.iOS;
    _met |= there && !hidden && !_waits;
    final live = _live && (there || !_met || _stands);
    final waits = live && !_met && (there ? hidden : _waits);
    if (live == _live && waits == _waits) return;
    cloudyOutOfBuild(() {
      if (mounted) _turn(live: live, waits: waits);
    });
  }

  // The framework rejects a role and a live region on one node, and only the
  // live region announces on iOS and Android, so the role node wraps the live
  // one. The notice owns what sits in it, so its arrival is one post: a
  // labelled spinner built in its first frame keeps its label and posts
  // nothing, and posts its own once built or relabelled later.
  @override
  Widget build(BuildContext context) {
    super.build(context);
    return _Role(
      role: widget.notice.variant == CloudyCalloutVariant.danger
          ? SemanticsRole.alert
          : SemanticsRole.status,
      told: _told,
      child: ExcludeSemantics(
        excluding: _waits,
        child: Semantics(
          container: true,
          liveRegion: _live,
          label: _live ? widget.label : null,
          child: CloudyAnnouncementOwner(child: widget.child),
        ),
      ),
    );
  }
}

/// A notice in its place, and whether nobody has heard of it yet.
typedef _Notice = ({
  (Key?, String) what,
  String says,
  Map<Element, (Type, Key?)> place,
  Map<Element, int> at,
  bool news,
});

/// A node with a role round [child], which calls [told] with itself whenever a
/// screen reader has been told of the page.
class _Role extends Semantics {
  _Role({required super.role, required this.told, required super.child})
    : super(container: true);

  final ValueChanged<SemanticsNode> told;

  @override
  RenderSemanticsAnnotations createRenderObject(BuildContext context) =>
      _RenderRole(told, properties: properties);
}

class _RenderRole extends RenderSemanticsAnnotations {
  _RenderRole(this._told, {required super.properties}) : super(container: true);

  final ValueChanged<SemanticsNode> _told;

  late SemanticsNode _node;
  SemanticsOwner? _tells;

  void _tell() => _told(_node);

  @override
  void assembleSemanticsNode(
    SemanticsNode node,
    SemanticsConfiguration config,
    Iterable<SemanticsNode> children,
  ) {
    super.assembleSemanticsNode(node, config, children);
    _node = node;
    final tells = owner!.semanticsOwner!;
    if (identical(tells, _tells)) return;
    _tells?.removeListener(_tell);
    _tells = tells..addListener(_tell);
  }

  @override
  void dispose() {
    _tells?.removeListener(_tell);
    super.dispose();
  }
}

/// One notice.
///
/// ```dart
/// CloudyCallout(
///   variant: CloudyCalloutVariant.warning,
///   title: 'Your card expires in 6 days',
///   body: 'Runs keep going until 7 september, then queue.',
///   actions: [
///     CloudyButton(label: 'Update card', onPressed: openBilling),
///   ],
///   onDismiss: hideNotice,
///   dismissLabel: 'Dismiss the card notice',
/// )
/// ```
///
/// Several at once on one page go into a `CloudyNotices`, which folds them
/// into the worst.
///
/// A screen reader reads a warning or a danger out as it comes; see
/// [pageNotice]. Inside a block or a `CloudyCard` it is a nested one; as a
/// `CloudyDataTable`'s failure or empty row it fills the row.
class CloudyCallout extends StatefulWidget implements CloudyOwnBlock {
  /// Constructs a [CloudyCallout].
  const CloudyCallout({
    required this.body,
    super.key,
    this.title,
    this.bodySpan,
    this.variant = CloudyCalloutVariant.neutral,
    this.actions = const [],
    this.onDismiss,
    this.dismissLabel,
    this.icon,
    this.bleed = false,
    this.pageNotice,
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

  /// Drawn in place of [body], which a screen reader still reads: for a body
  /// that holds a `CloudyProse.address` or a `CloudyProse.code`. With a
  /// `CloudyProse.link` in it a screen reader reads the span instead, to reach
  /// the link.
  final InlineSpan? bodySpan;

  /// What it weighs: its tone and its icon.
  final CloudyCalloutVariant variant;

  /// The way out: its buttons, at the end edge. They stay together, beside all
  /// of the words where the [title] and a [body] of one line both leave them
  /// room, and go under everything where one does not.
  final List<Widget> actions;

  /// Called once, when the callout is gone. Null drops the dismiss control.
  final VoidCallback? onDismiss;

  /// The dismiss control's accessible name, required with [onDismiss].
  final String? dismissLabel;

  /// Replaces the variant's icon: a running operation puts a spinner there. In
  /// a notice that is read out or a `CloudyDataTable` failure, a labelled
  /// spinner built in the frame the notice or failure arrives posts nothing of
  /// its own; one the app adds or relabels a frame or more later posts its own
  /// label.
  final Widget? icon;

  /// A page-wide notice with its own side insets and a column of words.
  final bool bleed;

  /// Whether a screen reader reads it out by itself when it arrives, as a
  /// status, a [CloudyCalloutVariant.danger] as an alert. Null, the default,
  /// does so for a [CloudyCalloutVariant.warning] and a danger, once: where
  /// only the figures in it change later, a count of seconds, it keeps still,
  /// and other words are another notice. False never does.
  ///
  /// True does so for any variant, and again whenever its text changes: for a
  /// condition the whole page is under that is no warning.
  ///
  /// It is read once, whoever reads it: under a `CloudyDataTable`'s failure,
  /// another notice that is read out, or a [Semantics] of the app's with
  /// `liveRegion` or the role of an alert or a status, it adds nothing. A
  /// labelled spinner in [icon] built in the notice's first frame stays
  /// readable and posts nothing of its own; one the app adds or relabels a
  /// frame or more later posts its own label, even in a frame that also changes
  /// the notice's text.
  final bool? pageNotice;

  /// The one-line form: [body] is the line, and [actions] stand at its end or,
  /// where it has no room for them, under it. A strip refuses [title],
  /// [onDismiss] and [bleed]: debug builds report each refused set once,
  /// release builds draw the strip without them. It plays its arrival on its
  /// first frame.
  final bool strip;

  /// What a screen reader reads after [body], trimmed, as the callout's
  /// text; never drawn, and not read without a body. As a `CloudyDataTable`
  /// failure the table's alert speaks it after the body too.
  final String? detail;

  /// Whether the callout is on screen. False folds it away, true unfolds it,
  /// and a change half way goes on from the place on screen. Standing, it goes
  /// over into another variant, other words and other actions by itself. What
  /// a finger holds in the list round it stays under the finger meanwhile.
  /// Reduced motion fades it and gives and takes its room at once. Folded, the
  /// callout takes no space and has no semantics node, and one that is read out
  /// as it comes is read again when it is shown.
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

  /// Whether a screen reader is told of it as it comes, where nothing round it
  /// reads it already. Internal.
  @internal
  bool get announces =>
      pageNotice ??
      variant == CloudyCalloutVariant.warning ||
          variant == CloudyCalloutVariant.danger;

  @override
  State<CloudyCallout> createState() => _CloudyCalloutState();
}

class _CloudyCalloutState extends State<CloudyCallout> {
  // A dismiss released and not yet delivered; and one that has been, which
  // keeps the callout away until it is shown again.
  bool _owed = false;
  bool _spent = false;
  // The refused params last reported, debug only.
  Set<String> _refused = const {};

  // The content keeps its state when what stands round it changes with its
  // actions.
  final GlobalKey _inside = GlobalKey(debugLabel: 'CloudyCallout content');

  @override
  void didUpdateWidget(CloudyCallout oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.shown || oldWidget.shown) return;
    // Shown again: a dismissal still owed was released on the way out this
    // turns round, so it is delivered once this frame is built.
    _spent = false;
    if (!_owed) return;
    _owed = false;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onDismiss?.call();
    }, debugLabel: 'CloudyCallout.dismiss');
  }

  void _dismiss() {
    if (_owed || _spent) return;
    setState(() => _owed = true);
  }

  void _gone() {
    if (!_owed) return;
    setState(() {
      _owed = false;
      _spent = true;
    });
    widget.onDismiss?.call();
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
                'its own form, so it draws without ${refused.join(', ')}.',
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

  @override
  Widget build(BuildContext context) {
    _checkRefused();
    final bleed = widget.bleed && !widget.strip;
    // The callout's own ground is inline: it passes the in-card marker
    // through, so a callout nested in this one's actions is still in the card,
    // and ends a table cell's fill, so that one keeps its corners.
    final nested =
        CloudyCardGround.of(context) || CloudyGround.maybeOf(context) != null;
    final corners = CloudyCardGround.fillsCell(context)
        ? BorderRadius.zero
        : nested
        ? CloudyRadii.allNested
        : CloudyRadii.allBlock;
    final tone = cloudyCalloutTone(widget.variant);
    final fold = CloudyFold(
      open: widget.shown && !_owed && !_spent,
      arrives: widget.strip,
      keeps: false,
      corners: corners,
      ground: CloudyToneFills.of(
        tone,
        CloudyTokens.of(context).palette,
        nested: nested,
      ).rest,
      onShut: _gone,
      child: CloudyOpaqueGround(
        child: Builder(
          builder: (context) => _announced(
            context,
            CloudyNoticeGround(
              key: _inside,
              tone: tone,
              nested: nested,
              child: bleed
                  ? Center(
                      heightFactor: 1,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: CloudyLayout.column - 2 * CloudySpace.edge,
                        ),
                        child: _content(context),
                      ),
                    )
                  : KeyedSubtree(child: _content(context)),
            ),
          ),
        ),
      ),
    );
    return CloudyPageRoom.beside(
      padding: EdgeInsets.symmetric(horizontal: bleed ? CloudySpace.edge : 0),
      child: CloudyApart(child: fold),
    );
  }

  Widget _content(BuildContext context) {
    // An owner speaking this callout carries its text already.
    final text = ExcludeSemantics(
      excluding: identical(
        CloudyAnnouncementOwner.maybeOf(context)?.speaks,
        widget,
      ),
      child: CloudyCalloutText(widget),
    );
    final crossed = !widget.strip && widget.onDismiss != null;
    return CloudyWithButtons(
      buttons: widget.actions,
      wrap: (button) => _read(1, button),
      room: CloudyButtonRoom(
        lead: cloudyNoticeLead,
        edge: CloudySpace.nested,
        ending: CloudySpace.between,
        top: CloudySpace.notice,
        between: CloudySpace.cut,
        under: CloudySpace.notice,
        // Under one line it would stand close under the cross.
        gap: crossed ? CloudySpace.notice : CloudySpace.action,
      ),
      // Other words take another room, which is gone over into.
      words: CloudySwap(
        room: CloudySwapRoom.glides,
        late: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const CloudyWordsPlace(CloudyWordsSpot.top),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: CloudySpace.inset,
                    vertical: CloudySpace.notice,
                  ),
                  child: CloudyCalloutMark(widget),
                ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsetsDirectional.only(
                      top: CloudySpace.notice,
                      end: crossed ? 0 : CloudySpace.inset,
                      bottom: CloudySpace.notice,
                    ),
                    child: _read(0, text, apart: !_joins(context)),
                  ),
                ),
                if (crossed)
                  CloudyWordsPlace(
                    CloudyWordsSpot.ending,
                    child: _read(2, _Dismiss(widget, _dismiss)),
                  ),
              ],
            ),
            const CloudyWordsPlace(
              CloudyWordsSpot.foot,
              child: SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }

  bool get _controls =>
      widget.actions.isNotEmpty || (!widget.strip && widget.onDismiss != null);

  // Whether the text is part of a node round it: of a live region, or, with no
  // control beside it, of whatever holds the callout.
  bool _joins(BuildContext context) =>
      widget.announces || CloudyAnnouncementOwner.reads(context) || !_controls;

  // The words are read first, whatever stands level with the title, then the
  // buttons, and the cross last.
  static Widget _read(double order, Widget child, {bool apart = true}) =>
      CloudyReadAt(order, apart: apart, child: child);

  Widget _announced(BuildContext context, Widget notice) {
    // A callout inside a notice's live region reads in that region's order,
    // and its text joins the region's announcement.
    if (CloudyAnnouncementOwner.reads(context)) return notice;
    if (widget.announces) {
      return CloudyLiveNotice(notice: widget, child: notice);
    }
    // Only a row with a control has an order to keep: a text-only callout
    // stacks its text, which then merges into a node around it (a tappable
    // card's name).
    return _controls ? CloudyReadingOrder(child: notice) : notice;
  }
}

/// Reads [child] in its turn among the parts of a notice, wherever it stands.
/// Internal.
class CloudyReadAt extends StatelessWidget {
  /// Reads [child] as number [order].
  const CloudyReadAt(
    this.order, {
    required this.child,
    super.key,
    this.apart = true,
  });

  /// Its turn.
  final double order;

  /// Whether it is a node of its own; else it joins the one round it.
  final bool apart;

  /// The part.
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: apart,
    explicitChildNodes: apart,
    sortKey: apart ? OrdinalSortKey(order) : null,
    child: child,
  );
}

/// What lies on a notice's tone: it answers a finger from there. The tone
/// itself is the ground of the fold round it, which is as large as the room
/// there is. Internal.
class CloudyNoticeGround extends StatelessWidget {
  /// Lays [child] on a notice.
  const CloudyNoticeGround({
    required this.tone,
    required this.nested,
    required this.child,
    super.key,
  });

  /// What it says.
  final CloudyTone tone;

  /// Whether it lies in another block.
  final bool nested;

  /// What lies in it.
  final Widget child;

  @override
  Widget build(BuildContext context) => KeyedSubtree(
    key: const ValueKey('cloudyCalloutBody'),
    child: CloudySlot.none(
      child: CloudyGround(tone: tone, nested: nested, child: child),
    ),
  );
}

/// A notice's words: its title over its body, or the body as its one line.
/// Internal.
class CloudyCalloutText extends StatelessWidget {
  /// Constructs the words of [callout].
  const CloudyCalloutText(this.callout, {super.key});

  /// The notice.
  final CloudyCallout callout;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    // A strip draws without the params it refuses.
    final title = callout.strip ? null : callout.title;
    final spokenTitle = title?.trim() ?? '';
    final body = CloudyCalloutBody(
      callout,
      style: callout.strip
          ? CloudyType.row.copyWith(color: p.text)
          : CloudyType.note.copyWith(color: title == null ? p.text : p.text2),
    );
    // A body alone reads as the one line of the notice, level with the icon.
    if (title == null) {
      final line = CloudyWordsPlace(CloudyWordsSpot.first, child: body);
      return callout.strip
          ? line
          : Padding(padding: const EdgeInsets.only(top: 1), child: line);
    }
    return Column(
      key: const ValueKey('cloudyCalloutText'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: CloudySpace.cut,
      children: [
        CloudyWordsPlace(
          CloudyWordsSpot.first,
          child: ExcludeSemantics(
            excluding: spokenTitle.isEmpty,
            child: CloudyNoticeWords(
              title,
              spoken: spokenTitle,
              style: CloudyType.row.copyWith(color: p.text),
            ),
          ),
        ),
        CloudyWordsPlace(CloudyWordsSpot.second, child: body),
      ],
    );
  }
}

/// A notice's body in [style], read trimmed with the detail behind it, a blank
/// one not at all. Internal.
class CloudyCalloutBody extends StatelessWidget {
  /// Constructs the body of [callout].
  const CloudyCalloutBody(this.callout, {required this.style, super.key});

  /// The notice.
  final CloudyCallout callout;

  /// The style of its words.
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final spoken = callout.body.trim();
    final detail = spoken.isEmpty ? '' : callout.detail?.trim() ?? '';
    return ExcludeSemantics(
      excluding: spoken.isEmpty,
      child: CloudyNoticeWords(
        callout.body,
        key: const ValueKey('cloudyCalloutBodyText'),
        span: callout.bodySpan,
        spoken: spoken,
        detail: detail,
        style: style,
      ),
    );
  }
}

/// Words that change where they stand: the figures that differ change in
/// place, other words cross over. They take their new room at once, which the
/// fold round them goes over into. A screen reader hears [spoken]. Internal.
class CloudyNoticeWords extends StatefulWidget {
  /// Says [text].
  const CloudyNoticeWords(
    this.text, {
    required this.spoken,
    required this.style,
    super.key,
    this.span,
    this.detail = '',
  });

  /// The words.
  final String text;

  /// Drawn in place of [text].
  final InlineSpan? span;

  /// What a screen reader says for them. It hears the words of a [span] that
  /// holds a link as they are, or it could not get at the link.
  final String spoken;

  /// What it says after them.
  final String detail;

  /// Their style.
  final TextStyle style;

  @override
  State<CloudyNoticeWords> createState() => _NoticeWordsState();
}

class _NoticeWordsState extends State<CloudyNoticeWords>
    with TickerProviderStateMixin {
  @override
  Widget build(BuildContext context) {
    final CloudyNoticeWords(:text, :span, :spoken, :detail, :style) = widget;
    final links = span != null && cloudyHoldsLink(span);
    return Semantics(
      label: links
          ? null
          : detail.isEmpty
          ? spoken
          : '$spoken\n$detail',
      hint: links && detail.isNotEmpty ? detail : null,
      child: ExcludeSemantics(
        excluding: !links,
        child: span == null
            ? CloudyWords(text, vsync: this, style: style, glidesHeight: false)
            : CloudySwap(
                state: text,
                focus: false,
                inTurn: true,
                child: cloudyHoldsGlue(span)
                    ? CloudyGluedText(span, style: style)
                    : Text.rich(span, style: style),
              ),
      ),
    );
  }
}

/// The cross: an icon in a box of its own, set so far into the notice's corner
/// that it stands level with the first line.
class _Dismiss extends StatelessWidget {
  const _Dismiss(this.callout, this.onPressed);

  final CloudyCallout callout;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    const box = CloudyControls.inRow;
    return Padding(
      padding: EdgeInsetsDirectional.only(
        top: math.max(
          0,
          CloudySpace.notice + (cloudyNoticeLine(context) - box) / 2,
        ),
        // As far from the end, and from the lower edge of a notice of one line,
        // as from the upper one.
        end: CloudySpace.between,
        bottom: CloudySpace.between,
      ),
      child: CloudyPressable(
        key: const ValueKey('cloudyCalloutClose'),
        onPressed: onPressed,
        semanticLabel: callout.dismissLabel,
        child: SizedBox.square(
          dimension: box,
          child: Center(
            child: IconTheme(
              data: IconThemeData(
                color: p.text3,
                size: CloudyControls.glyphInText,
              ),
              child: const CloudyIcon(CloudyIcons.x),
            ),
          ),
        ),
      ),
    );
  }
}
