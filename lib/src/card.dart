// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// The cards: a block that holds one thing of any shape, the title such a card
// leads with, and the card that leads to a page and says the one thing that
// matters there now.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/block.dart';
import 'package:cloudy_xui/src/button.dart' show CloudyButton;
import 'package:cloudy_xui/src/callout.dart' show CloudyReadAt;
import 'package:cloudy_xui/src/group.dart' show CloudyMark;
import 'package:cloudy_xui/src/opening.dart';
import 'package:cloudy_xui/src/pair.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/row.dart' show CloudyRowArrow;
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart';
import 'package:cloudy_xui/src/with_buttons.dart';
import 'package:cloudy_xui/src/words.dart';
import 'package:cloudy_xui/src/words_joined.dart' show CloudyApart;
import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:material_ui/material_ui.dart';

/// One thing of any shape on a block of its own.
///
/// ```dart
/// CloudyCard(
///   child: Column(
///     children: [
///       CloudyCardTitle('nightly', pills: const [CloudyTag('live')]),
///       BuildFacts(build),
///     ],
///   ),
/// )
/// ```
///
/// Its buttons are handed to the card, which keeps them at the end edge and
/// lets nothing follow one: the [titleAction] stands on the title's line where
/// that has room for it, and at the foot with the [actions] where it has not.
///
/// ```dart
/// CloudyCard(
///   title: const CloudyCardTitle('Q4 pricing page', note: 'Draft'),
///   hint: 'Edited 3 minutes ago',
///   actions: [
///     CloudyButton(label: 'Discard', onPressed: discard),
///     CloudyButton(
///       label: 'Delete',
///       variant: CloudyButtonVariant.danger,
///       onPressed: delete,
///     ),
///   ],
/// )
/// ```
///
/// With [onTap] the whole card is one button, and what lies in it takes no
/// press of its own. Rows that belong together are a `CloudyBlock` instead,
/// and a card that leads to a page is a [CloudyShortcutCard].
class CloudyCard extends StatelessWidget implements CloudyOwnBlock {
  /// A card round [child].
  const CloudyCard({
    super.key,
    this.title,
    this.titleAction,
    this.child,
    this.hint,
    this.actions = const [],
    this.tone,
    this.onTap,
    this.id,
    this.semanticLabel,
    this.padding = const EdgeInsets.all(CloudySpace.inset),
    this.focusNode,
    this.autofocus = false,
    this.cloud = false,
  }) : assert(
         titleAction == null || title != null,
         "CloudyCard: a titleAction is the title's button; a card without a "
         'title takes its buttons as actions',
       ),
       assert(
         onTap == null || (titleAction == null && actions.length == 0),
         'CloudyCard: a card with onTap is one button and holds no other',
       );

  /// What it is called, over the [child].
  final CloudyCardTitle? title;

  /// The one small button that belongs to the [title]. It stands at the end of
  /// the title's line; where that would take the title a line, it goes to the
  /// foot, before the [actions].
  final Widget? titleAction;

  /// What the card holds; null leaves it empty.
  final Widget? child;

  /// A count or a short hint at the start of the foot, on the line of the
  /// [actions] where it has room there and over them where it has not.
  final String? hint;

  /// The buttons at the foot, at its end: under each other from the edge where
  /// they have no room on one line. For two that fill the width, lay out a row
  /// of your own as the last part of the [child].
  final List<Widget> actions;

  /// What the card says by its tone; null is the tone it lies on, plain on
  /// the page.
  final CloudyTone? tone;

  /// Runs on a tap, Enter or Space. Null makes it a card that only shows.
  final VoidCallback? onTap;

  /// What a page grows out of the card by: see `CloudyBlockRow.id`.
  final Object? id;

  /// What a screen reader calls a card with [onTap]; null reads out what is in
  /// it.
  final String? semanticLabel;

  /// The space round [child].
  final EdgeInsetsGeometry padding;

