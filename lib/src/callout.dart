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
import 'package:cloudy_xui/src/glued_text.dart';
import 'package:cloudy_xui/src/hit_area.dart';
import 'package:cloudy_xui/src/icon.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:cloudy_xui/src/with_buttons.dart';
import 'package:cloudy_xui/src/words.dart';
import 'package:cloudy_xui/src/words_joined.dart' show CloudyApart;
import 'package:flutter/foundation.dart' show internal, setEquals;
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
/// does for its failure seat and a [CloudyCallout.pageNotice] callout for its
/// own content: a page-notice callout under it drops its live region, and a
/// labelled `CloudySpinner` built in the owner's first frame, the frame its
/// region arrives in, posts nothing of its own, so that arrival is one post.
/// A spinner the app adds or relabels in any later frame posts its own
/// label, a frame after the arrival included. Internal.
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

/// The live region of a page notice round [child]: an alert when [alert],
/// else a status. Internal.
class CloudyLiveNotice extends StatelessWidget {
  /// Constructs the region.
  const CloudyLiveNotice({required this.alert, required this.child, super.key});

  /// Whether it interrupts what a reader is saying.
  final bool alert;

  /// The notice.
  final Widget child;

  // The framework rejects a role and a live region on one node, and only the
  // live region announces on iOS and Android, so the role node wraps the live
  // one. The notice owns what sits in it, so its arrival is one post: a
  // labelled spinner built in its first frame keeps its label and posts
  // nothing, and posts its own once built or relabelled later.
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    role: alert ? SemanticsRole.alert : SemanticsRole.status,
    child: Semantics(
      container: true,
      liveRegion: true,
      child: CloudyAnnouncementOwner(child: child),
    ),
  );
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
///   pageNotice: true,
/// )
/// ```
///
/// Several at once on one page go into a `CloudyNotices`, which folds them
/// into the worst.
///
/// Only a [pageNotice] announces; an inline callout announces nothing of its
/// own. Inside a block or a `CloudyCard` it is a nested one; as a
/// `CloudyDataTable`'s failure or empty row it fills the row.
class CloudyCallout extends StatefulWidget {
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
  /// a [pageNotice] or a `CloudyDataTable` failure, a labelled spinner built
  /// in the frame the notice or failure arrives posts nothing of its own; one
  /// the app adds or relabels a frame or more later posts its own label.
  final Widget? icon;

  /// A page-wide notice with its own side insets and a column of words.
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
  /// callout takes no space and has no semantics node, and a [pageNotice]
  /// announces again when it is shown.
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
    return Padding(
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
      widget.pageNotice || CloudyAnnouncementOwner.owns(context) || !_controls;

  // The words are read first, whatever stands level with the title, then the
  // buttons, and the cross last.
  static Widget _read(double order, Widget child, {bool apart = true}) =>
      CloudyReadAt(order, apart: apart, child: child);

  Widget _announced(BuildContext context, Widget notice) {
    // A callout inside a notice's live region reads in that region's order,
    // and its text joins the region's announcement.
    if (CloudyAnnouncementOwner.owns(context)) return notice;
    if (widget.pageNotice) {
      return CloudyLiveNotice(
        alert: widget.variant == CloudyCalloutVariant.danger,
        child: notice,
      );
    }
    // Only a row with a control has an order to keep: a text-only callout
    // stacks its text, which then merges into a node around it (a tappable
    // card's name, the chart's error state).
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
