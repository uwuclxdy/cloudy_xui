// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.
//
// CloudyStepsPage: a whole run of steps, and a page for each of them, as the
// content of a sheet or of a page.
//
// ignore_for_file: unnecessary_type_name_in_constructor
// The constructors keep the spelling the rest of the package has.
import 'package:cloudy_xui/src/code_selection.dart' show cloudyCopiesDrawn;
import 'package:cloudy_xui/src/glide.dart';
import 'package:cloudy_xui/src/letters.dart';
import 'package:cloudy_xui/src/natural.dart';
import 'package:cloudy_xui/src/own_way.dart';
import 'package:cloudy_xui/src/pressable.dart';
import 'package:cloudy_xui/src/reduce_motion.dart';
import 'package:cloudy_xui/src/sheet.dart'
    show CloudySheetRoute, CloudySheetScope;
import 'package:cloudy_xui/src/sheet_pages.dart';
import 'package:cloudy_xui/src/step_marks.dart';
import 'package:cloudy_xui/src/steps.dart';
import 'package:cloudy_xui/src/steps_rail.dart';
import 'package:cloudy_xui/src/steps_values.dart';
import 'package:cloudy_xui/src/swap.dart';
import 'package:cloudy_xui/src/theme.dart';
import 'package:cloudy_xui/src/tokens.dart';
import 'package:cloudy_xui/src/tone.dart' show cloudyOneUp;
import 'package:cloudy_xui/src/words_light.dart' show CloudyLightSweep;
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// All steps of a run on their rail, and the page of each step.
///
/// A step's page comes in over the list and goes back into it, by its arrow
/// and by a system back; from the list a back leaves whatever holds this. The
/// list keeps its place meanwhile. While the run goes on the list stays at its
/// end, until a finger moves it.
///
/// ```dart
/// showCloudySheet<void>(
///   context: context,
///   fits: true,
///   builder: (context, scroll) => CloudyStepsPage(steps: run.steps),
/// );
/// ```
class CloudyStepsPage extends StatefulWidget {
  /// The list of [steps], or the page of [first] in front of it.
  const CloudyStepsPage({
    required this.steps,
    super.key,
    this.title,
    this.first,
    this.controller,
    this.words = const CloudyStepsWords(),
  });

  /// The steps, first to last. One whose request can still be answered is not
  /// among them yet: that is answered where its card stands.
  final List<CloudyStep> steps;

  /// What the run came to, in place of the title it writes itself.
  final String? title;

  /// The id of the step it opens on. A back then leaves at once, as whoever
  /// came for that step never saw the list.
  final Object? first;

  /// What scrolls it. In a sheet null is the sheet's own.
  final ScrollController? controller;

  /// The words it says by itself.
  final CloudyStepsWords words;

  @override
  State<CloudyStepsPage> createState() => _CloudyStepsPageState();
}