  /// The focus node of a card with [onTap]; it makes its own when null.
  final FocusNode? focusNode;

  /// Whether a card with [onTap] takes focus when it appears.
  final bool autofocus;

  /// Whether the card floats over a hard shadow like a cloud: for the one small
  /// card of a page that is meant to stand out. It reaches [CloudySpace.nested]
  /// past the card's right and lower edge.
  final bool cloud;

  @override
  Widget build(BuildContext context) {
    final child = CloudyOpaqueGround(
      kind: CloudyGroundKind.card,
      child: _AsWide(
        child: title == null && hint == null && actions.isEmpty
            ? this.child
            : _Parts(this),
      ),
    );
    final ground = CloudyGround.maybeOf(context);
    // The one row of a block, straight in its place: a card laid beside
    // others in a line that has no end keeps its own width.
    final card = CloudySlot(
      tone: tone ?? ground?.tone ?? CloudyTone.plain,
      nested: ground != null,
      first: true,
      last: true,
      child: onTap == null
          ? CloudyBlockRow(minHeight: 0, padding: padding, child: child)
          : CloudyBlockRow.pressable(
              minHeight: 0,
              padding: padding,
              onPressed: onTap,
              id: id,
              semanticLabel: semanticLabel,
              focusNode: focusNode,
              autofocus: autofocus,
              child: child,
            ),
    );
    if (!cloud) return CloudyApart(child: card);
    return CustomPaint(
      painter: _Cloud(
        CloudyTokens.of(context).palette.cel,
        ground == null ? CloudyRadii.allBlock : CloudyRadii.allNested,
      ),
      child: CloudyApart(child: card),
    );
  }
}

/// The title of a card over what it holds, and the foot under both.
class _Parts extends StatelessWidget {
  const _Parts(this.card);