class _CloudyStepsPageState extends State<CloudyStepsPage>
    with TickerProviderStateMixin {
  late List<CloudyStep> _steps = _taken();

  List<CloudyStep> _taken() => [
    for (final step in widget.steps)
      if (!cloudyStepWaits(step)) cloudyStepAnswered(step, widget.words.ask),
  ];

  // 0 shows the list, 1 the step.
  late final CloudyGlide _in = _glide()
    ..addListener(_settle)
    ..addListener(_fit);
  late final CloudyGlide _seen = _glide();
  // From the page of one step to that of the next.
  late final CloudyGlide _next = _rested()
    ..addListener(_fit)
    ..addListener(_nextThere);
  late final CloudyGlide _nextSeen = _rested()..addListener(_nextThere);
  final ScrollController _ownList = ScrollController();
  final ScrollController _step = ScrollController();

  late Object? _at = _known(widget.first) ? widget.first : null;
  // The step whose page the one at [_at] takes the place of, and the one asked
  // for meanwhile.
  Object? _from;
  Object? _asked;
  late bool _alone = _at != null;

  CloudyGlide _glide() => CloudyGlide(
    vsync: this,
    value: _known(widget.first) ? 1 : 0,
    spring: CloudyMotion.page,
  );

  CloudyGlide _rested() =>
      CloudyGlide(vsync: this, value: 1, spring: CloudyMotion.page);

  bool _known(Object? id) => id != null && _steps.any((step) => step.id == id);

  // The controller moves whichever of the two is in front: a sheet is dragged
  // by what its content scrolls.
  bool get _stepInFront => _in.goal == 1;
  ScrollController get _list =>
      _stepInFront && _alone ? _ownList : _given ?? _ownList;
  ScrollController? get _given => widget.controller ?? _sheets;
  ScrollController? _sheets;

  // How high the head and the body of each page are, however much of them is
  // in sight. The list has no id.
  final Map<Object, ({double head, double body})> _heights = {};
  static const Object _listId = #list;
  bool _measuring = false;

  void _measured(Object page, {double? head, double? body}) {
    final was = _heights[page] ?? (head: 0, body: 0);
    _heights[page] = (head: head ?? was.head, body: body ?? was.body);
    if (_measuring) return;
    _measuring = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _measuring = false;
      if (mounted) _fit();
    });
  }

  double? _high(Object? page) => switch (_heights[page ?? _listId]) {
    (:final head, :final body) when head > 0 && body > 0 =>
      // More rails than one are taller than any stop, and never all built.
      page == null && _steps.length > _piece
          ? double.infinity
          : head + body + _under,
    _ => null,
  };

  // What keeps the end of each page clear of the home bar in a sheet, over the
  // least room the pages have there.
  double _under = 0;

  // A sheet that fits its content moves with the pages: as high as the one in
  // front, and between two of them as far as the one has slid over the other.
  void _fit() {
    final sheet = CloudySheetScope.maybeOf(context);
    // Pages of the app's own in the same sheet move it themselves.
    if (sheet == null || !sheet.fits || sheet.reader != null) return;
    final at = _high(_at);
    final next = _from != null;
    final behind = next
        ? _high(_from)
        : _alone && _stepInFront
        ? null
        : _high(null);
    if (at != null && behind != null && _at != null) {
      final way = next ? _next : _in;
      if (way.moving || way.value > 0 && way.value < 1) {
        return sheet.pass(behind, at, way.value);
      }
    }
    final front = _stepInFront ? at : _high(null);
    if (front != null) sheet.stand(front);
  }

  void _settle() {
    if (_in.moving || _in.value > 0 || _at == null) return;
    setState(() => _at = _from = _asked = null);
  }

  void _show(Object id) {
    if (_from != null) {
      // Two pages are on their way: a third waits for them.
      _asked = id;
      return;
    }
    final next = _stepInFront && _at != id;
    setState(() {
      if (next) _from = _at;
      _at = id;
    });
    if (!next) return _go(1);
    _next
      ..hold(0)
      ..go(context, 1);
    _nextSeen
      ..hold(0)
      ..go(context, 1, moves: false);
  }

  void _nextThere() {
    if (_next.moving || _nextSeen.moving || _from == null) return;
    if (_next.value < 1 || _nextSeen.value < 1) return;
    final asked = _asked;
    setState(() => _from = _asked = null);
    if (asked != null && _stepInFront && _known(asked)) _show(asked);
  }

  void _go(double to) {
    _in.go(context, to);
    _seen.go(context, to, moves: false);
    _turned();
  }

  // The sheet whose content this is: it takes a back page by page, and closes
  // from any page when it is dragged down or something beside it is tapped.
  CloudySheetRoute<Object?>? _sheet;

  void _turned() {
    final sheet = _sheet;
    if (sheet == null) return;
    sheet.pageBack = _stepInFront && !_alone ? _back : null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final sheet = CloudySheetScope.maybeOf(context);
    _sheets = sheet == null ? null : PrimaryScrollController.maybeOf(context);
    final under = sheet == null ? 0.0 : MediaQuery.paddingOf(context).bottom;
    if (under != _under) {
      _under = under;
      _measured(_listId);
    }
    // Pages of the app's own in the same sheet keep it for themselves.
    if (sheet == null ||
        !identical(ModalRoute.of(context), sheet) ||
        sheet.pageBack != null && sheet.pageBack != _back) {
      return;
    }
    _sheet = sheet;
    _turned();
  }

  void _back() {
    setState(() => _alone = false);
    _go(0);
  }

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addPostFrameCallback((_) => _toEnd());
  }

  @override
  void didUpdateWidget(CloudyStepsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _steps = _taken();
    if (_at != null && !_known(_at)) _go(0);
  }

  // A run at work when it was opened shows its newest step. A new row unfolds
  // by itself, so standing at the end in every frame is the movement.
  late bool _follows = _steps.any(
    (step) => step.state == CloudyStepState.running,
  );

  void _toEnd() {
    if (!mounted || !_follows || !_list.hasClients) return;
    // One the sheet has room for shows whole once that stands: scrolled while
    // the sheet still grows, its first rows would lie cut under the head.
    final whole = _high(null);
    if (whole != null && whole < MediaQuery.heightOf(context) * 0.4) return;
    final position = _list.position;
    if (position.pixels < position.maxScrollExtent) {
      position.jumpTo(position.maxScrollExtent);
    }
  }

  @override
  void dispose() {
    _sheet?.pageBack = null;
    _in.dispose();
    _seen.dispose();
    _next.dispose();
    _nextSeen.dispose();
    _ownList.dispose();
    _step.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = cloudyReduceMotion(context);
    final list = _alone && _stepInFront ? null : _listPage(context);
    Widget? page(Object? id) {
      final at = _steps.indexWhere((step) => step.id == id);
      return at < 0 ? null : _stepPage(context, at);
    }

    final step = page(_at);
    final from = _from == null ? null : page(_from);
    return PopScope(
      canPop: _sheet != null || !_stepInFront || _alone,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _back();
      },
      child: ClipRect(
        // As large as the page in front where a sheet asks how high that is.
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            if (list != null)
              _Slide(
                glide: _in,
                seen: _seen,
                still: still,
                away: -0.28,
                arrives: false,
                child: list,
              ),
            if (step != null)
              _Slide(
                glide: _in,
                seen: _seen,
                still: still,
                away: 1,
                arrives: true,
                child: Stack(
                  fit: StackFit.passthrough,
                  children: [
                    if (from != null)
                      _Slide(
                        key: ValueKey(_from),
                        glide: _next,
                        seen: _nextSeen,
                        still: still,
                        away: -0.28,
                        arrives: false,
                        child: from,
                      ),
                    _Slide(
                      key: ValueKey(_at),
                      glide: _next,
                      seen: _nextSeen,
                      still: still,
                      away: 1,
                      arrives: true,
                      child: step,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _failures(List<CloudyStep> failed, Object? at) {
    final p = CloudyTokens.of(context).palette;
    final words = widget.words.failures(failed.length);
    final next = failed.indexWhere((step) => step.id == at) + 1;
    return CloudyPressable(
      onPressed: () => _show(failed[next % failed.length].id),
      semanticLabel: words,
      fill: p.dangerQuiet,
      pressedFill: cloudyOneUp(p.dangerQuiet, p.danger, p),
      corners: CloudyRadii.allPill,
      child: _pill(
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: CloudySpace.nested,
          children: [
            const CloudyFailedStone(),
            CloudyLetters(
              style: CloudyType.word,
              child: Text(
                '${failed.length}',
                style: CloudyType.word.copyWith(color: p.dangerText),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _pill(Widget child) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: CloudyControls.inRow),
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: CloudySpace.inset,
        vertical: CloudySpace.nested,
      ),
      child: Center(widthFactor: 1, heightFactor: 1, child: child),
    ),
  );

  // Which step this is, and the way to all of them.
  Widget _placeOf(int index) {
    final p = CloudyTokens.of(context).palette;
    final words = widget.words;
    final place = words.place(index + 1, _steps.length);
    return CloudyPressable(
      onPressed: _back,
      semanticLabel: '$place, ${words.allSteps(_steps.length)}',
      fill: p.surface2,
      corners: CloudyRadii.allPill,
      child: _pill(
        CloudyLetters(
          style: CloudyType.word,
          child: Text(place, style: CloudyType.word.copyWith(color: p.text2)),
        ),
      ),
    );
  }

  /// [child] at the end of a page's head, where it makes its own room.
  static Widget _atEnd(Widget? child, {Object? what}) => CloudySwap(
    room: CloudySwapRoom.widens,
    inTurn: true,
    alignment: AlignmentDirectional.centerEnd,
    state: what,
    child: child == null
        ? null
        : Padding(
            padding: const EdgeInsetsDirectional.only(
              start: CloudySpace.between,
            ),
            child: child,
          ),
  );

  List<CloudyStep> get _failed => [
    for (final step in _steps)
      if (step.state == CloudyStepState.failed) step,
  ];

  // How many steps stand on one rail: a run of hundreds builds only the rails
  // in sight.
  static const int _piece = 24;

  Widget _listPage(BuildContext context) {
    final steps = _steps;
    final failed = _failed;
    // Before anything is done the head says what is being done.
    final title = widget.title ?? widget.words.titleOf(steps);
    final last = steps.lastOrNull;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CloudyNatural(
          onHeight: (height) => _measured(_listId, head: height),
          child: CloudySheetHead(
            title ??
                switch (last) {
                  CloudyStep(state: CloudyStepState.running) => cloudyGoesOn(
                    last.drawnWords,
                  ),
                  _ => last?.drawnWords ?? '',
                },
            semanticLabel: title ?? last?.words,
            end: _atEnd(
              failed.isEmpty ? null : _failures(failed, null),
              what: failed.length,
            ),
          ),
        ),
        Flexible(
          child: NotificationListener<Notification>(
            onNotification: (notification) {
              switch (notification) {
                case ScrollUpdateNotification(:final dragDetails)
                    when dragDetails != null:
                  _follows = false;
                case ScrollEndNotification(:final metrics):
                  _follows = metrics.extentAfter <= 1;
                case ScrollMetricsNotification():
                  _toEnd();
              }
              return false;
            },
            child: ListView.builder(
              controller: _list,
              padding: EdgeInsets.only(bottom: _under),
              // One rail is as high as it is; of more only those in sight are
              // ever built.
              shrinkWrap: steps.length <= _piece,
              itemCount: (steps.length / _piece).ceil(),
              itemBuilder: (context, i) => CloudyNatural(
                onHeight: i > 0
                    ? null
                    : (height) => _measured(_listId, body: height),
                child: Padding(
                  padding: EdgeInsets.only(
                    bottom: (i + 1) * _piece < steps.length
                        ? 0
                        : CloudySpace.edge,
                  ),
                  child: CloudyStepsRail(
                    open: true,
                    iconY: CloudyStepRow.iconY(context),
                    comesFrom: i > 0,
                    goesOn: (i + 1) * _piece < steps.length,
                    head: const SizedBox.shrink(),
                    rows: [
                      for (final step in steps.skip(i * _piece).take(_piece))
                        CloudyRailRow(
                          id: step.id,
                          icon: CloudyStepIcon(step),
                          running: step.state == CloudyStepState.running,
                          body: (context) => CloudyStepRow(
                            step: step,
                            words: widget.words,
                            sideways: true,
                            onPressed: step.details == null
                                ? null
                                : () => _show(step.id),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _stepPage(BuildContext context, int index) {
    final p = CloudyTokens.of(context).palette;
    final step = _steps[index];
    final failed = _failed;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CloudyNatural(
          onHeight: (height) => _measured(step.id, head: height),
          child: CloudySheetHead(
            step.state == CloudyStepState.running
                ? cloudyGoesOn(step.drawnWords)
                : step.drawnWords,
            semanticLabel: step.words,
            onBack: _alone ? null : _back,
            backLabel: widget.words.back,
            end: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _atEnd(
                  step.added == null && step.removed == null
                      ? null
                      : CloudyStepCounts(step),
                ),
                _atEnd(
                  step.state == CloudyStepState.running
                      ? Semantics(
                          label: widget.words.running,
                          child: CloudyLightSweep(
                            active: true,
                            child: CloudyStepIcon(step),
                          ),
                        )
                      : null,
                ),
                _atEnd(
                  step.state != CloudyStepState.failed
                      ? null
                      : failed.length > 1
                      ? _failures(failed, step.id)
                      : const CloudyFailedStone(),
                  what: failed.length,
                ),
                // Whoever came for one step finds the others here.
                _atEnd(_alone && _steps.length > 1 ? _placeOf(index) : null),
              ],
            ),
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            key: ValueKey(step.id),
            controller: _alone ? _given ?? _step : _step,
            padding: EdgeInsets.only(bottom: _under),
            child: CloudyNatural(
              onHeight: (height) => _measured(step.id, body: height),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  CloudySpace.inset,
                  CloudySpace.nested,
                  CloudySpace.inset,
                  CloudySpace.inset,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    CloudySwap(
                      room: CloudySwapRoom.glides,
                      inTurn: true,
                      state: step.note,
                      child: step.note == null
                          ? null
                          : Padding(
                              padding: const EdgeInsets.only(
                                bottom: CloudySpace.inset,
                              ),
                              child: cloudyCopiesDrawn(
                                step.drawnNote!,
                                CloudyOwnWay(
                                  step.drawnNote!,
                                  style: CloudyType.note.copyWith(
                                    color: p.text3,
                                  ),
                                ),
                              ),
                            ),
                    ),
                    if (step.details case final details?)
                      CloudySwap(
                        room: CloudySwapRoom.glides,
                        child: Builder(builder: details),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// One of the two pages on its way. Under reduced motion it only fades.
class _Slide extends StatelessWidget {
  const _Slide({
    required this.glide,
    required this.seen,
    required this.still,
    required this.away,
    required this.arrives,
    required this.child,
    super.key,
  });

  final CloudyGlide glide;
  final CloudyGlide seen;
  final bool still;

  // Where it stands when the other is in front, in its own widths.
  final double away;
  final bool arrives;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    // Neither has a ground of its own, so the one in front takes the place of
    // the other instead of lying over it.
    final uncovered = ClipRect(
      clipper: still || arrives ? null : _Uncovered(glide, away, rtl: rtl),
      child: child,
    );
    return AnimatedBuilder(
      animation: Listenable.merge([glide, seen]),
      builder: (context, child) {
        final off = arrives ? 1 - glide.value : glide.value;
        final faint = arrives ? 1 - seen.value : seen.value;
        final behind = off >= 1 && faint >= 1;
        return IgnorePointer(
          ignoring: (glide.goal == 1) != arrives,
          child: Visibility(
            visible: !behind,
            maintainState: true,
            child: FractionalTranslation(
              translation: Offset(still ? 0 : off * away * (rtl ? -1 : 1), 0),
              child: Opacity(
                // Fading, the old one is gone before the new one is seen.
                opacity: still
                    ? (1 - 2 * faint).clamp(0, 1)
                    : arrives
                    ? 1
                    : 1 - faint.clamp(0, 1),
                child: child,
              ),
            ),
          ),
        );
      },
      child: RepaintBoundary(child: uncovered),
    );
  }
}

/// The part of the page behind that the one in front has not reached, seen
/// from the page behind, which goes aside by [away] of its width meanwhile.
class _Uncovered extends CustomClipper<Rect> {
  _Uncovered(this.glide, this.away, {required this.rtl}) : super(reclip: glide);

  final CloudyGlide glide;
  final double away;
  final bool rtl;

  @override
  Rect getClip(Size size) {
    final front = glide.value.clamp(0.0, 1.0);
    final edge = size.width * (1 - front - front * away);
    return rtl
        ? Rect.fromLTRB(size.width - edge, 0, size.width, size.height)
        : Rect.fromLTRB(0, 0, edge, size.height);
  }

  @override
  bool shouldReclip(_Uncovered old) =>
      !identical(old.glide, glide) || old.away != away || old.rtl != rtl;
}