  final CloudyCard card;

  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final CloudyCard(:title, :titleAction, :child, :hint, :actions) = card;
    // Without a button the card's texts still join the node round it.
    final apart = titleAction != null || actions.isNotEmpty;
    return Semantics(
      container: apart,
      explicitChildNodes: apart,
      textDirection: Directionality.of(context),
      child: CloudyWithButtons(
        buttons: [?titleAction],
        footButtons: actions,
        wrap: (button) => CloudyReadAt(1, apart: apart, child: button),
        room: const CloudyButtonRoom(gap: CloudySpace.inset, lineIsRow: true),
        words: CloudySwap(
          room: CloudySwapRoom.glides,
          late: false,
          child: CloudyReadAt(
            0,
            apart: apart,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (title != null)
                  CloudyWordsPlace(CloudyWordsSpot.first, child: title),
                if (child != null)
                  Padding(
                    key: const ValueKey('child'),
                    padding: EdgeInsets.only(
                      top: title == null ? 0 : CloudySpace.inset,
                    ),
                    child: child,
                  ),
                if (hint != null)
                  CloudyWordsPlace(
                    CloudyWordsSpot.hint,
                    child: CloudyClock(
                      builder: (context, vsync) => CloudyWords(
                        hint,
                        vsync: vsync,
                        style: CloudyType.note.copyWith(color: p.text4),
                      ),
                    ),
                  ),
                const CloudyWordsPlace(CloudyWordsSpot.foot),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Cloud extends CustomPainter {
  const _Cloud(this.color, this.corners);

  final Color color;
  final BorderRadius corners;

  static const Offset _off = Offset(CloudySpace.nested, CloudySpace.nested);

  @override
  void paint(Canvas canvas, Size size) =>
      canvas.drawRRect(corners.toRRect(_off & size), Paint()..color = color);

  @override
  bool shouldRepaint(_Cloud oldDelegate) =>
      color != oldDelegate.color || corners != oldDelegate.corners;
}

/// Hands its child the whole width where there is one, and its own width in a
/// line that has no end.
class _AsWide extends SingleChildRenderObjectWidget {
  const _AsWide({super.child});

  @override
  RenderProxyBox createRenderObject(BuildContext context) => _RenderAsWide();
}

class _RenderAsWide extends RenderProxyBox {
  BoxConstraints _wide(BoxConstraints constraints) =>
      constraints.hasBoundedWidth
      ? constraints.tighten(width: constraints.maxWidth)
      : constraints;

  @override
  void performLayout() => size =
      (child?..layout(_wide(constraints), parentUsesSize: true))?.size ??
      computeSizeForNoChild(_wide(constraints));

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      super.computeDryLayout(_wide(constraints));
}

/// What a card or a page's part is called, with what is to be known about it
/// at the end of the line: pills, an age. They go under the title where the
/// line is too short for both.
///
/// ```dart
/// CloudyCardTitle(
///   'nightly',
///   note: 'Every day at 3:00',
///   pills: const [CloudyTag('live'), CloudyTag('2 waiting')],
/// )
/// ```
class CloudyCardTitle extends StatefulWidget {
  /// The title [title].
  const CloudyCardTitle(
    this.title, {
    super.key,
    this.note,
    this.pills = const [],
    this.large = false,
  });

  /// The name.
  final String title;

  /// A quiet line under the name.
  final String? note;

  /// What ends the line, in order: tags and words. Several of them break into
  /// lines of their own. A button is none of them, since the card's text would
  /// follow it once it goes under the title: it is the card's
  /// [CloudyCard.titleAction], and debug builds report one in here.
  final List<Widget> pills;

  /// Whether this is the one thing the page is about, set as large as a page's
  /// title.
  final bool large;

  @override
  State<CloudyCardTitle> createState() => _CloudyCardTitleState();
}

class _CloudyCardTitleState extends State<CloudyCardTitle>
    with TickerProviderStateMixin {
  // Whether the button among the pills was reported, debug only.
  bool _refused = false;

  // A button can sit in anything an app wraps round it, so the built pills are
  // looked through.
  void _checkPills() {
    assert(() {
      if (widget.pills.isEmpty || _refused) return true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _refused || !_holdsButton(context as Element)) return;
        _refused = true;
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: FlutterError.fromParts([
              ErrorSummary('CloudyCardTitle: pills hold a button.'),
              ErrorDescription(
                'Where the title "${widget.title}" leaves its pills no room '
                "they go under it, and the card's text would follow the "
                'button.',
              ),
              ErrorHint(
                'Pass the title to CloudyCard.title and the button to '
                'CloudyCard.titleAction.',
              ),
            ]),
            library: 'cloudy_xui',
          ),
        );
      });
      return true;
    }(), 'looks for a button among the pills in debug builds only');
  }

  static bool _holdsButton(Element at) {
    if (at.widget is CloudyButton) return true;
    var holds = false;
    at.visitChildElements((child) => holds = holds || _holdsButton(child));
    return holds;
  }

  @override
  Widget build(BuildContext context) {
    _checkPills();
    final p = CloudyTokens.of(context).palette;
    final CloudyCardTitle(:title, :note, :pills, :large) = widget;
    final text = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: (large ? CloudyType.title : CloudyType.name).copyWith(
              color: p.text,
            ),
          ),
        ),
        CloudyWords(
          note,
          key: ValueKey(title),
          vsync: this,
          style: CloudyType.note.copyWith(color: p.text4),
        ),
      ],
    );
    if (pills.isEmpty) return text;
    return CloudyPair(
      text: text,
      end: DefaultTextStyle.merge(
        style: CloudyType.note.copyWith(color: p.text4),
        child: Wrap(
          spacing: CloudySpace.nested,
          runSpacing: CloudySpace.nested,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: pills,
        ),
      ),
    );
  }
}

/// A card that leads to a page and says the one thing that matters there now.
///
/// ```dart
/// CloudyShortcutCard(
///   'Jobs',
///   leading: const CloudyIcon(CloudyIcons.terminal),
///   figure: '2 need you',
///   aside: '4 min',
///   line: 'Which cookie should win when both are set?',
///   tone: CloudyTone.needsYou,
///   onPressed: () => open(Section.jobs),
/// )
/// ```
class CloudyShortcutCard extends StatefulWidget {
  /// A card that leads to [title].
  const CloudyShortcutCard(
    this.title, {
    required this.figure,
    required this.onPressed,
    super.key,
    this.leading,
    this.aside,
    this.line,
    this.child,
    this.tone,
    this.id,
    this.semanticLabel,
  });

  /// Where it leads.
  final String title;

  /// A drawing before [title].
  final Widget? leading;

  /// The one thing to know, in a word or three.
  final String figure;

  /// A small fact at the end of the figure's line: an age, a share.
  final String? aside;

  /// One line that explains the figure.
  final String? line;

  /// Anything more, under the line: a gauge, the first row of the page. It
  /// takes no press of its own, and a screen reader hears it only through
  /// [semanticLabel].
  final Widget? child;

  /// What the card says by its tone; the figure takes its colour from it.
  final CloudyTone? tone;

  /// Runs on a press; null leaves the card without one.
  final VoidCallback? onPressed;

  /// What the page grows out of the card by: see `CloudyBlockRow.id`.
  final Object? id;

  /// What a screen reader says for the card; null says its texts.
  final String? semanticLabel;

  @override
  State<CloudyShortcutCard> createState() => _CloudyShortcutCardState();
}

class _CloudyShortcutCardState extends State<CloudyShortcutCard>
    with TickerProviderStateMixin {
  @override
  Widget build(BuildContext context) {
    final p = CloudyTokens.of(context).palette;
    final CloudyShortcutCard(:title, :figure, :aside, :line, :tone) = widget;
    final says = switch (tone) {
      CloudyTone.needsYou => p.warning,
      CloudyTone.stopped => p.dangerText,
      _ => p.text,
    };
    final figureText = CloudyWords(
      figure,
      key: ValueKey(('figure', title)),
      vsync: this,
      style: CloudyType.title.copyWith(color: says),
    );
    final card = CloudyBlock(
      tone: tone,
      children: [
        CloudyBlockRow.pressable(
          onPressed: widget.onPressed,
          id: widget.id,
          semanticLabel:
              widget.semanticLabel ?? [title, figure, ?line, ?aside].join(', '),
          padding: const EdgeInsets.all(CloudySpace.inset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (widget.leading case final leading?) ...[
                    CloudyMark(child: leading),
                    const SizedBox(width: CloudySpace.beside),
                  ],
                  Expanded(
                    child: widget.id == null
                        ? Text(
                            title,
                            style: CloudyType.word.copyWith(color: p.text3),
                          )
                        : CloudyHero(
                            tag: 'name',
                            words: title,
                            child: Text(
                              title,
                              style: CloudyType.word.copyWith(color: p.text3),
                            ),
                          ),
                  ),
                  CloudyRowArrow(colour: p.text4),
                ],
              ),
              const SizedBox(height: 4),
              if (aside case final aside?)
                CloudyPair(
                  text: figureText,
                  underGap: 0,
                  end: CloudyWords(
                    aside,
                    key: ValueKey(('aside', title)),
                    vsync: this,
                    keeps: AlignmentDirectional.centerEnd,
                    style: CloudyType.note.copyWith(
                      color: p.text4,
                      fontFeatures: CloudyType.tnum,
                    ),
                  ),
                )
              else
                figureText,
              CloudyWords(
                line,
                key: ValueKey(('line', title)),
                vsync: this,
                style: CloudyType.note.copyWith(color: p.text4),
              ),
              if (widget.child case final child?)
                Padding(
                  padding: const EdgeInsets.only(top: CloudySpace.between),
                  child: child,
                ),
            ],
          ),
        ),
      ],
    );
    return CloudyApart(child: card);
  }
}
